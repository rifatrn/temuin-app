import { Router } from 'express';
import { requireAuth } from '../middleware/auth.js';
import * as notif from '../services/notificationService.js';
import { wrap } from './helpers.js';

export const notificationRoutes = Router();
notificationRoutes.use(requireAuth);

// GET /api/notifications  ->  { items, unread }
notificationRoutes.get('/', wrap(async (req, res) => {
  const [items, unread] = await Promise.all([
    notif.listNotifications(req.userId),
    notif.unreadCount(req.userId),
  ]);
  res.json({ items, unread });
}));

// POST /api/notifications/read-all
notificationRoutes.post('/read-all', wrap(async (req, res) => {
  await notif.markAllRead(req.userId);
  res.json({ ok: true });
}));
