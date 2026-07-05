import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase/client.dart';
import 'profile_providers.dart';

// Fetch the user's badges joined with badge metadata.
final myBadgesProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final sb = ref.watch(supabaseProvider);
  final uid = sb.auth.currentUser?.id;
  if (uid == null) return [];
  final rows = await sb
      .from('user_badges')
      .select('awarded_at, badge:badges(slug, name, description, icon)')
      .eq('user_id', uid)
      .order('awarded_at', ascending: false);
  return (rows as List).cast<Map<String, dynamic>>();
});

// Counts of issues reported vs resolved for the profile stats section.
final myIssueStatsProvider = FutureProvider<({int reported, int resolved})>((ref) async {
  final sb = ref.watch(supabaseProvider);
  final uid = sb.auth.currentUser?.id;
  if (uid == null) return (reported: 0, resolved: 0);
  final all = await sb.from('issues').select('status').eq('reporter_id', uid);
  final list = (all as List).cast<Map<String, dynamic>>();
  final resolved = list.where((r) => r['status'] == 'resolved').length;
  return (reported: list.length, resolved: resolved);
});

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(myProfileProvider);
    final badges = ref.watch(myBadgesProvider);
    final stats = ref.watch(myIssueStatsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('My profile')),
      body: me.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (p) {
          if (p == null) return const Center(child: Text('Not signed in'));
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // --- Avatar + name ---
              Center(
                child: CircleAvatar(
                  radius: 40,
                  backgroundImage:
                      p.avatarUrl == null ? null : NetworkImage(p.avatarUrl!),
                  child: p.avatarUrl == null
                      ? const Icon(Icons.person, size: 40)
                      : null,
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: Text(p.fullName ?? 'Anonymous',
                    style: Theme.of(context).textTheme.titleLarge),
              ),
              Center(
                child: Text(
                  '${p.role.name.toUpperCase()}'
                  '${p.locality != null ? " • ${p.locality}" : ""}',
                  style: TextStyle(color: Colors.grey.shade600),
                ),
              ),
              const SizedBox(height: 16),

              // --- Stats row ---
              stats.when(
                loading: () => const LinearProgressIndicator(),
                error: (_, __) => const SizedBox.shrink(),
                data: (s) => Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _stat(context, '${s.reported}', 'Reported'),
                    _stat(context, '${s.resolved}', 'Resolved'),
                    _stat(context, '${p.reputationPoints}', 'Reputation'),
                  ],
                ),
              ),
              const Divider(height: 32),

              // --- Badges ---
              Text('Badges', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              badges.when(
                loading: () => const LinearProgressIndicator(),
                error: (_, __) => const Text('Could not load badges.'),
                data: (list) => list.isEmpty
                    ? const Text('No badges yet — report issues and volunteer to earn them!',
                        style: TextStyle(color: Colors.grey))
                    : Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final b in list)
                            Tooltip(
                              message: (b['badge'] as Map)['description'] as String? ?? '',
                              child: Chip(
                                avatar: const Icon(Icons.workspace_premium, size: 18),
                                label: Text((b['badge'] as Map)['name'] as String? ?? ''),
                              ),
                            ),
                        ],
                      ),
              ),
              const Divider(height: 32),

              // --- Sign out ---
              OutlinedButton.icon(
                icon: const Icon(Icons.logout),
                label: const Text('Sign out'),
                onPressed: () => ref.read(supabaseProvider).auth.signOut(),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _stat(BuildContext context, String value, String label) => Column(
        children: [
          Text(value, style: Theme.of(context).textTheme.headlineMedium),
          Text(label, style: const TextStyle(fontSize: 12)),
        ],
      );
}
