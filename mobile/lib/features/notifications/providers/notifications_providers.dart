import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/client.dart';

class AppNotification {
  AppNotification({
    required this.id,
    required this.type,
    required this.payload,
    required this.createdAt,
    this.readAt,
  });

  final String id;
  final String type;
  final Map<String, dynamic> payload;
  final DateTime createdAt;
  final DateTime? readAt;
  bool get isUnread => readAt == null;

  factory AppNotification.fromRow(Map<String, dynamic> r) => AppNotification(
        id: r['id'] as String,
        type: r['type'] as String? ?? 'unknown',
        payload: (r['payload'] as Map?)?.cast<String, dynamic>() ?? const {},
        createdAt: DateTime.parse(r['created_at'] as String),
        readAt: r['read_at'] == null ? null : DateTime.parse(r['read_at'] as String),
      );
}

/// Realtime-backed stream of notifications for the current user.
/// Emits a fresh list whenever a row is inserted / updated / deleted.
final myNotificationsStreamProvider = StreamProvider<List<AppNotification>>((ref) {
  final sb = ref.watch(supabaseProvider);
  final uid = sb.auth.currentUser?.id;
  if (uid == null) return Stream.value(const []);

  return sb
      .from('notifications')
      .stream(primaryKey: ['id'])
      .eq('user_id', uid)
      .order('created_at')
      .limit(100)
      .map((rows) => rows.map(AppNotification.fromRow).toList().reversed.toList());
});

final unreadCountProvider = Provider<int>((ref) {
  final list = ref.watch(myNotificationsStreamProvider).value ?? const [];
  return list.where((n) => n.isUnread).length;
});
