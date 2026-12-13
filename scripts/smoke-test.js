// Menguji seluruh alur bisnis TemuIn langsung ke service + database (tanpa REST).
// Data uji dibuat dengan email unik lalu dihapus di akhir.
import assert from 'node:assert/strict';
import { closePool, query } from '../src/db.js';
import * as auth from '../src/services/authService.js';
import * as reports from '../src/services/reportService.js';
import * as claims from '../src/services/claimService.js';
import * as chat from '../src/services/chatService.js';
import * as notif from '../src/services/notificationService.js';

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

async function expectError(fn, contains) {
  try {
    await fn();
  } catch (err) {
    assert.ok(
      err.message.includes(contains),
      `Pesan error "${err.message}" tidak mengandung "${contains}"`,
    );
    return;
  }
  assert.fail(`Seharusnya error yang mengandung "${contains}", tetapi berhasil.`);
}

const stamp = Date.now();
const email = (n) => `smoke_${n}_${stamp}@mhs.unesa.ac.id`;
const created = [];
let A, B, C, report, claimB, claimC;

console.log('\n=== AKUN ===');
await step('Email di luar domain UNESA ditolak', () =>
  expectError(() => auth.register({ name: 'Uji Coba', email: 'uji@gmail.com', password: 'password123' }), 'Hanya email mahasiswa UNESA'));
await step('Password kurang dari 8 karakter ditolak', () =>
  expectError(() => auth.register({ name: 'Uji Coba', email: email('pendek'), password: '123' }), 'minimal 8'));
await step('Daftar tiga akun (A = penemu, B dan C = pengklaim)', async () => {
  A = await auth.register({ name: 'Akun A', email: email('a'), password: 'password123', preference: 'finding' });
  B = await auth.register({ name: 'Akun B', email: email('b'), password: 'password123' });
  C = await auth.register({ name: 'Akun C', email: email('c'), password: 'password123' });
  created.push(A.user.id, B.user.id, C.user.id);
  assert.ok(A.token && B.token && C.token);
});
await step('Email yang sama tidak bisa didaftarkan dua kali', () =>
  expectError(() => auth.register({ name: 'Akun A', email: email('a').toUpperCase(), password: 'password123' }), 'sudah terdaftar'));
await step('Login berhasil dan token bisa diverifikasi', async () => {
  const r = await auth.login({ email: email('a'), password: 'password123' });
  assert.equal(auth.verifyToken(r.token), A.user.id);
});
await step('Login dengan password salah ditolak', () =>
  expectError(() => auth.login({ email: email('a'), password: 'salahsalah' }), 'Email atau password salah'));
await step('Login dengan email non-UNESA ditolak', () =>
  expectError(() => auth.login({ email: 'x@gmail.com', password: 'password123' }), 'Hanya email mahasiswa UNESA'));
await step('Token palsu ditolak', () =>
  expectError(async () => auth.verifyToken('token.palsu.sekali'), 'Sesi berakhir'));

console.log('\n=== LAPORAN ===');
await step('Laporan temuan tanpa ciri khusus ditolak', () =>
  expectError(() => reports.createReport(A.user.id, {
    type: 'found', title: 'Dompet uji', category: 'wallet', description: 'Dompet kulit cokelat tua uji coba',
    location: 'Perpustakaan', eventDate: '2026-01-01' }), 'Ciri khusus'));
