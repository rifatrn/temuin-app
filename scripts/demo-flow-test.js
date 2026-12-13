// Uji alur otomatis lewat HTTP: klaim -> disetujui -> chat -> serah terima.
// Jalankan server dulu (npm run dev), lalu: npm run demo-test
const BASE = process.env.API_URL ?? 'http://localhost:3000';
let pass = 0;
let fail = 0;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

function ok(cond, label) {
  if (cond) { pass++; console.log(`  ok   ${label}`); }
  else { fail++; console.log(`  GAGAL ${label}`); }
}

async function api(method, path, token, body) {
  const res = await fetch(`${BASE}/api${path}`, {
    method,
    headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  const json = await res.json().catch(() => ({}));
  return { status: res.status, json };
}

async function waitFor(fn, timeoutMs, label) {
  const start = Date.now();
  while (Date.now() - start < timeoutMs) {
    const v = await fn();
    if (v) return v;
    await sleep(1000);
  }
  console.log(`  (timeout menunggu: ${label})`);
  return null;
}

const email = `demo.${Date.now()}@mhs.unesa.ac.id`;
const reg = await api('POST', '/auth/register', null, { name: 'Penguji Alur', email, password: 'password123' });
ok(reg.status === 201, 'register');
const token = reg.json.token;

const list = await api('GET', '/reports?type=found&limit=50', token);
const target = list.json.items.find((r) => r.type === 'found');
ok(!!target, 'ada laporan temuan contoh');

const claim = await api('POST', `/reports/${target.id}/claims`, token, {
  answers: 'Ada stiker kecil di bagian dalam dan goresan di pojok',
  whenWhere: 'Kemarin siang di perpustakaan',
});
ok(claim.status === 201 && claim.json.status === 'pending', 'klaim dikirim (pending)');
const claimId = claim.json.id;

console.log('  ...menunggu penemu contoh meninjau (+-6 dtk)');
const approved = await waitFor(async () => {
  const c = await api('GET', `/claims/${claimId}`, token);
  return c.json.status === 'approved' ? c : null;
}, 20000, 'persetujuan');
ok(!!approved, 'klaim disetujui otomatis');

const greet = await waitFor(async () => {
  const m = await api('GET', `/claims/${claimId}/messages`, token);
  return m.json.items.some((x) => !x.isSystem) ? m : null;
}, 15000, 'sapaan');
ok(!!greet, 'penemu menyapa di chat');

await api('POST', `/claims/${claimId}/messages`, token, { text: 'Halo, kapan bisa ketemu?' });
const reply = await waitFor(async () => {
  const m = await api('GET', `/claims/${claimId}/messages`, token);
  const lastIsOther = m.json.items.filter((x) => !x.isSystem).at(-1);
  return lastIsOther && lastIsOther.senderId !== reg.json.user.id ? lastIsOther : null;
}, 15000, 'balasan chat');
ok(!!reply && /jam|sore|kelas/i.test(reply.text ?? ''), `balasan sesuai isi pesan: "${reply?.text}"`);

await api('POST', `/claims/${claimId}/confirm-handover`, token);
const done = await waitFor(async () => {
  const c = await api('GET', `/claims/${claimId}`, token);
  return c.json.status === 'completed' ? c : null;
}, 20000, 'serah terima');
ok(!!done, 'serah terima selesai otomatis');

// Laporan temuan milik sendiri -> ada klaim masuk
const mine = await api('POST', '/reports', token, {
  type: 'found', title: 'Botol minum biru', category: 'other',
  description: 'Ditemukan di kantin fakultas teknik.', location: 'Kantin FT',
  eventDate: new Date().toISOString().slice(0, 10), secretHints: 'Ada stiker bunga kecil di tutupnya',
});
ok(mine.status === 201, 'laporan temuan dibuat');
console.log('  ...menunggu klaim masuk (+-14 dtk)');
const incoming = await waitFor(async () => {
  const r = await api('GET', `/reports/${mine.json.id}/claims`, token);
  return r.json.items?.length > 0 ? r : null;
}, 30000, 'klaim masuk');
ok(!!incoming, 'ada klaim masuk otomatis');

console.log(`\n${pass} lulus, ${fail} gagal`);
process.exit(fail ? 1 : 0);
