import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../profile/profile_providers.dart';
import '../providers/discussions_providers.dart';

class NewDiscussionScreen extends ConsumerStatefulWidget {
  const NewDiscussionScreen({super.key});
  @override
  ConsumerState<NewDiscussionScreen> createState() => _NewDiscussionScreenState();
}

class _NewDiscussionScreenState extends ConsumerState<NewDiscussionScreen> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    setState(() { _busy = true; _error = null; });
    try {
      final me = ref.read(myProfileProvider).value;
      final id = await createDiscussion(
        ref,
        title: _title.text.trim(),
        body: _body.text.trim(),
        locality: me?.locality,
      );
      if (!mounted) return;
      ref.invalidate(discussionsListProvider);
      context.go('/discussions/$id');
    } catch (e) {
      setState(() { _error = '$e'; _busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Start a discussion')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _title,
            decoration: const InputDecoration(
              labelText: 'Title', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _body,
            maxLines: 8,
            decoration: const InputDecoration(
              labelText: "What's on your mind?", border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          if (_error != null) Text(_error!, style: const TextStyle(color: Colors.red)),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy ? const CircularProgressIndicator() : const Text('Post'),
          ),
        ],
      ),
    );
  }
}