await step('Buat laporan temuan (A)', async () => {
  report = await reports.createReport(A.user.id, {
    type: 'found', title: `Dompet uji ${stamp}`, category: 'wallet',
    description: 'Dompet kulit cokelat tua ditemukan di bangku perpustakaan.',
    location: 'Perpustakaan', eventDate: new Date().toISOString().slice(0, 10),
    secretHints: 'Ada foto kucing oranye di dalam dompet', keptAt: 'Dititipkan di meja layanan',
    photoPaths: ['uploads/00000000-0000-4000-8000-000000000001.jpg'] });
  assert.equal(report.status, 'active');
  assert.deepEqual(report.photos, ['uploads/00000000-0000-4000-8000-000000000001.jpg']);
});
await step('Ciri khusus rahasia hanya terlihat oleh pelapor', async () => {
  const forB = await reports.getReport(report.id, B.user.id);
  const forA = await reports.getReport(report.id, A.user.id);
  const anon = await reports.getReport(report.id);
  assert.equal('secretHints' in forB, false);
  assert.equal('secretHints' in anon, false);
  assert.equal(forA.secretHints, 'Ada foto kucing oranye di dalam dompet');
});
await step('Pencarian kata kunci menemukan laporan', async () => {
  const hit = await reports.listReports({ q: `dompet uji ${stamp}` });
  assert.ok(hit.some((r) => r.id === report.id));
});
await step('Pencarian lewat nama kategori ("kartu" -> Dompet & Kartu)', async () => {
  const hit = await reports.listReports({ q: 'kartu' });
  assert.ok(hit.some((r) => r.id === report.id));
});
await step('Filter jenis dan kategori bekerja', async () => {
  const lost = await reports.listReports({ type: 'lost', q: `dompet uji ${stamp}` });
  assert.equal(lost.length, 0);
  const wallet = await reports.listReports({ type: 'found', category: 'wallet', q: `uji ${stamp}` });
  assert.ok(wallet.some((r) => r.id === report.id));
});
await step('Karakter khusus pada pencarian tidak merusak query', async () => {
  const hit = await reports.listReports({ q: "100% '; DROP TABLE users; --" });
  assert.ok(Array.isArray(hit));
  const still = await query('SELECT count(*)::int AS n FROM users');
  assert.ok(still.rows[0].n >= 3);
});

console.log('\n=== KLAIM ===');
await step('Tidak bisa mengklaim laporan sendiri', () =>
  expectError(() => claims.createClaim(A.user.id, report.id, {
    answers: 'Ada foto kucing oranye di dalamnya', whenWhere: 'Selasa sore di perpustakaan' }), 'laporanmu sendiri'));
await step('Jawaban klaim terlalu singkat ditolak', () =>
  expectError(() => claims.createClaim(B.user.id, report.id, { answers: 'dompet', whenWhere: 'kemarin sore' }), 'minimal 15'));
await step('B mengajukan klaim -> laporan menjadi under_claim', async () => {
  claimB = await claims.createClaim(B.user.id, report.id, {
    answers: 'Ada foto kucing oranye dan kartu member', whenWhere: 'Selasa sore di perpustakaan lantai 2' });
  assert.equal(claimB.status, 'pending');
  assert.equal((await reports.getReport(report.id)).status, 'under_claim');
});
await step('B tidak bisa mengklaim dua kali', () =>
  expectError(() => claims.createClaim(B.user.id, report.id, {
    answers: 'Ada foto kucing oranye dan kartu member', whenWhere: 'Selasa sore di perpustakaan' }), 'sudah pernah'));
await step('C juga mengajukan klaim', async () => {
  claimC = await claims.createClaim(C.user.id, report.id, {
    answers: 'Dompet cokelat isinya KTP dan uang tunai', whenWhere: 'Rabu pagi dekat rak buku' });
  assert.equal(claimC.status, 'pending');
});
await step('Hanya penemu yang melihat daftar klaim laporannya', async () => {
  const list = await claims.listForReport(A.user.id, report.id);
  assert.equal(list.length, 2);
  await expectError(() => claims.listForReport(B.user.id, report.id), 'Hanya pelapor');
});
await step('Penemu melihat ciri rahasia di detail klaim, pengklaim tidak', async () => {
  const forA = await claims.getClaim(A.user.id, claimB.id);
  const forB = await claims.getClaim(B.user.id, claimB.id);
  assert.equal(forA.reportSecretHints, 'Ada foto kucing oranye di dalam dompet');
  assert.equal('reportSecretHints' in forB, false);
});
await step('Pihak ketiga tidak bisa melihat klaim orang lain', () =>
  expectError(() => claims.getClaim(C.user.id, claimB.id), 'tidak ditemukan'));
