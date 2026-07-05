class CivicEvent {
  CivicEvent({
    required this.id,
    required this.title,
    required this.description,
    required this.startsAt,
    required this.endsAt,
    this.category,
    this.locality,
    this.capacity,
    this.organizerName,
    this.registered = false,
    this.registeredAsVolunteer = false,
  });

  final String id;
  final String title;
  final String description;
  final String? category;
  final String? locality;
  final DateTime startsAt;
  final DateTime endsAt;
  final int? capacity;
  final String? organizerName;
  final bool registered;
  final bool registeredAsVolunteer;

  factory CivicEvent.fromRow(Map<String, dynamic> r) => CivicEvent(
        id: r['id'] as String,
        title: r['title'] as String? ?? '',
        description: r['description'] as String? ?? '',
        category: r['category'] as String?,
        locality: r['locality'] as String?,
        startsAt: DateTime.parse(r['starts_at'] as String),
        endsAt: DateTime.parse(r['ends_at'] as String),
        capacity: r['capacity'] as int?,
        organizerName: (r['organizer'] as Map?)?['full_name'] as String?,
      );
}
