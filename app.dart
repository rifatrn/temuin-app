import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/widgets/app_widgets.dart';
import 'core/theme/app_theme.dart';

class TemuInApp extends ConsumerWidget {
  const TemuInApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'TemuIn',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      routerConfig: router,
      builder: (context, child) =>
          _ResponsiveFrame(child: child ?? const SizedBox.shrink()),
    );
  }
}

/// Di layar lebar (laptop/tablet) aplikasi tampil dalam bingkai selebar ponsel
/// di tengah, bukan melebar penuh. Di ponsel, tampil normal memenuhi layar.
class _ResponsiveFrame extends StatelessWidget {
  const _ResponsiveFrame({required this.child});

  final Widget child;
  static const double _maxWidth = 480;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    if (mq.size.width <= _maxWidth + 40) return child;

    return AuroraBackground(
      child: Center(
        child: SizedBox(
          width: _maxWidth,
          height: mq.size.height,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              boxShadow: [
                BoxShadow(color: Color(0x3314284B), blurRadius: 48, spreadRadius: 2),
              ],
            ),
            child: ClipRect(
              child: MediaQuery(
                data: mq.copyWith(size: Size(_maxWidth, mq.size.height)),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