await step('Penemu minta info tambahan, pengklaim menjawab', async () => {
  const asked = await claims.requestInfo(A.user.id, claimB.id, 'Apa warna kartu member di dalamnya?');
  assert.equal(asked.status, 'need_more_info');
  const answered = await claims.submitExtraInfo(B.user.id, claimB.id, 'Kartu membernya berwarna hitam');
  assert.equal(answered.status, 'pending');
  assert.equal(answered.extraInfo, 'Kartu membernya berwarna hitam');
});
await step('Pengklaim tidak bisa menyetujui klaimnya sendiri', () =>
  expectError(() => claims.approveClaim(B.user.id, claimB.id), 'Hanya penemu'));
await step('Setujui B -> klaim C otomatis ditolak, laporan return_process', async () => {
  const approved = await claims.approveClaim(A.user.id, claimB.id);
  assert.equal(approved.status, 'approved');
  const c = await claims.getClaim(C.user.id, claimC.id);
  assert.equal(c.status, 'rejected');
  assert.equal((await reports.getReport(report.id)).status, 'return_process');
  assert.ok((await notif.listNotifications(C.user.id)).some((n) => n.title === 'Klaim ditolak'));
});
await step('Klaim yang sudah diproses tidak bisa disetujui lagi', () =>
  expectError(() => claims.approveClaim(A.user.id, claimB.id), 'sudah diproses'));

console.log('\n=== CHAT & SERAH TERIMA ===');
await step('Pihak ketiga tidak bisa mengirim atau membaca chat', async () => {
  await expectError(() => chat.sendMessage(C.user.id, claimB.id, { text: 'halo' }), 'tidak ditemukan');
  await expectError(() => chat.listMessages(C.user.id, claimB.id), 'tidak ditemukan');
});
await step('Pesan kosong ditolak', () =>
  expectError(() => chat.sendMessage(B.user.id, claimB.id, { text: '   ' }), 'masih kosong'));
await step('B dan A saling berkirim pesan', async () => {
  await chat.sendMessage(B.user.id, claimB.id, { text: 'Halo kak, terima kasih sudah menemukan' });
  await chat.sendMessage(A.user.id, claimB.id, { text: 'Sama-sama, bisa ketemu jam 3?' });
  const r = await chat.listMessages(A.user.id, claimB.id);
  assert.equal(r.archived, false);
  assert.equal(r.messages.length, 3); // 1 pesan sistem + 2 pesan
  assert.equal(r.messages[0].isSystem, true);
  assert.equal(r.messages[1].senderName, 'Akun B');
});
await step('Konfirmasi satu pihak belum menyelesaikan klaim', async () => {
  const c1 = await claims.confirmHandover(B.user.id, claimB.id);
  assert.equal(c1.status, 'approved');
  await expectError(() => claims.confirmHandover(B.user.id, claimB.id), 'sudah mengonfirmasi');
});
await step('Konfirmasi kedua pihak -> klaim dan laporan selesai', async () => {
  const c2 = await claims.confirmHandover(A.user.id, claimB.id);
  assert.equal(c2.status, 'completed');
  assert.equal((await reports.getReport(report.id)).status, 'completed');
});
await step('Chat diarsipkan setelah selesai (tidak bisa kirim, masih bisa baca)', async () => {
  await expectError(() => chat.sendMessage(B.user.id, claimB.id, { text: 'masih bisa?' }), 'diarsipkan');
  const r = await chat.listMessages(B.user.id, claimB.id);
  assert.equal(r.archived, true);
  assert.ok(r.messages.length >= 4);
});

