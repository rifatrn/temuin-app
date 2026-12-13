// Menguji REST API lewat HTTP sungguhan (server dijalankan di port acak, lalu dihentikan).
// Data uji dibuat dengan email unik dan dihapus di akhir.
import assert from 'node:assert/strict';
import { readdir, rm } from 'node:fs/promises';
import http from 'node:http';
import path from 'node:path';
import { createApp } from '../src/app.js';
import { config } from '../src/config.js';
import { closePool, query } from '../src/db.js';

let passed = 0;
let failed = 0;
async function step(name, fn) {
  try {
    await fn();
    passed++;
    console.log(`  OK     ${name}`);
  } catch (err) {
    failed++;
    console.log(`  GAGAL  ${name}\n         -> ${err.message}`);
  }
}

function listen(app) {
  return new Promise((resolve) => {
    const server = app.listen(0, '127.0.0.1', () =>
      resolve({ server, base: `http://127.0.0.1:${server.address().port}` }),
    );
  });
}

const { server, base } = await listen(createApp({ logRequests: false }));

async function call(method, url, { token, json, form } = {}) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  let body;
  if (json !== undefined) {
    headers['Content-Type'] = 'application/json';
    body = JSON.stringify(json);
  }
  if (form) body = form;
  const res = await fetch(base + url, { method, headers, body });
  const text = await res.text();
  let data = null;
  try { data = JSON.parse(text); } catch { data = text; }
  return { status: res.status, body: data, headers: res.headers };
}
const expectStatus = (r, status, code) => {
  assert.equal(r.status, status, `status ${r.status} (harapan ${status}): ${JSON.stringify(r.body)}`);
  if (code) assert.equal(r.body?.error?.code, code, `kode error ${r.body?.error?.code} (harapan ${code})`);
};

// PNG 1x1 yang valid
const PNG = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
  'base64',
);
const pngForm = (bytes = PNG, type = 'image/png', name = 'foto.png', field = 'file') => {
  const f = new FormData();
  f.append(field, new Blob([bytes], { type }), name);
  return f;
};
const today = new Date().toISOString().slice(0, 10);
const stamp = Date.now();
const email = (n) => `api_${n}_${stamp}@mhs.unesa.ac.id`;
const createdUsers = [];
const uploaded = [];
let A, B, C, photo, report, claimB, claimC;

console.log('\n=== SERVER DASAR ===');
await step('GET /health -> 200 dan database terhubung', async () => {
  const r = await call('GET', '/health');
  expectStatus(r, 200);
  assert.equal(r.body.status, 'ok');
});
await step('Alamat tidak dikenal -> 404 berbentuk JSON', async () => {
  const r = await call('GET', '/api/tidak-ada');
  expectStatus(r, 404, 'not_found');
});
await step('JSON rusak -> 400 (bukan 500)', async () => {
  const res = await fetch(`${base}/api/auth/login`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: '{rusak',
  });
  assert.equal(res.status, 400);
  assert.equal((await res.json()).error.code, 'invalid_json');
});
await step('Tanpa token -> 401; token palsu -> 401', async () => {
  expectStatus(await call('GET', '/api/reports'), 401, 'unauthorized');
  expectStatus(await call('GET', '/api/reports', { token: 'token.palsu.sekali' }), 401);
  expectStatus(await call('GET', '/api/me'), 401);
});

