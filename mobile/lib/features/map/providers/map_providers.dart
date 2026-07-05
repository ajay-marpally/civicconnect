import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../core/supabase/client.dart';

class MapIssuePoint {
  MapIssuePoint({
    required this.id,
    required this.title,
    required this.lat,
    required this.lon,
    required this.severity,
    required this.status,
    required this.supportCount,
    this.categorySlug,
  });

  final String id;
  final String title;
  final double lat;
  final double lon;
  final int severity;
  final String status;
  final int supportCount;
  final String? categorySlug;

  factory MapIssuePoint.fromRow(Map<String, dynamic> r) => MapIssuePoint(
        id: r['id'] as String,
        title: r['title'] as String? ?? '',
        lat: (r['lat'] as num).toDouble(),
        lon: (r['lon'] as num).toDouble(),
        severity: (r['severity'] as int?) ?? 3,
        status: r['status'] as String? ?? 'reported',
        supportCount: (r['support_count'] as int?) ?? 0,
        categorySlug: r['category_slug'] as String?,
      );
}

class MapFilters {
  const MapFilters({this.status, this.categorySlug, this.minSeverity = 1});
  final String? status;
  final String? categorySlug;
  final int minSeverity;
}

final mapFiltersProvider = StateProvider<MapFilters>((_) => const MapFilters());

final mapIssuesProvider = FutureProvider<List<MapIssuePoint>>((ref) async {
  final sb = ref.watch(supabaseProvider);
  final f = ref.watch(mapFiltersProvider);
  var q = sb.from('issues_map').select().gte('severity', f.minSeverity);
  if (f.status != null) q = q.eq('status', f.status!);
  if (f.categorySlug != null) q = q.eq('category_slug', f.categorySlug!);
  final rows = await q.limit(1000);
  return (rows as List)
      .cast<Map<String, dynamic>>()
      .map(MapIssuePoint.fromRow)
      .toList();
});
