import { Router } from 'express';
import * as auth from '../services/authService.js';
import { wrap } from './helpers.js';

export const authRoutes = Router();

// POST /api/auth/register  { name, email, password, preference? }
authRoutes.post('/register', wrap(async (req, res) => {
  const result = await auth.register(req.body ?? {});
  res.status(201).json(result);
}));

// POST /api/auth/login  { email, password }
authRoutes.post('/login', wrap(async (req, res) => {
  res.json(await auth.login(req.body ?? {}));
}));