console.log('\n=== AKUN ===');
await step('Daftar dengan email non-UNESA -> 400 email_domain', async () => {
  expectStatus(await call('POST', '/api/auth/register', { json: { name: 'Uji Coba', email: 'x@gmail.com', password: 'password123' } }), 400, 'email_domain');
});
await step('Daftar dengan password pendek -> 400', async () => {
  expectStatus(await call('POST', '/api/auth/register', { json: { name: 'Uji Coba', email: email('pendek'), password: '123' } }), 400);
});
await step('Daftar tiga akun -> 201 + token', async () => {
  for (const [key, name] of [['a', 'Akun A'], ['b', 'Akun B'], ['c', 'Akun C']]) {
    const r = await call('POST', '/api/auth/register', { json: { name, email: email(key), password: 'password123' } });
    expectStatus(r, 201);
    assert.ok(r.body.token && r.body.user.id);
    assert.equal('passwordHash' in r.body.user || 'password_hash' in r.body.user, false);
    createdUsers.push(r.body.user.id);
    if (key === 'a') A = r.body; if (key === 'b') B = r.body; if (key === 'c') C = r.body;
  }
});
await step('Email kembar -> 409', async () => {
  expectStatus(await call('POST', '/api/auth/register', { json: { name: 'Akun A', email: email('a').toUpperCase(), password: 'password123' } }), 409, 'email_taken');
});
await step('Login benar -> 200; salah -> 401', async () => {
  expectStatus(await call('POST', '/api/auth/login', { json: { email: email('a'), password: 'password123' } }), 200);
  expectStatus(await call('POST', '/api/auth/login', { json: { email: email('a'), password: 'salahsalah' } }), 401);
});
await step('GET /api/me dan PATCH /api/me', async () => {
  const me = await call('GET', '/api/me', { token: A.token });
  expectStatus(me, 200);
  assert.equal(me.body.user.email, email('a'));
  const upd = await call('PATCH', '/api/me', { token: A.token, json: { preference: 'finding' } });
  expectStatus(upd, 200);
  assert.equal(upd.body.user.preference, 'finding');
  expectStatus(await call('PATCH', '/api/me', { token: A.token, json: { preference: 'ngawur' } }), 400);
});

console.log('\n=== UNGGAH FOTO ===');
await step('Unggah PNG valid -> 201 dan bisa diakses', async () => {
  const r = await call('POST', '/api/uploads', { token: A.token, form: pngForm() });
  expectStatus(r, 201);
  assert.match(r.body.path, /^uploads\/[0-9a-f-]{36}\.png$/);
  photo = r.body.path;
  uploaded.push(photo);
  const img = await fetch(`${base}/${photo}`);
  assert.equal(img.status, 200);
  assert.equal(img.headers.get('content-type'), 'image/png');
});
await step('Berkas bukan gambar (pura-pura image/png) -> 400', async () => {
  expectStatus(await call('POST', '/api/uploads', { token: A.token, form: pngForm(Buffer.from('<script>alert(1)</script>'), 'image/png', 'x.png') }), 400, 'invalid_image');
});
await step('Berkas terlalu besar -> 413', async () => {
  const big = Buffer.concat([PNG.subarray(0, 8), Buffer.alloc((config.maxUploadMb + 1) * 1024 * 1024)]);
  expectStatus(await call('POST', '/api/uploads', { token: A.token, form: pngForm(big) }), 413, 'file_too_large');
});
await step('Tanpa berkas -> 400; field salah -> 400; tanpa token -> 401', async () => {
  expectStatus(await call('POST', '/api/uploads', { token: A.token, form: new FormData() }), 400);
  expectStatus(await call('POST', '/api/uploads', { token: A.token, form: pngForm(PNG, 'image/png', 'f.png', 'gambar') }), 400);
  expectStatus(await call('POST', '/api/uploads', { form: pngForm() }), 401);
});
await step('Path traversal pada /uploads tidak membocorkan berkas', async () => {
  const status = await new Promise((resolve, reject) => {
    http.get(`${base}/uploads/..%2f.env`, (res) => { res.resume(); resolve(res.statusCode); }).on('error', reject);
  });
  assert.ok(status !== 200, `status ${status}`);
});

