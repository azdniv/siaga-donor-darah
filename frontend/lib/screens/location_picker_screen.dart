import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../l10n/strings.dart';
import '../services/geocode_service.dart';
import '../services/location_service.dart';
import '../widgets/app_widgets.dart';
import '../widgets/osm_map.dart';

/// Memilih lokasi di peta: ketuk untuk menaruh pin, atau cari nama tempat.
/// Menutup dengan [LatLng] terpilih.
class LocationPickerScreen extends StatefulWidget {
  final LatLng? initial;

  const LocationPickerScreen({super.key, this.initial});

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  static const _surabaya = LatLng(-7.2575, 112.7521);

  final _map = MapController();
  final _search = TextEditingController();
  LatLng? _picked;
  List<PlaceResult> _results = [];
  bool _searching = false;
  bool _locating = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _picked = widget.initial;
  }

  @override
  void dispose() {
    _search.dispose();
    _map.dispose();
    super.dispose();
  }

  void _moveTo(LatLng p, {double zoom = 16}) {
    setState(() => _picked = p);
    _map.move(p, zoom);
  }

  Future<void> _doSearch() async {
    final q = _search.text.trim();
    if (q.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _searching = true;
      _message = null;
      _results = [];
    });
    try {
      final r = await GeocodeService.search(q);
      if (!mounted) return;
      setState(() {
        _results = r;
        _message = r.isEmpty ? context.tr('map_no_result') : null;
      });
    } catch (_) {
      if (mounted) setState(() => _message = context.tr('map_search_fail'));
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _myLocation() async {
    setState(() => _locating = true);
    try {
      final p = await LocationService.current();
      if (mounted) _moveTo(LatLng(p.latitude, p.longitude));
    } on LocationException catch (e) {
      if (mounted) setState(() => _message = e.message);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final center = _picked ?? _surabaya;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('map_pick_title'))),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: center,
              initialZoom: widget.initial == null ? 12 : 16,
              onTap: (_, p) => setState(() {
                _picked = p;
                _results = [];
              }),
              interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
            ),
            children: osmLayers(context, [
              if (_picked != null) pinMarker(context, _picked!, size: 52),
            ]),
          ),
          Positioned(
            left: 12,
            right: 12,
            top: 12,
            child: Column(
              children: [
                Material(
                  elevation: 3,
                  borderRadius: BorderRadius.circular(28),
                  color: scheme.surface,
                  child: TextField(
                    controller: _search,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _doSearch(),
                    decoration: InputDecoration(
                      hintText: context.tr('map_search_hint'),
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _searching
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2)),
                            )
                          : IconButton(
                              icon: const Icon(Icons.arrow_forward_rounded),
                              onPressed: _doSearch),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                    ),
                  ),
                ),
                if (_results.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    constraints: const BoxConstraints(maxHeight: 240),
                    decoration: BoxDecoration(
                      color: scheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [
                        BoxShadow(blurRadius: 8, color: Colors.black26)
                      ],
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      itemCount: _results.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) => ListTile(
                        dense: true,
                        leading: const Icon(Icons.place_outlined),
                        title: Text(_results[i].name,
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                        onTap: () {
                          final target = _results[i].point;
                          setState(() => _results = []);
                          _moveTo(target);
                        },
                      ),
                    ),
                  ),
                if (_message != null)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: scheme.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(_message!,
                        style: TextStyle(color: scheme.onErrorContainer)),
                  ),
              ],
            ),
          ),
          Positioned(
            right: 12,
            bottom: 120,
            child: FloatingActionButton.small(
              heroTag: 'my_loc',
              onPressed: _locating ? null : _myLocation,
              child: _locating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.my_location_rounded),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _picked == null
                    ? context.tr('map_tap_hint')
                    : '${_picked!.latitude.toStringAsFixed(6)}, ${_picked!.longitude.toStringAsFixed(6)}',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
              AppButton(
                label: context.tr('map_use_here'),
                icon: Icons.check_rounded,
                onPressed: _picked == null
                    ? null
                    : () => Navigator.of(context).pop(_picked),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
