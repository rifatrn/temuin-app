import { config } from '../config.js';
import { AppError } from '../errors.js';

const body = (code, message) => ({ error: { code, message } });

export function notFound(req, res) {
  res.status(404).json(body('not_found', 'Alamat tidak ditemukan.'));
}

// Semua error berakhir di sini, dengan bentuk JSON yang seragam:
// { "error": { "code": "...", "message": "..." } }
// eslint-disable-next-line no-unused-vars
export function errorHandler(err, req, res, next) {
  if (res.headersSent) return next(err);

  if (err instanceof AppError) {
    return res.status(err.status).json(body(err.code, err.message));
  }
  if (err?.type === 'entity.parse.failed') {
    return res.status(400).json(body('invalid_json', 'Format JSON tidak valid.'));
  }
  if (err?.type === 'entity.too.large') {
    return res.status(413).json(body('too_large', 'Data yang dikirim terlalu besar.'));
  }
  if (err?.name === 'MulterError') {
    if (err.code === 'LIMIT_FILE_SIZE') {
      return res.status(413).json(body('file_too_large', `Ukuran foto maksimal ${config.maxUploadMb} MB.`));
    }
    return res.status(400).json(body('invalid_upload', 'Unggahan tidak valid. Kirim satu berkas pada field "file".'));
  }

  // Error tak terduga: detail hanya di log server, tidak dikirim ke pengguna.
  console.error('Error tak terduga:', err);
  res.status(500).json(body('server_error', 'Terjadi kesalahan di server.'));
}
