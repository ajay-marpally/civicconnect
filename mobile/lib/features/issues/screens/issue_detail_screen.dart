import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/client.dart';
import '../../profile/profile_providers.dart';
import '../models/issue.dart';
import '../providers/issues_providers.dart';

class IssueDetailScreen extends ConsumerStatefulWidget {
  const IssueDetailScreen({required this.id, super.key});
  final String id;

  @override
  ConsumerState<IssueDetailScreen> createState() => _IssueDetailScreenState();
}

class _IssueDetailScreenState extends ConsumerState<IssueDetailScreen> {
  bool _toggling = false;
  bool _updating = false;
  IssueStatus? _nextStatus;
  final _note = TextEditingController();

  static const _officialTransitions = {
    IssueStatus.reported: [IssueStatus.underReview],
    IssueStatus.underReview: [IssueStatus.assigned, IssueStatus.inProgress],
    IssueStatus.assigned: [IssueStatus.inProgress],
    IssueStatus.inProgress: [IssueStatus.resolved],
    IssueStatus.resolved: [IssueStatus.closed],
  };

  static const _statusLabel = {
    IssueStatus.reported: 'Reported',
    IssueStatus.underReview: 'Under review',
    IssueStatus.assigned: 'Assigned',
    IssueStatus.inProgress: 'In progress',
    IssueStatus.resolved: 'Resolved',
    IssueStatus.closed: 'Closed',
  };

  Future<void> _toggleSupport() async {
    setState(() => _toggling = true);
    try {
      await ref.read(supabaseProvider)
          .rpc('toggle_issue_support', params: {'p_issue_id': widget.id});
      ref.invalidate(issueByIdProvider(widget.id));
    } finally {
      if (mounted) setState(() => _toggling = false);
    }
  }

  Future<void> _updateStatus(IssueStatus to) async {
    setState(() => _updating = true);
    try {
      await ref.read(supabaseProvider).from('issues').update({
        'status': _dbStatus(to),
        if (_note.text.trim().isNotEmpty) 'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', widget.id);
      // Log note separately via status_events (trigger already logs the change;
      // update note field in most recent event if provided).
      if (_note.text.trim().isNotEmpty) {
        final events = await ref.read(supabaseProvider)
            .from('issue_status_events')
            .select()
            .eq('issue_id', widget.id)
            .order('created_at', ascending: false)
            .limit(1);
        if ((events as List).isNotEmpty) {
          await ref.read(supabaseProvider)
              .from('issue_status_events')
              .update({'note': _note.text.trim()})
              .eq('id', events.first['id'] as String);
        }
      }
      _note.clear();
      setState(() => _nextStatus = null);
      ref.invalidate(issueByIdProvider(widget.id));
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  String _dbStatus(IssueStatus s) => switch (s) {
        IssueStatus.underReview => 'under_review',
        IssueStatus.assigned => 'assigned',
        IssueStatus.inProgress => 'in_progress',
        IssueStatus.resolved => 'resolved',
        IssueStatus.closed => 'closed',
        _ => 'reported',
      };

  @override
  Widget build(BuildContext context) {
    final issueAsync = ref.watch(issueByIdProvider(widget.id));
    final role = ref.watch(myProfileProvider).value?.role;

    return Scaffold(
      appBar: AppBar(title: const Text('Issue')),
      body: issueAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (issue) {
          if (issue == null) return const Center(child: Text('Not found'));
          final transitions = _officialTransitions[issue.status] ?? [];
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(issue.title, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                Chip(label: Text(_statusLabel[issue.status] ?? issue.status.name)),
                Chip(label: Text('Severity ${issue.severity}')),
                Chip(label: Text('${issue.supportCount} supports')),
                if (issue.locality != null) Chip(label: Text(issue.locality!)),
              ]),
              const SizedBox(height: 16),
              Text(issue.description),
              const SizedBox(height: 24),

              // Citizen: support button
              if (role == UserRole.citizen)
                FilledButton.icon(
                  onPressed: _toggling ? null : _toggleSupport,
                  icon: const Icon(Icons.thumb_up_alt_outlined),
                  label: Text(_toggling ? 'Working…' : 'Support this report'),
                ),

              // Official: status update panel
              if (role == UserRole.official && transitions.isNotEmpty) ...[
                const Divider(height: 32),
                Text('Update status', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                DropdownButtonFormField<IssueStatus>(
                  value: _nextStatus,
                  decoration: const InputDecoration(
                    labelText: 'Move to', border: OutlineInputBorder()),
                  items: [
                    for (final s in transitions)
                      DropdownMenuItem(value: s, child: Text(_statusLabel[s] ?? s.name)),
                  ],
                  onChanged: (v) => setState(() => _nextStatus = v),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _note,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Note (optional)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: (_nextStatus == null || _updating)
                      ? null
                      : () => _updateStatus(_nextStatus!),
                  child: _updating
                      ? const CircularProgressIndicator()
                      : const Text('Save update'),
                ),
              ],

              // Status history
              const Divider(height: 32),
              Text('History', style: Theme.of(context).textTheme.titleMedium),
              _StatusHistory(issueId: widget.id),
            ],
          );
        },
      ),
    );
  }
}

class _StatusHistory extends ConsumerWidget {
  const _StatusHistory({required this.issueId});
  final String issueId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventsAsync = ref.watch(issueStatusEventsProvider(issueId));
    return eventsAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Text('$e'),
      data: (events) => Column(
        children: [
          for (final e in events)
            ListTile(
              dense: true,
              leading: const Icon(Icons.arrow_forward, size: 16),
              title: Text(e['to_status'] as String? ?? ''),
              subtitle: e['note'] != null ? Text(e['note'] as String) : null,
              trailing: Text(
                _formatDate(e['created_at'] as String?),
                style: const TextStyle(fontSize: 11),
              ),
            ),
        ],
      ),
    );
  }

  String _formatDate(String? iso) {
    if (iso == null) return '';
    final d = DateTime.tryParse(iso)?.toLocal();
    if (d == null) return '';
    return '${d.day}/${d.month} ${d.hour}:${d.minute.toString().padLeft(2, '0')}';
  }
}
