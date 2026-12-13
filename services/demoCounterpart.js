import { config } from '../config.js';
import { query } from '../db.js';
import { createClaim, approveClaim, confirmHandover, submitExtraInfo } from './claimService.js';
import { sendMessage } from './chatService.js';

/**
 * Lawan bicara otomatis untuk pengguna contoh (users.is_demo = true).
 *
 * Pengguna contoh tidak bisa login, jadi tanpa ini klaim ke laporan contoh
 * tidak akan pernah ditinjau. Worker kecil ini memeriksa database tiap
 * beberapa detik lalu bertindak seperti orang sungguhan lewat service yang
 * sama dengan REST API: menyetujui klaim, menyapa, membalas chat,
 * mengonfirmasi serah terima, dan sesekali mengklaim barang temuan milik
 * pengguna asli. Matikan dengan DEMO_COUNTERPART=false di .env.
 */

const TICK_MS = 2000;

// ------------------------------------------------------------- balasan chat
const has = (t, re) => re.test(t);

export function replyFor({ replierIsFinder, text, place, turn }) {
  const t = String(text ?? '').toLowerCase();
  if (!t) return 'Fotonya sudah kulihat, makasih ya!';
  if (has(t, /terima kasih|makasih|thanks|thank you|thx/)) {
    return replierIsFinder
      ? 'Sama-sama! Senang barangnya bisa balik ke kamu.'
      : 'Sama-sama, justru aku yang makasih banget ya.';
  }
  if (has(t, /\b(kapan|jam|waktu|besok|hari ini|nanti)\b/)) {
    return replierIsFinder
      ? 'Aku bisa habis kelas, sekitar jam 3 sore. Kamu gimana?'
      : 'Aku kosong habis kelas jam 3 nih. Cocok nggak?';
  }
  if (has(t, /di ?mana|tempat|lokasi|ketemu|bertemu|janjian/)) {
    return `Gimana kalau ketemu di sekitar ${place}? Ramai, jadi aman buat dua-duanya.`;
  }
  if (has(t, /\b(halo|hai|hi|hello|pagi|siang|sore|malam)\b|assalamualaikum/)) {
    return replierIsFinder
      ? 'Hai! Barangnya aman di aku. Mau diambil kapan?'
      : 'Hai kak! Makasih ya sudah bantuin.';
  }
  if (has(t, /\b(oke|ok|siap|sip|baik|boleh|deal)\b/)) {
    return 'Sip, kabari ya kalau sudah di lokasi.';
  }
  const finder = [
    'Oke, noted! Nanti kabari lagi ya.',
    'Siap. Kalau sudah serah terima, jangan lupa konfirmasi di aplikasi.',
    'Boleh banget, aku standby kok.',
  ];
  const claimant = ['Oke kak, siap!', 'Baik, aku tunggu kabarnya ya.', 'Sip, makasih banyak kak.'];
  const list = replierIsFinder ? finder : claimant;
  return list[turn % list.length];
}

// ------------------------------------------------------------------ langkah
async function safely(label, fn) {
  try {
    await fn();
  } catch (err) {
    // Keadaan sudah berubah (klaim dibatalkan, dsb.): abaikan, coba lagi nanti.
    if (process.env.DEMO_COUNTERPART_DEBUG) console.log(`[demo] ${label}:`, err.message);
  }
}

/** Penemu contoh menyetujui klaim yang menunggu > 6 detik. */
async function autoApprove() {
  const { rows } = await query(
    `SELECT c.id, r.reporter_id
       FROM claims c
       JOIN reports r ON r.id = c.report_id
       JOIN users ru ON ru.id = r.reporter_id
       JOIN users cu ON cu.id = c.claimant_id
      WHERE c.status = 'pending' AND ru.is_demo AND NOT cu.is_demo
        AND c.created_at < clock_timestamp() - interval '6 seconds'`,
  );
  for (const row of rows) await safely('approve', () => approveClaim(row.reporter_id, row.id));
}

/** Pengklaim contoh menjawab pertanyaan tambahan dari penemu asli. */
async function autoExtraInfo() {
  const { rows } = await query(
    `SELECT c.id, c.claimant_id
       FROM claims c
       JOIN users cu ON cu.id = c.claimant_id
      WHERE c.status = 'need_more_info' AND cu.is_demo
        AND c.updated_at < clock_timestamp() - interval '5 seconds'`,
  );
  for (const row of rows) {
    await safely('extra-info', () =>
      submitExtraInfo(
        row.claimant_id,
        row.id,
        'Satu lagi: ada stiker kecil di bagian dalam dan baret halus di sisi kiri.',
      ),
    );
  }
}

