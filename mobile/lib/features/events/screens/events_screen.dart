import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../providers/events_providers.dart';

class EventsScreen extends ConsumerWidget {
  const EventsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final events = ref.watch(upcomingEventsProvider);
    final registered = ref.watch(myEventRegistrationsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Upcoming events')),
      body: events.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (list) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(upcomingEventsProvider);
            ref.invalidate(myEventRegistrationsProvider);
          },
          child: ListView.builder(
            itemCount: list.length,
            itemBuilder: (_, i) {
              final e = list[i];
              final isRegistered = registered.value?.contains(e.id) ?? false;
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.title, style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 4),
                      Text('${DateFormat.yMMMd().add_jm().format(e.startsAt.toLocal())}'
                          '${e.locality != null ? " • ${e.locality}" : ""}',
                          style: TextStyle(color: Colors.grey.shade600)),
                      const SizedBox(height: 8),
                      Text(e.description, maxLines: 3, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 12),
                      Row(children: [
                        if (isRegistered)
                          OutlinedButton.icon(
                            onPressed: () async {
                              await unregisterFromEvent(ref, eventId: e.id);
                              ref.invalidate(myEventRegistrationsProvider);
                            },
                            icon: const Icon(Icons.check_circle_outlined),
                            label: const Text('Registered'),
                          )
                        else ...[
                          FilledButton(
                            onPressed: () async {
                              await registerForEvent(ref, eventId: e.id, asVolunteer: false);
                              ref.invalidate(myEventRegistrationsProvider);
                            },
                            child: const Text('Attend'),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: () async {
                              await registerForEvent(ref, eventId: e.id, asVolunteer: true);
                              ref.invalidate(myEventRegistrationsProvider);
                            },
                            icon: const Icon(Icons.volunteer_activism_outlined),
                            label: const Text('Volunteer'),
                          ),
                        ],
                      ]),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
