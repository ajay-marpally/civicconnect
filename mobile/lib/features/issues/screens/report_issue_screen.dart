import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show FileOptions;

import '../../../core/supabase/client.dart';
import '../models/issue_category.dart';
import '../providers/categories_provider.dart';
import '../services/classify_service.dart';

class ReportIssueScreen extends ConsumerStatefulWidget {
  const ReportIssueScreen({super.key});
  @override
  ConsumerState<ReportIssueScreen> createState() => _ReportIssueScreenState();
}

enum _Step { pickImage, classifying, review, submitting }

class _ReportIssueScreenState extends ConsumerState<ReportIssueScreen> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  int _severity = 3;
  bool _anonymous = false;
  String? _imagePath;
  String? _storagePath;
  Position? _gps;
  ClassificationResult? _classification;
  IssueCategory? _selectedCategory;
  _Step _step = _Step.pickImage;
  String? _error;

  Future<void> _pickAndClassify(ImageSource source) async {
    setState(() { _error = null; });
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: source, imageQuality: 85, maxWidth: 1920,
    );
    if (picked == null) return;
    setState(() { _imagePath = picked.path; _step = _Step.classifying; });

    try {
      final gps = await _fetchGps();
      final sb = ref.read(supabaseProvider);
      final uid = sb.auth.currentUser!.id;
      final fileName = '$uid/${DateTime.now().millisecondsSinceEpoch}.jpg';
      await sb.storage.from('issues').upload(
        fileName,
        File(picked.path),
        fileOptions: const FileOptions(contentType: 'image/jpeg'),
      );
      final publicUrl = sb.storage.from('issues').getPublicUrl(fileName);

      final result = await ClassifyService(sb).classify(
        imageUrl: publicUrl,
        latitude: gps.latitude,
        longitude: gps.longitude,
      );

      final categories = await ref.read(issueCategoriesProvider.future);
      final suggested = categories.firstWhere(
        (c) => c.slug == result.categorySlug,
        orElse: () => categories.firstWhere((c) => c.slug == 'other'),
      );

      setState(() {
        _storagePath = fileName;
        _gps = gps;
        _classification = result;
        _selectedCategory = suggested;
        _step = _Step.review;
      });
    } catch (e) {
      setState(() { _error = 'Classification failed: $e'; _step = _Step.pickImage; });
    }
  }

  Future<Position> _fetchGps() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      throw Exception('Location permission required to report an issue.');
    }
    return Geolocator.getCurrentPosition();
  }

  Future<void> _supportExisting(String issueId) async {
    final sb = ref.read(supabaseProvider);
    await sb.rpc('toggle_issue_support', params: {'p_issue_id': issueId});
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Thanks — you supported the existing report.')),
    );
    context.go('/issues/$issueId');
  }

  Future<void> _submit() async {
    if (_selectedCategory == null || _gps == null || _classification == null) return;
    setState(() { _step = _Step.submitting; _error = null; });
    try {
      final sb = ref.read(supabaseProvider);
      final uid = sb.auth.currentUser!.id;
      final row = await sb.from('issues').insert({
        'reporter_id': uid,
        'is_anonymous': _anonymous,
        'title': _title.text.trim(),
        'description': _description.text.trim(),
        'category_id': _selectedCategory!.id,
        'severity': _severity,
        // PostGIS geography accepts WKT via a text cast in PostgREST.
        'location': 'SRID=4326;POINT(${_gps!.longitude} ${_gps!.latitude})',
        'image_embedding': _classification!.embedding,
        'ai_suggested_category_id': _selectedCategory!.id,
        'ai_confidence': _classification!.confidence,
        'ai_is_civic_issue': _classification!.isCivicIssue,
      }).select().single();

      await sb.from('issue_images').insert({
        'issue_id': row['id'],
        'storage_path': _storagePath,
        'uploaded_by': uid,
      });

      if (!mounted) return;
      context.go('/issues/${row['id']}');
    } catch (e) {
      setState(() { _error = '$e'; _step = _Step.review; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Report an issue')),
      body: switch (_step) {
        _Step.pickImage => _buildPick(),
        _Step.classifying => _buildBusy('Analysing photo...'),
        _Step.submitting => _buildBusy('Submitting...'),
        _Step.review => _buildReview(),
      },
    );
  }

  Widget _buildBusy(String label) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 16),
          Text(label),
        ]),
      );

  Widget _buildPick() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.report_problem_outlined, size: 64),
            const SizedBox(height: 12),
            const Text('Start by capturing a photo of the issue.',
              textAlign: TextAlign.center),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () => _pickAndClassify(ImageSource.camera),
              icon: const Icon(Icons.camera_alt),
              label: const Text('Take photo'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => _pickAndClassify(ImageSource.gallery),
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Choose from gallery'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 16),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
          ]),
        ),
      );

  Widget _buildReview() {
    final cats = ref.watch(issueCategoriesProvider);
    final dupes = _classification?.duplicates ?? [];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_imagePath != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(File(_imagePath!), height: 220, fit: BoxFit.cover),
          ),
        const SizedBox(height: 16),
        if (dupes.isNotEmpty) ...[
          Card(
            color: Colors.amber.shade50,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Similar reports nearby',
                  style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                for (final d in dupes)
                  ListTile(
                    dense: true,
                    title: Text(d.title),
                    subtitle: Text('${d.distanceM.toStringAsFixed(0)} m • '
                        '${(d.similarity * 100).toStringAsFixed(0)}% match • '
                        '${d.supportCount} supports'),
                    trailing: TextButton(
                      onPressed: () => _supportExisting(d.id),
                      child: const Text('Support'),
                    ),
                  ),
                const Text('Or file a new report:', style: TextStyle(fontSize: 12)),
              ]),
            ),
          ),
          const SizedBox(height: 12),
        ],
        TextField(
          controller: _title,
          decoration: const InputDecoration(labelText: 'Title', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _description,
          maxLines: 4,
          decoration: const InputDecoration(labelText: 'Description', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        cats.when(
          loading: () => const LinearProgressIndicator(),
          error: (e, _) => Text('$e'),
          data: (list) => DropdownButtonFormField<IssueCategory>(
            initialValue: _selectedCategory,
            decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder()),
            items: [
              for (final c in list)
                DropdownMenuItem(value: c, child: Text(c.name)),
            ],
            onChanged: (v) => setState(() => _selectedCategory = v),
          ),
        ),
        const SizedBox(height: 12),
        Row(children: [
          const Text('Severity'),
          Expanded(
            child: Slider(
              value: _severity.toDouble(),
              min: 1, max: 5, divisions: 4,
              label: '$_severity',
              onChanged: (v) => setState(() => _severity = v.round()),
            ),
          ),
          Text('$_severity'),
        ]),
        SwitchListTile(
          value: _anonymous,
          onChanged: (v) => setState(() => _anonymous = v),
          title: const Text('Report anonymously'),
          subtitle: const Text('Your name will be hidden from public views.'),
        ),
        if (_classification != null)
          Text('AI: ${_classification!.reason}',
            style: TextStyle(color: Colors.grey.shade700)),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: const TextStyle(color: Colors.red)),
        ],
        const SizedBox(height: 24),
        FilledButton(onPressed: _submit, child: const Text('Submit report')),
      ],
    );
  }
}
