import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'package:pulse/features/auth/data/auth_repository.dart';
import 'package:pulse/features/auth/presentation/login_screen.dart';
import 'package:pulse/features/auth/presentation/onboarding_screen.dart';
import 'package:pulse/features/admin/presentation/admin_dashboard_screen.dart';
import 'package:pulse/features/forums/presentation/forum_chat_screen.dart';
import 'package:pulse/features/forums/presentation/forums_list_screen.dart';
import 'package:pulse/features/profile/presentation/profile_screen.dart';
import 'package:pulse/features/radar/presentation/radar_screen.dart';
import 'package:pulse/features/profile/data/profile_repository.dart';

import '../app/theme/app_theme.dart';

part 'router.g.dart';

const _loadingPath = '/loading';

@riverpod
GoRouter router(Ref ref) {
  final authState = ref.watch(authStateProvider);
  final currentUser = ref.watch(currentUserProvider);

  return GoRouter(
    initialLocation: '/radar',
    routes: [
      GoRoute(
        path: _loadingPath,
        builder: (context, state) => const _LoadingScreen(),
      ),
      GoRoute(
        name: 'login',
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        name: 'onboarding',
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => ScaffoldWithBottomNav(child: child),
        routes: [
          GoRoute(
            name: 'radar',
            path: '/radar',
            builder: (context, state) => const RadarScreen(),
          ),
          GoRoute(
            name: 'forums',
            path: '/forums',
            builder: (context, state) => const ForumsListScreen(),
            routes: [
              GoRoute(
                name: 'forumChat',
                path: ':forumId',
                builder: (context, state) => ForumChatScreen(
                  forumId: state.pathParameters['forumId']!,
                ),
              ),
            ],
          ),
          GoRoute(
            name: 'profile',
            path: '/profile',
            builder: (context, state) => const ProfileScreen(),
          ),
          GoRoute(
            name: 'admin',
            path: '/admin',
            builder: (context, state) => const AdminDashboardScreen(),
          ),
        ],
      ),
    ],
    redirect: (context, state) {
      final location = state.matchedLocation;
      final isLoadingRoute = location == _loadingPath;
      final isLoginRoute = location == '/login';
      final isOnboardingRoute = location == '/onboarding';
      final isAdminRoute = location == '/admin';

      if (authState.isLoading) {
        return isLoadingRoute ? null : _loadingPath;
      }

      final session = switch (authState) {
        AsyncData(:final value) => value.session,
        _ => null,
      };
      if (session == null) {
        return isLoginRoute ? null : '/login';
      }

      if (currentUser.isLoading) {
        return isLoadingRoute ? null : _loadingPath;
      }

      final profile = switch (currentUser) {
        AsyncData(:final value) => value,
        _ => null,
      };
      if (profile == null) {
        return isOnboardingRoute ? null : '/onboarding';
      }

      if (isAdminRoute && !profile.isAdmin) {
        return '/radar';
      }

      if (isLoginRoute || isOnboardingRoute || isLoadingRoute) {
        return '/radar';
      }

      return null;
    },
  );
}

class ScaffoldWithBottomNav extends ConsumerWidget {
  const ScaffoldWithBottomNav({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentUserAsync = ref.watch(currentUserProvider);
    final currentUser = switch (currentUserAsync) {
      AsyncData(:final value) => value,
      _ => null,
    };
    final isAdmin = currentUser?.isAdmin ?? false;
    final location = GoRouterState.of(context).matchedLocation;

    final destinations = <_NavDestination>[
      const _NavDestination(
        path: '/radar',
        label: 'Radar',
        icon: Icons.radar_outlined,
        activeIcon: Icons.radar,
      ),
      const _NavDestination(
        path: '/forums',
        label: 'Forums',
        icon: Icons.chat_bubble_outline,
        activeIcon: Icons.chat_bubble,
      ),
      const _NavDestination(
        path: '/profile',
        label: 'Profile',
        icon: Icons.person_outline,
        activeIcon: Icons.person,
      ),
      if (isAdmin)
        const _NavDestination(
          path: '/admin',
          label: 'Admin',
          icon: Icons.shield_outlined,
          activeIcon: Icons.shield,
        ),
    ];

    final currentIndex = _indexForLocation(location, isAdmin);

    return Scaffold(
      body: child,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: AppColors.primary.withOpacity(0.15),
              width: 0.5,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: currentIndex,
          onDestinationSelected: (index) =>
              context.go(destinations[index].path),
          destinations: [
            for (final dest in destinations)
              NavigationDestination(
                icon: Icon(dest.icon),
                selectedIcon: Icon(dest.activeIcon),
                label: dest.label,
              ),
          ],
        ),
      ),
    );
  }
}

int _indexForLocation(String location, bool isAdmin) {
  if (location.startsWith('/forums')) return 1;
  if (location.startsWith('/profile')) return 2;
  if (isAdmin && location.startsWith('/admin')) return 3;
  return 0;
}

class _NavDestination {
  const _NavDestination({
    required this.path,
    required this.label,
    required this.icon,
    required this.activeIcon,
  });

  final String path;
  final String label;
  final IconData icon;
  final IconData activeIcon;
}

class _LoadingScreen extends StatefulWidget {
  const _LoadingScreen();

  @override
  State<_LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<_LoadingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _pulseAnim = Tween<double>(begin: 0.9, end: 1.1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Animated rings
            SizedBox(
              width: 120,
              height: 120,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedBuilder(
                    animation: _controller,
                    builder: (_, __) => CustomPaint(
                      size: const Size(120, 120),
                      painter: _LoadingRingPainter(_controller.value),
                    ),
                  ),
                  AnimatedBuilder(
                    animation: _pulseAnim,
                    builder: (_, child) => Transform.scale(
                      scale: _pulseAnim.value,
                      child: child,
                    ),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.primary,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withOpacity(0.5),
                            blurRadius: 20,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: const Icon(Icons.radar, color: Colors.white, size: 22),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            Text(
              'PULSE',
              style: GoogleFonts.inter(
                color: AppColors.primary,
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: 6,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Finding your signal...',
              style: GoogleFonts.inter(
                color: AppColors.textMuted,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoadingRingPainter extends CustomPainter {
  const _LoadingRingPainter(this.value);

  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    for (var i = 0; i < 3; i++) {
      final phase = (value + i / 3.0) % 1.0;
      final radius = phase * (size.width / 2);
      final opacity = (1.0 - phase) * 0.6;

      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = AppColors.primary.withOpacity(opacity);

      canvas.drawCircle(center, radius, paint);
    }

    // Rotating arc indicator
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..color = AppColors.primary.withOpacity(0.6);

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: size.width / 2 - 4),
      value * 2 * math.pi,
      math.pi * 0.6,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _LoadingRingPainter oldDelegate) =>
      oldDelegate.value != value;
}
