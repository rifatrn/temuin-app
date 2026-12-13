import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/enums.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/cards.dart';
import '../../data/data_store.dart';
import '../../data/search_filter.dart';
import '../auth/auth_providers.dart';

Duration _d(int ms) => Duration(milliseconds: ms);

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentAppUserProvider).value;
    final uid = ref.watch(currentUserIdProvider);
    final store = ref.watch(dataStoreProvider);
    final preference = user?.preference ?? UserPreference.both;
    final name = ref.watch(currentUserNameProvider);
    final firstName = name.trim().split(' ').first;
    final unread = store.unreadCount(uid);

    final latest =
        store.latestReports().where((r) => r.isOpenForSearch).take(5).toList();
    final openCount = store.reports.where((r) => r.isOpenForSearch).length;
    final doneCount =
        store.reports.where((r) => r.status == ReportStatus.completed).length;

    final lostAction = _HeroAction(
      label: 'Aku kehilangan',
      icon: Icons.search_off_rounded,
      onTap: () => context.push('/new-report/lost'),
    );
    final foundAction = _HeroAction(
      label: 'Aku nemu barang',
      icon: Icons.inventory_2_rounded,
      onTap: () => context.push('/new-report/found'),
    );
    // Preferensi hanya mengubah urutan (tombol pertama paling menonjol).
    final preferFound = preference == UserPreference.finding;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            // ------------------------------------------------------ header
            FadeSlideIn(
              child: Row(
                children: [
                  GlassContainer(
                    radius: 18,
                    padding: const EdgeInsets.all(7),
                    child: const AppLogo(withWordmark: false, width: 36),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hai, $firstName',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                        ),
                        const Text(
                          'Mau cari atau lapor apa hari ini?',
                          style: TextStyle(color: AppColors.inkSoft, fontSize: 13.5),
                        ),
                      ],
                    ),
                  ),
                  GlassContainer(
                    radius: 18,
                    child: IconButton(
                      tooltip: 'Notifikasi',
                      onPressed: () => context.push('/notifications'),
                      icon: Badge(
                        isLabelVisible: unread > 0,
                        label: Text('$unread'),
                        child: const Icon(Icons.notifications_rounded,
                            size: 26, color: AppColors.amalfiTile),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            FadeSlideIn(
              delay: _d(80),
              child: AppCard(
                radius: 20,
                onTap: () => context.go('/search'),
                child: const Row(
                  children: [
                    Icon(Icons.search_rounded, color: AppColors.amalfiTile),
                    SizedBox(width: 12),
                    Text('Cari dompet, HP, kunci...',
                        style: TextStyle(color: AppColors.inkSoft, fontWeight: FontWeight.w500)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            FadeSlideIn(
              delay: _d(160),
              child: _HeroCard(
                primary: preferFound ? foundAction : lostAction,
                secondary: preferFound ? lostAction : foundAction,
              ),
            ),
            const SizedBox(height: 16),

            FadeSlideIn(
              delay: _d(240),
              child: Row(
                children: [
                  Expanded(
                    child: _StatTile(
                      value: openCount,
                      label: 'Laporan aktif',
                      icon: Icons.campaign_rounded,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _StatTile(
                      value: doneCount,
                      label: 'Barang kembali',
                      icon: Icons.favorite_rounded,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),

            FadeSlideIn(
              delay: _d(320),
              child: const SectionTitle('Kategori'),
            ),
            FadeSlideIn(
              delay: _d(360),
              child: SizedBox(
                height: 100,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: ItemCategory.values.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 4),
                  itemBuilder: (context, i) => _CategoryTile(
                    ItemCategory.values[i],
                    onTap: () {
                      final filter = ref.read(searchFilterProvider.notifier);
                      filter.reset();
                      filter.setCategory(ItemCategory.values[i]);
                      context.go('/search');
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),

            FadeSlideIn(
              delay: _d(420),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('Laporan terbaru',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  ),
                  TextButton(
                    onPressed: () {
                      ref.read(searchFilterProvider.notifier).reset();
                      context.go('/search');
                    },
                    child: const Text('Lihat semua'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            if (latest.isEmpty)
              const AppCard(
                child: EmptyState(
                  icon: Icons.inbox_rounded,
                  title: 'Belum ada laporan',
                  message: 'Jadi yang pertama membuat laporan.',
                ),
              )
            else
              for (var i = 0; i < latest.length; i++)
                FadeSlideIn(
                  key: ValueKey(latest[i].id),
                  delay: _d(480 + 70 * i),
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ReportCard(
                      report: latest[i],
                      onTap: () => context.push('/reports/${latest[i].id}'),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _HeroAction {
  const _HeroAction({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.primary,
    required this.secondary,
  });

  final _HeroAction primary;
  final _HeroAction secondary;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [
          BoxShadow(color: Color(0x663F51C9), blurRadius: 30, offset: Offset(0, 14)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: Stack(
          children: [
            Positioned(
              right: -34,
              top: -34,
              child: _Orb(size: 150, color: Colors.white.withAlpha(36)),
            ),
            Positioned(
              right: 36,
              bottom: -56,
              child: _Orb(size: 120, color: AppColors.citrusZest.withAlpha(120)),
            ),
            Positioned(
              left: -40,
              bottom: -40,
              child: _Orb(size: 110, color: AppColors.seaBreeze.withAlpha(70)),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(40),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: Colors.white.withAlpha(90)),
                    ),
                    child: const Text(
                      'Find it. Claim it. Bring it back.',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Barang kamu hilang?\nKita bantu temuin.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(child: _HeroButton(action: primary, filled: true)),
                      const SizedBox(width: 10),
                      Expanded(child: _HeroButton(action: secondary, filled: false)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Orb extends StatelessWidget {
  const _Orb({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _HeroButton extends StatelessWidget {
  const _HeroButton({required this.action, required this.filled});

  final _HeroAction action;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final fg = filled ? AppColors.ink : Colors.white;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: filled ? AppColors.ctaGradient : null,
        color: filled ? null : Colors.white.withAlpha(38),
        borderRadius: BorderRadius.circular(16),
        border: filled ? null : Border.all(color: Colors.white.withAlpha(110)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: action.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(action.icon, size: 18, color: fg),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    action.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fg,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.value, required this.label, required this.icon});

  final int value;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFDCEBFF), Color(0xFFE9E3FF)],
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: AppColors.amalfiTile, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CountUp(
                  value: value,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                Text(label, style: const TextStyle(fontSize: 12, color: AppColors.inkSoft)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile(this.category, {required this.onTap});

  final ItemCategory category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 84,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              GlassContainer(
                radius: 20,
                blur: 12,
                child: SizedBox(
                  width: 58,
                  height: 58,
                  child: Icon(category.icon, color: AppColors.amalfiTile),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                category.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
