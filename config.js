import 'dotenv/config';
import path from 'node:path';

function required(name) {
  const value = process.env[name];
  if (!value || value.startsWith('GANTI_')) {
    throw new Error(
      `Variabel ${name} belum diisi di file .env. Salin .env.example menjadi .env lalu isi nilainya.`,
    );
  }
  return value;
}

export const config = {
  port: Number(process.env.PORT ?? 3000),
  db: {
    host: process.env.DB_HOST ?? 'localhost',
    port: Number(process.env.DB_PORT ?? 5432),
    database: process.env.DB_NAME ?? 'temuin',
    user: process.env.DB_USER ?? 'temuin_app',
    password: required('DB_PASSWORD'),
  },
  jwtSecret: required('JWT_SECRET'),
  uploadDir: path.resolve(process.env.UPLOAD_DIR ?? 'uploads'),
  maxUploadMb: Number(process.env.MAX_UPLOAD_MB ?? 5),
  // Asal tambahan yang boleh memanggil API dari browser (localhost selalu boleh).
  corsOrigins: (process.env.CORS_ORIGINS ?? '').split(',').map((s) => s.trim()).filter(Boolean),
  // Pengguna contoh (seed) bertindak otomatis. Matikan dengan DEMO_COUNTERPART=false.
  demoCounterpart: process.env.DEMO_COUNTERPART !== 'false',
  jwtExpiresIn: process.env.JWT_EXPIRES_IN ?? '7d',
  allowedEmailDomains: (process.env.ALLOWED_EMAIL_DOMAINS ?? 'mhs.unesa.ac.id')
    .split(',')
    .map((s) => s.trim().toLowerCase())
    .filter(Boolean),
};
