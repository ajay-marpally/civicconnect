class Discussion {
  Discussion({
    required this.id,
    required this.authorId,
    required this.title,
    required this.body,
    required this.createdAt,
    this.locality,
    this.authorName,
    this.likeCount = 0,
    this.commentCount = 0,
    this.likedByMe = false,
  });

  final String id;
  final String authorId;
  final String? authorName;
  final String? locality;
  final String title;
  final String body;
  final DateTime createdAt;
  final int likeCount;
  final int commentCount;
  final bool likedByMe;

  factory Discussion.fromRow(Map<String, dynamic> r) => Discussion(
        id: r['id'] as String,
        authorId: r['author_id'] as String,
        authorName: (r['author'] as Map?)?['full_name'] as String?,
        locality: r['locality'] as String?,
        title: r['title'] as String? ?? '',
        body: r['body'] as String? ?? '',
        createdAt: DateTime.parse(r['created_at'] as String),
      );
}

class DiscussionComment {
  DiscussionComment({
    required this.id,
    required this.discussionId,
    required this.authorId,
    required this.body,
    required this.createdAt,
    this.parentCommentId,
    this.authorName,
  });

  final String id;
  final String discussionId;
  final String? parentCommentId;
  final String authorId;
  final String? authorName;
  final String body;
  final DateTime createdAt;

  factory DiscussionComment.fromRow(Map<String, dynamic> r) => DiscussionComment(
        id: r['id'] as String,
        discussionId: r['discussion_id'] as String,
        parentCommentId: r['parent_comment_id'] as String?,
        authorId: r['author_id'] as String,
        authorName: (r['author'] as Map?)?['full_name'] as String?,
        body: r['body'] as String? ?? '',
        createdAt: DateTime.parse(r['created_at'] as String),
      );
}
