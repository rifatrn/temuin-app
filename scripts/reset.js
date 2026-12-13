import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { closePool, pool } from '../src/db.js';
import { seedDemoData } from '../src/seedData.js';

const dir = path.dirname(fileURLToPath(import.meta.url));
const read = (name) => readFile(path.join(dir, '..', 'db', name), 'utf8');

try {
  console.log('Menghapus semua tabel...');
  await pool.query(await read('drop.sql'));
  console.log('Membuat ulang tabel...');
  await pool.query(await read('schema.sql'));
  const result = await seedDemoData(pool);
  console.log(`Selesai. Data contoh: ${result.reports} laporan.`);
} catch (err) {
  console.error('Reset gagal:', err.message);
  process.exitCode = 1;
} finally {
  await closePool();
}
