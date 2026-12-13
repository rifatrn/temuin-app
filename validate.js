import { AppError } from './errors.js';

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export const isUuid = (value) => typeof value === 'string' && UUID_RE.test(value);

// Path foto yang sah HANYA yang dihasilkan endpoint unggah: uploads/<uuid>.<jpg|png|webp>
const UPLOAD_PATH_RE =
  /^uploads\/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.(jpg|png|webp)$/i;

/** ID yang bukan UUID dianggap "tidak ditemukan" (bukan error server). */
export function uuid(value, label = 'Data') {
  if (typeof value !== 'string' || !UUID_RE.test(value)) {
    throw AppError.notFound(`${label} tidak ditemukan.`);
  }
  return value;
}

export function str(value, label, { min = 1, max = 2000 } = {}) {
  if (typeof value !== 'string') throw AppError.badRequest(`${label} wajib diisi.`);
  const v = value.trim();
  if (v.length < min) {
    throw AppError.badRequest(min <= 1 ? `${label} wajib diisi.` : `${label} minimal ${min} karakter.`);
  }
  if (v.length > max) throw AppError.badRequest(`${label} maksimal ${max} karakter.`);
  return v;
}

export function optionalStr(value, label, { max = 2000 } = {}) {
  if (value === undefined || value === null) return null;
  if (typeof value !== 'string') throw AppError.badRequest(`${label} tidak valid.`);
  const v = value.trim();
  if (v.length === 0) return null;
  if (v.length > max) throw AppError.badRequest(`${label} maksimal ${max} karakter.`);
  return v;
}

export function oneOf(value, allowed, label) {
  if (!allowed.includes(value)) throw AppError.badRequest(`${label} tidak valid.`);
  return value;
}

/** Terima 'YYYY-MM-DD' atau ISO datetime; kembalikan 'YYYY-MM-DD'. */
export function isoDate(value, label) {
  if (typeof value !== 'string') throw AppError.badRequest(`${label} wajib diisi.`);
  const m = /^(\d{4})-(\d{2})-(\d{2})/.exec(value.trim());
  if (!m) throw AppError.badRequest(`${label} tidak valid.`);
  const text = m[0];
  const d = new Date(`${text}T00:00:00Z`);
  // Tolak tanggal yang tidak ada (mis. 2026-02-31).
  if (Number.isNaN(d.getTime()) || d.toISOString().slice(0, 10) !== text) {
    throw AppError.badRequest(`${label} tidak valid.`);
  }
  if (d.getTime() > Date.now() + 2 * 24 * 60 * 60 * 1000) {
    throw AppError.badRequest(`${label} tidak boleh di masa depan.`);
  }
  return text;
}

export function photoPaths(value, label = 'Foto', max = 3) {
  if (value === undefined || value === null) return [];
  if (
    !Array.isArray(value) ||
    value.length > max ||
    value.some((p) => typeof p !== 'string' || !UPLOAD_PATH_RE.test(p.trim()))
  ) {
    throw AppError.badRequest(`${label} tidak valid (maksimal ${max}, harus hasil unggahan).`);
  }
  return value.map((p) => p.trim());
}

/** Satu path gambar hasil unggahan (atau null bila kosong). */
export function uploadPathOrNull(value, label = 'Gambar') {
  if (value === undefined || value === null || value === '') return null;
  if (typeof value !== 'string' || !UPLOAD_PATH_RE.test(value.trim())) {
    throw AppError.badRequest(`${label} tidak valid.`);
  }
  return value.trim();
}
