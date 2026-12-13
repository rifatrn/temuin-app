import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_widgets.dart';
import '../../core/widgets/cards.dart';
import '../../data/data_store.dart';
import '../auth/auth_providers.dart';

class ActivityScreen extends ConsumerWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(dataStoreProvider);
    final uid = ref.watch(currentUserIdProvider);

    final myReports = store.reportsBy(uid);
    final myClaims = store.claimsByClaimant(uid);
    final incoming = store.claimsForFinder(uid);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Aktivitas'),
          bottom: const TabBar(
            labelColor: AppColors.amalfiTile,
            unselectedLabelColor: AppColors.inkSoft,
            indicatorColor: AppColors.citrusZest,
            indicatorWeight: 3,
            dividerColor: AppColors.outline,
            labelStyle: TextStyle(fontWeight: FontWeight.w800),
            tabs: [
              Tab(text: 'Laporan saya'),
              Tab(text: 'Klaim saya'),
              Tab(text: 'Klaim masuk'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // ----------------------------------------------- laporan saya
            myReports.isEmpty
                ? _Empty(
                    icon: Icons.edit_note_rounded,
                    title: 'Belum ada laporan',
                    message: 'Laporan barang hilang atau temuanmu akan muncul di sini.',
                    actionLabel: 'Buat laporan',
                    onAction: () => context.go('/report'),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: myReports.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, i) => FadeSlideIn(
                      key: ValueKey(myReports[i].id),
                      delay: Duration(milliseconds: 45 * (i < 8 ? i : 8)),
                      child: ReportCard(
                        report: myReports[i],
                        onTap: () => context.push('/reports/${myReports[i].id}'),
                      ),
                    ),
                  ),

            // ------------------------------------------------ klaim saya
            myClaims.isEmpty
                ? _Empty(
                    icon: Icons.assignment_rounded,
                    title: 'Belum ada klaim',
                    message: 'Kalau kamu mengklaim barang temuan, statusnya bisa dipantau di sini.',
                    actionLabel: 'Cari barang',
                    onAction: () => context.go('/search'),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: myClaims.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, i) => FadeSlideIn(
                      key: ValueKey(myClaims[i].id),
                      delay: Duration(milliseconds: 45 * (i < 8 ? i : 8)),
                      child: ClaimTile(
                        claim: myClaims[i],
                        asFinder: false,
                        onTap: () => context.push('/claims/${myClaims[i].id}'),
                      ),
                    ),
                  ),

            // ----------------------------------------------- klaim masuk
            incoming.isEmpty
                ? const _Empty(
                    icon: Icons.move_to_inbox_rounded,
                    title: 'Belum ada klaim masuk',
                    message: 'Saat ada yang mengklaim barang temuanmu, klaimnya tampil di sini.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: incoming.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, i) => FadeSlideIn(
                      key: ValueKey(incoming[i].id),
                      delay: Duration(milliseconds: 45 * (i < 8 ? i : 8)),
                      child: ClaimTile(
                        claim: incoming[i],
                        asFinder: true,
                        onTap: () => context.push('/claims/${incoming[i].id}'),
                      ),
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            EmptyState(icon: icon, title: title, message: message),
            if (actionLabel != null && onAction != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 48),
                child: PrimaryButton(label: actionLabel!, onPressed: onAction),
              ),
          ],
        ),
      ),
    );
  }
}