/** Pihak contoh menyapa lebih dulu setelah klaim disetujui. */
async function autoGreet() {
  const { rows } = await query(
    `SELECT c.id, c.claimant_id, r.reporter_id, r.title, ru.is_demo AS owner_demo,
            cu.display_name AS claimant_name
       FROM claims c
       JOIN reports r ON r.id = c.report_id
       JOIN users ru ON ru.id = r.reporter_id
       JOIN users cu ON cu.id = c.claimant_id
      WHERE c.status = 'approved' AND ru.is_demo <> cu.is_demo
        AND c.updated_at < clock_timestamp() - interval '2 seconds'
        AND NOT EXISTS (SELECT 1 FROM messages m WHERE m.claim_id = c.id AND NOT m.is_system)`,
  );
  for (const row of rows) {
    const text = row.owner_demo
      ? `Halo ${String(row.claimant_name).split(' ')[0]}, klaimmu sudah aku setujui. Barangnya aman kok. Kapan kamu bisa ambil?`
      : `Halo kak, makasih banyak ya sudah nemuin ${row.title}! Kita ketemu di mana enaknya?`;
    const sender = row.owner_demo ? row.reporter_id : row.claimant_id;
    await safely('greet', () => sendMessage(sender, row.id, { text }));
  }
}

/** Membalas pesan terakhir dari pengguna asli. */
async function autoReply() {
  const { rows } = await query(
    `SELECT c.id, c.claimant_id, r.reporter_id, r.location, ru.is_demo AS owner_demo,
            lm.body,
            (SELECT count(*)::int FROM messages m
              WHERE m.claim_id = c.id AND NOT m.is_system) AS turn
       FROM claims c
       JOIN reports r ON r.id = c.report_id
       JOIN users ru ON ru.id = r.reporter_id
       JOIN users cu ON cu.id = c.claimant_id
       JOIN LATERAL (
         SELECT sender_id, body, created_at FROM messages m
          WHERE m.claim_id = c.id AND NOT m.is_system
          ORDER BY created_at DESC LIMIT 1
       ) lm ON true
      WHERE c.status = 'approved' AND ru.is_demo <> cu.is_demo
        AND lm.created_at < clock_timestamp() - interval '1500 milliseconds'
        AND lm.sender_id = CASE WHEN ru.is_demo THEN c.claimant_id ELSE r.reporter_id END`,
  );
  for (const row of rows) {
    const text = replyFor({
      replierIsFinder: row.owner_demo,
      text: row.body,
      place: row.location || 'kampus',
      turn: row.turn,
    });
    const sender = row.owner_demo ? row.reporter_id : row.claimant_id;
    await safely('reply', () => sendMessage(sender, row.id, { text }));
  }
}

/** Pihak contoh ikut mengonfirmasi serah terima 3 detik setelah pengguna asli. */
async function autoHandover() {
  const { rows } = await query(
    `SELECT c.id, c.claimant_id, r.reporter_id, ru.is_demo AS owner_demo
       FROM claims c
       JOIN reports r ON r.id = c.report_id
       JOIN users ru ON ru.id = r.reporter_id
       JOIN users cu ON cu.id = c.claimant_id
      WHERE c.status = 'approved' AND ru.is_demo <> cu.is_demo
        AND CASE WHEN ru.is_demo
              THEN c.owner_confirmed_at  < clock_timestamp() - interval '3 seconds' AND c.finder_confirmed_at IS NULL
              ELSE c.finder_confirmed_at < clock_timestamp() - interval '3 seconds' AND c.owner_confirmed_at  IS NULL
            END`,
  );
  for (const row of rows) {
    const demoId = row.owner_demo ? row.reporter_id : row.claimant_id;
    await safely('handover', () => confirmHandover(demoId, row.id));
  }
}

/** Laporan temuan milik pengguna asli diklaim seseorang setelah 12 detik. */
async function autoIncomingClaim() {
  const { rows } = await query(
    `SELECT r.id, r.location, s.secret_hints
       FROM reports r
       JOIN users u ON u.id = r.reporter_id
       LEFT JOIN report_secrets s ON s.report_id = r.id
      WHERE r.type = 'found' AND r.status = 'active' AND NOT u.is_demo
        AND r.created_at < clock_timestamp() - interval '12 seconds'
        AND r.created_at > clock_timestamp() - interval '1 hour'
        AND NOT EXISTS (SELECT 1 FROM claims c WHERE c.report_id = r.id)`,
  );
  if (rows.length === 0) return;
  const demo = await query(`SELECT id FROM users WHERE is_demo ORDER BY email`);
  if (demo.rows.length === 0) return;
  for (const row of rows) {
    const idx = parseInt(row.id.replace(/-/g, '').slice(0, 6), 16) % demo.rows.length;
    const hint = String(row.secret_hints ?? '').split(',')[0].trim();
    await safely('incoming-claim', () =>
      createClaim(demo.rows[idx].id, row.id, {
        answers: hint
          ? `Seingat saya: ${hint}. Ada juga goresan halus di bagian pojok.`
          : 'Ada stiker kecil di bagian belakang dan goresan halus di pojok.',
        whenWhere: `Kemarin siang di sekitar ${row.location}.`,
      }),
    );
  }
}

// -------------------------------------------------------------------- worker
export function startDemoCounterpart() {
  if (!config.demoCounterpart) return null;
  let running = false;
  const timer = setInterval(async () => {
    if (running) return; // jangan menumpuk bila satu putaran lambat
    running = true;
    try {
      await autoApprove();
      await autoExtraInfo();
      await autoGreet();
      await autoReply();
      await autoHandover();
      await autoIncomingClaim();
    } catch (err) {
      console.error('[demo] worker error:', err.message);
    } finally {
      running = false;
    }
  }, TICK_MS);
  timer.unref?.();
  console.log('Lawan bicara otomatis (pengguna contoh): aktif');
  return timer;
}
