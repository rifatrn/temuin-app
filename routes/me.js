import { Router } from 'express';
import { requireAuth } from '../middleware/auth.js';
import * as auth from '../services/authService.js';
import { wrap } from './helpers.js';

export const meRoutes = Router();
meRoutes.use(requireAuth);

// GET /api/me
meRoutes.get('/', wrap(async (req, res) => {
  res.json({ user: await auth.getUser(req.userId) });
}));

// PATCH /api/me  { preference }
meRoutes.patch('/', wrap(async (req, res) => {
  res.json({ user: await auth.updatePreference(req.userId, (req.body ?? {}).preference) });
}));
