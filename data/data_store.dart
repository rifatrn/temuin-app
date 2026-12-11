import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_config.dart';
import '../core/constants/enums.dart';
import 'models.dart';

/// Pengguna palsu (seed/demo) yang dipakai untuk menguji alur dua pihak.
bool isDemoUser(String id) => id.startsWith('seed_') || id.startsWith('demo_');

class StoreException implements Exception {
  StoreException(this.message);
  final String message;
  @override
  String toString() => message;
}

int _seq = 0;
String _newId(String prefix) =>
    '$prefix${DateTime.now().microsecondsSinceEpoch}_${_seq++}';

class StoreState {
  const StoreState({
    required this.reports,
    required this.claims,
    required this.messages,
    required this.notifications,
    this.typing = const <String>{},
  });

  /// Id klaim yang lawan bicaranya sedang "mengetik".
  final Set<String> typing;

  bool isTyping(String claimId) => typing.contains(claimId);

  final List<Report> reports;
  final List<Claim> claims;
  final Map<String, List<ChatMessage>> messages;
  final List<AppNotification> notifications;

  StoreState copyWith({
    List<Report>? reports,
    List<Claim>? claims,
    Map<String, List<ChatMessage>>? messages,
    List<AppNotification>? notifications,
    Set<String>? typing,
  }) =>
      StoreState(
        typing: typing ?? this.typing,
        reports: reports ?? this.reports,
        claims: claims ?? this.claims,
        messages: messages ?? this.messages,
        notifications: notifications ?? this.notifications,
      );

  Report? reportById(String id) {
    for (final r in reports) {
      if (r.id == id) return r;
    }
    return null;
  }

