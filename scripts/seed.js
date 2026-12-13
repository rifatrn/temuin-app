import { closePool, pool } from '../src/db.js';
import { seedDemoData } from '../src/seedData.js';

try {
  const result = await seedDemoData(pool);
  console.log(
    result.skipped
      ? 'Data contoh sudah ada, dilewati.'
      : `Data contoh dimasukkan: ${result.reports} laporan.`,
  );
} catch (err) {
  console.error('Seed gagal:', err.message);
  process.exitCode = 1;
} finally {
  await closePool();
}
