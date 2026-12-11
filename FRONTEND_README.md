# TemuIn: Frontend (versi dengan logo, filter email UNESA, dan animasi)

- Login memakai Firebase Auth. Hanya email @mhs.unesa.ac.id yang diterima
  (diatur di lib/core/constants/app_config.dart > allowedEmailDomains).
- Tidak ada lagi verifikasi lewat email.
- Data laporan, klaim, chat, dan notifikasi masih disimpan di memori.
- Lawan bicara (pemilik laporan contoh) bertindak otomatis: meninjau klaim, menyapa, membalas chat, dan konfirmasi serah terima. Diatur lewat AppConfig.simulateCounterpart.
- Tampilan: glassmorphism (latar aurora + kartu kaca). Komponen ada di lib/core/widgets/app_widgets.dart (AuroraBackground, GlassContainer, AppCard).
- Aset logo: assets/images/logo.png (dengan tulisan) dan logo_mark.png (ikon saja).
- Ikon tab browser: web/favicon.png dan web/icons/.

## Saat back-end siap
Ganti isi method di lib/data/data_store.dart dengan pemanggilan Firestore atau
REST API, lalu matikan AppConfig.simulateCounterpart.
