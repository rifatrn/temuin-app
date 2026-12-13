import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { closePool, pool } from '../src/db.js';

const dir = path.dirname(fileURLToPath(import.meta.url));
const sql = await readFile(path.join(dir, '..', 'db', 'schema.sql'), 'utf8');

try {
  await pool.query(sql);
  console.log('Migrasi selesai: semua tabel TemuIn sudah siap.');
} catch (err) {
  console.error('Migrasi gagal:', err.message);
  process.exitCode = 1;
} finally {
  await closePool();
}
