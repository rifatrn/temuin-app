import { query } from '../db.js';
import { AppError } from '../errors.js';
import { verifyToken } from '../services/authService.js';
import { isUuid } from '../validate.js';

/**
 * Wajib login. Token dikirim lewat header:  Authorization: Bearer <token>
 * Hasilnya: req.userId berisi id pengguna.
 */
export async function requireAuth(req, res, next) {
  try {
    const match = /^Bearer\s+(.+)$/i.exec(req.get('authorization') ?? '');
    if (!match) throw AppError.unauthorized();

    const userId = verifyToken(match[1].trim());
    if (!isUuid(userId)) throw AppError.unauthorized('Sesi tidak valid. Silakan masuk lagi.');

    const { rows } = await query('SELECT 1 FROM users WHERE id = $1', [userId]);
    if (rows.length === 0) {
      throw AppError.unauthorized('Akun tidak ditemukan. Silakan masuk lagi.');
    }
    req.userId = userId;
    next();
  } catch (err) {
    next(err);
  }
}