  Claim? claimById(String id) {
    for (final c in claims) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<Report> latestReports() {
    final list = List<Report>.from(reports);
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  List<Report> reportsBy(String uid) =>
      latestReports().where((r) => r.reporterId == uid).toList();

  List<Claim> claimsForReport(String reportId) {
    final list = claims.where((c) => c.reportId == reportId).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  List<Claim> claimsByClaimant(String uid) {
    final list = claims.where((c) => c.claimantId == uid).toList();
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  List<Claim> claimsForFinder(String uid) {
    final list = claims.where((c) => c.reportOwnerId == uid).toList();
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  List<ChatMessage> messagesFor(String claimId) =>
      messages[claimId] ?? const <ChatMessage>[];

  List<AppNotification> notificationsFor(String uid) {
    final list = notifications.where((n) => n.userId == uid).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  int unreadCount(String uid) =>
      notifications.where((n) => n.userId == uid && !n.read).length;
}

class DataStore extends Notifier<StoreState> {
  @override
  StoreState build() => _seed();

  // ---------------------------------------------------------------- helpers

  List<Report> _withReportStatus(String id, ReportStatus status) => state
      .reports
      .map((r) => r.id == id ? r.copyWith(status: status) : r)
      .toList();

  List<Claim> _withClaim(Claim updated) =>
      state.claims.map((c) => c.id == updated.id ? updated : c).toList();

  Map<String, List<ChatMessage>> _withMessage(ChatMessage m) {
    final map = Map<String, List<ChatMessage>>.from(state.messages);
    map[m.claimId] = [...(map[m.claimId] ?? const <ChatMessage>[]), m];
    return map;
  }

  AppNotification _note(
          String userId, String title, String body, String route) =>
      AppNotification(
        id: _newId('n'),
        userId: userId,
        title: title,
        body: body,
        route: route,
        createdAt: DateTime.now(),
      );

  ChatMessage _system(String claimId, String text) => ChatMessage(
        id: _newId('m'),
        claimId: claimId,
        senderId: 'system',
        senderName: 'Sistem',
        text: text,
        createdAt: DateTime.now(),
        isSystem: true,
      );

  Report _requireReport(String id) {
    final r = state.reportById(id);
    if (r == null) throw StoreException('Laporan tidak ditemukan.');
    return r;
  }

  Claim _requireClaim(String id) {
    final c = state.claimById(id);
    if (c == null) throw StoreException('Klaim tidak ditemukan.');
    return c;
  }

  // ---------------------------------------------------------------- laporan

  Report createReport({
    required ReportType type,
    required String reporterId,
    required String reporterName,
    required String title,
    required ItemCategory category,
    required String description,
    required String location,
    required DateTime eventDate,
    List<Uint8List> photos = const [],
    String? secretHints,
    String? keptAt,
  }) {
    final report = Report(
      id: _newId('r'),
      type: type,
      reporterId: reporterId,
      reporterName: reporterName,
      title: title.trim(),
      category: category,
      description: description.trim(),
      location: location.trim(),
      eventDate: eventDate,
      createdAt: DateTime.now(),
      photos: photos,
      secretHints: (secretHints ?? '').trim().isEmpty ? null : secretHints!.trim(),
      keptAt: (keptAt ?? '').trim().isEmpty ? null : keptAt!.trim(),
    );
    state = state.copyWith(reports: [report, ...state.reports]);
    if (type == ReportType.found && !isDemoUser(reporterId)) {
      _scheduleIncomingClaim(report.id);
    }
    return report;
  }

  void closeReport(String reportId, String uid) {
    final report = _requireReport(reportId);
    if (report.reporterId != uid) {
      throw StoreException('Hanya pelapor yang bisa menutup laporan.');
    }
    if (report.status == ReportStatus.completed ||
        report.status == ReportStatus.closed) {
      throw StoreException('Laporan ini sudah ditutup.');
    }
    if (report.status == ReportStatus.returnProcess) {
      throw StoreException(
          'Selesaikan atau batalkan serah terima dulu sebelum menutup laporan.');
    }
    final now = DateTime.now();
    final notes = <AppNotification>[];
    final claims = state.claims.map((c) {
      if (c.reportId == reportId && c.isOpen) {
        notes.add(_note(c.claimantId, 'Klaim ditolak',
            'Laporan "${c.reportTitle}" ditutup oleh pelapor.', '/claims/${c.id}'));
        return c.copyWith(
          status: ClaimStatus.rejected,
          rejectReason: 'Laporan ditutup oleh pelapor.',
          updatedAt: now,
        );
      }
      return c;
    }).toList();
    state = state.copyWith(
      claims: claims,
      reports: _withReportStatus(reportId, ReportStatus.closed),
      notifications: [...notes, ...state.notifications],
    );
  }

  // ------------------------------------------------------------------ klaim

  Claim createClaim({
    required String reportId,
    required String claimantId,
    required String claimantName,
    required String answers,
    required String whenWhere,
    List<Uint8List> evidence = const [],
  }) {
    final report = _requireReport(reportId);
    if (report.type != ReportType.found) {
      throw StoreException('Klaim hanya bisa diajukan untuk barang yang ditemukan.');
    }
    if (!report.isOpenForSearch) {
      throw StoreException('Laporan ini sudah tidak menerima klaim.');
    }
    if (report.reporterId == claimantId) {
      throw StoreException('Kamu tidak bisa mengklaim laporanmu sendiri.');
    }
    final duplicate = state.claims.any((c) =>
        c.reportId == reportId &&
        c.claimantId == claimantId &&
        c.status != ClaimStatus.cancelled);
    if (duplicate) {
      throw StoreException('Kamu sudah pernah mengajukan klaim untuk barang ini.');
    }
    final now = DateTime.now();
    final claim = Claim(
      id: _newId('c'),
      reportId: reportId,
      reportTitle: report.title,
      reportOwnerId: report.reporterId,
      reportOwnerName: report.reporterName,
      claimantId: claimantId,
      claimantName: claimantName,
      answers: answers.trim(),
      whenWhere: whenWhere.trim(),
      evidence: evidence,
      createdAt: now,
      updatedAt: now,
    );
    state = state.copyWith(
      claims: [claim, ...state.claims],
      reports: _withReportStatus(reportId, ReportStatus.underClaim),
      notifications: [
        _note(report.reporterId, 'Klaim baru masuk',
            '$claimantName mengklaim "${report.title}".', '/claims/${claim.id}'),
        ...state.notifications,
      ],
    );
    if (isDemoUser(report.reporterId) && !isDemoUser(claimantId)) {
      _autoReviewClaim(claim.id);
    }
    return claim;
  }

  void requestInfo(String claimId, String finderId, String message) {
    final claim = _requireClaim(claimId);
    if (claim.reportOwnerId != finderId) {
      throw StoreException('Hanya penemu yang bisa meminta info tambahan.');
    }
    if (claim.status != ClaimStatus.pending) {
      throw StoreException('Klaim ini tidak sedang menunggu review.');
    }
    state = state.copyWith(
      claims: _withClaim(claim.copyWith(
        status: ClaimStatus.needMoreInfo,
        ownerNote: message.trim(),
        updatedAt: DateTime.now(),
      )),
      notifications: [
        _note(claim.claimantId, 'Penemu butuh info tambahan',
            'Jawab pertanyaan untuk "${claim.reportTitle}".', '/claims/$claimId'),
        ...state.notifications,
      ],
    );
    if (isDemoUser(claim.claimantId)) {
      _later(5000, () => submitExtraInfo(
            claimId,
            claim.claimantId,
            'Satu lagi: ada stiker kecil di bagian dalam dan baret halus di sisi kiri.',
          ));
    }
  }

  void submitExtraInfo(String claimId, String claimantId, String text) {
    final claim = _requireClaim(claimId);
    if (claim.claimantId != claimantId) {
      throw StoreException('Hanya pengklaim yang bisa mengirim info tambahan.');
    }
    if (claim.status != ClaimStatus.needMoreInfo) {
      throw StoreException('Penemu tidak sedang meminta info tambahan.');
    }
    state = state.copyWith(
      claims: _withClaim(claim.copyWith(
        status: ClaimStatus.pending,
        extraInfo: text.trim(),
        updatedAt: DateTime.now(),
      )),
      notifications: [
        _note(claim.reportOwnerId, 'Info tambahan diterima',
            '${claim.claimantName} menjawab pertanyaanmu.', '/claims/$claimId'),
        ...state.notifications,
      ],
    );
  }

  void approveClaim(String claimId, String finderId) {
    final claim = _requireClaim(claimId);
    if (claim.reportOwnerId != finderId) {
      throw StoreException('Hanya penemu yang bisa menyetujui klaim.');
    }
    if (!claim.isOpen) throw StoreException('Klaim ini sudah diproses.');
    final now = DateTime.now();
    final notes = <AppNotification>[];
    final updatedClaims = state.claims.map((c) {
      if (c.id == claimId) {
        return c.copyWith(status: ClaimStatus.approved, updatedAt: now);
      }
      if (c.reportId == claim.reportId && c.isOpen) {
        notes.add(_note(c.claimantId, 'Klaim ditolak',
            'Klaim lain untuk "${c.reportTitle}" sudah disetujui.', '/claims/${c.id}'));
        return c.copyWith(
          status: ClaimStatus.rejected,
          rejectReason: 'Klaim lain untuk barang ini sudah disetujui.',
          updatedAt: now,
        );
      }
      return c;
    }).toList();
    notes.add(_note(claim.claimantId, 'Klaim disetujui',
        'Atur serah terima "${claim.reportTitle}" lewat chat.', '/claims/$claimId'));
    state = state.copyWith(
      claims: updatedClaims,
      reports: _withReportStatus(claim.reportId, ReportStatus.returnProcess),
      messages: _withMessage(_system(claimId,
          'Klaim disetujui. Atur waktu dan tempat serah terima di sini. '
          'Pilih tempat ramai di area kampus dan jangan bagikan data pribadi yang tidak perlu.')),
      notifications: [...notes, ...state.notifications],
    );
    // Pihak lawan menyapa lebih dulu di chat.
    if (isDemoUser(claim.reportOwnerId) && !isDemoUser(claim.claimantId)) {
      _say(
        claimId,
        claim.reportOwnerId,
        claim.reportOwnerName,
        'Halo ${claim.claimantName.split(' ').first}, klaimmu sudah aku setujui. '
        'Barangnya aman kok. Kapan kamu bisa ambil?',
        afterMs: 1800,
      );
    } else if (isDemoUser(claim.claimantId) && !isDemoUser(claim.reportOwnerId)) {
      _say(
        claimId,
        claim.claimantId,
        claim.claimantName,
        'Halo kak, makasih banyak ya sudah nemuin barangku! '
        'Kita ketemu di mana enaknya?',
        afterMs: 1800,
      );
    }
  }

  void rejectClaim(String claimId, String finderId, String reason) {
    final claim = _requireClaim(claimId);
    if (claim.reportOwnerId != finderId) {
      throw StoreException('Hanya penemu yang bisa menolak klaim.');
    }
    if (!claim.isOpen) throw StoreException('Klaim ini sudah diproses.');
    final othersOpen = state.claims.any(
        (c) => c.reportId == claim.reportId && c.id != claimId && c.isOpen);
    state = state.copyWith(
      claims: _withClaim(claim.copyWith(
        status: ClaimStatus.rejected,
        rejectReason: reason.trim(),
        updatedAt: DateTime.now(),
      )),
      reports: othersOpen
          ? state.reports
          : _withReportStatus(claim.reportId, ReportStatus.active),
      notifications: [
        _note(claim.claimantId, 'Klaim ditolak',
            'Klaim untuk "${claim.reportTitle}" ditolak.', '/claims/$claimId'),
        ...state.notifications,
      ],
    );
  }

  void cancelClaim(String claimId, String claimantId) {
    final claim = _requireClaim(claimId);
    if (claim.claimantId != claimantId) {
      throw StoreException('Hanya pengklaim yang bisa membatalkan klaim.');
    }
    if (!claim.isOpen && !claim.isApproved) {
      throw StoreException('Klaim ini sudah tidak bisa dibatalkan.');
    }
    final othersOpen = state.claims.any(
        (c) => c.reportId == claim.reportId && c.id != claimId && c.isOpen);
    state = state.copyWith(
      claims: _withClaim(claim.copyWith(
        status: ClaimStatus.cancelled,
        updatedAt: DateTime.now(),
      )),
      reports: _withReportStatus(
        claim.reportId,
        othersOpen ? ReportStatus.underClaim : ReportStatus.active,
      ),
      messages: claim.isApproved
          ? _withMessage(_system(claimId, 'Klaim dibatalkan oleh pengklaim. Chat diarsipkan.'))
          : state.messages,
      notifications: [
        _note(claim.reportOwnerId, 'Klaim dibatalkan',
            '${claim.claimantName} membatalkan klaim "${claim.reportTitle}".',
            '/claims/$claimId'),
        ...state.notifications,
      ],
    );
  }

  // ------------------------------------------------------------------- chat

  void sendMessage({
    required String claimId,
    required String senderId,
    required String senderName,
    String? text,
    Uint8List? image,
  }) {
    final claim = _requireClaim(claimId);
    if (senderId != claim.claimantId && senderId != claim.reportOwnerId) {
      throw StoreException('Kamu bukan peserta chat ini.');
    }
    if (!claim.chatActive) throw StoreException('Chat ini sudah diarsipkan.');
    final trimmed = (text ?? '').trim();
    if (trimmed.isEmpty && image == null) throw StoreException('Pesan masih kosong.');
    final msg = ChatMessage(
      id: _newId('m'),
      claimId: claimId,
      senderId: senderId,
      senderName: senderName,
      text: trimmed.isEmpty ? null : trimmed,
      image: image,
      createdAt: DateTime.now(),
    );
    state = state.copyWith(messages: _withMessage(msg));

    final iAmFinder = senderId == claim.reportOwnerId;
    final otherId = iAmFinder ? claim.claimantId : claim.reportOwnerId;
    if (isDemoUser(otherId)) {
      _say(
        claimId,
        otherId,
        iAmFinder ? claim.claimantName : claim.reportOwnerName,
        _replyFor(
          replierIsFinder: !iAmFinder,
          userText: trimmed,
          claim: claim,
        ),
        afterMs: 900,
      );
    }
  }

  // ------------------------------------------------------------ serah terima

  void confirmHandover(String claimId, String uid) {
    final claim = _requireClaim(claimId);
    if (!claim.isApproved) {
      throw StoreException('Serah terima belum bisa dikonfirmasi.');
    }
    final now = DateTime.now();
    Claim updated;
    String who;
    if (uid == claim.claimantId) {
      if (claim.ownerConfirmedAt != null) {
        throw StoreException('Kamu sudah mengonfirmasi.');
      }
      updated = claim.copyWith(ownerConfirmedAt: now, updatedAt: now);
      who = 'Pemilik mengonfirmasi barang sudah diterima.';
    } else if (uid == claim.reportOwnerId) {
      if (claim.finderConfirmedAt != null) {
        throw StoreException('Kamu sudah mengonfirmasi.');
      }
      updated = claim.copyWith(finderConfirmedAt: now, updatedAt: now);
      who = 'Penemu mengonfirmasi barang sudah diserahkan.';
    } else {
      throw StoreException('Kamu bukan peserta serah terima ini.');
    }

    final bothDone =
        updated.ownerConfirmedAt != null && updated.finderConfirmedAt != null;
    if (bothDone) updated = updated.copyWith(status: ClaimStatus.completed);
    final otherId = uid == claim.claimantId ? claim.reportOwnerId : claim.claimantId;

    state = state.copyWith(
      claims: _withClaim(updated),
      reports: bothDone
          ? _withReportStatus(claim.reportId, ReportStatus.completed)
          : state.reports,
      messages: _withMessage(_system(
        claimId,
        bothDone
            ? '$who Serah terima selesai, barang sudah kembali. Chat diarsipkan.'
            : '$who Menunggu konfirmasi pihak lainnya.',
      )),
      notifications: [
        _note(
          otherId,
          bothDone ? 'Serah terima selesai' : 'Pihak lain sudah konfirmasi',
          bothDone
              ? 'Barang "${claim.reportTitle}" resmi kembali ke pemiliknya.'
              : 'Giliran kamu mengonfirmasi serah terima "${claim.reportTitle}".',
          '/claims/$claimId',
        ),
        ...state.notifications,
      ],
    );
    if (!bothDone && isDemoUser(otherId)) {
      _later(3000, () => confirmHandover(claimId, otherId));
    }
  }

  // -------------------------------------------------------------- notifikasi

  void markNotificationsRead(String uid) {
    state = state.copyWith(
      notifications: state.notifications
          .map((n) => n.userId == uid ? n.copyWith(read: true) : n)
          .toList(),
    );
  }

  // ------------------------------------------------- lawan bicara otomatis
  //
  // Selama belum ada back-end, pemilik laporan contoh (id berawalan seed_ /
  // demo_) bertingkah seperti orang sungguhan: meninjau klaim, menyapa,
  // membalas chat, lalu mengonfirmasi serah terima. Semuanya berjalan sendiri
  // tanpa tombol atau label khusus. Atur lewat AppConfig.simulateCounterpart.

  final Set<String> _replying = <String>{};

  void _later(int ms, void Function() action) {
    if (!AppConfig.simulateCounterpart) return;
    Future<void>.delayed(Duration(milliseconds: ms), () {
      try {
        action();
      } on StoreException {
        // Keadaan sudah berubah (mis. klaim dibatalkan); abaikan saja.
      }
    });
  }

  /// Lawan bicara tampak mengetik, lalu mengirim [text].
  void _say(
    String claimId,
    String senderId,
    String senderName,
    String text, {
    int afterMs = 0,
    int typingMs = 1500,
  }) {
    if (!AppConfig.simulateCounterpart) return;
    if (!_replying.add(claimId)) return; // sudah ada balasan yang menunggu
    Future<void>.delayed(Duration(milliseconds: afterMs), () async {
      void finish() => _replying.remove(claimId);

      final c = state.claimById(claimId);
      if (c == null || !c.chatActive) {
        finish();
        return;
      }
      state = state.copyWith(typing: {...state.typing, claimId});
      await Future<void>.delayed(Duration(milliseconds: typingMs));

      final stillTyping = {...state.typing}..remove(claimId);
      final latest = state.claimById(claimId);
      if (latest == null || !latest.chatActive) {
        state = state.copyWith(typing: stillTyping);
        finish();
        return;
      }
      state = state.copyWith(
        typing: stillTyping,
        messages: _withMessage(ChatMessage(
          id: _newId('m'),
          claimId: claimId,
          senderId: senderId,
          senderName: senderName,
          text: text,
          createdAt: DateTime.now(),
        )),
      );
      finish();
    });
  }

  /// Penemu contoh meninjau klaim lalu menyetujuinya.
  void _autoReviewClaim(String claimId) {
    _later(6000, () {
      final c = state.claimById(claimId);
      if (c == null || c.status != ClaimStatus.pending) return;
      approveClaim(claimId, c.reportOwnerId);
    });
  }

  /// Seseorang mengklaim barang temuan milik pengguna setelah beberapa saat.
  void _scheduleIncomingClaim(String reportId) {
    _later(12000, () {
      final report = state.reportById(reportId);
      if (report == null || !report.isOpenForSearch) return;
      if (state.claims.any((c) => c.reportId == reportId)) return;
      const people = [
        ('demo_aditya', 'Aditya Pratama'),
        ('demo_bella', 'Bella Safira'),
        ('demo_candra', 'Candra Wijaya'),
        ('demo_dewi', 'Dewi Lestari'),
      ];
      final who = people[reportId.hashCode.abs() % people.length];
      final hint = (report.secretHints ?? '').split(',').first.trim();
      createClaim(
        reportId: reportId,
        claimantId: who.$1,
        claimantName: who.$2,
        answers: hint.isEmpty
            ? 'Ada stiker kecil di bagian belakang dan goresan halus di pojok.'
            : 'Seingat saya: $hint. Ada juga goresan halus di bagian pojok.',
        whenWhere: 'Kemarin siang di sekitar ${report.location}.',
      );
    });
  }

  /// Balasan singkat yang menyesuaikan isi pesan dan peran pembalas.
  String _replyFor({
    required bool replierIsFinder,
    required String userText,
    required Claim claim,
  }) {
    final t = userText.toLowerCase();
    bool has(String pattern) => RegExp(pattern).hasMatch(t);
    final place = state.reportById(claim.reportId)?.location ?? 'kampus';
    final turn = state.messagesFor(claim.id).where((m) => !m.isSystem).length;

    if (userText.isEmpty) {
      return 'Fotonya sudah kulihat, makasih ya!';
    }
    if (has(r'terima kasih|makasih|thanks|thank you|thx')) {
      return replierIsFinder
          ? 'Sama-sama! Senang barangnya bisa balik ke kamu.'
          : 'Sama-sama, justru aku yang makasih banget ya.';
    }
    if (has(r'\b(kapan|jam|waktu|besok|hari ini|nanti)\b')) {
      return replierIsFinder
          ? 'Aku bisa habis kelas, sekitar jam 3 sore. Kamu gimana?'
          : 'Aku kosong habis kelas jam 3 nih. Cocok nggak?';
    }
    if (has(r'di ?mana|tempat|lokasi|ketemu|bertemu|janjian')) {
      return 'Gimana kalau ketemu di sekitar $place? Ramai, jadi aman buat dua-duanya.';
    }
    if (has(r'\b(halo|hai|hi|hello|pagi|siang|sore|malam)\b|assalamualaikum')) {
      return replierIsFinder
          ? 'Hai! Barangnya aman di aku. Mau diambil kapan?'
          : 'Hai kak! Makasih ya sudah bantuin.';
    }
    if (has(r'\b(oke|ok|siap|sip|baik|boleh|deal)\b')) {
      return 'Sip, kabari ya kalau sudah di lokasi.';
    }
    const finderFallback = [
      'Oke, noted! Nanti kabari lagi ya.',
      'Siap. Kalau sudah serah terima, jangan lupa konfirmasi di aplikasi.',
      'Boleh banget, aku standby kok.',
    ];
    const claimantFallback = [
      'Oke kak, siap!',
      'Baik, aku tunggu kabarnya ya.',
      'Sip, makasih banyak kak.',
    ];
    final list = replierIsFinder ? finderFallback : claimantFallback;
    return list[turn % list.length];
  }
}

final dataStoreProvider =
    NotifierProvider<DataStore, StoreState>(DataStore.new);

// ------------------------------------------------------------------- data awal

StoreState _seed() {
  final now = DateTime.now();

  Report r(
    String id,
    ReportType type,
    String uid,
    String name,
    String title,
    ItemCategory cat,
    String desc,
    String loc,
    int daysAgo, {
    String? hints,
    String? keptAt,
  }) =>
      Report(
        id: id,
        type: type,
        reporterId: uid,
        reporterName: name,
        title: title,
        category: cat,
        description: desc,
        location: loc,
        eventDate: now.subtract(Duration(days: daysAgo)),
        createdAt: now.subtract(Duration(days: daysAgo, hours: 1)),
        secretHints: hints,
        keptAt: keptAt,
      );

  return StoreState(
    reports: [
      r('seed_r1', ReportType.found, 'seed_rina', 'Rina', 'Dompet kulit cokelat',
          ItemCategory.wallet,
          'Dompet kulit warna cokelat tua, ditemukan di bangku dekat rak buku.',
          'Perpustakaan', 1,
          hints: 'Ada foto kucing oranye di sekat plastik, kartu member gym warna hitam',
          keptAt: 'Dititipkan di meja layanan perpustakaan'),
      r('seed_r2', ReportType.lost, 'seed_dimas', 'Dimas',
          'Kunci motor + gantungan boneka', ItemCategory.keys,
          'Kunci motor Honda dengan gantungan boneka beruang kecil warna cokelat.',
          'Area parkir', 2),
      r('seed_r3', ReportType.found, 'seed_salsa', 'Salsa', 'Botol minum biru',
          ItemCategory.other,
          'Botol minum plastik warna biru tua, ada stiker di badannya.',
          'Gedung kuliah', 2,
          hints: 'Stiker bergambar kamera dan ada penyok di bagian bawah',
          keptAt: 'Dibawa pulang, bisa diambil di kampus'),
      r('seed_r4', ReportType.lost, 'seed_bagas', 'Bagas',
          'HP Samsung casing hitam', ItemCategory.phone,
          'HP Samsung casing hitam polos, layar ada retak tipis di pojok kanan atas.',
          'Kantin', 3),
      r('seed_r5', ReportType.found, 'seed_nia', 'Nia', 'Kartu mahasiswa (nama disamarkan)',
          ItemCategory.idCard,
          'Ditemukan kartu mahasiswa di dekat tempat wudu. Nama sengaja tidak ditulis di sini.',
          'Masjid / Musala', 3,
          hints: 'Nama lengkap dan program studi pemilik kartu',
          keptAt: 'Dititipkan ke petugas keamanan'),
      r('seed_r6', ReportType.found, 'seed_fajar', 'Fajar', 'Hoodie abu-abu',
          ItemCategory.clothing,
          'Hoodie abu-abu ukuran L, tertinggal di kursi taman.',
          'Lapangan / Taman', 4,
          hints: 'Ada tulisan kecil di bagian dalam kerah dan noda tinta di lengan kiri'),
      r('seed_r7', ReportType.lost, 'seed_tari', 'Tari',
          'Buku catatan Kalkulus sampul hijau', ItemCategory.stationery,
          'Buku catatan tebal sampul hijau, isinya catatan kuliah satu semester.',
          'Laboratorium', 5),
      r('seed_r8', ReportType.found, 'seed_rafi', 'Rafi', 'Earphone nirkabel putih',
          ItemCategory.phone,
          'Earphone nirkabel putih lengkap dengan case pengisi daya.',
          'Gedung kuliah', 6,
          hints: 'Case ada goresan di tutup dan stiker huruf di bagian dalam',
          keptAt: 'Dititipkan di ruang jurusan'),
    ],
    claims: const [],
    messages: const {},
    notifications: const [],
  );
}
