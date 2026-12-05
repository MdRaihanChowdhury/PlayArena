import 'package:flutter_test/flutter_test.dart';
import 'package:playarena/features/turf/domain/entities/turf.dart';

void main() {
  group('Turf Model Tests', () {
    test('Turf should correctly convert to Map', () {
      const turf = Turf(
        id: 'turf001',
        ownerId: 'owner001',
        name: 'PlayArena Sports Zone',
        address: 'Road 12, Banani',
        city: 'Dhaka',
        description: 'A premium sports facility.',
        sports: ['Football', 'Cricket'],
        amenities: ['Parking', 'Washroom'],
        images: [],
        pricePerHour: 1500,
        openingTime: '08:00',
        closingTime: '23:00',
        status: 'pending',
      );

      final map = turf.toMap();

      expect(map['name'], 'PlayArena Sports Zone');
      expect(map['ownerId'], 'owner001');
      expect(map['city'], 'Dhaka');
      expect(map['pricePerHour'], 1500);
      expect(map['status'], 'pending');
      expect(map['sports'], ['Football', 'Cricket']);
    });

    test('Turf should correctly convert from Map', () {
      final map = {
        'ownerId': 'owner001',
        'name': 'PlayArena Sports Zone',
        'address': 'Road 12, Banani',
        'city': 'Dhaka',
        'description': 'A premium sports facility.',
        'sports': ['Football', 'Cricket'],
        'amenities': ['Parking', 'Washroom'],
        'images': [],
        'pricePerHour': 1500,
        'openingTime': '08:00',
        'closingTime': '23:00',
        'status': 'approved',
      };

      final turf = Turf.fromMap(map, 'turf001');

      expect(turf.id, 'turf001');
      expect(turf.name, 'PlayArena Sports Zone');
      expect(turf.pricePerHour, 1500);
      expect(turf.status, 'approved');
      expect(turf.sports.length, 2);
    });
  });
}
