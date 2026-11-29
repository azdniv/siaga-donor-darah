import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../l10n/strings.dart';
import '../widgets/app_widgets.dart';
import '../widgets/osm_map.dart';

/// Peta layar penuh untuk melihat satu lokasi (misalnya rumah sakit).
class MapViewScreen extends StatelessWidget {
  final LatLng point;
  final String title;

  /// Judul bilah atas; bawaan "Lokasi rumah sakit".
  final String? screenTitle;

  const MapViewScreen({
    super.key,
    required this.point,
    required this.title,
    this.screenTitle,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final coords =
        '${point.latitude.toStringAsFixed(6)}, ${point.longitude.toStringAsFixed(6)}';
    return Scaffold(
      appBar: AppBar(title: Text(screenTitle ?? context.tr('map_hospital'))),
      body: FlutterMap(
        options: MapOptions(
          initialCenter: point,
          initialZoom: 16,
          interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
        ),
        children: osmLayers(context, [pinMarker(context, point, size: 52)]),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 16)),
              Text(coords, style: TextStyle(color: scheme.onSurfaceVariant)),
              const SizedBox(height: 10),
              AppButton(
                label: context.tr('map_copy'),
                icon: Icons.copy_rounded,
                style: AppButtonStyle.tonal,
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: coords));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                          SnackBar(content: Text(context.tr('map_copied'))));
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
