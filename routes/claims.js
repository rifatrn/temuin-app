import { Router } from 'express';
import { requireAuth } from '../middleware/auth.js';
import * as chat from '../services/chatService.js';
import * as claims from '../services/claimService.js';
import { wrap } from './helpers.js';

export const claimRoutes = Router();
claimRoutes.use(requireAuth);

// GET /api/claims/mine       klaim yang saya ajukan
claimRoutes.get('/mine', wrap(async (req, res) => {
  res.json({ items: await claims.listByClaimant(req.userId) });
}));

// GET /api/claims/incoming   klaim masuk ke laporan temuan saya
claimRoutes.get('/incoming', wrap(async (req, res) => {
  res.json({ items: await claims.listForFinder(req.userId) });
}));

// GET /api/claims/:id
claimRoutes.get('/:id', wrap(async (req, res) => {
  res.json(await claims.getClaim(req.userId, req.params.id));
}));

// POST /api/claims/:id/request-info  { message }
claimRoutes.post('/:id/request-info', wrap(async (req, res) => {
  res.json(await claims.requestInfo(req.userId, req.params.id, (req.body ?? {}).message));
}));

// POST /api/claims/:id/extra-info  { text }
claimRoutes.post('/:id/extra-info', wrap(async (req, res) => {
  res.json(await claims.submitExtraInfo(req.userId, req.params.id, (req.body ?? {}).text));
}));

// POST /api/claims/:id/approve
claimRoutes.post('/:id/approve', wrap(async (req, res) => {
  res.json(await claims.approveClaim(req.userId, req.params.id));
}));

// POST /api/claims/:id/reject  { reason }
claimRoutes.post('/:id/reject', wrap(async (req, res) => {
  res.json(await claims.rejectClaim(req.userId, req.params.id, (req.body ?? {}).reason));
}));

// POST /api/claims/:id/cancel
claimRoutes.post('/:id/cancel', wrap(async (req, res) => {
  res.json(await claims.cancelClaim(req.userId, req.params.id));
}));

// POST /api/claims/:id/confirm-handover
claimRoutes.post('/:id/confirm-handover', wrap(async (req, res) => {
  res.json(await claims.confirmHandover(req.userId, req.params.id));
}));

// GET /api/claims/:id/messages
claimRoutes.get('/:id/messages', wrap(async (req, res) => {
  const { archived, messages } = await chat.listMessages(req.userId, req.params.id);
  res.json({ archived, items: messages });
}));

// POST /api/claims/:id/messages  { text?, imagePath? }
claimRoutes.post('/:id/messages', wrap(async (req, res) => {
  res.status(201).json(await chat.sendMessage(req.userId, req.params.id, req.body ?? {}));
}));
