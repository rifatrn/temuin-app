import { query, tx } from '../db.js';
import { AppError } from '../errors.js';
import {
  CATEGORIES,
  CATEGORY_VALUES,
  CLAIM_STATUS as CS,
  REPORT_STATUS as RS,
  REPORT_TYPES,
} from '../domain/constants.js';
import { isoDate, oneOf, optionalStr, photoPaths, str, uuid } from '../validate.js';
import { notify } from './helpers.js';

const SELECT_REPORT = `
  SELECT r.*, u.display_name AS reporter_name,
         COALESCE(
           (SELECT json_agg(p.file_path ORDER BY p.position, p.created_at)
              FROM report_photos p WHERE p.report_id = r.id),
           '[]'::json
         ) AS photos
    FROM reports r
    JOIN users u ON u.id = r.reporter_id`;

/** secretHints hanya disertakan bila diisi (khusus pelapor). */
export function toReport(row, secretHints) {
  const report = {
    id: row.id,
    type: row.type,
    reporterId: row.reporter_id,
    reporterName: row.reporter_name,
    title: row.title,
    category: row.category,
    description: row.description,
    location: row.location,
    eventDate: row.event_date,
    keptAt: row.kept_at,
    status: row.status,
    photos: row.photos ?? [],
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
  if (secretHints !== undefined) report.secretHints = secretHints;
  return report;
}

export async function createReport(userId, input) {
  const type = oneOf(input.type, REPORT_TYPES, 'Jenis laporan');
  const isFound = type === 'found';

  const data = {
    title: str(input.title, 'Nama barang', { min: 3, max: 120 }),
    category: oneOf(input.category, CATEGORY_VALUES, 'Kategori'),
    description: str(input.description, 'Deskripsi', { min: 10, max: 2000 }),
    location: str(input.location, 'Lokasi', { min: 3, max: 200 }),
    eventDate: isoDate(input.eventDate, 'Tanggal'),
    keptAt: isFound ? optionalStr(input.keptAt, 'Posisi barang', { max: 200 }) : null,
    secretHints: isFound ? str(input.secretHints, 'Ciri khusus', { min: 8, max: 1000 }) : null,
    photos: photoPaths(input.photoPaths, 'Foto', 3),
  };

  const id = await tx(async (c) => {
    const { rows } = await c.query(
      `INSERT INTO reports (type, reporter_id, title, category, description, location, event_date, kept_at)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8) RETURNING id`,
      [type, userId, data.title, data.category, data.description, data.location, data.eventDate, data.keptAt],
    );
    const reportId = rows[0].id;
    if (data.secretHints) {
      await c.query(`INSERT INTO report_secrets (report_id, secret_hints) VALUES ($1, $2)`, [
        reportId,
        data.secretHints,
      ]);
    }
    for (let i = 0; i < data.photos.length; i++) {
      await c.query(
        `INSERT INTO report_photos (report_id, file_path, position) VALUES ($1, $2, $3)`,
        [reportId, data.photos[i], i],
      );
    }
    return reportId;
  });

  return getReport(id, userId);
}

export async function getReport(id, viewerId = null) {
  uuid(id, 'Laporan');
  const { rows } = await query(`${SELECT_REPORT} WHERE r.id = $1`, [id]);
  if (rows.length === 0) throw AppError.notFound('Laporan tidak ditemukan.');
  const row = rows[0];

  // Ciri khusus RAHASIA hanya dikirim ke pelapor sendiri.
  if (viewerId && row.reporter_id === viewerId) {
    const s = await query(`SELECT secret_hints FROM report_secrets WHERE report_id = $1`, [id]);
    return toReport(row, s.rows[0]?.secret_hints ?? null);
  }
  return toReport(row);
}

function clampInt(value, min, max, fallback) {
  const n = Number(value);
  if (!Number.isInteger(n)) return fallback;
  return Math.min(Math.max(n, min), max);
}

/**
 * Daftar laporan untuk halaman Cari.
 * filters: { q, type, category, withinDays, onlyActive, newestFirst, limit, offset }
 */
export async function listReports(filters = {}) {
  const where = [];
  const params = [];
  const add = (value) => {
    params.push(value);
    return `$${params.length}`;
  };

  if (filters.onlyActive !== false) where.push(`r.status IN ('active', 'under_claim')`);
  if (filters.type) where.push(`r.type = ${add(oneOf(filters.type, REPORT_TYPES, 'Jenis'))}`);
  if (filters.category) {
    where.push(`r.category = ${add(oneOf(filters.category, CATEGORY_VALUES, 'Kategori'))}`);
  }
  if (filters.withinDays !== undefined && filters.withinDays !== null && filters.withinDays !== '') {
    const days = Number(filters.withinDays);
    if (!Number.isInteger(days) || days < 1 || days > 3650) {
      throw AppError.badRequest('Rentang hari tidak valid.');
    }
    where.push(`r.created_at >= now() - make_interval(days => ${add(days)})`);
  }

  // Setiap kata kunci harus cocok di judul / deskripsi / lokasi / nama kategori.
  const words = String(filters.q ?? '')
    .toLowerCase()
    .split(/\s+/)
    .filter(Boolean)
    .slice(0, 8);
  for (const w of words) {
    const pattern = add(`%${w.replace(/[\\%_]/g, '\\$&')}%`);
    const categoryHits = CATEGORIES.filter((c) => c.label.toLowerCase().includes(w)).map((c) => c.value);
    let clause = `r.title ILIKE ${pattern} OR r.description ILIKE ${pattern} OR r.location ILIKE ${pattern}`;
    if (categoryHits.length > 0) clause += ` OR r.category = ANY(${add(categoryHits)}::text[])`;
    where.push(`(${clause})`);
  }

  const limit = clampInt(filters.limit, 1, 100, 50);
  const offset = clampInt(filters.offset, 0, 100000, 0);
  const order = filters.newestFirst === false ? 'ASC' : 'DESC';

  const sql = `${SELECT_REPORT}
    ${where.length ? `WHERE ${where.join(' AND ')}` : ''}
    ORDER BY r.created_at ${order}
    LIMIT ${add(limit)} OFFSET ${add(offset)}`;

  const { rows } = await query(sql, params);
  return rows.map((row) => toReport(row));
}

/** Laporan milik pengguna sendiri (termasuk ciri khusus rahasia). */
export async function listMyReports(userId) {
  const { rows } = await query(
    `${SELECT_REPORT} WHERE r.reporter_id = $1 ORDER BY r.created_at DESC`,
    [userId],
  );
  const secrets = await query(
    `SELECT s.report_id, s.secret_hints
       FROM report_secrets s JOIN reports r ON r.id = s.report_id
      WHERE r.reporter_id = $1`,
    [userId],
  );
  const map = new Map(secrets.rows.map((s) => [s.report_id, s.secret_hints]));
  return rows.map((row) => toReport(row, map.get(row.id) ?? null));
}

export async function closeReport(userId, reportId) {
  uuid(reportId, 'Laporan');
  await tx(async (c) => {
    const { rows } = await c.query(`SELECT * FROM reports WHERE id = $1 FOR UPDATE`, [reportId]);
    const report = rows[0];
    if (!report) throw AppError.notFound('Laporan tidak ditemukan.');
    if (report.reporter_id !== userId) {
      throw AppError.forbidden('Hanya pelapor yang bisa menutup laporan.');
    }
    if (report.status === RS.COMPLETED || report.status === RS.CLOSED) {
      throw AppError.conflict('Laporan ini sudah ditutup.');
    }
    if (report.status === RS.RETURN_PROCESS) {
      throw AppError.conflict('Selesaikan atau batalkan serah terima dulu sebelum menutup laporan.');
    }

    const rejected = await c.query(
      `UPDATE claims
          SET status = $2, reject_reason = 'Laporan ditutup oleh pelapor.', updated_at = now()
        WHERE report_id = $1 AND status IN ('pending', 'need_more_info')
        RETURNING id, claimant_id`,
      [reportId, CS.REJECTED],
    );
    for (const claim of rejected.rows) {
      await notify(
        c,
        claim.claimant_id,
        'Klaim ditolak',
        `Laporan "${report.title}" ditutup oleh pelapor.`,
        `/claims/${claim.id}`,
      );
    }
    await c.query(`UPDATE reports SET status = $2, updated_at = now() WHERE id = $1`, [
      reportId,
      RS.CLOSED,
    ]);
  });
  return getReport(reportId, userId);
}
