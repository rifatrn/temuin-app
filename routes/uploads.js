import { Router } from 'express';
import multer from 'multer';
import { randomUUID } from 'node:crypto';
import { writeFile } from 'node:fs/promises';
import path from 'node:path';
import { config } from '../config.js';
import { AppError } from '../errors.js';
import { requireAuth } from '../middleware/auth.js';
import { wrap } from './helpers.js';

export const uploadRoutes = Router();
uploadRoutes.use(requireAuth);

// Berkas ditampung di memori dulu, diperiksa, baru ditulis ke disk.
const receive = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: config.maxUploadMb * 1024 * 1024, files: 1, fields: 5 },
});

/** Jenis gambar ditentukan dari ISI berkas (bukan nama/tipe yang diklaim pengirim). */
function detectImage(buf) {
  if (buf.length >= 3 && buf[0] === 0xff && buf[1] === 0xd8 && buf[2] === 0xff) return 'jpg';
  if (
    buf.length >= 8 &&
    buf.subarray(0, 8).equals(Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]))
  ) {
    return 'png';
  }
  if (buf.length >= 12 && buf.toString('ascii', 0, 4) === 'RIFF' && buf.toString('ascii', 8, 12) === 'WEBP') {
    return 'webp';
  }
  return null;
}

// POST /api/uploads   (multipart/form-data, field "file")  ->  { path: "uploads/<uuid>.jpg" }
uploadRoutes.post('/', receive.single('file'), wrap(async (req, res) => {
  if (!req.file) {
    throw AppError.badRequest('Pilih foto yang akan diunggah (field "file").');
  }
  const ext = detectImage(req.file.buffer);
  if (!ext) {
    throw AppError.badRequest('File harus berupa gambar JPG, PNG, atau WebP.', 'invalid_image');
  }
  // Nama berkas dibuat server (UUID), nama asli dari pengirim tidak dipakai sama sekali.
  const name = `${randomUUID()}.${ext}`;
  await writeFile(path.join(config.uploadDir, name), req.file.buffer);
  res.status(201).json({ path: `uploads/${name}` });
}));
