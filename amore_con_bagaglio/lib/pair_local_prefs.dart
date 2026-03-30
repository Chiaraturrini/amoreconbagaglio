import 'package:hive_flutter/hive_flutter.dart';

import 'gallery_constants.dart';

const String kPairDocIdKey = 'pair_doc_id_v1';

Future<String?> loadPairDocId() async {
  final Object? v = Hive.box<dynamic>(kSettingsBoxName).get(kPairDocIdKey);
  if (v == null) {
    return null;
  }
  final String s = v.toString().trim();
  return s.isEmpty ? null : s;
}

Future<void> savePairDocId(String id) async {
  await Hive.box<dynamic>(kSettingsBoxName).put(kPairDocIdKey, id.trim());
}

Future<void> clearPairDocId() async {
  await Hive.box<dynamic>(kSettingsBoxName).delete(kPairDocIdKey);
}
