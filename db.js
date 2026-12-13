import pg from 'pg';
import { config } from './config.js';

const { Pool } = pg;

// Kolom DATE dikembalikan sebagai teks 'YYYY-MM-DD', bukan objek Date,
// supaya tanggal tidak bergeser karena zona waktu.
pg.types.setTypeParser(1082, (value) => value);

export const pool = new Pool(config.db);

pool.on('error', (err) => {
  console.error('Koneksi database bermasalah:', err.message);
});

/** Jalankan satu query biasa. */
export function query(text, params) {
  return pool.query(text, params);
}

/**
 * Jalankan beberapa query sebagai SATU transaksi: semuanya berhasil, atau
 * semuanya dibatalkan. Dipakai untuk aksi yang mengubah banyak tabel sekaligus
 * (mis. menyetujui klaim).
 */
export async function tx(work) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const result = await work(client);
    await client.query('COMMIT');
    return result;
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  } finally {
    client.release();
  }
}

export async function closePool() {
  await pool.end();
}
