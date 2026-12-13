// Diagnosis koneksi database. Jalankan: node scripts/check-db.js
// Tidak menampilkan password; hanya panjang dan ciri-cirinya.
import 'dotenv/config';
import { readFile } from 'node:fs/promises';
import net from 'node:net';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import pg from 'pg';

const dir = path.dirname(fileURLToPath(import.meta.url));

const cfg = {
  host: process.env.DB_HOST ?? 'localhost',
  port: Number(process.env.DB_PORT ?? 5432),
  database: process.env.DB_NAME ?? 'temuin',
  user: process.env.DB_USER ?? 'temuin_app',
  password: process.env.DB_PASSWORD ?? '',
};

const line = (text = '') => console.log(text);
const hasWarning = [];

function describePassword(p) {
  if (!p) return 'KOSONG';
  const flags = [];
  if (/\s/.test(p)) flags.push('mengandung spasi');
  if (p.includes('#')) flags.push('mengandung tanda #');
  if (/^["'`]|["'`]$/.test(p)) flags.push('diawali/diakhiri tanda kutip');
  const base = `${p.length} karakter, diawali "${p[0]}", diakhiri "${p[p.length - 1]}"`;
  return flags.length ? `${base} (${flags.join(', ')})` : base;
}

/** Baca nilai mentah dari file .env untuk dibandingkan dengan yang dibaca dotenv. */
async function readRawEnv() {
  const raw = {};
  try {
    const text = await readFile(path.join(dir, '..', '.env'), 'utf8');
    for (const l of text.split(/\r?\n/)) {
      const m = /^\s*([A-Z_]+)\s*=(.*)$/.exec(l);
      if (m) raw[m[1]] = m[2].trim().replace(/^(["'`])(.*)\1$/, '$2');
    }
    return raw;
  } catch {
    return null;
  }
}

function portOpen(host, port, timeout = 700) {
  return new Promise((resolve) => {
    const socket = net.connect({ host, port });
    const done = (ok) => {
      socket.destroy();
      resolve(ok);
    };
    socket.setTimeout(timeout);
    socket.once('connect', () => done(true));
    socket.once('timeout', () => done(false));
    socket.once('error', () => done(false));
  });
}

async function tryConnect(overrides = {}) {
  const client = new pg.Client({ ...cfg, ...overrides, connectionTimeoutMillis: 3000 });
  try {
    await client.connect();
    const r = await client.query(
      `SELECT current_user AS u, current_database() AS d, current_setting('port') AS p,
              split_part(version(), ',', 1) AS v`,
    );
    return { ok: true, info: r.rows[0] };
  } catch (err) {
    return { ok: false, error: err.message, code: err.code };
  } finally {
    client.end().catch(() => {});
  }
}

line('=== DIAGNOSIS KONEKSI DATABASE TEMUIN ===');
line();
line('1) Pengaturan yang terbaca dari .env');
line(`   DB_HOST     : ${cfg.host}`);
line(`   DB_PORT     : ${cfg.port}`);
line(`   DB_NAME     : ${cfg.database}`);
line(`   DB_USER     : ${cfg.user}`);
line(`   DB_PASSWORD : ${describePassword(cfg.password)}`);

// Apakah isi .env yang terbaca sama dengan yang tertulis di file?
const raw = await readRawEnv();
line();
if (raw === null) {
  line('2) File .env: TIDAK DITEMUKAN di folder backend (nama harus persis ".env").');
  hasWarning.push('File .env tidak ada.');
} else {
  line('2) Kecocokan isi file .env dengan yang dibaca program');
  let allSame = true;
  for (const key of ['DB_HOST', 'DB_PORT', 'DB_NAME', 'DB_USER', 'DB_PASSWORD']) {
    if (raw[key] !== undefined && raw[key] !== (process.env[key] ?? '')) {
      allSame = false;
      const reason =
        key === 'DB_PASSWORD' && raw[key].includes('#')
          ? 'tanda # dianggap awal komentar sehingga password terpotong. Hapus # dari password atau beri tanda kutip.'
          : 'ada variabel lingkungan Windows bernama sama yang menimpa isi .env.';
      line(`   ${key}: isi file (${raw[key].length} karakter) BERBEDA dengan yang dipakai (${(process.env[key] ?? '').length} karakter). Kemungkinan: ${reason}`);
      hasWarning.push(`${key} tidak terbaca sesuai file .env.`);
    }
  }
  if (allSame) line('   Sama. Isi .env terbaca utuh.');
}

line();
line('3) Mencoba terhubung dengan pengaturan di atas...');
const main = await tryConnect();
if (main.ok) {
  line(`   BERHASIL. Terhubung sebagai "${main.info.u}" ke database "${main.info.d}" (port ${main.info.p}).`);
  line(`   Server: ${main.info.v}`);
  line();
  line('KESIMPULAN: koneksi sudah benar. Jalankan: npm run db:migrate');
  process.exit(0);
}
line(`   GAGAL: ${main.error}${main.code ? ` [${main.code}]` : ''}`);

line();
line('4) Mencari server PostgreSQL yang aktif di komputer ini...');
const open = [];
for (const port of [5432, 5433, 5434, 5435, 5436]) {
  if (await portOpen('127.0.0.1', port)) open.push(port);
}
if (open.length === 0) {
  line('   Tidak ada PostgreSQL yang mendengarkan di port 5432-5436 (alamat 127.0.0.1).');
} else {
  line(`   Port aktif: ${open.join(', ')}`);
  for (const port of open) {
    const r = await tryConnect({ host: '127.0.0.1', port });
    line(
      r.ok
        ? `   - port ${port}: login BERHASIL dengan user dan password ini (versi: ${r.info.v})`
        : `   - port ${port}: login gagal (${r.error})`,
    );
    if (r.ok && port !== cfg.port) {
      hasWarning.push(`Login berhasil di port ${port}, bukan ${cfg.port}. Ubah DB_PORT=${port} di .env.`);
    }
  }
}

line();
line('5) Mencoba alamat host lain pada port yang sama...');
for (const host of ['127.0.0.1', '::1']) {
  if (host === cfg.host) continue;
  const r = await tryConnect({ host });
  line(`   - host ${host}: ${r.ok ? 'BERHASIL' : `gagal (${r.error})`}`);
  if (r.ok) hasWarning.push(`Login berhasil dengan DB_HOST=${host}. Ubah DB_HOST di .env.`);
}

line();
line('=== KESIMPULAN ===');
if (hasWarning.length > 0) {
  hasWarning.forEach((w) => line(`- ${w}`));
} else if (main.code === '28P01') {
  line('- PostgreSQL menjawab, tetapi menolak user/password ini. Artinya password di pgAdmin');
  line('  berbeda dengan DB_PASSWORD, ATAU user "' + cfg.user + '" belum ada di server pada port ' + cfg.port + '.');
  line('  Buka pgAdmin > Query Tool pada server yang sama, lalu jalankan:');
  line('    SHOW port;');
  line("    SELECT rolname FROM pg_roles WHERE rolname = '" + cfg.user + "';");
  line("    ALTER ROLE " + cfg.user + " WITH LOGIN PASSWORD 'temuin123';");
  line('  lalu isi DB_PASSWORD=temuin123 di .env dan DB_PORT sesuai hasil SHOW port.');
} else if (main.code === '3D000') {
  line(`- Login benar, tetapi database "${cfg.database}" belum dibuat. Buat di pgAdmin dengan Owner "${cfg.user}".`);
} else if (main.code === 'ECONNREFUSED') {
  line('- Tidak ada PostgreSQL di host/port itu. Cek port di pgAdmin (Properties > Connection) dan pastikan layanan berjalan.');
}
process.exit(1);