console.log('\n=== BATAL, TOLAK, TUTUP ===');
let report2, claim2;
await step('Pengklaim membatalkan klaim -> laporan kembali active, bisa klaim lagi', async () => {
  report2 = await reports.createReport(A.user.id, {
    type: 'found', title: `Botol uji ${stamp}`, category: 'other',
    description: 'Botol minum biru dengan stiker kamera di badannya.',
    location: 'Kantin', eventDate: new Date().toISOString().slice(0, 10),
    secretHints: 'Stiker kamera dan penyok di bawah' });
  claim2 = await claims.createClaim(B.user.id, report2.id, {
    answers: 'Botol biru dengan stiker kamera dan penyok', whenWhere: 'Kamis siang di kantin' });
  const cancelled = await claims.cancelClaim(B.user.id, claim2.id);
  assert.equal(cancelled.status, 'cancelled');
  assert.equal((await reports.getReport(report2.id)).status, 'active');
  claim2 = await claims.createClaim(B.user.id, report2.id, {
    answers: 'Botol biru dengan stiker kamera dan penyok', whenWhere: 'Kamis siang di kantin' });
  assert.equal(claim2.status, 'pending');
});
await step('Penemu menolak klaim -> laporan kembali active', async () => {
  const rejected = await claims.rejectClaim(A.user.id, claim2.id, 'Ciri yang disebutkan belum cocok.');
  assert.equal(rejected.status, 'rejected');
  assert.equal(rejected.rejectReason, 'Ciri yang disebutkan belum cocok.');
  assert.equal((await reports.getReport(report2.id)).status, 'active');
});
await step('Hanya pelapor yang bisa menutup laporan', () =>
  expectError(() => reports.closeReport(B.user.id, report2.id), 'Hanya pelapor'));
await step('Pelapor menutup laporan, klaim terbuka ikut ditolak', async () => {
  const c3 = await claims.createClaim(C.user.id, report2.id, {
    answers: 'Botol biru ada stiker di badannya', whenWhere: 'Kamis siang di kantin dekat kasir' });
  const closed = await reports.closeReport(A.user.id, report2.id);
  assert.equal(closed.status, 'closed');
  assert.equal((await claims.getClaim(C.user.id, c3.id)).status, 'rejected');
  await expectError(() => claims.createClaim(B.user.id, report2.id, {
    answers: 'Botol biru ada stiker di badannya', whenWhere: 'Kamis siang di kantin' }), 'tidak menerima klaim');
});

console.log('\n=== NOTIFIKASI ===');
await step('Notifikasi tercatat, bisa dihitung dan ditandai dibaca', async () => {
  const before = await notif.unreadCount(A.user.id);
  assert.ok(before >= 3, `unread A = ${before}`);
  const list = await notif.listNotifications(A.user.id);
  assert.ok(list.every((n) => n.route.startsWith('/claims/')));
  await notif.markAllRead(A.user.id);
  assert.equal(await notif.unreadCount(A.user.id), 0);
});

console.log('\n=== KONKURENSI ===');
await step('Dua persetujuan bersamaan: hanya satu yang berhasil', async () => {
  const r = await reports.createReport(A.user.id, {
    type: 'found', title: `Hoodie uji ${stamp}`, category: 'clothing',
    description: 'Hoodie abu-abu ukuran L tertinggal di taman.',
    location: 'Taman', eventDate: new Date().toISOString().slice(0, 10),
    secretHints: 'Ada tulisan kecil di dalam kerah' });
  const cb = await claims.createClaim(B.user.id, r.id, { answers: 'Hoodie abu-abu ada tulisan di kerah', whenWhere: 'Jumat pagi di taman' });
  const cc = await claims.createClaim(C.user.id, r.id, { answers: 'Hoodie abu-abu ukuran L warna gelap', whenWhere: 'Jumat pagi di taman' });
  const results = await Promise.allSettled([
    claims.approveClaim(A.user.id, cb.id),
    claims.approveClaim(A.user.id, cc.id),
  ]);
  const ok = results.filter((x) => x.status === 'fulfilled').length;
  assert.equal(ok, 1, `yang berhasil: ${ok}`);
  const approved = await query(`SELECT count(*)::int AS n FROM claims WHERE report_id = $1 AND status = 'approved'`, [r.id]);
  assert.equal(approved.rows[0].n, 1);
});

// ---- bersih-bersih ----
await query('DELETE FROM users WHERE id = ANY($1::uuid[])', [created]);
await closePool();

console.log(`\nHasil: ${passed} lulus, ${failed} gagal.`);
process.exitCode = failed === 0 ? 0 : 1;
