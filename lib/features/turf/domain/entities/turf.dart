import 'package:cloud_firestore/cloud_firestore.dart';

class Turf {
  final String id;
  final String ownerId;
  final String name;
  final String address;
  final String city;
  final String description;
  final List<String> sports;
  final List<String> amenities;
  final List<String> images;
  final String locationUrl;
  final int pricePerHour;
  final String openingTime;
  final String closingTime;
  final int slotDurationHours;
  final List<int> closedDays;
  final String status;
  final DateTime? createdAt;

  const Turf({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.address,
    required this.city,
    required this.description,
    required this.sports,
    required this.amenities,
    required this.images,
    this.locationUrl = '',
    required this.pricePerHour,
    required this.openingTime,
    required this.closingTime,
    this.slotDurationHours = 1,
    this.closedDays = const [],
    required this.status,
    this.createdAt,
  });

  factory Turf.fromMap(Map<String, dynamic> map, String documentId) {
    final timestamp = map['createdAt'];

    DateTime? parsedCreatedAt;
    if (timestamp is Timestamp) {
      parsedCreatedAt = timestamp.toDate();
    } else if (timestamp is DateTime) {
      parsedCreatedAt = timestamp;
    } else if (timestamp is String) {
      parsedCreatedAt = DateTime.tryParse(timestamp);
    }

    return Turf(
      id: documentId,
      ownerId: map['ownerId']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      address: map['address']?.toString() ?? '',
      city: map['city']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      sports: List<String>.from(map['sports'] ?? []),
      amenities: List<String>.from(map['amenities'] ?? []),
      images: List<String>.from(map['images'] ?? []),
      locationUrl: map['locationUrl']?.toString() ?? '',
      pricePerHour: (map['pricePerHour'] as num?)?.toInt() ?? 0,
      openingTime: map['openingTime']?.toString() ?? '09:00',
      closingTime: map['closingTime']?.toString() ?? '22:00',
      slotDurationHours:
      (map['slotDurationHours'] as num?)?.toInt() ?? 1,
      closedDays: (map['closedDays'] as List<dynamic>? ?? [])
          .map((day) => (day as num).toInt())
          .toList(),
      status: map['status']?.toString() ?? 'pending',
      createdAt: parsedCreatedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'ownerId': ownerId,
      'name': name,
      'address': address,
      'city': city,
      'description': description,
      'sports': sports,
      'amenities': amenities,
      'images': images,
      'locationUrl': locationUrl,
      'pricePerHour': pricePerHour,
      'openingTime': openingTime,
      'closingTime': closingTime,
      'slotDurationHours': slotDurationHours,
      'closedDays': closedDays,
      'status': status,
    };
  }
}
