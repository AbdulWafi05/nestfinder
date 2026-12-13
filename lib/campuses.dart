// Campuses the map and "distance from campus" are centred on.
// The student picks theirs in Profile > Edit profile (profiles.campus stores
// the campus NAME below). Coordinates are approximate campus centres - adjust
// them here if a pin looks off.
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import 'auth_service.dart' show AuthException;
import 'profile_service.dart';

class Campus {
  final String name; // saved in profiles.campus
  final String short; // used in labels, e.g. "Distance from UTHM"
  final String region;
  final LatLng point;
  const Campus(this.name, this.short, this.region, this.point);
}

const kDefaultCampus = Campus(
  'UTHM Parit Raja',
  'UTHM',
  'Johor',
  LatLng(1.8530, 103.0860),
);

const kCampuses = <Campus>[
  kDefaultCampus,
  Campus('UTHM Pagoh', 'UTHM Pagoh', 'Johor', LatLng(2.1486, 102.7339)),
  Campus('UTM Skudai', 'UTM', 'Johor', LatLng(1.5593, 103.6381)),
  Campus('UTeM Durian Tunggal', 'UTeM', 'Melaka', LatLng(2.3090, 102.3189)),
  Campus('UM Kuala Lumpur', 'UM', 'Kuala Lumpur', LatLng(3.1209, 101.6538)),
  Campus('UPM Serdang', 'UPM', 'Selangor', LatLng(2.9936, 101.7068)),
  Campus('UKM Bangi', 'UKM', 'Selangor', LatLng(2.9277, 101.7811)),
  Campus('UiTM Shah Alam', 'UiTM', 'Selangor', LatLng(3.0689, 101.4983)),
  Campus('UIAM Gombak', 'UIAM', 'Selangor', LatLng(3.2514, 101.7340)),
  Campus('UPSI Tanjong Malim', 'UPSI', 'Perak', LatLng(3.6870, 101.5240)),
  Campus('UTP Seri Iskandar', 'UTP', 'Perak', LatLng(4.3837, 100.9696)),
  Campus('UTAR Kampar', 'UTAR', 'Perak', LatLng(4.3380, 101.1430)),
  Campus('USM Penang', 'USM', 'Pulau Pinang', LatLng(5.3561, 100.3018)),
  Campus('UniMAP Pauh Putra', 'UniMAP', 'Perlis', LatLng(6.4604, 100.2734)),
  Campus('UUM Sintok', 'UUM', 'Kedah', LatLng(6.4608, 100.5047)),
  Campus('UMP Gambang', 'UMP', 'Pahang', LatLng(3.5436, 103.4278)),
  Campus('UMT Kuala Nerus', 'UMT', 'Terengganu', LatLng(5.4068, 103.0888)),
  Campus('UniSZA Gong Badak', 'UniSZA', 'Terengganu', LatLng(5.3935, 103.0650)),
  Campus('UMS Kota Kinabalu', 'UMS', 'Sabah', LatLng(6.0332, 116.1182)),
  Campus('UNIMAS Kota Samarahan', 'UNIMAS', 'Sarawak', LatLng(1.4655, 110.4284)),
  Campus('Monash Malaysia', 'Monash', 'Selangor', LatLng(3.0640, 101.6000)),
  Campus('Sunway University', 'Sunway', 'Selangor', LatLng(3.0670, 101.6030)),
  Campus("Taylor's University", "Taylor's", 'Selangor', LatLng(3.0620, 101.6170)),
];

/// Campus saved under [name], or null when empty / unknown.
Campus? campusByName(String? name) {
  if (name == null || name.isEmpty) return null;
  for (final c in kCampuses) {
    if (c.name == name) return c;
  }
  return null;
}

/// The campus the signed-in student chose. Search and the map read
/// [CampusState.current]; it falls back to UTHM when nothing is chosen.
class CampusState {
  CampusState._();

  static final ValueNotifier<Campus> notifier = ValueNotifier(kDefaultCampus);
  static Campus get current => notifier.value;

  /// Re-reads the campus from the profile (call when a search screen opens, so
  /// switching accounts never keeps the previous account's campus).
  static Future<void> refresh() async {
    try {
      final p = await ProfileService.loadProfile();
      notifier.value = campusByName(p.campus) ?? kDefaultCampus;
    } on AuthException {
      // keep what we have
    }
  }

  static void set(Campus? c) => notifier.value = c ?? kDefaultCampus;
}
