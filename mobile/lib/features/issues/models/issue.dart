enum IssueStatus { reported, underReview, assigned, inProgress, resolved, closed }

IssueStatus _parseStatus(String? s) => switch (s) {
      'under_review' => IssueStatus.underReview,
      'assigned' => IssueStatus.assigned,
      'in_progress' => IssueStatus.inProgress,
      'resolved' => IssueStatus.resolved,
      'closed' => IssueStatus.closed,
      _ => IssueStatus.reported,
    };

class Issue {
  Issue({
    required this.id,
    required this.title,
    required this.description,
    required this.severity,
    required this.status,
    required this.supportCount,
    this.locality,
    this.categoryId,
    this.reporterId,
    this.createdAt,
  });

  final String id;
  final String title;
  final String description;
  final int severity;
  final IssueStatus status;
  final int supportCount;
  final String? locality;
  final String? categoryId;
  final String? reporterId;
  final DateTime? createdAt;

  factory Issue.fromRow(Map<String, dynamic> r) => Issue(
        id: r['id'] as String,
        title: r['title'] as String? ?? '',
        description: r['description'] as String? ?? '',
        severity: (r['severity'] as int?) ?? 3,
        status: _parseStatus(r['status'] as String?),
        supportCount: (r['support_count'] as int?) ?? 0,
        locality: r['locality'] as String?,
        categoryId: r['category_id'] as String?,
        reporterId: r['reporter_id'] as String?,
        createdAt: r['created_at'] == null ? null : DateTime.tryParse(r['created_at'] as String),
      );
}
