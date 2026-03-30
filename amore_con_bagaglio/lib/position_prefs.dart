import 'package:hive_flutter/hive_flutter.dart';

import 'gallery_constants.dart';

const String kSharePosLatKey = 'share_pos_lat_v1';
const String kSharePosLngKey = 'share_pos_lng_v1';
const String kSharePosAtKey = 'share_pos_at_ms_v1';

const Duration kSharePositionValidity = Duration(minutes: 30);

double? _readDouble(Object? v) {
  if (v == null) {
    return null;
  }
  if (v is double) {
    return v;
  }
  if (v is int) {
    return v.toDouble();
  }
  return null;
}

int? _readMs(Object? v) {
  if (v == null) {
    return null;
  }
  if (v is int) {
    return v;
  }
  if (v is double) {
    return v.toInt();
  }
  return null;
}

Future<({double lat, double lng, DateTime savedAt})?> loadSharePosition() async {
  final Box<dynamic> box = Hive.box<dynamic>(kSettingsBoxName);
  final double? lat = _readDouble(box.get(kSharePosLatKey));
  final double? lng = _readDouble(box.get(kSharePosLngKey));
  final int? at = _readMs(box.get(kSharePosAtKey));
  if (lat == null || lng == null || at == null) {
    return null;
  }
  return (
    lat: lat,
    lng: lng,
    savedAt: DateTime.fromMillisecondsSinceEpoch(at),
  );
}

bool sharePositionIsValid(DateTime savedAt) {
  return DateTime.now().difference(savedAt) < kSharePositionValidity;
}

Future<void> saveSharePosition(double lat, double lng) async {
  final Box<dynamic> box = Hive.box<dynamic>(kSettingsBoxName);
  final int now = DateTime.now().millisecondsSinceEpoch;
  await box.put(kSharePosLatKey, lat);
  await box.put(kSharePosLngKey, lng);
  await box.put(kSharePosAtKey, now);
}

Future<void> clearSharePosition() async {
  final Box<dynamic> box = Hive.box<dynamic>(kSettingsBoxName);
  await box.delete(kSharePosLatKey);
  await box.delete(kSharePosLngKey);
  await box.delete(kSharePosAtKey);
}
