import bcrypt from 'bcryptjs';
import jwt from 'jsonwebtoken';
import { config } from '../config.js';
import { query } from '../db.js';
import { AppError } from '../errors.js';
import { PREFERENCES } from '../domain/constants.js';
import { str, oneOf, uuid } from '../validate.js';

const EMAIL_RE = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;
const BCRYPT_ROUNDS = 10;
// Hash palsu: dipakai agar waktu respons login tetap mirip meski email tidak ada.
const DUMMY_HASH = bcrypt.hashSync('tidak-dipakai', BCRYPT_ROUNDS);

/** Email harus berformat benar dan berdomain kampus yang diizinkan. */
export function isEmailAllowed(email) {
  const lower = String(email ?? '').trim().toLowerCase();
  const at = lower.indexOf('@');
  if (at <= 0 || at !== lower.lastIndexOf('@')) return false;
  if (config.allowedEmailDomains.length === 0) return true;
  return config.allowedEmailDomains.includes(lower.slice(at + 1));
}

function domainMessage() {
  const hint = config.allowedEmailDomains.length ? `@${config.allowedEmailDomains[0]}` : '';
  return `Hanya email mahasiswa UNESA (${hint}) yang bisa dipakai.`;
}

export function toUser(row) {
  return {
    id: row.id,
    email: row.email,
    displayName: row.display_name,
    faculty: row.faculty,
    preference: row.preference,
    createdAt: row.created_at,
  };
}

export function signToken(userId) {
  return jwt.sign({ sub: userId }, config.jwtSecret, { expiresIn: config.jwtExpiresIn });
}

/** Mengembalikan id pengguna dari token, atau melempar 401. */
export function verifyToken(token) {
  try {
    const payload = jwt.verify(token, config.jwtSecret);
    return payload.sub;
  } catch {
    throw AppError.unauthorized('Sesi berakhir. Silakan masuk lagi.');
  }
}

export async function register(input) {
  const name = str(input.name, 'Nama', { min: 2, max: 80 });
  const email = String(input.email ?? '').trim().toLowerCase();
  const password = str(input.password, 'Password', { min: 8, max: 72 });
  const preference = oneOf(input.preference ?? 'both', PREFERENCES, 'Preferensi');

  if (!EMAIL_RE.test(email)) throw AppError.badRequest('Format email belum benar.');
  if (!isEmailAllowed(email)) throw AppError.badRequest(domainMessage(), 'email_domain');

  const hash = await bcrypt.hash(password, BCRYPT_ROUNDS);
  try {
    const { rows } = await query(
      `INSERT INTO users (email, password_hash, display_name, preference)
       VALUES ($1, $2, $3, $4) RETURNING *`,
      [email, hash, name, preference],
    );
    return { user: toUser(rows[0]), token: signToken(rows[0].id) };
  } catch (err) {
    if (err.code === '23505') {
      throw AppError.conflict('Email ini sudah terdaftar. Coba masuk saja.', 'email_taken');
    }
    throw err;
  }
}

export async function login(input) {
  const email = String(input.email ?? '').trim().toLowerCase();
  const password = String(input.password ?? '');

  if (!isEmailAllowed(email)) throw AppError.badRequest(domainMessage(), 'email_domain');

  const { rows } = await query(`SELECT * FROM users WHERE lower(email) = $1`, [email]);
  const row = rows[0];
  const ok = await bcrypt.compare(password, row ? row.password_hash : DUMMY_HASH);
  if (!row || !ok || row.is_demo) {
    throw AppError.unauthorized('Email atau password salah.');
  }
  return { user: toUser(row), token: signToken(row.id) };
}

export async function getUser(userId) {
  uuid(userId, 'Pengguna');
  const { rows } = await query(`SELECT * FROM users WHERE id = $1`, [userId]);
  if (rows.length === 0) throw AppError.notFound('Pengguna tidak ditemukan.');
  return toUser(rows[0]);
}

export async function updatePreference(userId, preference) {
  const pref = oneOf(preference, PREFERENCES, 'Preferensi');
  const { rows } = await query(
    `UPDATE users SET preference = $2 WHERE id = $1 RETURNING *`,
    [userId, pref],
  );
  if (rows.length === 0) throw AppError.notFound('Pengguna tidak ditemukan.');
  return toUser(rows[0]);
}