console.log('\n=== LAPORAN ===');
await step('Path foto sembarangan (URL luar) ditolak -> 400', async () => {
  expectStatus(await call('POST', '/api/reports', { token: A.token, json: {
    type: 'lost', title: 'Dompet uji', category: 'wallet', description: 'Dompet kulit cokelat tua uji coba',
    location: 'Perpustakaan', eventDate: today, photoPaths: ['http://evil.example/x.png'] } }), 400);
});
await step('Buat laporan temuan dengan foto -> 201', async () => {
  const r = await call('POST', '/api/reports', { token: A.token, json: {
    type: 'found', title: `Dompet api ${stamp}`, category: 'wallet',
    description: 'Dompet kulit cokelat tua ditemukan di bangku perpustakaan.',
    location: 'Perpustakaan', eventDate: today, secretHints: 'Ada foto kucing oranye di dalam dompet',
    keptAt: 'Dititipkan di meja layanan', photoPaths: [photo] } });
  expectStatus(r, 201);
  report = r.body;
  assert.deepEqual(report.photos, [photo]);
  assert.equal(report.status, 'active');
});
await step('Ciri rahasia hanya terlihat oleh pelapor', async () => {
  const forB = await call('GET', `/api/reports/${report.id}`, { token: B.token });
  const forA = await call('GET', `/api/reports/${report.id}`, { token: A.token });
  expectStatus(forB, 200);
  assert.equal('secretHints' in forB.body, false);
  assert.equal(forA.body.secretHints, 'Ada foto kucing oranye di dalam dompet');
});
await step('Pencarian dan filter lewat query string', async () => {
  const hit = await call('GET', `/api/reports?q=${encodeURIComponent(`dompet api ${stamp}`)}&type=found&category=wallet`, { token: B.token });
  expectStatus(hit, 200);
  assert.ok(hit.body.items.some((r) => r.id === report.id));
  const none = await call('GET', `/api/reports?q=${encodeURIComponent(`dompet api ${stamp}`)}&type=lost`, { token: B.token });
  assert.equal(none.body.items.length, 0);
  expectStatus(await call('GET', '/api/reports?type=ngawur', { token: B.token }), 400);
});
await step('/api/reports/mine memuat laporan sendiri beserta ciri rahasia', async () => {
  const r = await call('GET', '/api/reports/mine', { token: A.token });
  expectStatus(r, 200);
  const mine = r.body.items.find((x) => x.id === report.id);
  assert.ok(mine && mine.secretHints);
});
await step('ID bukan UUID -> 404 (bukan 500)', async () => {
  expectStatus(await call('GET', '/api/reports/abc', { token: A.token }), 404);
  expectStatus(await call('GET', '/api/claims/abc', { token: A.token }), 404);
});

