import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/client.dart';
import '../models/event.dart';

final upcomingEventsProvider = FutureProvider<List<CivicEvent>>((ref) async {
  final sb = ref.watch(supabaseProvider);
  final rows = await sb
      .from('events')
      .select('*, organizer:profiles!events_organizer_id_fkey(full_name)')
      .eq('cancelled', false)
      .gte('ends_at', DateTime.now().toIso8601String())
      .order('starts_at')
      .limit(100);
  return (rows as List)
      .cast<Map<String, dynamic>>()
      .map(CivicEvent.fromRow)
      .toList();
});

final myEventRegistrationsProvider = FutureProvider<Set<String>>((ref) async {
  final sb = ref.watch(supabaseProvider);
  final uid = sb.auth.currentUser?.id;
  if (uid == null) return {};
  final rows = await sb.from('event_participants').select('event_id').eq('user_id', uid);
  return (rows as List).map((r) => r['event_id'] as String).toSet();
});

Future<void> registerForEvent(
  WidgetRef ref, {
  required String eventId,
  required bool asVolunteer,
}) async {
  final sb = ref.read(supabaseProvider);
  final uid = sb.auth.currentUser!.id;
  await sb.from('event_participants').upsert({
    'event_id': eventId,
    'user_id': uid,
    'role': asVolunteer ? 'volunteer' : 'participant',
  });
}

Future<void> unregisterFromEvent(WidgetRef ref, {required String eventId}) async {
  final sb = ref.read(supabaseProvider);
  final uid = sb.auth.currentUser!.id;
  await sb
      .from('event_participants')
      .delete()
      .eq('event_id', eventId)
      .eq('user_id', uid);
}
