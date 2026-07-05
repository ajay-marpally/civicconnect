import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/issues_providers.dart';

class OfficialQueueScreen extends ConsumerWidget {
  const OfficialQueueScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queue = ref.watch(officialQueueProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Department queue')),
      body: queue.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) => ListView.separated(
          itemCount: list.length,
          separatorBuilder: (_, __) => const Divider(height: 0),
          itemBuilder: (_, i) {
            final it = list[i];
            return ListTile(
              title: Text(it.title),
              subtitle: Text('S${it.severity} • ${it.status.name} • ${it.supportCount} supports'),
              onTap: () => context.go('/issues/${it.id}'),
            );
          },
        ),
      ),
    );
  }
}
