import 'package:flutter/material.dart';

/// Semua nilai `value` = string yang disimpan di Firestore. JANGAN diubah
/// setelah ada data, karena back-end dan rules bergantung padanya.

enum ReportType {
  lost('lost', 'Barang Hilang'),
  found('found', 'Barang Ditemukan');

  const ReportType(this.value, this.label);
  final String value;
  final String label;

  static ReportType fromValue(String? v) => ReportType.values
      .firstWhere((e) => e.value == v, orElse: () => ReportType.lost);
}

enum ReportStatus {
  active('active', 'Aktif'),
  underClaim('under_claim', 'Ada klaim'),
  returnProcess('return_process', 'Proses pengembalian'),
  completed('completed', 'Selesai'),
  closed('closed', 'Ditutup');

  const ReportStatus(this.value, this.label);
  final String value;
  final String label;

  static ReportStatus fromValue(String? v) => ReportStatus.values
      .firstWhere((e) => e.value == v, orElse: () => ReportStatus.active);
}

enum ClaimStatus {
  pending('pending', 'Menunggu review'),
  needMoreInfo('need_more_info', 'Butuh info tambahan'),
  approved('approved', 'Disetujui'),
  rejected('rejected', 'Ditolak'),
  completed('completed', 'Selesai'),
  cancelled('cancelled', 'Dibatalkan');

  const ClaimStatus(this.value, this.label);
  final String value;
  final String label;

  static ClaimStatus fromValue(String? v) => ClaimStatus.values
      .firstWhere((e) => e.value == v, orElse: () => ClaimStatus.pending);
}

enum UserPreference {
  searching('searching', 'Mencari barang'),
  finding('finding', 'Menemukan barang'),
  both('both', 'Keduanya');

  const UserPreference(this.value, this.label);
  final String value;
  final String label;

  static UserPreference fromValue(String? v) => UserPreference.values
      .firstWhere((e) => e.value == v, orElse: () => UserPreference.both);
}

enum ItemCategory {
  wallet('wallet', 'Dompet & Kartu', Icons.account_balance_wallet_rounded),
  phone('phone', 'HP & Gadget', Icons.smartphone_rounded),
  bag('bag', 'Tas', Icons.backpack_rounded),
  keys('keys', 'Kunci', Icons.key_rounded),
  idCard('id_card', 'KTM & Dokumen', Icons.badge_rounded),
  clothing('clothing', 'Pakaian & Aksesori', Icons.checkroom_rounded),
  stationery('stationery', 'Buku & Alat Tulis', Icons.menu_book_rounded),
  other('other', 'Lainnya', Icons.category_rounded);

  const ItemCategory(this.value, this.label, this.icon);
  final String value;
  final String label;
  final IconData icon;

  static ItemCategory fromValue(String? v) => ItemCategory.values
      .firstWhere((e) => e.value == v, orElse: () => ItemCategory.other);
}
