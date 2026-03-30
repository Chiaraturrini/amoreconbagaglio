import 'package:hive_flutter/hive_flutter.dart';

import 'gallery_constants.dart';

const String kMeetingWindowFromKey = 'meeting_window_from_v1';
const String kMeetingWindowToKey = 'meeting_window_to_v1';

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

Future<({DateTime? from, DateTime? to})> loadMeetingWindow() async {
  final Box<dynamic> box = Hive.box<dynamic>(kSettingsBoxName);
  final int? fromMs = _readMs(box.get(kMeetingWindowFromKey));
  final int? toMs = _readMs(box.get(kMeetingWindowToKey));
  return (
    from: fromMs != null ? DateTime.fromMillisecondsSinceEpoch(fromMs) : null,
    to: toMs != null ? DateTime.fromMillisecondsSinceEpoch(toMs) : null,
  );
}

Future<void> saveMeetingStart(DateTime from) async {
  final Box<dynamic> box = Hive.box<dynamic>(kSettingsBoxName);
  await box.put(kMeetingWindowFromKey, from.millisecondsSinceEpoch);
  await box.delete(kMeetingWindowToKey);
}

Future<void> saveMeetingEnd(DateTime to) async {
  final Box<dynamic> box = Hive.box<dynamic>(kSettingsBoxName);
  await box.put(kMeetingWindowToKey, to.millisecondsSinceEpoch);
}

Future<void> clearMeetingWindow() async {
  final Box<dynamic> box = Hive.box<dynamic>(kSettingsBoxName);
  await box.delete(kMeetingWindowFromKey);
  await box.delete(kMeetingWindowToKey);
}
