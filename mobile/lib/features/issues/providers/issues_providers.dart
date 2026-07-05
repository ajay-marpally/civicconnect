import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/client.dart';
import '../../profile/profile_providers.dart';
import '../models/issue.dart';

final myLocalityIssuesProvider = FutureProvider<List<Issue>>((ref) async {
  final sb = ref.watch(supabaseProvider);
  final me = ref.watch(myProfileProvider).value;
  final rows = me?.locality == null
      ? await sb.from('issues_view').select()
          .order('created_at', ascending: false).limit(50)
      : await sb.from('issues_view').select()
          .eq('locality', me!.locality!)
          .order('created_at', ascending: false)
          .limit(50);
  return (rows as List).cast<Map<String, dynamic>>().map(Issue.fromRow).toList();
});

final issueByIdProvider = FutureProvider.family<Issue?, String>((ref, id) async {
  final sb = ref.watch(supabaseProvider);
  final r = await sb.from('issues_view').select().eq('id', id).maybeSingle();
  return r == null ? null : Issue.fromRow(r);
});

final officialQueueProvider = FutureProvider<List<Issue>>((ref) async {
  final sb = ref.watch(supabaseProvider);
  final me = ref.watch(myProfileProvider).value;
  if (me?.departmentId == null) return [];
  final rows = await sb.from('issues').select()
      .eq('assigned_department_id', me!.departmentId!)
      .not('status', 'in', '("resolved","closed","closed_hidden")')
      .order('severity', ascending: false)
      .order('created_at', ascending: true)
      .limit(100);
  return (rows as List).cast<Map<String, dynamic>>().map(Issue.fromRow).toList();
});

final issueStatusEventsProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>((ref, issueId) async {
  final sb = ref.watch(supabaseProvider);
  final rows = await sb
      .from('issue_status_events')
      .select('to_status, note, created_at')
      .eq('issue_id', issueId)
      .order('created_at', ascending: false);
  return (rows as List).cast<Map<String, dynamic>>();
});
