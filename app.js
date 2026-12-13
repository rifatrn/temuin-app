import cors from 'cors';
import express from 'express';
import { rateLimit } from 'express-rate-limit';
import helmet from 'helmet';
import fs from 'node:fs';
import { config } from './config.js';
import { query } from './db.js';
import { errorHandler, notFound } from './middleware/errors.js';
import { apiRouter } from './routes/index.js';

// Browser (mis. Flutter web) memakai port acak di localhost, jadi semua port localhost diizinkan.
const LOCAL_ORIGIN = /^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/;

const corsOptions = {
  origin(origin, callback) {
    // Tanpa header Origin = aplikasi mobile, curl, atau server-ke-server.
    const allowed = !origin || LOCAL_ORIGIN.test(origin) || config.corsOrigins.includes(origin);
    callback(null, allowed);
  },
  methods: ['GET', 'POST', 'PATCH', 'DELETE', 'OPTIONS'],
  allowedHeaders: ['Content-Type', 'Authorization'],
  maxAge: 86400,
};

function requestLogger(req, res, next) {
  const start = Date.now();
  res.on('finish', () => {
    console.log(`${req.method} ${req.originalUrl.split('?')[0]} ${res.statusCode} ${Date.now() - start}ms`);
  });
  next();
}

export function createApp(options = {}) {
  const {
    logRequests = true,
    authLimit = { windowMs: 15 * 60 * 1000, limit: 30 },
    apiLimit = { windowMs: 60 * 1000, limit: 300 },
  } = options;

  fs.mkdirSync(config.uploadDir, { recursive: true });

  const app = express();
  // "cross-origin": foto harus bisa dimuat oleh aplikasi dari alamat/port yang berbeda.
  app.use(helmet({ crossOriginResourcePolicy: { policy: 'cross-origin' } }));
  app.use(cors(corsOptions));
  app.use(express.json({ limit: '100kb' }));
  if (logRequests) app.use(requestLogger);

  // Cek server hidup DAN database bisa dihubungi.
  app.get('/health', async (req, res) => {
    try {
      const { rows } = await query('SELECT current_database() AS db, now() AS waktu');
      res.json({ status: 'ok', database: rows[0].db, waktuServer: rows[0].waktu });
    } catch (err) {
      res.status(500).json({
        status: 'error',
        message: 'Database tidak bisa dihubungi. Cek isi file .env dan pastikan PostgreSQL berjalan.',
        detail: err.message,
      });
    }
  });

  // Foto unggahan. Nama berkas = UUID acak sehingga tidak bisa ditebak.
  app.use(
    '/uploads',
    express.static(config.uploadDir, { index: false, dotfiles: 'ignore', maxAge: '7d', immutable: true }),
  );

  app.use(
    '/api',
    rateLimit({
      windowMs: apiLimit.windowMs,
      limit: apiLimit.limit,
      standardHeaders: true,
      legacyHeaders: false,
      handler: (req, res) =>
        res.status(429).json({
          error: { code: 'too_many_requests', message: 'Terlalu banyak permintaan. Pelan-pelan ya.' },
        }),
    }),
    apiRouter({ authLimit }),
  );

  app.use(notFound);
  app.use(errorHandler);
  return app;
}
