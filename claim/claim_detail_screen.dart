import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/enums.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/utils/ui.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/claim_timeline.dart';
import '../../data/data_store.dart';
import '../../data/models.dart';
import '../auth/auth_providers.dart';

class ClaimDetailScreen extends ConsumerStatefulWidget {
  const ClaimDetailScreen({super.key, required this.claimId});

  final String claimId;

  @override
  ConsumerState<ClaimDetailScreen> createState() => _ClaimDetailScreenState();
}

class _ClaimDetailScreenState extends ConsumerState<ClaimDetailScreen> {
  final _extra = TextEditingController();
  String? _extraError;

  @override
  void dispose() {
    _extra.dispose();
    super.dispose();
  }

  void _run(VoidCallback action, {String? success}) {
    try {
      action();
      if (success != null) showToast(context, success);
    } on StoreException catch (e) {
      showToast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = ref.watch(dataStoreProvider);
    final uid = ref.watch(currentUserIdProvider);
    final notifier = ref.read(dataStoreProvider.notifier);
    final claim = store.claimById(widget.claimId);

    if (claim == null || (claim.claimantId != uid && claim.reportOwnerId != uid)) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(
          child: EmptyState(
            icon: Icons.lock_outline_rounded,
            title: 'Klaim tidak ditemukan',
            message: 'Klaim ini tidak ada atau bukan milikmu.',
          ),
        ),
      );
    }

