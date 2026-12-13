import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/enums.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/utils/ui.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/cards.dart';
import '../../data/data_store.dart';
import '../../data/models.dart';
import '../auth/auth_providers.dart';
import 'report_form_screen.dart';

class ReportDetailScreen extends ConsumerWidget {
  const ReportDetailScreen({super.key, required this.reportId});

  final String reportId;

  void _run(BuildContext context, VoidCallback action, {String? success}) {
    try {
      action();
      if (success != null) showToast(context, success);
    } on StoreException catch (e) {
      showToast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(dataStoreProvider);
    final uid = ref.watch(currentUserIdProvider);
    final report = store.reportById(reportId);

    if (report == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(
          child: EmptyState(
            icon: Icons.search_off_rounded,
            title: 'Laporan tidak ditemukan',
            message: 'Laporan ini mungkin sudah dihapus.',
          ),
        ),
      );
    }

    final isMine = report.reporterId == uid;
    final notifier = ref.read(dataStoreProvider.notifier);
    final claims = store.claimsForReport(report.id);
    final myClaim = claims
        .where((c) => c.claimantId == uid && c.status != ClaimStatus.cancelled)
        .firstOrNull;

    return Scaffold(
      appBar: AppBar(
        title: Text(report.type == ReportType.lost ? 'Barang Hilang' : 'Barang Ditemukan'),
        actions: [
          const HomeAction(),
          if (!isMine)
            PopupMenuButton<String>(
              onSelected: (_) => showReportAbuseSheet(context),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'report', child: Text('Laporkan penyalahgunaan')),
              ],
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        children: [
          FadeSlideIn(child: _Gallery(report: report)),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              TypeBadge(report.type),
              StatusBadge(label: report.status.label, kind: reportStatusKind(report.status)),
              StatusBadge(label: report.category.label, kind: BadgeKind.neutral),
            ],
          ),
          const SizedBox(height: 12),
          Text(report.title,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.25)),
          const SizedBox(height: 14),
          InfoLine(icon: Icons.place_rounded, text: report.location),
          InfoLine(
            icon: Icons.event_rounded,
            text: '${report.type == ReportType.lost ? 'Hilang' : 'Ditemukan'} pada ${formatDate(report.eventDate)}',
          ),
          InfoLine(
            icon: Icons.person_rounded,
            text: 'Dilaporkan oleh ${isMine ? 'kamu' : report.reporterName} • ${timeAgo(report.createdAt)}',
          ),
          if (report.keptAt != null)
            InfoLine(icon: Icons.inventory_rounded, text: 'Posisi barang: ${report.keptAt}'),
          const SizedBox(height: 8),
          const SectionTitle('Deskripsi'),
          Text(report.description, style: const TextStyle(height: 1.5)),

          if (isMine && report.secretHints != null) ...[
            const SizedBox(height: 20),
            AppCard(
              color: AppColors.creamGelato,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.lock_rounded, size: 18, color: AppColors.waitingFg),
                      SizedBox(width: 8),
                      Text('Ciri khusus (hanya kamu yang lihat)',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(report.secretHints!, style: const TextStyle(height: 1.45)),
                ],
              ),
            ),
          ],

          const SizedBox(height: 24),

          // ------------------------------------------------ aksi pemilik laporan
          if (isMine) ...[
            if (report.type == ReportType.found) ...[
              SectionTitle('Klaim masuk (${claims.length})'),
              if (claims.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Belum ada yang mengklaim. Kamu akan dapat notifikasi saat ada klaim.',
                    style: TextStyle(color: AppColors.inkSoft, height: 1.4),
                  ),
                )
              else
                for (final c in claims)
                  FadeSlideIn(
                    key: ValueKey(c.id),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ClaimTile(
                        claim: c,
                        asFinder: true,
                        onTap: () => context.push('/claims/${c.id}'),
                      ),
                    ),
                  ),
            ] else
              const Text(
                'Laporan barang hilang. Kalau ada yang menemukan, kamu akan dapat kabar lewat notifikasi.',
                style: TextStyle(color: AppColors.inkSoft, height: 1.4),
              ),
            if (report.isOpenForSearch) ...[
              const SizedBox(height: 12),
              SecondaryButton(
                icon: Icons.lock_outline_rounded,
                label: 'Tutup laporan',
                onPressed: () async {
                  final ok = await confirmDialog(
                    context,
                    title: 'Tutup laporan ini?',
                    message: 'Laporan tidak akan muncul lagi di pencarian dan klaim yang masih berjalan akan ditolak.',
                    confirmLabel: 'Tutup laporan',
                    danger: true,
                  );
                  if (ok && context.mounted) {
                    _run(context, () => notifier.closeReport(report.id, uid),
                        success: 'Laporan ditutup.');
                  }
                },
              ),
            ],
          ]

          // ---------------------------------------------- aksi pengguna lain
          else ...[
            if (report.type == ReportType.found && report.isOpenForSearch) ...[
              if (myClaim != null) ...[
                AppCard(
                  color: AppColors.seaBreezeTint,
                  child: Row(
                    children: [
                      const Icon(Icons.assignment_turned_in_rounded, color: AppColors.amalfiTile),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Kamu sudah mengajukan klaim (${myClaim.status.label.toLowerCase()}).',
                          style: const TextStyle(fontWeight: FontWeight.w600, height: 1.35),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                PrimaryButton(
                  label: 'Lihat klaim saya',
                  onPressed: () => context.push('/claims/${myClaim.id}'),
                ),
              ] else
                PrimaryButton(
                  icon: Icons.back_hand_rounded,
                  label: 'Ini barang saya, ajukan klaim',
                  onPressed: () => context.push('/reports/${report.id}/claim'),
                ),
              const SizedBox(height: 10),
              const Text(
                'Kamu akan diminta menyebutkan ciri khusus yang hanya diketahui pemilik asli.',
                style: TextStyle(fontSize: 12.5, color: AppColors.inkSoft, height: 1.4),
              ),
            ] else if (report.type == ReportType.lost && report.isOpenForSearch) ...[
              PrimaryButton(
                icon: Icons.volunteer_activism_rounded,
                label: 'Saya menemukan barang ini',
                onPressed: () => context.push(
                  '/new-report/found',
                  extra: ReportPrefill(
                    title: report.title,
                    category: report.category,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'Kamu akan membuat laporan barang ditemukan, lalu pemilik bisa mengajukan klaim.',
                style: TextStyle(fontSize: 12.5, color: AppColors.inkSoft, height: 1.4),
              ),
            ] else
              AppCard(
                color: AppColors.outline,
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, color: AppColors.inkSoft),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        report.status == ReportStatus.completed
                            ? 'Barang ini sudah kembali ke pemiliknya.'
                            : report.status == ReportStatus.returnProcess
                                ? 'Barang ini sedang dalam proses pengembalian.'
                                : 'Laporan ini sudah ditutup.',
                        style: const TextStyle(fontWeight: FontWeight.w600, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _Gallery extends StatefulWidget {
  const _Gallery({required this.report});

  final Report report;

  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final photos = widget.report.photos;
    if (photos.isEmpty) {
      return Container(
        height: 200,
        decoration: BoxDecoration(
          color: AppColors.seaBreezeTint,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(widget.report.category.icon, size: 64, color: AppColors.amalfiTile),
            const SizedBox(height: 8),
            const Text('Belum ada foto',
                style: TextStyle(color: AppColors.inkSoft, fontWeight: FontWeight.w600)),
          ],
        ),
      );
    }
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: SizedBox(
            height: 260,
            child: PageView.builder(
              itemCount: photos.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) => GestureDetector(
                onTap: () => showImagePreview(context, photos[i]),
                child: Image.memory(photos[i], fit: BoxFit.cover, width: double.infinity),
              ),
            ),
          ),
        ),
        if (photos.length > 1) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < photos.length; i++)
                Container(
                  width: i == _index ? 18 : 7,
                  height: 7,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: i == _index ? AppColors.amalfiTile : AppColors.outline,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
