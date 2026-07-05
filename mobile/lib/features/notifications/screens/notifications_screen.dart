import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/supabase/client.dart';
import '../providers/notifications_providers.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  static const _labels = {
    'issue_status_update': 'Issue update',
    'issue_new_nearby': 'New nearby issue',
    'discussion_reply': 'New reply',
    'event_reminder': 'Event reminder',
    'event_registered': 'Event registered',
    'civic_alert': 'Civic alert',
    'badge_awarded': 'Badge earned',
  };

  Future<void> _markRead(WidgetRef ref, String id) async {
    await ref.read(supabaseProvider)
        .from('notifications')
        .update({'read_at': DateTime.now().toIso8601String()})
        .eq('id', id);
  }

  void _navigateFrom(BuildContext context, WidgetRef ref, AppNotification n) {
    _markRead(ref, n.id);
    final issueId = n.payload['issue_id'] as String?;
    if (issueId != null) context.go('/issues/$issueId');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(myNotificationsStreamProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: feed.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) {
          if (list.isEmpty) {
            return const Center(child: Text('No notifications yet.'));
          }
          return ListView.separated(
            itemCount: list.length,
            separatorBuilder: (_, __) => const Divider(height: 0),
            itemBuilder: (_, i) {
              final n = list[i];
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: n.isUnread ? Colors.blue : Colors.grey.shade300,
                  child: const Icon(Icons.notifications, color: Colors.white),
                ),
                title: Text(_labels[n.type] ?? n.type),
                subtitle: Text(DateFormat.yMMMd().add_jm().format(n.createdAt.toLocal())),
                trailing: n.isUnread
                    ? const Icon(Icons.circle, size: 8, color: Colors.blue)
                    : null,
                onTap: () => _navigateFrom(context, ref, n),
              );
            },
          );
        },
      ),
    );
  }
}
