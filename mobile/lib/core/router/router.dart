import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/sign_in_screen.dart';
import '../../features/discussions/screens/discussion_detail_screen.dart';
import '../../features/discussions/screens/discussions_screen.dart';
import '../../features/discussions/screens/new_discussion_screen.dart';
import '../../features/events/screens/events_screen.dart';
import '../../features/issues/screens/issue_detail_screen.dart';
import '../../features/issues/screens/issues_list_screen.dart';
import '../../features/issues/screens/official_queue_screen.dart';
import '../../features/issues/screens/report_issue_screen.dart';
import '../../features/map/screens/issues_map_screen.dart';
import '../../features/notifications/screens/notifications_screen.dart';
import '../../features/notifications/providers/notifications_providers.dart';
import '../../features/profile/profile_providers.dart';
import '../../features/profile/profile_screen.dart';
import '../supabase/client.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authStateProvider);
  final loggedIn = auth.asData?.value.session != null
      || ref.read(supabaseProvider).auth.currentSession != null;

  return GoRouter(
    initialLocation: '/issues',
    redirect: (context, state) {
      final onSignIn = state.matchedLocation == '/sign-in';
      if (!loggedIn && !onSignIn) return '/sign-in';
      if (loggedIn && onSignIn) return '/issues';
      return null;
    },
    routes: [
      GoRoute(path: '/sign-in', builder: (_, __) => const SignInScreen()),
      ShellRoute(
        builder: (context, state, child) => HomeShell(child: child),
        routes: [
          GoRoute(path: '/issues', builder: (_, __) => const IssuesListScreen(), routes: [
            GoRoute(path: 'report', builder: (_, __) => const ReportIssueScreen()),
            GoRoute(path: ':id', builder: (_, s) => IssueDetailScreen(id: s.pathParameters['id']!)),
          ]),
          GoRoute(path: '/map', builder: (_, __) => const IssuesMapScreen()),
          GoRoute(path: '/discussions', builder: (_, __) => const DiscussionsScreen(), routes: [
            GoRoute(path: 'new', builder: (_, __) => const NewDiscussionScreen()),
            GoRoute(path: ':id', builder: (_, s) => DiscussionDetailScreen(id: s.pathParameters['id']!)),
          ]),
          GoRoute(path: '/events', builder: (_, __) => const EventsScreen()),
          GoRoute(path: '/notifications', builder: (_, __) => const NotificationsScreen()),
          GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),
          GoRoute(path: '/official/queue', builder: (_, __) => const OfficialQueueScreen()),
        ],
      ),
    ],
  );
});

class HomeShell extends ConsumerWidget {
  const HomeShell({required this.child, super.key});
  final Widget child;

  static const _citizenTabs = [
    (path: '/issues',       icon: Icons.report_problem_outlined, label: 'Issues'),
    (path: '/map',          icon: Icons.map_outlined,            label: 'Map'),
    (path: '/discussions',  icon: Icons.forum_outlined,          label: 'Discuss'),
    (path: '/events',       icon: Icons.event_outlined,          label: 'Events'),
    (path: '/profile',      icon: Icons.person_outline,          label: 'Me'),
  ];

  static const _officialTabs = [
    (path: '/official/queue', icon: Icons.assignment_outlined, label: 'Queue'),
    (path: '/map',            icon: Icons.map_outlined,        label: 'Map'),
    (path: '/notifications',  icon: Icons.notifications_none,  label: 'Alerts'),
    (path: '/profile',        icon: Icons.person_outline,      label: 'Me'),
  ];

  Widget _notifBadge(String path, IconData icon, int unread) {
    final isNotifTab = path == '/notifications';
    if (!isNotifTab || unread == 0) return Icon(icon);
    return Badge(label: Text('$unread'), child: Icon(icon));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(myProfileProvider).value;
    final tabs = (profile?.role == UserRole.official) ? _officialTabs : _citizenTabs;

    final location = GoRouterState.of(context).matchedLocation;
    final currentIndex = tabs.indexWhere((t) => location.startsWith(t.path));

    final unread = ref.watch(unreadCountProvider);

    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: currentIndex < 0 ? 0 : currentIndex,
        onDestinationSelected: (i) => context.go(tabs[i].path),
        destinations: [
          for (final t in tabs)
            NavigationDestination(
              icon: _notifBadge(t.path, t.icon, unread),
              label: t.label,
            ),
        ],
      ),
    );
  }
}
