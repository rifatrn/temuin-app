import { query } from '../db.js';

function toNotification(row) {
  return {
    id: row.id,
    title: row.title,
    body: row.body,
    route: row.route,
    read: row.is_read,
    createdAt: row.created_at,
  };
}

export async function listNotifications(userId, limit = 100) {
  const { rows } = await query(
    `SELECT * FROM notifications WHERE user_id = $1 ORDER BY created_at DESC, id DESC LIMIT $2`,
    [userId, Math.min(Math.max(Number(limit) || 100, 1), 200)],
  );
  return rows.map(toNotification);
}

export async function unreadCount(userId) {
  const { rows } = await query(
    `SELECT count(*)::int AS n FROM notifications WHERE user_id = $1 AND NOT is_read`,
    [userId],
  );
  return rows[0].n;
}

export async function markAllRead(userId) {
  await query(`UPDATE notifications SET is_read = true WHERE user_id = $1 AND NOT is_read`, [userId]);
}
