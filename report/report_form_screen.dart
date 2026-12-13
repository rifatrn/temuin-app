import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_config.dart';
import '../../core/constants/enums.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/utils/ui.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/category_selector.dart';
import '../../core/widgets/photo_picker.dart';
import '../../data/data_store.dart';
import '../auth/auth_providers.dart';

/// Data awal untuk mengisi formulir (mis. dari "Saya menemukan barang ini").
class ReportPrefill {
  const ReportPrefill({this.title, this.category, this.description});

  final String? title;
  final ItemCategory? category;
  final String? description;
}

class ReportFormScreen extends ConsumerStatefulWidget {
  const ReportFormScreen({super.key, required this.type, this.prefill});

  final ReportType type;
  final ReportPrefill? prefill;

  @override
  ConsumerState<ReportFormScreen> createState() => _ReportFormScreenState();
}

class _ReportFormScreenState extends ConsumerState<ReportFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _description;
  final _location = TextEditingController();
  final _secret = TextEditingController();
  final _keptAt = TextEditingController();

  ItemCategory? _category;
  DateTime _date = DateTime.now();
  List<Uint8List> _photos = [];
  bool _categoryError = false;
  bool _saving = false;

  bool get _isFound => widget.type == ReportType.found;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.prefill?.title ?? '');
    _description = TextEditingController(text: widget.prefill?.description ?? '');
    _category = widget.prefill?.category;
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _location.dispose();
    _secret.dispose();
    _keptAt.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: now.subtract(const Duration(days: 90)),
      lastDate: now,
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _submit() async {
    final valid = _formKey.currentState!.validate();
    setState(() => _categoryError = _category == null);
    if (!valid || _category == null) {
      showToast(context, 'Lengkapi dulu data yang wajib diisi ya.');
      return;
    }

    setState(() => _saving = true);
    try {
      final report = ref.read(dataStoreProvider.notifier).createReport(
            type: widget.type,
            reporterId: ref.read(currentUserIdProvider),
            reporterName: ref.read(currentUserNameProvider),
            title: _title.text,
            category: _category!,
            description: _description.text,
            location: _location.text,
            eventDate: _date,
            photos: _photos,
            secretHints: _isFound ? _secret.text : null,
            keptAt: _isFound ? _keptAt.text : null,
          );
      if (!mounted) return;
      showToast(context, 'Laporan terkirim.');
      context.pushReplacement('/reports/${report.id}');
    } on StoreException catch (e) {
      if (mounted) showToast(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isFound ? 'Lapor Barang Ditemukan' : 'Lapor Barang Hilang')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isFound
                      ? 'Terima kasih sudah mau mengembalikan barang orang.'
                      : 'Tenang, kita bantu cari. Makin lengkap info, makin besar peluangnya.',
                  style: const TextStyle(height: 1.4),
                ),
                const SizedBox(height: 20),

                const _Label('Foto barang', hint: 'Opsional, maksimal 3 foto'),
                PhotoPicker(
                  photos: _photos,
                  onChanged: (p) => setState(() => _photos = p),
                ),
                const SizedBox(height: 20),

                const _Label('Nama barang *'),
                TextFormField(
                  controller: _title,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: _isFound ? 'Contoh: Dompet kulit cokelat' : 'Contoh: Kunci motor + gantungan',
                  ),
                  validator: (v) =>
                      (v == null || v.trim().length < 3) ? 'Isi nama barang minimal 3 huruf' : null,
                ),
                const SizedBox(height: 20),

                const _Label('Kategori *'),
                CategorySelector(
                  selected: _category,
                  onChanged: (c) => setState(() {
                    _category = c;
                    _categoryError = false;
                  }),
                ),
                if (_categoryError)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text('Pilih salah satu kategori',
                        style: TextStyle(color: AppColors.danger, fontSize: 12.5)),
                  ),
                const SizedBox(height: 20),

                const _Label('Deskripsi umum *', hint: 'Akan tampil ke semua pengguna'),
                TextFormField(
                  controller: _description,
                  minLines: 3,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: _isFound
                        ? 'Warna, merek, kondisi. Jangan tulis ciri khusus di sini.'
                        : 'Warna, merek, ukuran, ciri yang bisa dikenali orang.',
                  ),
                  validator: (v) => (v == null || v.trim().length < 10)
                      ? 'Deskripsi minimal 10 karakter'
                      : null,
                ),
                const SizedBox(height: 20),

                _Label(_isFound ? 'Lokasi ditemukan *' : 'Lokasi terakhir terlihat *'),
                TextFormField(
                  controller: _location,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(hintText: 'Contoh: Perpustakaan lantai 2'),
                  validator: (v) =>
                      (v == null || v.trim().length < 3) ? 'Isi lokasi' : null,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final place in AppConfig.campusLocations)
                      ActionChip(
                        label: Text(place),
                        backgroundColor: AppColors.seaBreezeTint,
                        side: BorderSide.none,
                        labelStyle: const TextStyle(
                          color: AppColors.amalfiTile,
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                        ),
                        onPressed: () => setState(() => _location.text = place),
                      ),
                  ],
                ),
                const SizedBox(height: 20),

                _Label(_isFound ? 'Tanggal ditemukan' : 'Tanggal hilang'),
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: _pickDate,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      suffixIcon: Icon(Icons.calendar_month_rounded),
                    ),
                    child: Text(formatDate(_date)),
                  ),
                ),

                if (_isFound) ...[
                  const SizedBox(height: 20),
                  const _Label('Barang sekarang ada di mana?', hint: 'Opsional'),
                  TextFormField(
                    controller: _keptAt,
                    decoration: const InputDecoration(
                      hintText: 'Contoh: Dititipkan di pos keamanan',
                    ),
                  ),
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
                            Text('Ciri khusus (rahasia) *',
                                style: TextStyle(fontWeight: FontWeight.w800)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Hanya kamu yang bisa melihat ini. Dipakai untuk mencocokkan jawaban orang yang mengklaim, '
                          'misalnya isi dompet, goresan, stiker, atau wallpaper.',
                          style: TextStyle(fontSize: 13, height: 1.4),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _secret,
                          minLines: 2,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            hintText: 'Contoh: ada foto kucing di sekat plastik, kartu member warna hitam',
                          ),
                          validator: (v) => (_isFound && (v == null || v.trim().length < 8))
                              ? 'Tulis minimal satu ciri khusus (8 karakter)'
                              : null,
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 28),
                PrimaryButton(
                  label: 'Kirim laporan',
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

class _Label extends StatelessWidget {
  const _Label(this.text, {this.hint});

  final String text;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: const TextStyle(fontWeight: FontWeight.w800)),
          if (hint != null)
            Text(hint!, style: const TextStyle(fontSize: 12.5, color: AppColors.inkSoft)),
        ],
      ),
    );
  }
}
