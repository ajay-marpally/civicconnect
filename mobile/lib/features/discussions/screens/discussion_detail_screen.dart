import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../providers/discussions_providers.dart';

class DiscussionDetailScreen extends ConsumerStatefulWidget {
  const DiscussionDetailScreen({required this.id, super.key});
  final String id;

  @override
  ConsumerState<DiscussionDetailScreen> createState() => _DiscussionDetailScreenState();
}

class _DiscussionDetailScreenState extends ConsumerState<DiscussionDetailScreen> {
  final _comment = TextEditingController();
  bool _posting = false;

  Future<void> _postComment() async {
    if (_comment.text.trim().isEmpty) return;
    setState(() => _posting = true);
    try {
      await postComment(ref,
          discussionId: widget.id, body: _comment.text.trim());
      _comment.clear();
      ref.invalidate(discussionCommentsProvider(widget.id));
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  Future<void> _like(String type, String id) async {
    await toggleLike(ref, targetType: type, targetId: id);
    ref.invalidate(discussionCommentsProvider(widget.id));
    ref.invalidate(discussionByIdProvider(widget.id));
  }

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(discussionByIdProvider(widget.id));
    final comments = ref.watch(discussionCommentsProvider(widget.id));
    return Scaffold(
      appBar: AppBar(title: const Text('Discussion')),
      body: Column(children: [
        Expanded(
          child: d.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('$e')),
            data: (post) {
              if (post == null) return const Center(child: Text('Not found'));
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(post.title, style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 8),
                  Text(
                    '${post.authorName ?? "Someone"} • '
                    '${DateFormat.yMMMd().add_jm().format(post.createdAt.toLocal())}',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 12),
                  Text(post.body),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () => _like('discussion', post.id),
                    icon: const Icon(Icons.thumb_up_outlined),
                    label: const Text('Like'),
                  ),
                  const Divider(height: 24),
                  Text('Comments', style: Theme.of(context).textTheme.titleMedium),
                  comments.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (e, _) => Text('$e'),
                    data: (list) => Column(
                      children: [
                        for (final c in list)
                          ListTile(
                            title: Text(c.authorName ?? 'Someone'),
                            subtitle: Text(c.body),
                            trailing: IconButton(
                              icon: const Icon(Icons.thumb_up_outlined, size: 18),
                              onPressed: () => _like('comment', c.id),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _comment,
                  decoration: const InputDecoration(
                    hintText: 'Write a comment...',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: _posting ? null : _postComment,
                icon: const Icon(Icons.send),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
