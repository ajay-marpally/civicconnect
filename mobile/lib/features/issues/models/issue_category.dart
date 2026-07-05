class IssueCategory {
  IssueCategory({required this.id, required this.slug, required this.name, this.icon});
  final String id;
  final String slug;
  final String name;
  final String? icon;

  factory IssueCategory.fromRow(Map<String, dynamic> r) => IssueCategory(
        id: r['id'] as String,
        slug: r['slug'] as String,
        name: r['name'] as String,
        icon: r['icon'] as String?,
      );
}
