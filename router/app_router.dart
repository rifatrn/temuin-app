import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/activity/activity_screen.dart';
import '../../features/auth/auth_providers.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/register_screen.dart';
import '../../features/auth/splash_screen.dart';
import '../../features/auth/welcome_screen.dart';
import '../../features/chat/chat_screen.dart';
import '../../features/claim/claim_detail_screen.dart';
import '../../features/claim/claim_form_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/report/report_detail_screen.dart';
import '../../features/report/report_form_screen.dart';
import '../../features/report/report_screen.dart';
import '../../features/search/search_screen.dart';
import '../../features/shell/main_shell.dart';
import '../constants/enums.dart';
import '../widgets/app_widgets.dart';

/// Transisi halaman: memudar sambil naik sedikit.
CustomTransitionPage<void> _page(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    // Setiap halaman membawa latar aurora sendiri supaya transisi tetap bersih.
    child: AuroraBackground(child: child),
    transitionDuration: const Duration(milliseconds: 320),
    reverseTransitionDuration: const Duration(milliseconds: 220),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = animation.drive(CurveTween(curve: Curves.easeOutCubic));
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: curved.drive(
            Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero),
          ),
          child: child,
        ),
      );
    },
  );
}

/// Perpindahan antar tab utama dengan efek memudar halus.
class _AnimatedBranchContainer extends StatelessWidget {
  const _AnimatedBranchContainer({
    required this.currentIndex,
    required this.children,
  });

  final int currentIndex;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        for (var i = 0; i < children.length; i++)
          Positioned.fill(
            child: ExcludeSemantics(
              excluding: i != currentIndex,
              // Urutan penting: animasi fade/slide berada di LUAR TickerMode.
              // Jika TickerMode membungkus animasinya, animasi fade-out tab
              // yang ditinggalkan ikut dibekukan dan tab lama menutupi layar.
              child: AnimatedOpacity(
                opacity: i == currentIndex ? 1 : 0,
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOut,
                child: AnimatedSlide(
                  offset: i == currentIndex ? Offset.zero : const Offset(0, 0.015),
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  child: IgnorePointer(
                    ignoring: i != currentIndex,
                    child: TickerMode(
                      enabled: i == currentIndex,
                      child: children[i],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  // Setiap status login berubah, router mengecek ulang aturan redirect.
  final refresh = ValueNotifier<int>(0);
  ref.listen(authStateProvider, (_, __) => refresh.value++);
  ref.onDispose(refresh.dispose);

  const authPaths = {'/welcome', '/login', '/register'};

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authStateProvider);
      final loc = state.matchedLocation;

      if (auth.isLoading) return loc == '/splash' ? null : '/splash';

      final loggedIn = auth.value != null;
      if (!loggedIn) return authPaths.contains(loc) ? null : '/welcome';
      if (authPaths.contains(loc) || loc == '/splash') return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/splash', pageBuilder: (c, s) => _page(s, const SplashScreen())),
      GoRoute(path: '/welcome', pageBuilder: (c, s) => _page(s, const WelcomeScreen())),
      GoRoute(path: '/login', pageBuilder: (c, s) => _page(s, const LoginScreen())),
      GoRoute(path: '/register', pageBuilder: (c, s) => _page(s, const RegisterScreen())),

      // ---- halaman di luar bottom navigation (menutup seluruh layar) ----
      GoRoute(
        path: '/new-report/:type',
        pageBuilder: (context, state) {
          final type = state.pathParameters['type'] == 'found'
              ? ReportType.found
              : ReportType.lost;
          final extra = state.extra;
          return _page(
            state,
            ReportFormScreen(
              type: type,
              prefill: extra is ReportPrefill ? extra : null,
            ),
          );
        },
      ),
      GoRoute(
        path: '/reports/:id',
        pageBuilder: (context, state) => _page(
            state, ReportDetailScreen(reportId: state.pathParameters['id'] ?? '')),
      ),
      GoRoute(
        path: '/reports/:id/claim',
        pageBuilder: (context, state) => _page(
            state, ClaimFormScreen(reportId: state.pathParameters['id'] ?? '')),
      ),
      GoRoute(
        path: '/claims/:id',
        pageBuilder: (context, state) => _page(
            state, ClaimDetailScreen(claimId: state.pathParameters['id'] ?? '')),
      ),
      GoRoute(
        path: '/claims/:id/chat',
        pageBuilder: (context, state) =>
            _page(state, ChatScreen(claimId: state.pathParameters['id'] ?? '')),
      ),
      GoRoute(
        path: '/notifications',
        pageBuilder: (context, state) => _page(state, const NotificationsScreen()),
      ),

      // ---- tab utama ----
      StatefulShellRoute(
        builder: (context, state, shell) => MainShell(navigationShell: shell),
        navigatorContainerBuilder: (context, shell, children) =>
            _AnimatedBranchContainer(
          currentIndex: shell.currentIndex,
          children: children,
        ),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/search', builder: (_, __) => const SearchScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/report', builder: (_, __) => const ReportScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/activity', builder: (_, __) => const ActivityScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),
          ]),
        ],
      ),
    ],
  );
});
