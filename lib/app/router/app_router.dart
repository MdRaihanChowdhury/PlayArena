import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/turf/presentation/screens/explore_screen.dart';
import '../../features/turf/presentation/screens/turf_details_screen.dart';
import '../../features/turf/presentation/screens/add_turf_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/auth/presentation/screens/profile_screen.dart';
import '../../features/owner_dashboard/presentation/screens/owner_dashboard_screen.dart';
import '../../features/admin_dashboard/presentation/screens/admin_dashboard_screen.dart';
import '../../features/admin_dashboard/presentation/screens/turf_approval_screen.dart';
import '../../features/player_shell/presentation/screens/player_shell_screen.dart';
import '../../features/booking/presentation/screens/bookings_screen.dart';

class AuthRefreshNotifier extends ChangeNotifier {
  AuthRefreshNotifier() {
    _subscription =
        FirebaseAuth.instance.authStateChanges().listen((_) {
          notifyListeners();
        });
  }

  late final StreamSubscription<User?> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

class AppRouter {
  static final _rootNavigatorKey =
  GlobalKey<NavigatorState>();

  static final _homeNavigatorKey =
  GlobalKey<NavigatorState>();

  static final _exploreNavigatorKey =
  GlobalKey<NavigatorState>();

  static final _bookingsNavigatorKey =
  GlobalKey<NavigatorState>();

  static final _profileNavigatorKey =
  GlobalKey<NavigatorState>();

  static final AuthRefreshNotifier _authRefreshNotifier =
  AuthRefreshNotifier();

  static final GoRouter router = GoRouter(
    navigatorKey: _rootNavigatorKey,

    initialLocation:
    FirebaseAuth.instance.currentUser == null
        ? '/login'
        : '/',

    refreshListenable: _authRefreshNotifier,

    redirect: (context, state) async {
      final user = FirebaseAuth.instance.currentUser;
      final path = state.matchedLocation;

      final isLoginPage = path == '/login';
      final isRegisterPage = path == '/register';
      final isAuthPage = isLoginPage || isRegisterPage;

      if (user == null) {
        return isAuthPage ? null : '/login';
      }

      try {
        final document = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();

        if (!document.exists) {
          await FirebaseAuth.instance.signOut();
          return '/login';
        }

        final role = document.data()?['role'] as String?;

        if (role == 'admin') {
          final isAdminRoute =
              path == '/admin-dashboard' ||
                  path.startsWith('/admin-turf/');

          if (isAuthPage || !isAdminRoute) {
            return '/admin-dashboard';
          }

          return null;
        }

        if (role == 'turf_owner') {
          final isOwnerRoute =
              path == '/owner-dashboard' ||
                  path == '/add-turf';

          if (isAuthPage || !isOwnerRoute) {
            return '/owner-dashboard';
          }

          return null;
        }

        if (role == 'player') {
          final isPlayerRoute =
              path == '/' ||
                  path == '/explore' ||
                  path == '/bookings' ||
                  path == '/profile' ||
                  path.startsWith('/turf/');

          if (isAuthPage || !isPlayerRoute) {
            return '/';
          }

          return null;
        }

        await FirebaseAuth.instance.signOut();
        return '/login';
      } catch (error) {
        return null;
      }
    },

    routes: [
      // Player section with persistent bottom navigation.
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return PlayerShellScreen(
            navigationShell: navigationShell,
          );
        },
        branches: [
          StatefulShellBranch(
            navigatorKey: _homeNavigatorKey,
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) =>
                const HomeScreen(),
              ),
            ],
          ),

          StatefulShellBranch(
            navigatorKey: _exploreNavigatorKey,
            routes: [
              GoRoute(
                path: '/explore',
                builder: (context, state) =>
                const ExploreScreen(),
              ),
            ],
          ),

          StatefulShellBranch(
            navigatorKey: _bookingsNavigatorKey,
            routes: [
              GoRoute(
                path: '/bookings',
                builder: (context, state) =>
                const BookingsScreen(),
              ),
            ],
          ),

          StatefulShellBranch(
            navigatorKey: _profileNavigatorKey,
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) =>
                const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),

      // Turf details opens above the player shell.
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/turf/:turfId',
        builder: (context, state) {
          final turfId = state.pathParameters['turfId']!;

          return TurfDetailsScreen(
            turfId: turfId,
          );
        },
      ),

      // Authentication.
      GoRoute(
        path: '/login',
        builder: (context, state) =>
        const LoginScreen(),
      ),

      GoRoute(
        path: '/register',
        builder: (context, state) =>
        const RegisterScreen(),
      ),

      // Owner section.
      GoRoute(
        path: '/owner-dashboard',
        builder: (context, state) =>
        const OwnerDashboardScreen(),
      ),

      GoRoute(
        path: '/add-turf',
        builder: (context, state) =>
        const AddTurfScreen(),
      ),

      // Admin section.
      GoRoute(
        path: '/admin-dashboard',
        builder: (context, state) =>
        const AdminDashboardScreen(),
      ),

      GoRoute(
        path: '/admin-turf/:turfId',
        builder: (context, state) {
          final turfId = state.pathParameters['turfId']!;

          return TurfApprovalScreen(
            turfId: turfId,
          );
        },
      ),
    ],
  );
}
