import bcrypt from 'bcryptjs';
import { randomUUID } from 'node:crypto';

// Data contoh yang sama dengan data demo di aplikasi Flutter.
// Pengguna demo TIDAK bisa login (password acak dan ditandai is_demo).

const DEMO_USERS = [
  ['rina', 'Rina'], ['dimas', 'Dimas'], ['salsa', 'Salsa'], ['bagas', 'Bagas'],
  ['nia', 'Nia'], ['fajar', 'Fajar'], ['tari', 'Tari'], ['rafi', 'Rafi'],
];

const DEMO_REPORTS = [
  { by: 'rina', type: 'found', title: 'Dompet kulit cokelat', category: 'wallet',
    description: 'Dompet kulit warna cokelat tua, ditemukan di bangku dekat rak buku.',
    location: 'Perpustakaan', daysAgo: 1,
    hints: 'Ada foto kucing oranye di sekat plastik, kartu member gym warna hitam',
    keptAt: 'Dititipkan di meja layanan perpustakaan' },
  { by: 'dimas', type: 'lost', title: 'Kunci motor + gantungan boneka', category: 'keys',
    description: 'Kunci motor Honda dengan gantungan boneka beruang kecil warna cokelat.',
    location: 'Area parkir', daysAgo: 2 },
  { by: 'salsa', type: 'found', title: 'Botol minum biru', category: 'other',
    description: 'Botol minum plastik warna biru tua, ada stiker di badannya.',
    location: 'Gedung kuliah', daysAgo: 2,
    hints: 'Stiker bergambar kamera dan ada penyok di bagian bawah',
    keptAt: 'Dibawa pulang, bisa diambil di kampus' },
  { by: 'bagas', type: 'lost', title: 'HP Samsung casing hitam', category: 'phone',
    description: 'HP Samsung casing hitam polos, layar ada retak tipis di pojok kanan atas.',
    location: 'Kantin', daysAgo: 3 },
  { by: 'nia', type: 'found', title: 'Kartu mahasiswa (nama disamarkan)', category: 'id_card',
    description: 'Ditemukan kartu mahasiswa di dekat tempat wudu. Nama sengaja tidak ditulis di sini.',
    location: 'Masjid / Musala', daysAgo: 3,
    hints: 'Nama lengkap dan program studi pemilik kartu',
    keptAt: 'Dititipkan ke petugas keamanan' },
  { by: 'fajar', type: 'found', title: 'Hoodie abu-abu', category: 'clothing',
    description: 'Hoodie abu-abu ukuran L, tertinggal di kursi taman.',
    location: 'Lapangan / Taman', daysAgo: 4,
    hints: 'Ada tulisan kecil di bagian dalam kerah dan noda tinta di lengan kiri' },
  { by: 'tari', type: 'lost', title: 'Buku catatan Kalkulus sampul hijau', category: 'stationery',
    description: 'Buku catatan tebal sampul hijau, isinya catatan kuliah satu semester.',
    location: 'Laboratorium', daysAgo: 5 },
  { by: 'rafi', type: 'found', title: 'Earphone nirkabel putih', category: 'phone',
    description: 'Earphone nirkabel putih lengkap dengan case pengisi daya.',
    location: 'Gedung kuliah', daysAgo: 6,
    hints: 'Case ada goresan di tutup dan stiker huruf di bagian dalam',
    keptAt: 'Dititipkan di ruang jurusan' },
];

/** Isi data contoh. Aman dipanggil berulang: dilewati bila sudah ada. */
export async function seedDemoData(client) {
  const exists = await client.query(`SELECT 1 FROM users WHERE is_demo LIMIT 1`);
  if (exists.rows.length > 0) return { skipped: true, reports: 0 };

  const hash = bcrypt.hashSync(randomUUID(), 4);
  const ids = {};
  for (const [key, name] of DEMO_USERS) {
    const { rows } = await client.query(
      `INSERT INTO users (email, password_hash, display_name, is_demo)
       VALUES ($1, $2, $3, true) RETURNING id`,
      [`demo_${key}@demo.temuin.local`, hash, name],
    );
    ids[key] = rows[0].id;
  }

  for (const r of DEMO_REPORTS) {
    const { rows } = await client.query(
      `INSERT INTO reports
         (type, reporter_id, title, category, description, location, event_date, kept_at, created_at, updated_at)
       VALUES ($1, $2, $3, $4, $5, $6,
               current_date - $7::int, $8,
               now() - make_interval(days => $7::int, hours => 1),
               now() - make_interval(days => $7::int, hours => 1))
       RETURNING id`,
      [r.type, ids[r.by], r.title, r.category, r.description, r.location, r.daysAgo, r.keptAt ?? null],
    );
    if (r.hints) {
      await client.query(`INSERT INTO report_secrets (report_id, secret_hints) VALUES ($1, $2)`, [
        rows[0].id,
        r.hints,
      ]);
    }
  }
  return { skipped: false, reports: DEMO_REPORTS.length };
}
