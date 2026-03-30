import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';

import 'gallery_constants.dart';

const String kFilmsKey = 'films_entries_v2';
const String kFilmsKeyLegacy = 'films_titles_v1';
const String kFilmChatKey = 'films_chat_v1';

class FilmEntry {
  FilmEntry({
    required this.title,
    this.ratingAlex = 0,
    this.ratingChiara = 0,
  });

  final String title;
  final int ratingAlex;
  final int ratingChiara;

  static int _clampStars(Object? r) {
    if (r is int) {
      return r.clamp(0, 5);
    }
    if (r is num) {
      return r.toInt().clamp(0, 5);
    }
    return 0;
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'title': title,
      'rating_alex': ratingAlex.clamp(0, 5),
      'rating_chiara': ratingChiara.clamp(0, 5),
    };
  }

  static FilmEntry fromMap(Map<dynamic, dynamic> m) {
    final Object? t = m['title'];
    int alex = _clampStars(m['rating_alex']);
    int chiara = _clampStars(m['rating_chiara']);
    if (alex == 0 && chiara == 0 && m.containsKey('rating')) {
      final int legacy = _clampStars(m['rating']);
      alex = legacy;
      chiara = legacy;
    }
    return FilmEntry(
      title: t?.toString() ?? '',
      ratingAlex: alex,
      ratingChiara: chiara,
    );
  }
}

List<FilmEntry> _decodeFilmsRaw(Object? raw) {
  if (raw == null) {
    return <FilmEntry>[];
  }
  final Iterable<Object?> items;
  try {
    items = List<Object?>.from(raw as Iterable<dynamic>);
  } catch (_) {
    return <FilmEntry>[];
  }
  final List<FilmEntry> out = <FilmEntry>[];
  for (final Object? item in items) {
    out.add(_decodeFilmItem(item));
  }
  return out;
}

FilmEntry _decodeFilmItem(Object? e) {
  if (e == null) {
    return FilmEntry(title: '');
  }
  if (e is Map) {
    try {
      return FilmEntry.fromMap(Map<dynamic, dynamic>.from(e));
    } catch (_) {
      return FilmEntry(title: e.toString());
    }
  }
  final String s = e.toString();
  if (s.startsWith('{')) {
    try {
      final Map<String, dynamic> m = jsonDecode(s) as Map<String, dynamic>;
      return FilmEntry.fromMap(Map<dynamic, dynamic>.from(m));
    } catch (_) {
      return FilmEntry(title: s);
    }
  }
  return FilmEntry(title: s);
}

Future<List<FilmEntry>> loadFilms() async {
  final Box<dynamic> box = Hive.box<dynamic>(kSettingsBoxName);
  Object? raw = box.get(kFilmsKey);
  if (raw == null) {
    final Object? legacy = box.get(kFilmsKeyLegacy);
    if (legacy != null) {
      final List<FilmEntry> migrated = _decodeFilmsRaw(legacy);
      await saveFilms(migrated);
      await box.delete(kFilmsKeyLegacy);
      return List<FilmEntry>.from(migrated);
    }
    return <FilmEntry>[];
  }
  return List<FilmEntry>.from(_decodeFilmsRaw(raw));
}

Future<void> saveFilms(List<FilmEntry> films) async {
  final Box<dynamic> box = Hive.box<dynamic>(kSettingsBoxName);
  final List<Map<String, dynamic>> encoded = films
      .map((FilmEntry e) => Map<String, dynamic>.from(e.toMap()))
      .toList();
  await box.put(kFilmsKey, encoded);
  await box.delete(kFilmsKeyLegacy);
}

class FilmChatLine {
  FilmChatLine({required this.at, required this.text});

  final DateTime at;
  final String text;

  String toJsonString() {
    return jsonEncode(<String, dynamic>{
      't': at.millisecondsSinceEpoch,
      'm': text,
    });
  }

  static FilmChatLine? fromJsonString(String s) {
    try {
      final Map<String, dynamic> o = jsonDecode(s) as Map<String, dynamic>;
      final int? t = o['t'] as int?;
      final String? m = o['m'] as String?;
      if (t == null || m == null) {
        return null;
      }
      return FilmChatLine(
        at: DateTime.fromMillisecondsSinceEpoch(t),
        text: m,
      );
    } catch (_) {
      return null;
    }
  }
}

Future<List<FilmChatLine>> loadFilmChat() async {
  final Box<dynamic> box = Hive.box<dynamic>(kSettingsBoxName);
  final Object? raw = box.get(kFilmChatKey);
  if (raw is! List) {
    return <FilmChatLine>[];
  }
  final List<FilmChatLine> out = <FilmChatLine>[];
  for (final dynamic e in List<Object?>.from(raw as Iterable<dynamic>)) {
    final FilmChatLine? line = FilmChatLine.fromJsonString(e.toString());
    if (line != null) {
      out.add(line);
    }
  }
  return out;
}

Future<void> saveFilmChat(List<FilmChatLine> lines) async {
  final Box<dynamic> box = Hive.box<dynamic>(kSettingsBoxName);
  await box.put(
    kFilmChatKey,
    lines.map((FilmChatLine e) => e.toJsonString()).toList(),
  );
}
