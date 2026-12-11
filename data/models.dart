import 'dart:typed_data';

import '../core/constants/enums.dart';

/// Model data sisi aplikasi. Saat back-end siap, tambahkan fromMap/toMap
/// di sini; layar tidak perlu diubah.

class Report {
  const Report({
    required this.id,
    required this.type,
    required this.reporterId,
    required this.reporterName,
    required this.title,
    required this.category,
    required this.description,
    required this.location,
    required this.eventDate,
    required this.createdAt,
    this.photos = const [],
    this.status = ReportStatus.active,
    this.secretHints,
    this.keptAt,
  });

  final String id;
  final ReportType type;
  final String reporterId;
  final String reporterName;
  final String title;
  final ItemCategory category;
  final String description; // publik
  final String location;
  final DateTime eventDate;
  final DateTime createdAt;
  final List<Uint8List> photos;
  final ReportStatus status;

  /// RAHASIA: hanya boleh ditampilkan ke pelapor. Di back-end nanti
  /// disimpan di dokumen terpisah (reports/{id}/private/verification).
  final String? secretHints;

  /// Posisi barang saat ini (khusus laporan ditemukan).
  final String? keptAt;

  bool get isOpenForSearch =>
      status == ReportStatus.active || status == ReportStatus.underClaim;

  Report copyWith({ReportStatus? status}) => Report(
        id: id,
        type: type,
        reporterId: reporterId,
        reporterName: reporterName,
        title: title,
        category: category,
        description: description,
        location: location,
        eventDate: eventDate,
        createdAt: createdAt,
        photos: photos,
        status: status ?? this.status,
        secretHints: secretHints,
        keptAt: keptAt,
      );
}

class Claim {
  const Claim({
    required this.id,
    required this.reportId,
    required this.reportTitle,
    required this.reportOwnerId,
    required this.reportOwnerName,
    required this.claimantId,
    required this.claimantName,
    required this.answers,
    required this.whenWhere,
    required this.createdAt,
    required this.updatedAt,
    this.status = ClaimStatus.pending,
    this.evidence = const [],
    this.ownerNote,
    this.extraInfo,
    this.rejectReason,
    this.ownerConfirmedAt,
    this.finderConfirmedAt,
  });

  final String id;
  final String reportId;
  final String reportTitle;
  final String reportOwnerId; // penemu
  final String reportOwnerName;
  final String claimantId; // pengklaim (calon pemilik)
  final String claimantName;
  final String answers;
  final String whenWhere;
  final DateTime createdAt;
  final DateTime updatedAt;
  final ClaimStatus status;
  final List<Uint8List> evidence;
  final String? ownerNote; // pertanyaan tambahan dari penemu
  final String? extraInfo; // jawaban tambahan dari pengklaim
  final String? rejectReason;

  /// Pemilik (pengklaim) mengonfirmasi barang sudah diterima.
  final DateTime? ownerConfirmedAt;

  /// Penemu mengonfirmasi barang sudah diserahkan.
  final DateTime? finderConfirmedAt;

  bool get isOpen =>
      status == ClaimStatus.pending || status == ClaimStatus.needMoreInfo;
  bool get isApproved => status == ClaimStatus.approved;
  bool get chatActive => status == ClaimStatus.approved;

  Claim copyWith({
    ClaimStatus? status,
    String? ownerNote,
    String? extraInfo,
    String? rejectReason,
    DateTime? ownerConfirmedAt,
    DateTime? finderConfirmedAt,
    DateTime? updatedAt,
  }) =>
      Claim(
        id: id,
        reportId: reportId,
        reportTitle: reportTitle,
        reportOwnerId: reportOwnerId,
        reportOwnerName: reportOwnerName,
        claimantId: claimantId,
        claimantName: claimantName,
        answers: answers,
        whenWhere: whenWhere,
        createdAt: createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        status: status ?? this.status,
        evidence: evidence,
        ownerNote: ownerNote ?? this.ownerNote,
        extraInfo: extraInfo ?? this.extraInfo,
        rejectReason: rejectReason ?? this.rejectReason,
        ownerConfirmedAt: ownerConfirmedAt ?? this.ownerConfirmedAt,
        finderConfirmedAt: finderConfirmedAt ?? this.finderConfirmedAt,
      );
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.claimId,
    required this.senderId,
    required this.senderName,
    required this.createdAt,
    this.text,
    this.image,
    this.isSystem = false,
  });

  final String id;
  final String claimId;
  final String senderId;
  final String senderName;
  final DateTime createdAt;
  final String? text;
  final Uint8List? image;
  final bool isSystem;
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.route,
    required this.createdAt,
    this.read = false,
  });

  final String id;
  final String userId;
  final String title;
  final String body;
  final String route;
  final DateTime createdAt;
  final bool read;

  AppNotification copyWith({bool? read}) => AppNotification(
        id: id,
        userId: userId,
        title: title,
        body: body,
        route: route,
        createdAt: createdAt,
        read: read ?? this.read,
      );
}
