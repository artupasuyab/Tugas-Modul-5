import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart' as gc;
import 'package:terapkan_modul_pada_w11_12/data/events.dart';
import 'package:terapkan_modul_pada_w11_12/pages/google_map_page.dart';
import 'package:terapkan_modul_pada_w11_12/pages/osm_map_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Position? _pos;
  String? _address;
  StreamSubscription<Position>? _sub;
  bool _tracking = false;
  String _status = '';

  LocationAccuracy _accuracy = LocationAccuracy.high;

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<bool> _ensureServiceAndPermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      setState(() => _status = 'Location service OFF. Buka pengaturan untuk mengaktifkan.');
      await Geolocator.openLocationSettings();
      return false;
    }
    LocationPermission perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.deniedForever || perm == LocationPermission.denied) {
      setState(() => _status = 'Izin lokasi ditolak. Aktifkan via Settings.');
      return false;
    }
    return true;
  }

  Future<void> _getCurrent() async {
    if (!await _ensureServiceAndPermission()) return;
    try {
      final p = await Geolocator.getCurrentPosition(
        desiredAccuracy: _accuracy,
        timeLimit: const Duration(seconds: 15),
      );
      setState(() {
        _pos = p;
        _status = 'Lokasi diambil sekali.';
      });
      await _reverseGeocode(p);
    } catch (e) {
      setState(() => _status = 'Gagal mengambil lokasi: $e');
    }
  }

  Future<void> _reverseGeocode(Position p) async {
    try {
      final placemarks = await gc.placemarkFromCoordinates(p.latitude, p.longitude);
      if (placemarks.isNotEmpty) {
        final m = placemarks.first;
        setState(() {
          _address = '${m.street}, ${m.locality}, ${m.administrativeArea}';
        });
      }
    } catch (_) {}
  }

  Future<void> _toggleTracking() async {
    if (_tracking) {
      await _sub?.cancel();
      setState(() {
        _tracking = false;
        _status = 'Tracking dihentikan.';
      });
      return;
    }

    if (!await _ensureServiceAndPermission()) return;

    final settings = LocationSettings(
      accuracy: _accuracy,
      distanceFilter: 10,
    );


    _sub = Geolocator.getPositionStream(locationSettings: settings).listen((p) {
      setState(() {
        _pos = p;
        _tracking = true;
        _status = 'Tracking aktif.';
      });
      _reverseGeocode(p);
    }, onError: (e) {
      setState(() => _status = 'Error stream: $e');
    });
  }

  double _distanceTo(Map<String, dynamic> e) {
    if (_pos == null) return double.infinity;
    return Geolocator.distanceBetween(
      _pos!.latitude,
      _pos!.longitude,
      e['lat'] as double,
      e['lng'] as double,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Event Kampus Locator')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Status: $_status'),
            const SizedBox(height: 8),
            if (_pos != null) ...[
              Text('Lat: ${_pos!.latitude.toStringAsFixed(6)}'),
              Text('Lng: ${_pos!.longitude.toStringAsFixed(6)}'),
              Text('Accuracy: ${_pos!.accuracy.toStringAsFixed(1)} m'),
              Text('Speed: ${(_pos!.speed * 3.6).toStringAsFixed(1)} km/h'),
              Text('Heading: ${_pos!.heading.toStringAsFixed(0)}°'),
              Text('Time: ${_pos!.timestamp}'),
              if (_address != null) Text('Alamat: $_address'),
            ] else const Text('Belum ada data lokasi.'),
            const SizedBox(height: 12),
            const Text('Daftar Event Terdekat:', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Expanded(
              child: _pos == null
                  ? const Center(child: Text('Tekan "Get Current" untuk menampilkan event berdasarkan lokasi Anda'))
                  : ListView.builder(
                itemCount: events.length,
                itemBuilder: (context, i) {
                  final e = events[i];
                  final d = _distanceTo(e);
                  return ListTile(
                    leading: const Icon(Icons.event),
                    title: Text(e['title'] as String),
                    subtitle: Text(d.isFinite ? '${d.toStringAsFixed(0)} m dari lokasi Anda' : '—'),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [ DropdownButton<LocationAccuracy>(
                value: _accuracy,
                items: const [
                  DropdownMenuItem(
                    value: LocationAccuracy.high,
                    child: Text("High Accuracy"),
                  ),
                  DropdownMenuItem(
                    value: LocationAccuracy.low,
                    child: Text("Low Accuracy"),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) {
                    setState(() {
                      _accuracy = v;
                    });
                  }
                },
              ),
                ElevatedButton.icon(
                  onPressed: _getCurrent,
                  icon: const Icon(Icons.my_location),
                  label: const Text('Get Current'),
                ),
                FilledButton.icon(
                  onPressed: _toggleTracking,
                  icon: Icon(_tracking ? Icons.stop : Icons.play_arrow),
                  label: Text(_tracking ? 'Stop Tracking' : 'Start Tracking'),
                ),
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const GoogleMapPage()),
                  ),
                  icon: const Icon(Icons.map),
                  label: const Text('Google Maps'),
                ),
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const OsmMapPage()),
                  ),
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('OSM'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
