import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Satu hasil pencarian tempat.
class PlaceResult {
  final String name;
  final LatLng point;

  const PlaceResult(this.name, this.point);
}

/// Pencarian nama tempat lewat Nominatim (OpenStreetMap).
/// Dipakai hemat: hanya saat pengguna menekan tombol cari.
class GeocodeService {
  static Future<List<PlaceResult>> search(String query) async {
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': query,
      'format': 'json',
      'limit': '6',
      'countrycodes': 'id',
    });
    final res = await http.get(uri, headers: {
      'User-Agent': 'SiagaDarah/1.0 (tugas kuliah)',
      'Accept-Language': 'id,en',
    }).timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) {
      throw Exception('HTTP ${res.statusCode}');
    }
    final data = jsonDecode(res.body) as List<dynamic>;
    return data.map((e) {
      final m = e as Map<String, dynamic>;
      return PlaceResult(
        m['display_name'] as String,
        LatLng(double.parse(m['lat'] as String),
            double.parse(m['lon'] as String)),
      );
    }).toList();
  }
}
