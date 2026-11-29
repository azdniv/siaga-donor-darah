/// Lokasi donor darah (PMI, rumah sakit, atau lainnya) yang dikelola admin.
class DonationSite {
  final int id;
  final String name;
  final String kind; // pmi, hospital, other
  final String address;
  final double latitude;
  final double longitude;
  final String? phone;
  final String? hours;
  final double? distanceKm;

  const DonationSite({
    required this.id,
    required this.name,
    required this.kind,
    required this.address,
    required this.latitude,
    required this.longitude,
    this.phone,
    this.hours,
    this.distanceKm,
  });

  factory DonationSite.fromJson(Map<String, dynamic> j) => DonationSite(
        id: j['id'] as int,
        name: j['name'] as String,
        kind: j['kind'] as String,
        address: j['address'] as String,
        latitude: (j['latitude'] as num).toDouble(),
        longitude: (j['longitude'] as num).toDouble(),
        phone: j['phone'] as String?,
        hours: j['hours'] as String?,
        distanceKm: (j['distance_km'] as num?)?.toDouble(),
      );
}

class EventAttendee {
  final int id;
  final String name;

  const EventAttendee(this.id, this.name);
}

/// Acara donor darah dengan pendaftaran peserta.
class DonorEvent {
  final int id;
  final String title;
  final String? description;
  final int? siteId;
  final String locationName;
  final String? address;
  final double latitude;
  final double longitude;
  final DateTime startsAt;
  final DateTime endsAt;
  final String? organizer;
  final int? quota;
  final String status; // active, cancelled
  final int goingCount;
  final bool iAmGoing;
  final bool isFull;
  final double? distanceKm;

  /// Hanya diisi untuk admin.
  final List<EventAttendee>? attendees;

  const DonorEvent({
    required this.id,
    required this.title,
    required this.locationName,
    required this.latitude,
    required this.longitude,
    required this.startsAt,
    required this.endsAt,
    required this.status,
    required this.goingCount,
    required this.iAmGoing,
    required this.isFull,
    this.description,
    this.siteId,
    this.address,
    this.organizer,
    this.quota,
    this.distanceKm,
    this.attendees,
  });

  bool get isCancelled => status == 'cancelled';
  bool get isOver => endsAt.isBefore(DateTime.now());
  bool get isOngoing =>
      !isCancelled && !isOver && !startsAt.isAfter(DateTime.now());

  /// Bisa didaftari: aktif, belum selesai, dan kuota belum penuh.
  bool get canJoin => !isCancelled && !isOver && !isFull;

  factory DonorEvent.fromJson(Map<String, dynamic> j) {
    final raw = j['attendees'];
    return DonorEvent(
      id: j['id'] as int,
      title: j['title'] as String,
      description: j['description'] as String?,
      siteId: j['site_id'] as int?,
      locationName: j['location_name'] as String,
      address: j['address'] as String?,
      latitude: (j['latitude'] as num).toDouble(),
      longitude: (j['longitude'] as num).toDouble(),
      startsAt: DateTime.parse(j['starts_at'] as String),
      endsAt: DateTime.parse(j['ends_at'] as String),
      organizer: j['organizer'] as String?,
      quota: (j['quota'] as num?)?.toInt(),
      status: j['status'] as String,
      goingCount: (j['going_count'] as num).toInt(),
      iAmGoing: j['i_am_going'] == true,
      isFull: j['is_full'] == true,
      distanceKm: (j['distance_km'] as num?)?.toDouble(),
      attendees: raw is List
          ? raw
              .map((e) => EventAttendee(
                  (e as Map<String, dynamic>)['id'] as int, e['name'] as String))
              .toList()
          : null,
    );
  }
}
