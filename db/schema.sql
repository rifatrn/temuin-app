-- ============================================================================
-- Skema database TemuIn (PostgreSQL 13+)
-- Aman dijalankan berulang kali (memakai IF NOT EXISTS).
-- Nilai teks pada kolom bertanda CHECK HARUS sama dengan enum di aplikasi Flutter
-- (lib/core/constants/enums.dart). Jangan diubah sembarangan.
-- ============================================================================

-- ---------------------------------------------------------------- pengguna
CREATE TABLE IF NOT EXISTS users (
  id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  email         text        NOT NULL,
  password_hash text        NOT NULL,
  display_name  text        NOT NULL,
  faculty       text,
  preference    text        NOT NULL DEFAULT 'both'
                CHECK (preference IN ('searching', 'finding', 'both')),
  is_demo       boolean     NOT NULL DEFAULT false,
  created_at    timestamptz NOT NULL DEFAULT now()
);
-- Email unik tanpa membedakan huruf besar/kecil.
CREATE UNIQUE INDEX IF NOT EXISTS users_email_lower_uq ON users (lower(email));

-- ----------------------------------------------------------------- laporan
CREATE TABLE IF NOT EXISTS reports (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  type        text        NOT NULL CHECK (type IN ('lost', 'found')),
  reporter_id uuid        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
  title       text        NOT NULL,
  category    text        NOT NULL
              CHECK (category IN ('wallet','phone','bag','keys','id_card','clothing','stationery','other')),
  description text        NOT NULL,                -- PUBLIK
  location    text        NOT NULL,
  event_date  date        NOT NULL,
  kept_at     text,                                -- posisi barang (khusus 'found')
  status      text        NOT NULL DEFAULT 'active'
              CHECK (status IN ('active','under_claim','return_process','completed','closed')),
  created_at  timestamptz NOT NULL DEFAULT now(),
  updated_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS reports_status_created_idx ON reports (status, created_at DESC);
CREATE INDEX IF NOT EXISTS reports_type_idx           ON reports (type);
CREATE INDEX IF NOT EXISTS reports_category_idx       ON reports (category);
CREATE INDEX IF NOT EXISTS reports_reporter_idx       ON reports (reporter_id);

-- Ciri khusus RAHASIA. Dipisah dari tabel reports agar tidak ikut terbaca
-- ketika laporan ditampilkan ke publik. Hanya pelapor yang boleh membacanya.
CREATE TABLE IF NOT EXISTS report_secrets (
  report_id    uuid PRIMARY KEY REFERENCES reports (id) ON DELETE CASCADE,
  secret_hints text NOT NULL
);

CREATE TABLE IF NOT EXISTS report_photos (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  report_id  uuid        NOT NULL REFERENCES reports (id) ON DELETE CASCADE,
  file_path  text        NOT NULL,
  position   integer     NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS report_photos_report_idx ON report_photos (report_id, position);

-- ------------------------------------------------------------------- klaim
CREATE TABLE IF NOT EXISTS claims (
  id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  report_id          uuid        NOT NULL REFERENCES reports (id) ON DELETE CASCADE,
  claimant_id        uuid        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
  status             text        NOT NULL DEFAULT 'pending'
                     CHECK (status IN ('pending','need_more_info','approved','rejected','completed','cancelled')),
  answers            text        NOT NULL,         -- jawaban ciri khusus dari pengklaim
  when_where         text        NOT NULL,
  owner_note         text,                         -- pertanyaan tambahan dari penemu
  extra_info         text,                         -- jawaban tambahan dari pengklaim
  reject_reason      text,
  owner_confirmed_at  timestamptz,                 -- pemilik (pengklaim) menerima barang
  finder_confirmed_at timestamptz,                 -- penemu menyerahkan barang
  created_at         timestamptz NOT NULL DEFAULT now(),
  updated_at         timestamptz NOT NULL DEFAULT now()
);
-- Satu orang hanya boleh punya satu klaim yang belum dibatalkan per laporan.
CREATE UNIQUE INDEX IF NOT EXISTS claims_one_active_per_user_uq
  ON claims (report_id, claimant_id) WHERE status <> 'cancelled';
CREATE INDEX IF NOT EXISTS claims_report_idx   ON claims (report_id);
CREATE INDEX IF NOT EXISTS claims_claimant_idx ON claims (claimant_id, updated_at DESC);

CREATE TABLE IF NOT EXISTS claim_photos (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  claim_id   uuid        NOT NULL REFERENCES claims (id) ON DELETE CASCADE,
  file_path  text        NOT NULL,
  position   integer     NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS claim_photos_claim_idx ON claim_photos (claim_id, position);

-- -------------------------------------------------------------------- chat
CREATE TABLE IF NOT EXISTS messages (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  claim_id   uuid        NOT NULL REFERENCES claims (id) ON DELETE CASCADE,
  sender_id  uuid        REFERENCES users (id) ON DELETE CASCADE,
  is_system  boolean     NOT NULL DEFAULT false,
  body       text,
  image_path text,
  created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
  CHECK (is_system OR sender_id IS NOT NULL),
  CHECK (body IS NOT NULL OR image_path IS NOT NULL)
);
CREATE INDEX IF NOT EXISTS messages_claim_created_idx ON messages (claim_id, created_at);

-- ------------------------------------------------------------- notifikasi
CREATE TABLE IF NOT EXISTS notifications (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id    uuid        NOT NULL REFERENCES users (id) ON DELETE CASCADE,
  title      text        NOT NULL,
  body       text        NOT NULL,
  route      text        NOT NULL,                 -- contoh: /claims/<id>
  is_read    boolean     NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
CREATE INDEX IF NOT EXISTS notifications_user_idx ON notifications (user_id, created_at DESC);
