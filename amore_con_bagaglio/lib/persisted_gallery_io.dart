import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

Database? _db;

Future<Database> _database() async {
  if (_db != null) {
    return _db!;
  }
  final String dir = await getDatabasesPath();
  final String filePath = p.join(dir, 'amore_gallery.db');
  _db = await openDatabase(
    filePath,
    version: 1,
    onCreate: (Database db, int version) async {
      await db.execute(
        'CREATE TABLE gallery_images (id INTEGER PRIMARY KEY AUTOINCREMENT, data BLOB NOT NULL)',
      );
    },
  );
  return _db!;
}

Future<List<Uint8List>> loadPersistedGallery() async {
  final Database db = await _database();
  final List<Map<String, Object?>> rows = await db.query(
    'gallery_images',
    orderBy: 'id ASC',
  );
  final List<Uint8List> out = <Uint8List>[];
  for (final Map<String, Object?> row in rows) {
    final Object? raw = row['data'];
    if (raw is Uint8List) {
      out.add(raw);
    } else if (raw is List<int>) {
      out.add(Uint8List.fromList(raw));
    }
  }
  return out;
}

Future<void> persistGalleryImage(Uint8List bytes) async {
  final Database db = await _database();
  await db.insert(
    'gallery_images',
    <String, Object?>{'data': bytes},
  );
}
