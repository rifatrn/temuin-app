import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../core/widgets/app_widgets.dart';
import '../../data/data_store.dart';
import '../auth/auth_providers.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(currentUserIdProvider);
    final store = ref.watch(dataStoreProvider);
    final items = store.notificationsFor(uid);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikasi'),
        actions: [
          const HomeAction(),
          if (store.unreadCount(uid) > 0)
            TextButton(
              onPressed: () => ref.read(dataStoreProvider.notifier).markNotificationsRead(uid),
              child: const Text('Tandai dibaca'),
            ),
        ],
      ),
      body: items.isEmpty
          ? const Center(
              child: EmptyState(
                icon: Icons.notifications_none_rounded,
                title: 'Belum ada notifikasi',
                message: 'Kabar soal klaim dan serah terima akan muncul di sini.',
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(20),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final n = items[i];
                return FadeSlideIn(
                  key: ValueKey(n.id),
                  delay: Duration(milliseconds: 45 * (i < 8 ? i : 8)),
                  child: AppCard(
                  color: n.read ? null : AppColors.seaBreeze,
                  onTap: () => context.push(n.route),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        margin: const EdgeInsets.only(top: 6, right: 12),
                        decoration: BoxDecoration(
                          color: n.read ? Colors.transparent : AppColors.citrusZest,
                          shape: BoxShape.circle,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(n.title, style: const TextStyle(fontWeight: FontWeight.w800)),
                            const SizedBox(height: 2),
                            Text(n.body, style: const TextStyle(height: 1.4)),
                            const SizedBox(height: 4),
                            Text(
                              timeAgo(n.createdAt),
                              style: const TextStyle(fontSize: 12, color: AppColors.inkSoft),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  ),
                );
              },
            ),
    );
  }
}