console.log('\n=== KLAIM ===');
await step('B dan C mengajukan klaim -> 201', async () => {
  const rb = await call('POST', `/api/reports/${report.id}/claims`, { token: B.token, json: {
    answers: 'Ada foto kucing oranye dan kartu member', whenWhere: 'Selasa sore di perpustakaan lantai 2' } });
  expectStatus(rb, 201);
  claimB = rb.body;
  const rc = await call('POST', `/api/reports/${report.id}/claims`, { token: C.token, json: {
    answers: 'Dompet cokelat isinya KTP dan uang tunai', whenWhere: 'Rabu pagi dekat rak buku' } });
  expectStatus(rc, 201);
  claimC = rc.body;
});
await step('Klaim ganda -> 409; klaim laporan sendiri -> 409', async () => {
  expectStatus(await call('POST', `/api/reports/${report.id}/claims`, { token: B.token, json: {
    answers: 'Ada foto kucing oranye dan kartu member', whenWhere: 'Selasa sore di perpustakaan' } }), 409, 'duplicate_claim');
  expectStatus(await call('POST', `/api/reports/${report.id}/claims`, { token: A.token, json: {
    answers: 'Ada foto kucing oranye dan kartu member', whenWhere: 'Selasa sore di perpustakaan' } }), 409);
});
await step('Daftar klaim: hanya pelapor yang boleh melihat klaim laporannya', async () => {
  const ok = await call('GET', `/api/reports/${report.id}/claims`, { token: A.token });
  expectStatus(ok, 200);
  assert.equal(ok.body.items.length, 2);
  expectStatus(await call('GET', `/api/reports/${report.id}/claims`, { token: B.token }), 403, 'forbidden');
});
await step('/api/claims/mine dan /api/claims/incoming', async () => {
  const mine = await call('GET', '/api/claims/mine', { token: B.token });
  assert.equal(mine.body.items.length, 1);
  const incoming = await call('GET', '/api/claims/incoming', { token: A.token });
  assert.equal(incoming.body.items.length, 2);
});
await step('Detail klaim: pihak ketiga 404, penemu melihat ciri rahasia', async () => {
  expectStatus(await call('GET', `/api/claims/${claimB.id}`, { token: C.token }), 404);
  const forA = await call('GET', `/api/claims/${claimB.id}`, { token: A.token });
  const forB = await call('GET', `/api/claims/${claimB.id}`, { token: B.token });
  assert.equal(forA.body.reportSecretHints, 'Ada foto kucing oranye di dalam dompet');
  assert.equal('reportSecretHints' in forB.body, false);
});
await step('Minta info tambahan lalu dijawab', async () => {
  const asked = await call('POST', `/api/claims/${claimB.id}/request-info`, { token: A.token, json: { message: 'Apa warna kartu member di dalamnya?' } });
  expectStatus(asked, 200);
  assert.equal(asked.body.status, 'need_more_info');
  const answered = await call('POST', `/api/claims/${claimB.id}/extra-info`, { token: B.token, json: { text: 'Kartu membernya berwarna hitam' } });
  expectStatus(answered, 200);
  assert.equal(answered.body.status, 'pending');
});
await step('Pengklaim tidak bisa menyetujui -> 403; penemu menyetujui -> 200', async () => {
  expectStatus(await call('POST', `/api/claims/${claimB.id}/approve`, { token: B.token }), 403, 'forbidden');
  const ok = await call('POST', `/api/claims/${claimB.id}/approve`, { token: A.token });
  expectStatus(ok, 200);
  assert.equal(ok.body.status, 'approved');
  assert.equal((await call('GET', `/api/claims/${claimC.id}`, { token: C.token })).body.status, 'rejected');
  expectStatus(await call('POST', `/api/claims/${claimB.id}/approve`, { token: A.token }), 409);
});

console.log('\n=== CHAT & SERAH TERIMA ===');
await step('Pihak ketiga tidak bisa membaca atau mengirim chat -> 404', async () => {
  expectStatus(await call('GET', `/api/claims/${claimB.id}/messages`, { token: C.token }), 404);
  expectStatus(await call('POST', `/api/claims/${claimB.id}/messages`, { token: C.token, json: { text: 'halo' } }), 404);
});
await step('Pesan kosong -> 400; path gambar sembarangan -> 400', async () => {
  expectStatus(await call('POST', `/api/claims/${claimB.id}/messages`, { token: B.token, json: { text: '   ' } }), 400);
  expectStatus(await call('POST', `/api/claims/${claimB.id}/messages`, { token: B.token, json: { imagePath: '../../etc/passwd' } }), 400);
});
await step('B dan A berkirim pesan (teks dan gambar) -> 201', async () => {
  expectStatus(await call('POST', `/api/claims/${claimB.id}/messages`, { token: B.token, json: { text: 'Halo kak, terima kasih sudah menemukan' } }), 201);
  const withImage = await call('POST', `/api/claims/${claimB.id}/messages`, { token: A.token, json: { text: 'Ini fotonya', imagePath: photo } });
  expectStatus(withImage, 201);
  assert.equal(withImage.body.imagePath, photo);
  const list = await call('GET', `/api/claims/${claimB.id}/messages`, { token: A.token });
  assert.equal(list.body.archived, false);
  assert.equal(list.body.items.length, 3);
  assert.equal(list.body.items[0].isSystem, true);
});
await step('Konfirmasi serah terima dua pihak -> klaim completed', async () => {
  const c1 = await call('POST', `/api/claims/${claimB.id}/confirm-handover`, { token: B.token });
  assert.equal(c1.body.status, 'approved');
  expectStatus(await call('POST', `/api/claims/${claimB.id}/confirm-handover`, { token: B.token }), 409);
  const c2 = await call('POST', `/api/claims/${claimB.id}/confirm-handover`, { token: A.token });
  assert.equal(c2.body.status, 'completed');
  assert.equal((await call('GET', `/api/reports/${report.id}`, { token: A.token })).body.status, 'completed');
});
await step('Chat diarsipkan: tidak bisa kirim (409), masih bisa baca', async () => {
  expectStatus(await call('POST', `/api/claims/${claimB.id}/messages`, { token: B.token, json: { text: 'masih bisa?' } }), 409, 'chat_archived');
  const list = await call('GET', `/api/claims/${claimB.id}/messages`, { token: B.token });
  assert.equal(list.body.archived, true);
});

