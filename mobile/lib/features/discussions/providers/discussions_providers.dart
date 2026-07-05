import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/client.dart';
import '../models/discussion.dart';

final discussionsListProvider = FutureProvider<List<Discussion>>((ref) async {
  final sb = ref.watch(supabaseProvider);
  final rows = await sb
      .from('discussions')
      .select('*, author:profiles!discussions_author_id_fkey(full_name)')
      .order('created_at', ascending: false)
      .limit(50);
  return (rows as List)
      .cast<Map<String, dynamic>>()
      .map(Discussion.fromRow)
      .toList();
});

final discussionByIdProvider = FutureProvider.family<Discussion?, String>((ref, id) async {
  final sb = ref.watch(supabaseProvider);
  final r = await sb
      .from('discussions')
      .select('*, author:profiles!discussions_author_id_fkey(full_name)')
      .eq('id', id)
      .maybeSingle();
  return r == null ? null : Discussion.fromRow(r);
});

final discussionCommentsProvider =
    FutureProvider.family<List<DiscussionComment>, String>((ref, discussionId) async {
  final sb = ref.watch(supabaseProvider);
  final rows = await sb
      .from('discussion_comments')
      .select('*, author:profiles!discussion_comments_author_id_fkey(full_name)')
      .eq('discussion_id', discussionId)
      .order('created_at');
  return (rows as List)
      .cast<Map<String, dynamic>>()
      .map(DiscussionComment.fromRow)
      .toList();
});

Future<String> createDiscussion(
  WidgetRef ref, {
  required String title,
  required String body,
  String? locality,
}) async {
  final sb = ref.read(supabaseProvider);
  final uid = sb.auth.currentUser!.id;
  final row = await sb.from('discussions').insert({
    'author_id': uid,
    'title': title,
    'body': body,
    if (locality != null) 'locality': locality,
  }).select().single();
  return row['id'] as String;
}

Future<void> postComment(
  WidgetRef ref, {
  required String discussionId,
  required String body,
  String? parentCommentId,
}) async {
  final sb = ref.read(supabaseProvider);
  final uid = sb.auth.currentUser!.id;
  await sb.from('discussion_comments').insert({
    'discussion_id': discussionId,
    'author_id': uid,
    'body': body,
    if (parentCommentId != null) 'parent_comment_id': parentCommentId,
  });
}

Future<void> toggleLike(
  WidgetRef ref, {
  required String targetType,
  required String targetId,
}) async {
  final sb = ref.read(supabaseProvider);
  final uid = sb.auth.currentUser!.id;
  final existing = await sb
      .from('discussion_reactions')
      .select()
      .eq('target_type', targetType)
      .eq('target_id', targetId)
      .eq('user_id', uid)
      .maybeSingle();
  if (existing != null) {
    await sb
        .from('discussion_reactions')
        .delete()
        .eq('target_type', targetType)
        .eq('target_id', targetId)
        .eq('user_id', uid);
  } else {
    await sb.from('discussion_reactions').insert({
      'target_type': targetType,
      'target_id': targetId,
      'user_id': uid,
      'reaction': 'like',
    });
  }
}
