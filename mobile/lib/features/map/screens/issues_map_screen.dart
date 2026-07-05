import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../providers/map_providers.dart';

// OpenStreetMap raster style — no API key required.
const _osmStyle = <String, dynamic>{
  'version': 8,
  'sources': {
    'osm': {
      'type': 'raster',
      'tiles': ['https://tile.openstreetmap.org/{z}/{x}/{y}.png'],
      'tileSize': 256,
      'attribution': '&copy; OpenStreetMap contributors',
    },
  },
  'layers': [
    {'id': 'osm', 'type': 'raster', 'source': 'osm'},
  ],
};

class IssuesMapScreen extends ConsumerStatefulWidget {
  const IssuesMapScreen({super.key});
  @override
  ConsumerState<IssuesMapScreen> createState() => _IssuesMapScreenState();
}

class _IssuesMapScreenState extends ConsumerState<IssuesMapScreen> {
  MapLibreMapController? _map;
  final Map<String, String> _symbolToIssue = {};

  Future<void> _renderIssues() async {
    final map = _map;
    if (map == null) return;
    final points = await ref.read(mapIssuesProvider.future);
    await map.clearSymbols();
    _symbolToIssue.clear();
    for (final p in points) {
      final s = await map.addSymbol(SymbolOptions(
        geometry: LatLng(p.lat, p.lon),
        iconImage: 'marker-15',
        iconSize: 1.6,
        textField: p.title,
        textOffset: const Offset(0, 1.4),
        textSize: 11,
      ));
      _symbolToIssue[s.id] = p.id;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(mapIssuesProvider, (_, __) => _renderIssues());
    return Scaffold(
      appBar: AppBar(
        title: const Text('Community map'),
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: () => _openFilters(context),
          ),
        ],
      ),
      body: Stack(children: [
        MapLibreMap(
          styleString: _osmStyleJson(),
          initialCameraPosition: const CameraPosition(
            target: LatLng(17.385, 78.4867),
            zoom: 11,
          ),
          myLocationEnabled: true,
          onMapCreated: (c) {
            _map = c;
            c.onSymbolTapped.add((s) {
              final id = _symbolToIssue[s.id];
              if (id != null) context.go('/issues/$id');
            });
          },
          onStyleLoadedCallback: _renderIssues,
        ),
      ]),
    );
  }

  void _openFilters(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Consumer(builder: (ctx, ref, _) {
        final f = ref.watch(mapFiltersProvider);
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Filters', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            DropdownButtonFormField<String?>(
              initialValue: f.status,
              decoration: const InputDecoration(labelText: 'Status'),
              items: const [
                DropdownMenuItem(value: null, child: Text('All')),
                DropdownMenuItem(value: 'reported', child: Text('Reported')),
                DropdownMenuItem(value: 'under_review', child: Text('Under review')),
                DropdownMenuItem(value: 'assigned', child: Text('Assigned')),
                DropdownMenuItem(value: 'in_progress', child: Text('In progress')),
                DropdownMenuItem(value: 'resolved', child: Text('Resolved')),
              ],
              onChanged: (v) => ref.read(mapFiltersProvider.notifier).state =
                  MapFilters(status: v, categorySlug: f.categorySlug, minSeverity: f.minSeverity),
            ),
            const SizedBox(height: 12),
            Row(children: [
              const Text('Min severity'),
              Expanded(
                child: Slider(
                  value: f.minSeverity.toDouble(),
                  min: 1, max: 5, divisions: 4, label: '${f.minSeverity}',
                  onChanged: (v) => ref.read(mapFiltersProvider.notifier).state =
                      MapFilters(status: f.status, categorySlug: f.categorySlug, minSeverity: v.round()),
                ),
              ),
              Text('${f.minSeverity}'),
            ]),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Done'),
            ),
          ]),
        );
      }),
    );
  }
}

String _osmStyleJson() {
  // MapLibreMap requires a stringified style; keep it here so callers don't
  // have to hand-encode a static blob.
  return '{"version":8,"sources":{"osm":{"type":"raster",'
      '"tiles":["https://tile.openstreetmap.org/{z}/{x}/{y}.png"],'
      '"tileSize":256,"attribution":"&copy; OpenStreetMap contributors"}},'
      '"layers":[{"id":"osm","type":"raster","source":"osm"}]}';
}

// Kept as a reference for platform migrations that expect a Map rather than JSON string.
// ignore: unused_element
Map<String, dynamic> _osmStyleMap() => _osmStyle;