console.log('\n=== NOTIFIKASI ===');
await step('Daftar notifikasi, hitung belum dibaca, tandai dibaca', async () => {
  const r = await call('GET', '/api/notifications', { token: A.token });
  expectStatus(r, 200);
  assert.ok(r.body.items.length >= 3 && r.body.unread >= 3);
  expectStatus(await call('POST', '/api/notifications/read-all', { token: A.token }), 200);
  assert.equal((await call('GET', '/api/notifications', { token: A.token })).body.unread, 0);
});

console.log('\n=== KEAMANAN ===');
await step('CORS: localhost boleh, situs asing tidak', async () => {
  const probe = (origin) => new Promise((resolve, reject) => {
    const url = new URL(`${base}/health`);
    http.get({ hostname: url.hostname, port: url.port, path: url.pathname, headers: { Origin: origin } }, (res) => {
      res.resume(); resolve(res.headers['access-control-allow-origin']);
    }).on('error', reject);
  });
  assert.equal(await probe('http://localhost:54321'), 'http://localhost:54321');
  assert.equal(await probe('http://evil.example'), undefined);
});
await step('Header keamanan (helmet) terpasang dan foto boleh dimuat lintas asal', async () => {
  const res = await fetch(`${base}/${photo}`);
  assert.equal(res.headers.get('x-content-type-options'), 'nosniff');
  assert.equal(res.headers.get('cross-origin-resource-policy'), 'cross-origin');
  assert.equal(res.headers.get('x-powered-by'), null);
});
await step('Percobaan login berlebihan dibatasi -> 429', async () => {
  const limited = await listen(createApp({ logRequests: false, authLimit: { windowMs: 60000, limit: 3 } }));
  try {
    const codes = [];
    for (let i = 0; i < 5; i++) {
      const res = await fetch(`${limited.base}/api/auth/login`, {
        method: 'POST', headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ email: email('a'), password: 'salahsalah' }),
      });
      codes.push(res.status);
    }
    assert.deepEqual(codes, [401, 401, 401, 429, 429]);
  } finally {
    limited.server.close();
  }
});
await step('Token pengguna yang sudah dihapus tidak berlaku lagi -> 401', async () => {
  const temp = await call('POST', '/api/auth/register', { json: { name: 'Akun Sementara', email: email('temp'), password: 'password123' } });
  expectStatus(temp, 201);
  await query('DELETE FROM users WHERE id = $1', [temp.body.user.id]);
  expectStatus(await call('GET', '/api/me', { token: temp.body.token }), 401);
});

// ---- bersih-bersih ----
await query('DELETE FROM users WHERE id = ANY($1::uuid[])', [createdUsers]);
for (const f of await readdir(config.uploadDir).catch(() => [])) {
  if (uploaded.some((p) => p.endsWith(f))) await rm(path.join(config.uploadDir, f), { force: true });
}
server.close();
await closePool();

console.log(`\nHasil: ${passed} lulus, ${failed} gagal.`);
process.exitCode = failed === 0 ? 0 : 1;
