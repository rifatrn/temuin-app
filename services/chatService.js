import { query, tx } from '../db.js';
import { AppError } from '../errors.js';
import { CLAIM_STATUS as CS } from '../domain/constants.js';
import { optionalStr, uploadPathOrNull, uuid } from '../validate.js';

const SELECT_MESSAGE = `
  SELECT m.*, COALESCE(u.display_name, 'Sistem') AS sender_name
    FROM messages m
    LEFT JOIN users u ON u.id = m.sender_id`;

export function toMessage(row) {
  return {
    id: row.id,
    claimId: row.claim_id,
    senderId: row.sender_id,
    senderName: row.sender_name,
    text: row.body,
    imagePath: row.image_path,
    isSystem: row.is_system,
    createdAt: row.created_at,
  };
}

async function participantInfo(runner, userId, claimId, lockMode = '') {
  uuid(claimId, 'Chat');
  const { rows } = await runner.query(
    `SELECT c.status, c.claimant_id, r.reporter_id
       FROM claims c JOIN reports r ON r.id = c.report_id
      WHERE c.id = $1 ${lockMode}`,
    [claimId],
  );
  const row = rows[0];
  // Bukan peserta = dianggap tidak ada, supaya keberadaan klaim tidak bocor.
  if (!row || (row.claimant_id !== userId && row.reporter_id !== userId)) {
    throw AppError.notFound('Chat tidak ditemukan.');
  }
  return row;
}

/** Semua pesan sebuah klaim (termasuk yang sudah diarsipkan), urut dari terlama. */
export async function listMessages(userId, claimId) {
  const info = await participantInfo({ query }, userId, claimId);
  const { rows } = await query(
    `${SELECT_MESSAGE} WHERE m.claim_id = $1 ORDER BY m.created_at ASC, m.id ASC`,
    [claimId],
  );
  return { archived: info.status !== CS.APPROVED, messages: rows.map(toMessage) };
}

/** Kirim pesan. Hanya saat klaim berstatus approved. */
export async function sendMessage(userId, claimId, { text, imagePath } = {}) {
  const body = optionalStr(text, 'Pesan', { max: 2000 });
  const image = uploadPathOrNull(imagePath, 'Gambar');
  if (!body && !image) throw AppError.badRequest('Pesan masih kosong.');

  const messageId = await tx(async (c) => {
    // FOR SHARE: status klaim tidak bisa berubah sementara pesan disimpan.
    const info = await participantInfo(c, userId, claimId, 'FOR SHARE OF c');
    if (info.status !== CS.APPROVED) {
      throw AppError.conflict('Chat ini sudah diarsipkan.', 'chat_archived');
    }
    const ins = await c.query(
      `INSERT INTO messages (claim_id, sender_id, body, image_path)
       VALUES ($1, $2, $3, $4) RETURNING id`,
      [claimId, userId, body, image],
    );
    return ins.rows[0].id;
  });

  const { rows } = await query(`${SELECT_MESSAGE} WHERE m.id = $1`, [messageId]);
  return toMessage(rows[0]);
}
