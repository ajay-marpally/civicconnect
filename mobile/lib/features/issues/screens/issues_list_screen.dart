import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/issues_providers.dart';

class IssuesListScreen extends ConsumerWidget {
  const IssuesListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final issues = ref.watch(myLocalityIssuesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Issues near you')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/issues/report'),
        icon: const Icon(Icons.add_a_photo),
        label: const Text('Report'),
      ),
      body: issues.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Failed to load: $e')),
        data: (list) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(myLocalityIssuesProvider),
          child: ListView.separated(
            itemCount: list.length,
            separatorBuilder: (_, __) => const Divider(height: 0),
            itemBuilder: (_, i) {
              final it = list[i];
              return ListTile(
                title: Text(it.title),
                subtitle: Text('${it.status.name} • ${it.supportCount} supports'),
                trailing: Text('S${it.severity}'),
                onTap: () => context.go('/issues/${it.id}'),
              );
            },
          ),
        ),
      ),
    );
  }
}
