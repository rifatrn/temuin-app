# TemuIn Back-end: panduan singkat

Stack: Node.js + PostgreSQL (dikelola lewat pgAdmin 4).

## Persiapan sekali saja (pgAdmin 4)
1. Buka pgAdmin, sambungkan ke server PostgreSQL (password user `postgres`).
2. Klik kanan "Login/Group Roles" > Create > Login/Group Role...
   - General > Name: temuin_app
   - Definition > Password: (pilih sendiri, catat)
   - Privileges > Can login?: Yes  > Save
3. Klik kanan "Databases" > Create > Database...
   - Database: temuin
   - Owner: temuin_app  > Save

## Menjalankan
1. Ekstrak folder ini ke C:\Temuin\temuin-backend lalu buka di VS Code.
2. Terminal: npm install
3. Salin .env.example menjadi .env, lalu isi DB_PASSWORD dan JWT_SECRET.
   Membuat JWT_SECRET:
   node -e "import('node:crypto').then(m=>console.log(m.randomBytes(48).toString('hex')))"
4. npm run db:migrate   -> membuat semua tabel
5. npm run db:seed      -> data contoh (8 laporan)
6. npm run smoke        -> uji seluruh alur; harus berakhir "39 lulus, 0 gagal"
7. npm run dev          -> server di http://localhost:3000/health
8. npm run api-test     -> uji REST API lewat HTTP; harus berakhir "38 lulus, 0 gagal"

## Perintah
- npm run db:migrate  membuat/menambah tabel (aman diulang)
- npm run db:seed     isi data contoh (dilewati bila sudah ada)
- npm run db:reset    HAPUS semua data lalu buat ulang + data contoh
- npm run smoke       uji otomatis alur bisnis (data uji dihapus sendiri)
- npm run api-test    uji otomatis REST API lewat HTTP (data uji dihapus sendiri)
- npm run db:check    diagnosis koneksi database bila ada masalah login/port
- npm run dev         server dengan auto-restart saat file berubah

## Struktur
- db/schema.sql             definisi tabel
- src/services/*.js         aturan bisnis (satu file per area)
- src/db.js                 koneksi + transaksi
- src/server.js             server (REST API ditambahkan di tahap berikutnya)
- scripts/                  migrasi, seed, uji

## REST API
Daftar endpoint, contoh body, dan kode error: lihat docs/API.md
