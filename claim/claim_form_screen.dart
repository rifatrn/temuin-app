import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/enums.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/ui.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/photo_picker.dart';
import '../../data/data_store.dart';
import '../auth/auth_providers.dart';

class ClaimFormScreen extends ConsumerStatefulWidget {
  const ClaimFormScreen({super.key, required this.reportId});

  final String reportId;

  @override
  ConsumerState<ClaimFormScreen> createState() => _ClaimFormScreenState();
}

class _ClaimFormScreenState extends ConsumerState<ClaimFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _answers = TextEditingController();
  final _whenWhere = TextEditingController();
  List<Uint8List> _evidence = [];
  bool _agree = false;
  bool _agreeError = false;
  bool _saving = false;

  @override
  void dispose() {
    _answers.dispose();
    _whenWhere.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final valid = _formKey.currentState!.validate();
    setState(() => _agreeError = !_agree);
    if (!valid || !_agree) {
      showToast(context, 'Lengkapi dulu data yang wajib diisi ya.');
      return;
    }

    setState(() => _saving = true);
    try {
      final claim = ref.read(dataStoreProvider.notifier).createClaim(
            reportId: widget.reportId,
            claimantId: ref.read(currentUserIdProvider),
            claimantName: ref.read(currentUserNameProvider),
            answers: _answers.text,
            whenWhere: _whenWhere.text,
            evidence: _evidence,
          );
      if (!mounted) return;
      showToast(context, 'Klaim terkirim. Tunggu review dari penemu ya.');
      context.pushReplacement('/claims/${claim.id}');
    } on StoreException catch (e) {
      if (mounted) showToast(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final report = ref.watch(dataStoreProvider).reportById(widget.reportId);

    if (report == null || report.type != ReportType.found) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(
          child: EmptyState(
            icon: Icons.search_off_rounded,
            title: 'Laporan tidak ditemukan',
            message: 'Klaim hanya bisa diajukan untuk barang yang ditemukan.',
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Ajukan Klaim')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ReportCard(report: report),
                const SizedBox(height: 20),
                AppCard(
                  color: AppColors.seaBreezeTint,
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.verified_user_rounded, color: AppColors.amalfiTile),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Penemu akan membandingkan jawabanmu dengan ciri khusus barang yang hanya diketahui '
                          'pemilik asli. Jawab sespesifik mungkin, dan jangan menebak.',
                          style: TextStyle(height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                const Text('Ciri khusus barang *', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                const Text(
                  'Sebutkan hal yang tidak terlihat di foto: isi, goresan, stiker, wallpaper, nomor seri.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.inkSoft, height: 1.35),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _answers,
                  minLines: 4,
                  maxLines: 6,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Contoh: di dalam ada foto kucing oranye dan kartu member warna hitam',
                  ),
                  validator: (v) => (v == null || v.trim().length < 15)
                      ? 'Jelaskan minimal 15 karakter agar bisa diverifikasi'
                      : null,
                ),
                const SizedBox(height: 20),

                const Text('Kapan dan di mana barang ini hilang? *',
                    style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _whenWhere,
                  minLines: 2,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Contoh: Selasa sore sekitar jam 4, di Perpustakaan lantai 2',
                  ),
                  validator: (v) => (v == null || v.trim().length < 5)
                      ? 'Isi kapan dan di mana barang hilang'
                      : null,
                ),
                const SizedBox(height: 20),

                const Text('Foto bukti kepemilikan', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                const Text(
                  'Opsional. Misalnya foto lama saat memakai barang ini, atau nota pembelian.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.inkSoft, height: 1.35),
                ),
                const SizedBox(height: 8),
                PhotoPicker(
                  photos: _evidence,
                  onChanged: (p) => setState(() => _evidence = p),
                ),
                const SizedBox(height: 20),

                CheckboxListTile(
                  value: _agree,
                  onChanged: (v) => setState(() {
                    _agree = v ?? false;
                    _agreeError = false;
                  }),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text(
                    'Saya menyatakan bahwa ini benar barang saya dan informasi di atas jujur.',
                    style: TextStyle(fontSize: 13.5, height: 1.4),
                  ),
                ),
                if (_agreeError)
                  const Text('Centang pernyataan ini untuk melanjutkan',
                      style: TextStyle(color: AppColors.danger, fontSize: 12.5)),
                const SizedBox(height: 20),

                PrimaryButton(
                  label: 'Kirim klaim',
                  icon: Icons.send_rounded,
                  loading: _saving,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
