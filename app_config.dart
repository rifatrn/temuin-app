class AppConfig {
  AppConfig._();

  static const appName = 'TemuIn';
  static const tagline = 'Find it. Claim it. Bring it back.';

  /// Hanya email dengan domain ini yang boleh mendaftar dan masuk.
  /// Kosongkan daftar ini untuk mematikan filter (mode pengembangan).
  static const List<String> allowedEmailDomains = ['mhs.unesa.ac.id'];

  /// Contoh: "@mhs.unesa.ac.id" (kosong bila filter dimatikan).
  static String get domainHint =>
      allowedEmailDomains.isEmpty ? '' : '@${allowedEmailDomains.first}';

  static bool isEmailAllowed(String email) {
    if (allowedEmailDomains.isEmpty) return true;
    final lower = email.trim().toLowerCase();
    final at = lower.indexOf('@');
    // Harus tepat satu "@" dan ada nama pengguna sebelum "@".
    if (at <= 0 || at != lower.lastIndexOf('@')) return false;
    return allowedEmailDomains.contains(lower.substring(at + 1));
  }

  /// Simulasi lawan bicara (belum ada back-end yang tersambung): pemilik
  /// laporan contoh akan meninjau klaim, membalas chat, dan mengonfirmasi
  /// serah terima secara otomatis. Matikan (false) saat back-end siap.
  static const bool simulateCounterpart = true;

  static const int maxPhotos = 3;

  static const List<String> campusLocations = [
    'Perpustakaan',
    'Kantin',
    'Masjid / Musala',
    'Area parkir',
    'Gedung kuliah',
    'Laboratorium',
    'Lapangan / Taman',
    'Toilet',
    'Lainnya',
  ];
}
