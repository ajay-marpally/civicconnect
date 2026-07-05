import 'package:supabase_flutter/supabase_flutter.dart';

class DuplicateCandidate {
  DuplicateCandidate({
    required this.id,
    required this.title,
    required this.distanceM,
    required this.similarity,
    required this.supportCount,
    required this.status,
  });
  final String id;
  final String title;
  final double distanceM;
  final double similarity;
  final int supportCount;
  final String status;

  factory DuplicateCandidate.fromJson(Map<String, dynamic> j) => DuplicateCandidate(
        id: j['id'] as String,
        title: j['title'] as String? ?? '',
        distanceM: (j['distance_m'] as num).toDouble(),
        similarity: (j['similarity'] as num).toDouble(),
        supportCount: (j['support_count'] as int?) ?? 0,
        status: j['status'] as String? ?? 'reported',
      );
}

class ClassificationResult {
  ClassificationResult({
    required this.categorySlug,
    required this.confidence,
    required this.isCivicIssue,
    required this.reason,
    required this.embedding,
    required this.duplicates,
  });
  final String categorySlug;
  final double confidence;
  final bool isCivicIssue;
  final String reason;
  final List<double> embedding;
  final List<DuplicateCandidate> duplicates;

  factory ClassificationResult.fromJson(Map<String, dynamic> j) => ClassificationResult(
        categorySlug: j['category_slug'] as String? ?? 'other',
        confidence: (j['confidence'] as num?)?.toDouble() ?? 0,
        isCivicIssue: j['is_civic_issue'] as bool? ?? true,
        reason: j['reason'] as String? ?? '',
        embedding: ((j['embedding'] as List?) ?? const [])
            .map((e) => (e as num).toDouble())
            .toList(),
        duplicates: ((j['duplicate_candidates'] as List?) ?? const [])
            .cast<Map<String, dynamic>>()
            .map(DuplicateCandidate.fromJson)
            .toList(),
      );
}

class ClassifyService {
  ClassifyService(this._sb);
  final SupabaseClient _sb;

  Future<ClassificationResult> classify({
    required String imageUrl,
    required double latitude,
    required double longitude,
    String? description,
  }) async {
    final res = await _sb.functions.invoke(
      'classify_issue',
      body: {
        'image_url': imageUrl,
        'latitude': latitude,
        'longitude': longitude,
        if (description != null) 'description': description,
      },
    );
    return ClassificationResult.fromJson(res.data as Map<String, dynamic>);
  }
}
