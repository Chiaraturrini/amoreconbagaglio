import 'dart:async' show Timer, unawaited;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'pair_sync.dart';
import 'position_prefs.dart';

class PositionPage extends StatefulWidget {
  const PositionPage({super.key});

  @override
  State<PositionPage> createState() => _PositionPageState();
}

class _PositionPageState extends State<PositionPage> {
  final MapController _mapController = MapController();
  Timer? _tick;

  LatLng _mapCenter = LatLng(42.5, 12.5);
  double _zoom = 6;

  double? _markLat;
  double? _markLng;
  DateTime? _savedAt;
  bool _valid = false;

  @override
  void initState() {
    super.initState();
    _reloadFromStorage();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _revalidate());
    PairSync.instance.addListener(_onPairSync);
  }

  void _onPairSync() {
    _reloadFromStorage();
  }

  @override
  void dispose() {
    PairSync.instance.removeListener(_onPairSync);
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _reloadFromStorage() async {
    final ({double lat, double lng, DateTime savedAt})? p =
        await loadSharePosition();
    if (!mounted) {
      return;
    }
    if (p == null) {
      setState(() {
        _markLat = null;
        _markLng = null;
        _savedAt = null;
        _valid = false;
      });
      return;
    }
    final bool ok = sharePositionIsValid(p.savedAt);
    if (!ok) {
      await clearSharePosition();
      await PairSync.instance.pushSharePosition();
      if (!mounted) {
        return;
      }
      setState(() {
        _markLat = null;
        _markLng = null;
        _savedAt = null;
        _valid = false;
      });
      return;
    }
    setState(() {
      _markLat = p.lat;
      _markLng = p.lng;
      _savedAt = p.savedAt;
      _valid = true;
      _mapCenter = LatLng(p.lat, p.lng);
      _zoom = 14;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _mapController.move(LatLng(p.lat, p.lng), 14);
      }
    });
  }

  void _revalidate() {
    if (_savedAt == null || !_valid) {
      return;
    }
    if (!sharePositionIsValid(_savedAt!)) {
      unawaited(_expireShare());
    } else if (mounted) {
      setState(() {});
    }
  }

  Future<void> _expireShare() async {
    await clearSharePosition();
    await PairSync.instance.pushSharePosition();
    if (mounted) {
      setState(() {
        _markLat = null;
        _markLng = null;
        _savedAt = null;
        _valid = false;
      });
    }
  }

  Future<void> _saveAt(double lat, double lng) async {
    try {
      await saveSharePosition(lat, lng);
      await PairSync.instance.pushSharePosition();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Non riesco a salvare la posizione.')),
        );
      }
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _markLat = lat;
      _markLng = lng;
      _savedAt = DateTime.now();
      _valid = true;
    });
    _mapController.move(LatLng(lat, lng), 15);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Posizione segnata (valida 30 min)')),
    );
  }

  Future<void> _useGps() async {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Attiva il GPS o la localizzazione nelle impostazioni.'),
          ),
        );
      }
      return;
    }
    LocationPermission perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Permesso posizione negato.'),
          ),
        );
      }
      return;
    }
    try {
      final Position pos = await Geolocator.getCurrentPosition();
      await _saveAt(pos.latitude, pos.longitude);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Non riesco a leggere la posizione. Riprova.'),
          ),
        );
      }
    }
  }

  String? _remainingLine() {
    if (_savedAt == null || !_valid) {
      return null;
    }
    final DateTime end = _savedAt!.add(kSharePositionValidity);
    final Duration left = end.difference(DateTime.now());
    if (left.isNegative) {
      return null;
    }
    final int m = left.inMinutes;
    final int s = left.inSeconds % 60;
    String two(int n) => n.toString().padLeft(2, '0');
    return 'Valida ancora $m min ${two(s)} s';
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final String? remain = _remainingLine();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Material(
          color: scheme.primary.withValues(alpha: 0.12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  remain ??
                      'Tocca la mappa o usa il pulsante per segnare dove sei. Vale 30 minuti.',
                  style: TextStyle(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: Stack(
            children: <Widget>[
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: _mapCenter,
                  initialZoom: _zoom,
                  onTap: (TapPosition tap, LatLng p) {
                    _saveAt(p.latitude, p.longitude);
                  },
                ),
                children: <Widget>[
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.example.amore_con_bagaglio',
                  ),
                  if (_markLat != null && _markLng != null && _valid)
                    MarkerLayer(
                      markers: <Marker>[
                        Marker(
                          point: LatLng(_markLat!, _markLng!),
                          width: 48,
                          height: 48,
                          alignment: Alignment.bottomCenter,
                          child: Icon(
                            Icons.place,
                            color: scheme.primary,
                            size: 48,
                          ),
                        ),
                      ],
                    ),
                  SimpleAttributionWidget(
                    source: const Text('OpenStreetMap'),
                    alignment: Alignment.bottomRight,
                    backgroundColor: scheme.surface.withValues(alpha: 0.85),
                  ),
                ],
              ),
              Positioned(
                right: 16,
                bottom: 48,
                child: FloatingActionButton(
                  heroTag: 'pos_gps',
                  onPressed: _useGps,
                  backgroundColor: scheme.primary,
                  foregroundColor: Colors.white,
                  child: const Icon(Icons.my_location),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
