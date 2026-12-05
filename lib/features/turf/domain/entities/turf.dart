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
  final int pricePerHour;
  final String openingTime;
  final String closingTime;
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
    required this.pricePerHour,
    required this.openingTime,
    required this.closingTime,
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
      ownerId: map['ownerId'] ?? '',
      name: map['name'] ?? '',
      address: map['address'] ?? '',
      city: map['city'] ?? '',
      description: map['description'] ?? '',
      sports: List<String>.from(map['sports'] ?? []),
      amenities: List<String>.from(map['amenities'] ?? []),
      images: List<String>.from(map['images'] ?? []),
      pricePerHour: (map['pricePerHour'] as num?)?.toInt() ?? 0,
      openingTime: map['openingTime'] ?? '',
      closingTime: map['closingTime'] ?? '',
      status: map['status'] ?? 'pending',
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
      'pricePerHour': pricePerHour,
      'openingTime': openingTime,
      'closingTime': closingTime,
      'status': status,
    };
  }
}
