import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'films_storage.dart';
import 'gallery_constants.dart';
import 'meetings_prefs.dart';
import 'pair_local_prefs.dart';
import 'position_prefs.dart';

class PairSync extends ChangeNotifier {
  PairSync._();
  static final PairSync instance = PairSync._();

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _sub;

  static bool get cloudReady {
    if (kIsWeb) {
      return false;
    }
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  static String generatePairId() {
    const String chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final Random r = Random.secure();
    return List<String>.generate(
      20,
      (_) => chars[r.nextInt(chars.length)],
    ).join();
  }

  Future<void> startListening() async {
    if (!cloudReady) {
      return;
    }
    final String? id = await loadPairDocId();
    if (id == null) {
      return;
    }
    await _sub?.cancel();
    _sub = FirebaseFirestore.instance
        .collection('pairs')
        .doc(id)
        .snapshots()
        .listen((DocumentSnapshot<Map<String, dynamic>> snap) async {
      await _applySnapshot(snap.data());
      notifyListeners();
    });
  }

  Future<void> stopListening() async {
    await _sub?.cancel();
    _sub = null;
  }

  int? _readIntMs(Object? v) {
    if (v is int) {
      return v;
    }
    if (v is double) {
      return v.toInt();
    }
    return null;
  }

  Future<void> _applySnapshot(Map<String, dynamic>? data) async {
    if (data == null) {
      return;
    }
    final Box<dynamic> box = Hive.box<dynamic>(kSettingsBoxName);
    final int? fromMs = _readIntMs(data['meetingFromMs']);
    if (fromMs != null) {
      await box.put(kMeetingWindowFromKey, fromMs);
    } else {
      await box.delete(kMeetingWindowFromKey);
    }
    final int? toMs = _readIntMs(data['meetingToMs']);
    if (toMs != null) {
      await box.put(kMeetingWindowToKey, toMs);
    } else {
      await box.delete(kMeetingWindowToKey);
    }

    final double? lat = _readDouble(data['shareLat']);
    final double? lng = _readDouble(data['shareLng']);
    final int? atMs = _readIntMs(data['shareAtMs']);
    if (lat != null && lng != null && atMs != null) {
      await box.put(kSharePosLatKey, lat);
      await box.put(kSharePosLngKey, lng);
      await box.put(kSharePosAtKey, atMs);
    } else {
      await box.delete(kSharePosLatKey);
      await box.delete(kSharePosLngKey);
      await box.delete(kSharePosAtKey);
    }

    final Object? filmsRaw = data['films'];
    if (filmsRaw is List<dynamic>) {
      await box.put(kFilmsKey, filmsRaw);
      await box.delete(kFilmsKeyLegacy);
    } else {
      await box.delete(kFilmsKey);
    }

    final Object? chatRaw = data['filmChat'];
    if (chatRaw is List<dynamic>) {
      await box.put(
        kFilmChatKey,
        chatRaw.map((dynamic e) => e.toString()).toList(),
      );
    } else {
      await box.delete(kFilmChatKey);
    }
  }

  double? _readDouble(Object? v) {
    if (v is double) {
      return v;
    }
    if (v is int) {
      return v.toDouble();
    }
    return null;
  }

  Future<void> pushMeetingWindow() async {
    if (!cloudReady || FirebaseAuth.instance.currentUser == null) {
      return;
    }
    final String? id = await loadPairDocId();
    if (id == null) {
      return;
    }
    final DocumentReference<Map<String, dynamic>> ref =
        FirebaseFirestore.instance.collection('pairs').doc(id);
    final ({DateTime? from, DateTime? to}) w = await loadMeetingWindow();
    if (w.from == null) {
      await ref.update(<String, dynamic>{
        'meetingFromMs': FieldValue.delete(),
        'meetingToMs': FieldValue.delete(),
      });
      return;
    }
    if (w.to == null) {
      await ref.set(<String, dynamic>{
        'meetingFromMs': w.from!.millisecondsSinceEpoch,
        'meetingToMs': FieldValue.delete(),
      }, SetOptions(merge: true));
      return;
    }
    await ref.set(<String, dynamic>{
      'meetingFromMs': w.from!.millisecondsSinceEpoch,
      'meetingToMs': w.to!.millisecondsSinceEpoch,
    }, SetOptions(merge: true));
  }

  Future<void> pushSharePosition() async {
    if (!cloudReady || FirebaseAuth.instance.currentUser == null) {
      return;
    }
    final String? id = await loadPairDocId();
    if (id == null) {
      return;
    }
    final DocumentReference<Map<String, dynamic>> ref =
        FirebaseFirestore.instance.collection('pairs').doc(id);
    final ({double lat, double lng, DateTime savedAt})? p =
        await loadSharePosition();
    if (p == null) {
      await ref.update(<String, dynamic>{
        'shareLat': FieldValue.delete(),
        'shareLng': FieldValue.delete(),
        'shareAtMs': FieldValue.delete(),
      });
      return;
    }
    await ref.set(<String, dynamic>{
      'shareLat': p.lat,
      'shareLng': p.lng,
      'shareAtMs': p.savedAt.millisecondsSinceEpoch,
    }, SetOptions(merge: true));
  }

  Future<void> pushFilmsAndChat() async {
    if (!cloudReady || FirebaseAuth.instance.currentUser == null) {
      return;
    }
    final String? id = await loadPairDocId();
    if (id == null) {
      return;
    }
    final List<FilmEntry> films = await loadFilms();
    final List<FilmChatLine> chat = await loadFilmChat();
    final List<Map<String, dynamic>> encoded =
        films.map((FilmEntry e) => e.toMap()).toList();
    await FirebaseFirestore.instance.collection('pairs').doc(id).set(
      <String, dynamic>{
        'films': encoded,
        'filmChat': chat.map((FilmChatLine e) => e.toJsonString()).toList(),
      },
      SetOptions(merge: true),
    );
  }

  Future<String> createPairDocumentInCloud() async {
    final User? u = FirebaseAuth.instance.currentUser;
    if (u == null) {
      throw StateError('Utente non collegato.');
    }
    final String id = generatePairId();
    await FirebaseFirestore.instance.collection('pairs').doc(id).set(
      <String, dynamic>{
        'memberUids': <String>[u.uid],
      },
    );
    return id;
  }

  Future<void> activatePairId(String id) async {
    final String trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Codice vuoto.');
    }
    await savePairDocId(trimmed);
    await startListening();
    await pushMeetingWindow();
    await pushSharePosition();
    await pushFilmsAndChat();
  }

  Future<void> joinPairWithId(String rawId) async {
    final User? u = FirebaseAuth.instance.currentUser;
    if (u == null) {
      throw StateError('Utente non collegato.');
    }
    final String id = rawId.trim();
    if (id.isEmpty) {
      throw ArgumentError('Codice vuoto.');
    }
    final DocumentReference<Map<String, dynamic>> ref =
        FirebaseFirestore.instance.collection('pairs').doc(id);
    await FirebaseFirestore.instance.runTransaction(
      (Transaction tx) async {
        final DocumentSnapshot<Map<String, dynamic>> snap = await tx.get(ref);
        if (!snap.exists) {
          throw StateError('Codice non trovato.');
        }
        final List<dynamic> members = List<dynamic>.from(
          snap.data()?['memberUids'] ?? <dynamic>[],
        );
        if (members.contains(u.uid)) {
          return;
        }
        if (members.length >= 2) {
          throw StateError('Questa coppia ha già due persone.');
        }
        members.add(u.uid);
        tx.update(ref, <String, dynamic>{'memberUids': members});
      },
    );
    await savePairDocId(id);
    await startListening();
  }
}