    final report = store.reportById(claim.reportId);
    final isFinder = claim.reportOwnerId == uid;
    final isClaimant = !isFinder;
    final otherName = isFinder ? claim.claimantName : claim.reportOwnerName;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Klaim'),
        actions: const [HomeAction()],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
        children: [
          if (report != null)
            ReportCard(report: report, onTap: () => context.push('/reports/${report.id}')),
          const SizedBox(height: 20),

          Row(
            children: [
              Expanded(
                child: Text(
                  isFinder ? 'Klaim dari ${claim.claimantName}' : 'Klaim kamu',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
              StatusBadge(label: claim.status.label, kind: claimStatusKind(claim.status)),
            ],
          ),
          const SizedBox(height: 12),
          AppCard(child: ClaimTimeline(claim: claim)),
          const SizedBox(height: 20),

          // ------------------------------------------------ isi klaim
          const SectionTitle('Jawaban pengklaim'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _Caption('Ciri khusus barang'),
                Text(claim.answers, style: const TextStyle(height: 1.45)),
                const SizedBox(height: 14),
                const _Caption('Kapan dan di mana hilang'),
                Text(claim.whenWhere, style: const TextStyle(height: 1.45)),
                if (claim.evidence.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const _Caption('Foto bukti'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final bytes in claim.evidence)
                        GestureDetector(
                          onTap: () => showImagePreview(context, bytes),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.memory(bytes, width: 76, height: 76, fit: BoxFit.cover),
                          ),
                        ),
                    ],
                  ),
                ],
                if (claim.extraInfo != null) ...[
                  const SizedBox(height: 14),
                  const _Caption('Info tambahan dari pengklaim'),
                  Text(claim.extraInfo!, style: const TextStyle(height: 1.45)),
                ],
              ],
            ),
          ),

          if (claim.ownerNote != null) ...[
            const SizedBox(height: 16),
            AppCard(
              color: AppColors.creamGelato,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _Caption('Pertanyaan dari penemu'),
                  Text(claim.ownerNote!, style: const TextStyle(height: 1.45)),
                ],
              ),
            ),
          ],

          if (claim.rejectReason != null) ...[
            const SizedBox(height: 16),
            AppCard(
              color: AppColors.rejectedBg,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _Caption('Alasan'),
                  Text(claim.rejectReason!, style: const TextStyle(height: 1.45)),
                ],
              ),
            ),
          ],

          // ----------------------------------- pembanding (khusus penemu)
          if (isFinder && report?.secretHints != null) ...[
            const SizedBox(height: 16),
            AppCard(
              color: AppColors.seaBreezeTint,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.lock_rounded, size: 18, color: AppColors.amalfiTile),
                      SizedBox(width: 8),
                      Text('Ciri khusus dari laporanmu (rahasia)',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(report!.secretHints!, style: const TextStyle(height: 1.45)),
                  const SizedBox(height: 8),
                  const Text(
                    'Bandingkan dengan jawaban pengklaim di atas sebelum memutuskan.',
                    style: TextStyle(fontSize: 12.5, color: AppColors.inkSoft),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 24),

          // -------------------------------------------- aksi penemu
          if (isFinder && claim.isOpen) ...[
            PrimaryButton(
              icon: Icons.check_circle_rounded,
              label: 'Setujui klaim',
              onPressed: () async {
                final ok = await confirmDialog(
                  context,
                  title: 'Setujui klaim ini?',
                  message: 'Klaim lain untuk barang ini otomatis ditolak, dan kalian bisa chat untuk atur serah terima.',
                  confirmLabel: 'Setujui',
                );
                if (ok && mounted) {
                  _run(() => notifier.approveClaim(claim.id, uid), success: 'Klaim disetujui. Chat sudah dibuka.');
                }
              },
            ),
            if (claim.status == ClaimStatus.pending) ...[
              const SizedBox(height: 10),
              SecondaryButton(
                icon: Icons.help_outline_rounded,
                label: 'Minta info tambahan',
                onPressed: () async {
                  final text = await promptDialog(
                    context,
                    title: 'Minta info tambahan',
                    hint: 'Contoh: Apa warna bagian dalam dompetnya?',
                  );
                  if (text != null && mounted) {
                    _run(() => notifier.requestInfo(claim.id, uid, text), success: 'Pertanyaan terkirim.');
                  }
                },
              ),
            ],
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                onPressed: () async {
                  final text = await promptDialog(
                    context,
                    title: 'Tolak klaim',
                    hint: 'Alasan penolakan (akan dilihat pengklaim)',
                    confirmLabel: 'Tolak',
                  );
                  if (text != null && mounted) {
                    _run(() => notifier.rejectClaim(claim.id, uid, text), success: 'Klaim ditolak.');
                  }
                },
                child: const Text('Tolak klaim'),
              ),
            ),
          ],

          // ------------------------------------------ aksi pengklaim
          if (isClaimant && claim.status == ClaimStatus.needMoreInfo) ...[
            const SectionTitle('Jawab pertanyaan penemu'),
            TextField(
              controller: _extra,
              minLines: 3,
              maxLines: 5,
              decoration: InputDecoration(
                hintText: 'Tulis jawabanmu di sini',
                errorText: _extraError,
              ),
            ),
            const SizedBox(height: 12),
            PrimaryButton(
              icon: Icons.send_rounded,
              label: 'Kirim jawaban',
              onPressed: () {
                final text = _extra.text.trim();
                if (text.length < 5) {
                  setState(() => _extraError = 'Jawaban minimal 5 karakter');
                  return;
                }
                setState(() => _extraError = null);
                _run(() => notifier.submitExtraInfo(claim.id, uid, text), success: 'Jawaban terkirim.');
                _extra.clear();
              },
            ),
          ],

          if (isClaimant && (claim.isOpen || claim.isApproved)) ...[
            const SizedBox(height: 6),
            Center(
              child: TextButton(
                style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                onPressed: () async {
                  final ok = await confirmDialog(
                    context,
                    title: claim.isApproved ? 'Batalkan serah terima?' : 'Batalkan klaim?',
                    message: claim.isApproved
                        ? 'Klaim dibatalkan dan chat diarsipkan. Barang kembali tersedia untuk diklaim.'
                        : 'Klaim kamu akan dibatalkan.',
                    confirmLabel: 'Batalkan',
                    danger: true,
                  );
                  if (ok && mounted) {
                    _run(() => notifier.cancelClaim(claim.id, uid), success: 'Klaim dibatalkan.');
                  }
                },
                child: Text(claim.isApproved ? 'Batalkan serah terima' : 'Batalkan klaim'),
              ),
            ),
          ],

          // --------------------------------- serah terima + chat
          if (claim.isApproved || claim.status == ClaimStatus.completed) ...[
            const SectionTitle('Serah terima'),
            _HandoverCard(
              claim: claim,
              isFinder: isFinder,
              onConfirm: () async {
                final ok = await confirmDialog(
                  context,
                  title: isFinder ? 'Barang sudah kamu serahkan?' : 'Barang sudah kamu terima?',
                  message: 'Pastikan barang benar-benar sudah berpindah tangan. Konfirmasi tidak bisa dibatalkan.',
                  confirmLabel: 'Ya, konfirmasi',
                );
                if (ok && mounted) {
                  _run(() => notifier.confirmHandover(claim.id, uid), success: 'Konfirmasi tersimpan.');
                }
              },
            ),
            const SizedBox(height: 12),
            claim.isApproved
                ? PrimaryButton(
                    icon: Icons.chat_bubble_rounded,
                    label: 'Buka chat dengan $otherName',
                    onPressed: () => context.push('/claims/${claim.id}/chat'),
                  )
                : SecondaryButton(
                    icon: Icons.history_rounded,
                    label: 'Lihat riwayat chat',
                    onPressed: () => context.push('/claims/${claim.id}/chat'),
                  ),
            if (claim.status == ClaimStatus.completed) ...[
              const SizedBox(height: 12),
              const AppCard(
                color: AppColors.doneBg,
                child: Row(
                  children: [
                    Icon(Icons.check_circle_rounded, color: AppColors.doneFg),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Serah terima selesai. Barang sudah kembali ke pemiliknya.',
                        style: TextStyle(fontWeight: FontWeight.w700, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              PrimaryButton(
                icon: Icons.home_rounded,
                label: 'Kembali ke Beranda',
                onPressed: () => context.go('/home'),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppColors.inkSoft,
        ),
      ),
    );
  }
}

class _HandoverCard extends StatelessWidget {
  const _HandoverCard({
    required this.claim,
    required this.isFinder,
    required this.onConfirm,
  });

  final Claim claim;
  final bool isFinder;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final myDone = isFinder ? claim.finderConfirmedAt != null : claim.ownerConfirmedAt != null;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CheckRow(
            label: 'Penemu menyerahkan barang',
            time: claim.finderConfirmedAt,
          ),
          const SizedBox(height: 10),
          _CheckRow(
            label: 'Pemilik menerima barang',
            time: claim.ownerConfirmedAt,
          ),
          const SizedBox(height: 12),
          const Text(
            'Klaim dinyatakan selesai setelah kedua pihak mengonfirmasi.',
            style: TextStyle(fontSize: 12.5, color: AppColors.inkSoft, height: 1.4),
          ),
          if (claim.isApproved && !myDone) ...[
            const SizedBox(height: 14),
            PrimaryButton(
              icon: Icons.task_alt_rounded,
              label: isFinder ? 'Saya sudah menyerahkan barang' : 'Saya sudah menerima barang',
              onPressed: onConfirm,
            ),
          ],
        ],
      ),
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.label, required this.time});

  final String label;
  final DateTime? time;

  @override
  Widget build(BuildContext context) {
    final done = time != null;
    return Row(
      children: [
        Icon(
          done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
          color: done ? AppColors.doneFg : AppColors.outline,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(
                done ? formatDateTime(time!) : 'Belum dikonfirmasi',
                style: const TextStyle(fontSize: 12.5, color: AppColors.inkSoft),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
