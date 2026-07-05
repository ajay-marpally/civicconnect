import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/client.dart';
import '../models/issue_category.dart';

final issueCategoriesProvider = FutureProvider<List<IssueCategory>>((ref) async {
  final sb = ref.watch(supabaseProvider);
  final rows = await sb.from('issue_categories').select().order('name');
  return (rows as List)
      .cast<Map<String, dynamic>>()
      .map(IssueCategory.fromRow)
      .toList();
});
