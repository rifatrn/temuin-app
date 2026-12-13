/** Catat notifikasi untuk satu pengguna (dipanggil di dalam transaksi). */
export async function notify(client, userId, title, body, route) {
  await client.query(
    `INSERT INTO notifications (user_id, title, body, route) VALUES ($1, $2, $3, $4)`,
    [userId, title, body, route],
  );
}

/** Pesan otomatis dari sistem di chat sebuah klaim. */
export async function systemMessage(client, claimId, text) {
  await client.query(
    `INSERT INTO messages (claim_id, is_system, body) VALUES ($1, true, $2)`,
    [claimId, text],
  );
}
