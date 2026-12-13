import { query, tx } from '../db.js';
import { AppError } from '../errors.js';
import { CLAIM_STATUS as CS, REPORT_STATUS as RS } from '../domain/constants.js';
import { photoPaths, str, uuid } from '../validate.js';
import { notify, systemMessage } from './helpers.js';

const isOpen = (status) => status === CS.PENDING || status === CS.NEED_MORE_INFO;

const SELECT_CLAIM = `
  SELECT c.*,
         r.title       AS report_title,
         r.reporter_id AS report_owner_id,
         r.status      AS report_status,
         ou.display_name AS report_owner_name,
         cu.display_name AS claimant_name,
         COALESCE(
           (SELECT json_agg(p.file_path ORDER BY p.position, p.created_at)
              FROM claim_photos p WHERE p.claim_id = c.id),
           '[]'::json
         ) AS evidence
    FROM claims c
    JOIN reports r  ON r.id  = c.report_id
    JOIN users  ou  ON ou.id = r.reporter_id
    JOIN users  cu  ON cu.id = c.claimant_id`;

export function toClaim(row, reportSecretHints) {
  const claim = {
    id: row.id,
    reportId: row.report_id,
    reportTitle: row.report_title,
    reportStatus: row.report_status,
    reportOwnerId: row.report_owner_id,
    reportOwnerName: row.report_owner_name,
    claimantId: row.claimant_id,
    claimantName: row.claimant_name,
    status: row.status,
    answers: row.answers,
    whenWhere: row.when_where,
    evidence: row.evidence ?? [],
    ownerNote: row.owner_note,
    extraInfo: row.extra_info,
    rejectReason: row.reject_reason,
    ownerConfirmedAt: row.owner_confirmed_at,
    finderConfirmedAt: row.finder_confirmed_at,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
  if (reportSecretHints !== undefined) claim.reportSecretHints = reportSecretHints;
  return claim;
}

/**
 * Kunci laporan lalu klaimnya (selalu urutan yang sama: laporan dulu, baru klaim)
 * agar dua permintaan bersamaan tidak saling menunggu selamanya (deadlock).
 */
async function lockClaim(c, claimId) {
  uuid(claimId, 'Klaim');
  const pre = await c.query(`SELECT report_id FROM claims WHERE id = $1`, [claimId]);
  if (pre.rows.length === 0) throw AppError.notFound('Klaim tidak ditemukan.');
  const rep = await c.query(`SELECT * FROM reports WHERE id = $1 FOR UPDATE`, [pre.rows[0].report_id]);
  const cl = await c.query(`SELECT * FROM claims WHERE id = $1 FOR UPDATE`, [claimId]);
  if (cl.rows.length === 0 || rep.rows.length === 0) throw AppError.notFound('Klaim tidak ditemukan.');
  return { claim: cl.rows[0], report: rep.rows[0] };
}

async function userName(c, userId) {
  const { rows } = await c.query(`SELECT display_name FROM users WHERE id = $1`, [userId]);
  return rows[0]?.display_name ?? 'Seseorang';
}

async function hasOtherOpenClaims(c, reportId, exceptClaimId) {
  const { rows } = await c.query(
    `SELECT 1 FROM claims
      WHERE report_id = $1 AND id <> $2 AND status IN ('pending', 'need_more_info') LIMIT 1`,
    [reportId, exceptClaimId],
  );
  return rows.length > 0;
}

// ------------------------------------------------------------------ baca

/** Detail klaim. Hanya pengklaim dan penemu yang boleh melihat. */
export async function getClaim(userId, claimId) {
  uuid(claimId, 'Klaim');
  const { rows } = await query(`${SELECT_CLAIM} WHERE c.id = $1`, [claimId]);
  const row = rows[0];
  if (!row || (row.claimant_id !== userId && row.report_owner_id !== userId)) {
    throw AppError.notFound('Klaim tidak ditemukan.');
  }
  let hints;
  if (row.report_owner_id === userId) {
    const s = await query(`SELECT secret_hints FROM report_secrets WHERE report_id = $1`, [row.report_id]);
    hints = s.rows[0]?.secret_hints ?? null;
  }
  return toClaim(row, hints);
}

export async function listByClaimant(userId) {
  const { rows } = await query(
    `${SELECT_CLAIM} WHERE c.claimant_id = $1 ORDER BY c.updated_at DESC`,
    [userId],
  );
  return rows.map((r) => toClaim(r));
}

export async function listForFinder(userId) {
  const { rows } = await query(
    `${SELECT_CLAIM} WHERE r.reporter_id = $1 ORDER BY c.updated_at DESC`,
    [userId],
  );
  return rows.map((r) => toClaim(r));
}

export async function listForReport(userId, reportId) {
  uuid(reportId, 'Laporan');
  const rep = await query(`SELECT reporter_id FROM reports WHERE id = $1`, [reportId]);
  if (rep.rows.length === 0) throw AppError.notFound('Laporan tidak ditemukan.');
  if (rep.rows[0].reporter_id !== userId) {
    throw AppError.forbidden('Hanya pelapor yang bisa melihat klaim masuk.');
  }
  const { rows } = await query(
    `${SELECT_CLAIM} WHERE c.report_id = $1 ORDER BY c.created_at DESC`,
    [reportId],
  );
  return rows.map((r) => toClaim(r));
}

// ------------------------------------------------------------------ ubah

export async function createClaim(userId, reportId, input) {
  uuid(reportId, 'Laporan');
  const answers = str(input.answers, 'Ciri khusus', { min: 15, max: 1500 });
  const whenWhere = str(input.whenWhere, 'Kapan dan di mana hilang', { min: 5, max: 500 });
  const evidence = photoPaths(input.evidencePaths, 'Foto bukti', 3);

  const claimId = await tx(async (c) => {
    const rep = await c.query(`SELECT * FROM reports WHERE id = $1 FOR UPDATE`, [reportId]);
    const report = rep.rows[0];
    if (!report) throw AppError.notFound('Laporan tidak ditemukan.');
    if (report.type !== 'found') {
      throw AppError.conflict('Klaim hanya bisa diajukan untuk barang yang ditemukan.');
    }
    if (report.status !== RS.ACTIVE && report.status !== RS.UNDER_CLAIM) {
      throw AppError.conflict('Laporan ini sudah tidak menerima klaim.');
    }
    if (report.reporter_id === userId) {
      throw AppError.conflict('Kamu tidak bisa mengklaim laporanmu sendiri.');
    }
    const dup = await c.query(
      `SELECT 1 FROM claims WHERE report_id = $1 AND claimant_id = $2 AND status <> 'cancelled'`,
      [reportId, userId],
    );
    if (dup.rows.length > 0) {
      throw AppError.conflict('Kamu sudah pernah mengajukan klaim untuk barang ini.', 'duplicate_claim');
    }

    const ins = await c.query(
      `INSERT INTO claims (report_id, claimant_id, answers, when_where)
       VALUES ($1, $2, $3, $4) RETURNING id`,
      [reportId, userId, answers, whenWhere],
    );
    const id = ins.rows[0].id;
    for (let i = 0; i < evidence.length; i++) {
      await c.query(`INSERT INTO claim_photos (claim_id, file_path, position) VALUES ($1, $2, $3)`, [
        id,
        evidence[i],
        i,
      ]);
    }
    await c.query(`UPDATE reports SET status = $2, updated_at = now() WHERE id = $1`, [
      reportId,
      RS.UNDER_CLAIM,
    ]);
    const name = await userName(c, userId);
    await notify(c, report.reporter_id, 'Klaim baru masuk', `${name} mengklaim "${report.title}".`, `/claims/${id}`);
    return id;
  });
  return getClaim(userId, claimId);
}

/** Penemu meminta info tambahan. */
export async function requestInfo(userId, claimId, message) {
  const text = str(message, 'Pertanyaan', { min: 5, max: 500 });
  await tx(async (c) => {
    const { claim, report } = await lockClaim(c, claimId);
    if (report.reporter_id !== userId) {
      throw AppError.forbidden('Hanya penemu yang bisa meminta info tambahan.');
    }
    if (claim.status !== CS.PENDING) {
      throw AppError.conflict('Klaim ini tidak sedang menunggu review.');
    }
    await c.query(
      `UPDATE claims SET status = $2, owner_note = $3, updated_at = now() WHERE id = $1`,
      [claimId, CS.NEED_MORE_INFO, text],
    );
    await notify(
      c,
      claim.claimant_id,
      'Penemu butuh info tambahan',
      `Jawab pertanyaan untuk "${report.title}".`,
      `/claims/${claimId}`,
    );
  });
  return getClaim(userId, claimId);
}

/** Pengklaim menjawab permintaan info tambahan. */
export async function submitExtraInfo(userId, claimId, text) {
  const info = str(text, 'Jawaban', { min: 5, max: 1000 });
  await tx(async (c) => {
    const { claim, report } = await lockClaim(c, claimId);
    if (claim.claimant_id !== userId) {
      throw AppError.forbidden('Hanya pengklaim yang bisa mengirim info tambahan.');
    }
    if (claim.status !== CS.NEED_MORE_INFO) {
      throw AppError.conflict('Penemu tidak sedang meminta info tambahan.');
    }
    await c.query(
      `UPDATE claims SET status = $2, extra_info = $3, updated_at = now() WHERE id = $1`,
      [claimId, CS.PENDING, info],
    );
    const name = await userName(c, userId);
    await notify(c, report.reporter_id, 'Info tambahan diterima', `${name} menjawab pertanyaanmu.`, `/claims/${claimId}`);
  });
  return getClaim(userId, claimId);
}

/** Penemu menyetujui klaim: klaim lain otomatis ditolak, chat dibuka. */
export async function approveClaim(userId, claimId) {
  await tx(async (c) => {
    const { claim, report } = await lockClaim(c, claimId);
    if (report.reporter_id !== userId) {
      throw AppError.forbidden('Hanya penemu yang bisa menyetujui klaim.');
    }
    if (!isOpen(claim.status)) throw AppError.conflict('Klaim ini sudah diproses.');

    await c.query(`UPDATE claims SET status = $2, updated_at = now() WHERE id = $1`, [claimId, CS.APPROVED]);

    const others = await c.query(
      `UPDATE claims
          SET status = $3, reject_reason = 'Klaim lain untuk barang ini sudah disetujui.', updated_at = now()
        WHERE report_id = $1 AND id <> $2 AND status IN ('pending', 'need_more_info')
        RETURNING id, claimant_id`,
      [report.id, claimId, CS.REJECTED],
    );
    for (const o of others.rows) {
      await notify(c, o.claimant_id, 'Klaim ditolak', `Klaim lain untuk "${report.title}" sudah disetujui.`, `/claims/${o.id}`);
    }

    await c.query(`UPDATE reports SET status = $2, updated_at = now() WHERE id = $1`, [report.id, RS.RETURN_PROCESS]);
    await systemMessage(
      c,
      claimId,
      'Klaim disetujui. Atur waktu dan tempat serah terima di sini. ' +
        'Pilih tempat ramai di area kampus dan jangan bagikan data pribadi yang tidak perlu.',
    );
    await notify(c, claim.claimant_id, 'Klaim disetujui', `Atur serah terima "${report.title}" lewat chat.`, `/claims/${claimId}`);
  });
  return getClaim(userId, claimId);
}

export async function rejectClaim(userId, claimId, reason) {
  const why = str(reason, 'Alasan penolakan', { min: 5, max: 500 });
  await tx(async (c) => {
    const { claim, report } = await lockClaim(c, claimId);
    if (report.reporter_id !== userId) {
      throw AppError.forbidden('Hanya penemu yang bisa menolak klaim.');
    }
    if (!isOpen(claim.status)) throw AppError.conflict('Klaim ini sudah diproses.');

    await c.query(
      `UPDATE claims SET status = $2, reject_reason = $3, updated_at = now() WHERE id = $1`,
      [claimId, CS.REJECTED, why],
    );
    if (!(await hasOtherOpenClaims(c, report.id, claimId)) && report.status === RS.UNDER_CLAIM) {
      await c.query(`UPDATE reports SET status = $2, updated_at = now() WHERE id = $1`, [report.id, RS.ACTIVE]);
    }
    await notify(c, claim.claimant_id, 'Klaim ditolak', `Klaim untuk "${report.title}" ditolak.`, `/claims/${claimId}`);
  });
  return getClaim(userId, claimId);
}

/** Pengklaim membatalkan klaim (boleh juga setelah disetujui). */
export async function cancelClaim(userId, claimId) {
  await tx(async (c) => {
    const { claim, report } = await lockClaim(c, claimId);
    if (claim.claimant_id !== userId) {
      throw AppError.forbidden('Hanya pengklaim yang bisa membatalkan klaim.');
    }
    const wasApproved = claim.status === CS.APPROVED;
    if (!isOpen(claim.status) && !wasApproved) {
      throw AppError.conflict('Klaim ini sudah tidak bisa dibatalkan.');
    }

    await c.query(`UPDATE claims SET status = $2, updated_at = now() WHERE id = $1`, [claimId, CS.CANCELLED]);
    const othersOpen = await hasOtherOpenClaims(c, report.id, claimId);
    await c.query(`UPDATE reports SET status = $2, updated_at = now() WHERE id = $1`, [
      report.id,
      othersOpen ? RS.UNDER_CLAIM : RS.ACTIVE,
    ]);
    if (wasApproved) {
      await systemMessage(c, claimId, 'Klaim dibatalkan oleh pengklaim. Chat diarsipkan.');
    }
    const name = await userName(c, userId);
    await notify(c, report.reporter_id, 'Klaim dibatalkan', `${name} membatalkan klaim "${report.title}".`, `/claims/${claimId}`);
  });
  return getClaim(userId, claimId);
}

/**
 * Konfirmasi serah terima oleh salah satu pihak.
 * Klaim baru "completed" setelah KEDUA pihak mengonfirmasi.
 */
export async function confirmHandover(userId, claimId) {
  await tx(async (c) => {
    const { claim, report } = await lockClaim(c, claimId);
    if (claim.status !== CS.APPROVED) {
      throw AppError.conflict('Serah terima belum bisa dikonfirmasi.');
    }

    let column;
    let who;
    let otherId;
    if (userId === claim.claimant_id) {
      if (claim.owner_confirmed_at) throw AppError.conflict('Kamu sudah mengonfirmasi.');
      column = 'owner_confirmed_at';
      who = 'Pemilik mengonfirmasi barang sudah diterima.';
      otherId = report.reporter_id;
    } else if (userId === report.reporter_id) {
      if (claim.finder_confirmed_at) throw AppError.conflict('Kamu sudah mengonfirmasi.');
      column = 'finder_confirmed_at';
      who = 'Penemu mengonfirmasi barang sudah diserahkan.';
      otherId = claim.claimant_id;
    } else {
      throw AppError.forbidden('Kamu bukan peserta serah terima ini.');
    }

    // Nama kolom berasal dari dua pilihan tetap di atas, bukan dari input pengguna.
    const upd = await c.query(
      `UPDATE claims SET ${column} = now(), updated_at = now() WHERE id = $1
       RETURNING owner_confirmed_at, finder_confirmed_at`,
      [claimId],
    );
    const bothDone = upd.rows[0].owner_confirmed_at && upd.rows[0].finder_confirmed_at;

    if (bothDone) {
      await c.query(`UPDATE claims SET status = $2 WHERE id = $1`, [claimId, CS.COMPLETED]);
      await c.query(`UPDATE reports SET status = $2, updated_at = now() WHERE id = $1`, [report.id, RS.COMPLETED]);
    }
    await systemMessage(
      c,
      claimId,
      bothDone
        ? `${who} Serah terima selesai, barang sudah kembali. Chat diarsipkan.`
        : `${who} Menunggu konfirmasi pihak lainnya.`,
    );
    await notify(
      c,
      otherId,
      bothDone ? 'Serah terima selesai' : 'Pihak lain sudah konfirmasi',
      bothDone
        ? `Barang "${report.title}" resmi kembali ke pemiliknya.`
        : `Giliran kamu mengonfirmasi serah terima "${report.title}".`,
      `/claims/${claimId}`,
    );
  });
  return getClaim(userId, claimId);
}
