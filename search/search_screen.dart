import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/enums.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/cards.dart';
import '../../data/data_store.dart';
import '../../data/search_filter.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: ref.read(searchFilterProvider).query);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _openFilterSheet() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => const _FilterSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Jaga kolom teks tetap sinkron bila filter diubah dari luar (mis. Home).
    ref.listen<SearchFilter>(searchFilterProvider, (prev, next) {
      if (_controller.text != next.query) _controller.text = next.query;
    });

    final filter = ref.watch(searchFilterProvider);
    final notifier = ref.read(searchFilterProvider.notifier);
    final results = applyFilter(ref.watch(dataStoreProvider).reports, filter);

    return Scaffold(
      appBar: AppBar(title: const Text('Cari')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    onChanged: notifier.setQuery,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Cari dompet, HP, kunci...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: filter.query.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () {
                                _controller.clear();
                                notifier.setQuery('');
                              },
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: 'Filter',
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.glassFill,
                    foregroundColor: AppColors.amalfiTile,
                    minimumSize: const Size(52, 52),
                  ),
                  onPressed: _openFilterSheet,
                  icon: Badge(
                    isLabelVisible: filter.advancedCount > 0,
                    label: Text('${filter.advancedCount}'),
                    child: const Icon(Icons.tune_rounded),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              scrollDirection: Axis.horizontal,
              children: [
                _FilterChip(
                  label: 'Semua',
                  selected: filter.type == null,
                  onTap: () => notifier.setType(null),
                ),
                _FilterChip(
                  label: 'Hilang',
                  selected: filter.type == ReportType.lost,
                  onTap: () => notifier.setType(ReportType.lost),
                ),
                _FilterChip(
                  label: 'Ditemukan',
                  selected: filter.type == ReportType.found,
                  onTap: () => notifier.setType(ReportType.found),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 40,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              scrollDirection: Axis.horizontal,
              children: [
                _FilterChip(
                  label: 'Semua kategori',
                  selected: filter.category == null,
                  onTap: () => notifier.setCategory(null),
                ),
                for (final c in ItemCategory.values)
                  _FilterChip(
                    label: c.label,
                    icon: c.icon,
                    selected: filter.category == c,
                    onTap: () => notifier.setCategory(c),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
            child: Text(
              '${results.length} laporan ditemukan',
              style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.inkSoft),
            ),
          ),
          Expanded(
            child: results.isEmpty
                ? Center(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const EmptyState(
                            icon: Icons.search_off_rounded,
                            title: 'Belum ada yang cocok',
                            message: 'Coba kata kunci lain, ubah filter, atau buat laporan baru.',
                          ),
                          TextButton(
                            onPressed: () {
                              _controller.clear();
                              notifier.reset();
                            },
                            child: const Text('Reset semua filter'),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                    itemCount: results.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, i) => FadeSlideIn(
                      key: ValueKey(results[i].id),
                      delay: Duration(milliseconds: 45 * (i < 8 ? i : 8)),
                      child: ReportCard(
                        report: results[i],
                        onTap: () => context.push('/reports/${results[i].id}'),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        avatar: icon == null
            ? null
            : Icon(icon, size: 16, color: selected ? Colors.white : AppColors.amalfiTile),
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        selectedColor: AppColors.amalfiTile,
        backgroundColor: AppColors.glassFill,
        side: BorderSide(color: selected ? AppColors.amalfiTile : AppColors.glassBorder),
        labelStyle: TextStyle(
          color: selected ? Colors.white : AppColors.ink,
          fontWeight: FontWeight.w600,
        ),
        onSelected: (_) => onTap(),
      ),
    );
  }
}

class _FilterSheet extends ConsumerWidget {
  const _FilterSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(searchFilterProvider);
    final notifier = ref.read(searchFilterProvider.notifier);

    Widget chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
          label: Text(label),
          selected: selected,
          showCheckmark: false,
          selectedColor: AppColors.amalfiTile,
          backgroundColor: AppColors.glassFill,
          side: BorderSide(color: selected ? AppColors.amalfiTile : AppColors.glassBorder),
          labelStyle: TextStyle(
            color: selected ? Colors.white : AppColors.ink,
            fontWeight: FontWeight.w600,
          ),
          onSelected: (_) => onTap(),
        );

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Filter', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            const Text('Waktu laporan', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                chip('Kapan saja', filter.withinDays == null, () => notifier.setWithinDays(null)),
                chip('7 hari terakhir', filter.withinDays == 7, () => notifier.setWithinDays(7)),
                chip('30 hari terakhir', filter.withinDays == 30, () => notifier.setWithinDays(30)),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Urutkan', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                chip('Terbaru', filter.newestFirst, () => notifier.setNewestFirst(true)),
                chip('Terlama', !filter.newestFirst, () => notifier.setNewestFirst(false)),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Hanya laporan yang masih aktif',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('Sembunyikan laporan yang sudah selesai atau ditutup'),
              value: filter.onlyActive,
              onChanged: notifier.setOnlyActive,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: SecondaryButton(
                    label: 'Reset',
                    onPressed: () {
                      notifier.setWithinDays(null);
                      notifier.setNewestFirst(true);
                      notifier.setOnlyActive(true);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: PrimaryButton(
                    label: 'Selesai',
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
