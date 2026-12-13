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
import '../../features/auth/presentation/screens/privacy_security_screen.dart';
import '../../features/owner_dashboard/presentation/screens/owner_dashboard_screen.dart';
import '../../features/owner_dashboard/presentation/screens/manage_time_slots_screen.dart';
import '../../features/admin_dashboard/presentation/screens/admin_dashboard_screen.dart';
import '../../features/admin_dashboard/presentation/screens/turf_approval_screen.dart';
import '../../features/player_shell/presentation/screens/player_shell_screen.dart';
import '../../features/booking/presentation/screens/bookings_screen.dart';
import '../../features/booking/presentation/screens/owner_bookings_screen.dart';
import '../../features/matches/presentation/screens/open_matches_screen.dart';
import '../../features/matches/presentation/screens/create_match_screen.dart';
import '../../features/matches/presentation/screens/match_details_screen.dart';
import '../../features/matches/presentation/screens/match_history_screen.dart';
import '../../features/tournaments/presentation/screens/tournaments_screen.dart';
import '../../features/tournaments/presentation/screens/create_tournament_screen.dart';
import '../../features/tournaments/presentation/screens/tournament_details_screen.dart';
import '../../features/leaderboard/presentation/screens/leaderboard_screen.dart';
import '../../features/notifications/presentation/screens/notifications_screen.dart';


class AuthRefreshNotifier extends ChangeNotifier {
  AuthRefreshNotifier() {
    _subscription = FirebaseAuth.instance.authStateChanges().listen((_) {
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
  static final _rootNavigatorKey = GlobalKey<NavigatorState>();
  static final _homeNavigatorKey = GlobalKey<NavigatorState>();
  static final _exploreNavigatorKey = GlobalKey<NavigatorState>();
  static final _bookingsNavigatorKey = GlobalKey<NavigatorState>();
  static final _profileNavigatorKey = GlobalKey<NavigatorState>();

  static final AuthRefreshNotifier _authRefreshNotifier =
  AuthRefreshNotifier();

  static final GoRouter router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation:
    FirebaseAuth.instance.currentUser == null ? '/login' : '/',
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
          if (isRegisterPage) return null;
          return isAuthPage ? null : '/login';
        }

        final role = document.data()?['role'] as String?;

        if (role == 'admin') {
          final isAdminRoute = path == '/admin-dashboard' ||
              path.startsWith('/admin-turf/');

          if (isAuthPage || !isAdminRoute) {
            return '/admin-dashboard';
          }
          return null;
        }

        if (role == 'turf_owner') {
          final isOwnerRoute = path == '/owner-dashboard' ||
              path == '/add-turf' ||
              path == '/owner-bookings' ||
              path == '/owner-time-slots'||
              path == '/notifications';

          if (isAuthPage || !isOwnerRoute) {
            return '/owner-dashboard';
          }
          return null;
        }

        if (role == 'player') {
          final isPlayerRoute = path == '/' ||
              path == '/explore' ||
              path == '/bookings' ||
              path == '/profile' ||
              path == '/notifications' ||
              path == '/match-history' ||
              path == '/leaderboard' ||
              path.startsWith('/turf/') ||
              path == '/matches' ||
              path == '/matches/create' ||
              path.startsWith('/matches/') ||
              path == '/tournaments' ||
              path == '/tournaments/create' ||
              path == '/privacy-security' ||
              path.startsWith('/tournaments/');

          if (isAuthPage || !isPlayerRoute) return '/';
          return null;
        }

        return isAuthPage ? null : '/login';
      } catch (error) {
        return null;
      }
    },
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return PlayerShellScreen(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            navigatorKey: _homeNavigatorKey,
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _exploreNavigatorKey,
            routes: [
              GoRoute(
                path: '/explore',
                builder: (context, state) => const ExploreScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _bookingsNavigatorKey,
            routes: [
              GoRoute(
                path: '/bookings',
                builder: (context, state) => const BookingsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _profileNavigatorKey,
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),

      // Notifications page
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/privacy-security',
        builder: (context, state) => const PrivacySecurityScreen(),
      ),

      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/turf/:turfId',
        builder: (context, state) {
          final turfId = state.pathParameters['turfId']!;
          return TurfDetailsScreen(turfId: turfId);
        },
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/matches',
        builder: (context, state) => const OpenMatchesScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/matches/create',
        builder: (context, state) => const CreateMatchScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/matches/:matchId',
        builder: (context, state) {
          return MatchDetailsScreen(
            matchId: state.pathParameters['matchId']!,
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/match-history',
        builder: (context, state) => const MatchHistoryScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/leaderboard',
        builder: (context, state) => LeaderboardScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/tournaments',
        builder: (context, state) => const TournamentsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/tournaments/create',
        builder: (context, state) => const CreateTournamentScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/tournaments/:tournamentId',
        builder: (context, state) {
          return TournamentDetailsScreen(
            tournamentId: state.pathParameters['tournamentId']!,
          );
        },
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/owner-dashboard',
        builder: (context, state) => const OwnerDashboardScreen(),
      ),
      GoRoute(
        path: '/add-turf',
        builder: (context, state) => const AddTurfScreen(),
      ),
      GoRoute(
        path: '/owner-bookings',
        builder: (context, state) => const OwnerBookingsScreen(),
      ),
      GoRoute(
        path: '/owner-time-slots',
        builder: (context, state) => const ManageTimeSlotsScreen(),
      ),
      GoRoute(
        path: '/admin-dashboard',
        builder: (context, state) => const AdminDashboardScreen(),
      ),
      GoRoute(
        path: '/admin-turf/:turfId',
        builder: (context, state) {
          return TurfApprovalScreen(
            turfId: state.pathParameters['turfId']!,
          );
        },
      ),
    ],
  );
}
