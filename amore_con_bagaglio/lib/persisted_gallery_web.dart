import 'dart:typed_data';

import 'package:hive_flutter/hive_flutter.dart';

import 'gallery_constants.dart';

Future<List<Uint8List>> loadPersistedGallery() async {
  final Box<dynamic> box = Hive.box<dynamic>(kGalleryBoxName);
  final List<int> keys = box.keys.cast<int>().toList()..sort();
  final List<Uint8List> out = <Uint8List>[];
  for (final int k in keys) {
    final Object? raw = box.get(k);
    if (raw is List) {
      out.add(Uint8List.fromList(List<int>.from(raw)));
    }
  }
  return out;
}

Future<void> persistGalleryImage(Uint8List bytes) async {
  final Box<dynamic> box = Hive.box<dynamic>(kGalleryBoxName);
  await box.add(bytes.toList());
}
