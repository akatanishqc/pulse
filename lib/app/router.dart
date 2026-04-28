import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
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
                builder: (context, state) =>
                    ForumChatScreen(forumId: state.pathParameters['forumId']!),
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
      const _NavDestination(path: '/radar', label: 'Radar', icon: Icons.radar),
      const _NavDestination(
        path: '/forums',
        label: 'Forums',
        icon: Icons.chat_bubble,
      ),
      const _NavDestination(
        path: '/profile',
        label: 'Profile',
        icon: Icons.person,
      ),
      if (isAdmin)
        const _NavDestination(
          path: '/admin',
          label: 'Admin',
          icon: Icons.shield,
        ),
    ];

    final currentIndex = _indexForLocation(location, isAdmin);

    return Scaffold(
      body: child,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: const Color(0xFF7C6FFF).withOpacity(0.2),
              width: 0.5,
            ),
          ),
        ),
        child: NavigationBar(
          backgroundColor: const Color(0xFF0D0D1A),
          indicatorColor: const Color(0xFF7C6FFF).withOpacity(0.2),
          selectedIndex: currentIndex,
          onDestinationSelected: (index) =>
              context.go(destinations[index].path),
          destinations: [
            for (final destination in destinations)
              NavigationDestination(
                icon: Icon(destination.icon),
                label: destination.label,
              ),
          ],
        ),
      ),
    );
  }
}

int _indexForLocation(String location, bool isAdmin) {
  if (location.startsWith('/forums')) {
    return 1;
  }
  if (location.startsWith('/profile')) {
    return 2;
  }
  if (isAdmin && location.startsWith('/admin')) {
    return 3;
  }
  return 0;
}

class _NavDestination {
  const _NavDestination({
    required this.path,
    required this.label,
    required this.icon,
  });

  final String path;
  final String label;
  final IconData icon;
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
