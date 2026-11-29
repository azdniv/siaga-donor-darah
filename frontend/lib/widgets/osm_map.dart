import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../l10n/strings.dart';

const _tileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const _userAgent = 'id.ac.unesa.siaga_donor_darah';

/// Lapisan ubin OpenStreetMap beserta atribusi yang diwajibkan.
List<Widget> osmLayers(BuildContext context, List<Marker> markers) => [
      TileLayer(urlTemplate: _tileUrl, userAgentPackageName: _userAgent),
      MarkerLayer(markers: markers),
      RichAttributionWidget(
        attributions: [TextSourceAttribution(context.tr('map_attrib'))],
      ),
    ];

/// Pin merah yang ujung bawahnya tepat di koordinat.
Marker pinMarker(BuildContext context, LatLng point, {double size = 46}) =>
    Marker(
      point: point,
      width: size,
      height: size,
      alignment: Alignment.topCenter,
      child: Icon(Icons.location_on_rounded,
          size: size, color: Theme.of(context).colorScheme.primary),
    );

/// Peta kecil yang tidak bisa digeser. Mengetuknya membuka peta penuh.
class MiniMap extends StatelessWidget {
  final LatLng point;
  final double height;
  final VoidCallback? onTap;

  const MiniMap({
    super.key,
    required this.point,
    this.height = 160,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: height,
        child: Stack(
          children: [
            FlutterMap(
              options: MapOptions(
                initialCenter: point,
                initialZoom: 15,
                interactionOptions:
                    const InteractionOptions(flags: InteractiveFlag.none),
              ),
              children: osmLayers(context, [pinMarker(context, point)]),
            ),
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: onTap,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
