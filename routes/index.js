import { Router } from 'express';
import { rateLimit } from 'express-rate-limit';
import { authRoutes } from './auth.js';
import { claimRoutes } from './claims.js';
import { meRoutes } from './me.js';
import { notificationRoutes } from './notifications.js';
import { reportRoutes } from './reports.js';
import { uploadRoutes } from './uploads.js';

function limiter({ windowMs, limit }) {
  return rateLimit({
    windowMs,
    limit,
    standardHeaders: true,
    legacyHeaders: false,
    handler: (req, res) =>
      res.status(429).json({
        error: {
          code: 'too_many_requests',
          message: 'Terlalu banyak percobaan. Coba lagi beberapa menit lagi.',
        },
      }),
  });
}

export function apiRouter({ authLimit }) {
  const router = Router();
  // Pendaftaran/login dibatasi ketat untuk menahan tebak-tebakan password.
  router.use('/auth', limiter(authLimit), authRoutes);
  router.use('/me', meRoutes);
  router.use('/reports', reportRoutes);
  router.use('/claims', claimRoutes);
  router.use('/notifications', notificationRoutes);
  router.use('/uploads', uploadRoutes);
  return router;
}
