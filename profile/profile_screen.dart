import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/ui.dart';
import '../../core/widgets/app_widgets.dart';
import '../../data/data_store.dart';
import '../auth/auth_providers.dart';
import '../auth/preference_chips.dart';

Duration _d(int ms) => Duration(milliseconds: ms);

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentAppUserProvider).value;
    final uid = ref.watch(currentUserIdProvider);
    final store = ref.watch(dataStoreProvider);

    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final initial =
        user.displayName.isEmpty ? '?' : user.displayName[0].toUpperCase();
    final reportCount = store.reportsBy(uid).length;
    final claimCount = store.claimsByClaimant(uid).length;
    final incomingCount = store.claimsForFinder(uid).length;

    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          FadeSlideIn(
            child: Row(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: AppColors.heroGradient,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x553F51C9),
                        blurRadius: 18,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Text(
                    initial,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.displayName,
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(user.email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppColors.inkSoft)),
                      const SizedBox(height: 8),
                      const StatusBadge(
                        label: 'Mahasiswa UNESA',
                        kind: BadgeKind.done,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          FadeSlideIn(
            delay: _d(100),
            child: Row(
              children: [
                Expanded(child: _Stat(value: reportCount, label: 'Laporan')),
                const SizedBox(width: 10),
                Expanded(child: _Stat(value: claimCount, label: 'Klaim saya')),
                const SizedBox(width: 10),
                Expanded(child: _Stat(value: incomingCount, label: 'Klaim masuk')),
              ],
            ),
          ),
          const SizedBox(height: 24),

          FadeSlideIn(
            delay: _d(180),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionTitle('Preferensi'),
                const Text(
                  'Mengatur tampilan Home saja. Kamu tetap bisa memakai semua fitur.',
                  style: TextStyle(color: AppColors.inkSoft, fontSize: 13),
                ),
                const SizedBox(height: 12),
                PreferenceChips(
                  selected: user.preference,
                  onChanged: (p) =>
                      ref.read(authRepositoryProvider).updatePreference(user.uid, p),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),

          FadeSlideIn(
            delay: _d(260),
            child: AppCard(
              color: AppColors.seaBreezeTint,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.shield_rounded, color: AppColors.amalfiTile),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'TemuIn hanya untuk mahasiswa dengan email ${AppConfig.domainHint}. '
                      'Jaga keamanan saat serah terima: pilih tempat ramai di area kampus.',
                      style: const TextStyle(height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          FadeSlideIn(
            delay: _d(320),
            child: SecondaryButton(
              label: 'Keluar',
              icon: Icons.logout_rounded,
              onPressed: () async {
                final ok = await confirmDialog(
                  context,
                  title: 'Keluar dari TemuIn?',
                  message: 'Kamu perlu masuk lagi untuk memakai aplikasi.',
                  confirmLabel: 'Keluar',
                );
                if (ok) ref.read(authRepositoryProvider).signOut();
              },
            ),
          ),
          const SizedBox(height: 20),
          const Center(
            child: Text(
              'TemuIn adalah proyek mahasiswa dan bukan aplikasi resmi UNESA.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      child: Column(
        children: [
          CountUp(
            value: value,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: AppColors.inkSoft)),
        ],
      ),
    );
  }
}
