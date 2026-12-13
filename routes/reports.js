import { Router } from 'express';
import { requireAuth } from '../middleware/auth.js';
import * as claims from '../services/claimService.js';
import * as reports from '../services/reportService.js';
import { boolParam, wrap } from './helpers.js';

export const reportRoutes = Router();
reportRoutes.use(requireAuth);

// GET /api/reports?q=&type=&category=&withinDays=&onlyActive=&newestFirst=&limit=&offset=
reportRoutes.get('/', wrap(async (req, res) => {
  const q = req.query;
  const items = await reports.listReports({
    q: q.q,
    type: q.type,
    category: q.category,
    withinDays: q.withinDays,
    onlyActive: boolParam(q.onlyActive),
    newestFirst: boolParam(q.newestFirst),
    limit: q.limit,
    offset: q.offset,
  });
  res.json({ items });
}));

// GET /api/reports/mine   (HARUS di atas "/:id")
reportRoutes.get('/mine', wrap(async (req, res) => {
  res.json({ items: await reports.listMyReports(req.userId) });
}));

// POST /api/reports
reportRoutes.post('/', wrap(async (req, res) => {
  res.status(201).json(await reports.createReport(req.userId, req.body ?? {}));
}));

// GET /api/reports/:id
reportRoutes.get('/:id', wrap(async (req, res) => {
  res.json(await reports.getReport(req.params.id, req.userId));
}));

// POST /api/reports/:id/close
reportRoutes.post('/:id/close', wrap(async (req, res) => {
  res.json(await reports.closeReport(req.userId, req.params.id));
}));

// GET /api/reports/:id/claims   (khusus pelapor)
reportRoutes.get('/:id/claims', wrap(async (req, res) => {
  res.json({ items: await claims.listForReport(req.userId, req.params.id) });
}));

// POST /api/reports/:id/claims  { answers, whenWhere, evidencePaths? }
reportRoutes.post('/:id/claims', wrap(async (req, res) => {
  res.status(201).json(await claims.createClaim(req.userId, req.params.id, req.body ?? {}));
}));
