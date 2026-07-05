import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../providers/discussions_providers.dart';

class DiscussionsScreen extends ConsumerWidget {
  const DiscussionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(discussionsListProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Discussions')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/discussions/new'),
        icon: const Icon(Icons.add),
        label: const Text('New post'),
      ),
      body: list.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (posts) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(discussionsListProvider),
          child: ListView.separated(
            itemCount: posts.length,
            separatorBuilder: (_, __) => const Divider(height: 0),
            itemBuilder: (_, i) {
              final d = posts[i];
              return ListTile(
                title: Text(d.title),
                subtitle: Text(
                  '${d.authorName ?? "Someone"} • '
                  '${DateFormat.yMMMd().format(d.createdAt.toLocal())}'
                  '${d.locality != null ? " • ${d.locality}" : ""}',
                ),
                onTap: () => context.go('/discussions/${d.id}'),
              );
            },
          ),
        ),
      ),
    );
  }
}
