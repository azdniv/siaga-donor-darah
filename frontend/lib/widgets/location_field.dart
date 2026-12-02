import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import 'app_widgets.dart';

/// Ringkasan lokasi terpilih beserta tombol "Pilih di peta" dan "Gunakan lokasi saya".
/// Dipakai di form permintaan darah dan profil pendonor supaya pengguna tidak perlu
/// mengetik koordinat.
class LocationField extends StatelessWidget {
  final double? latitude;
  final double? longitude;
  final bool locating;

  /// Tampilkan pesan bahwa lokasi wajib dipilih (setelah pengguna mencoba menyimpan).
  final bool showError;
  final VoidCallback onPickMap;
  final VoidCallback onMyLocation;

  const LocationField({
    super.key,
    required this.latitude,
    required this.longitude,
    required this.onPickMap,
    required this.onMyLocation,
    this.locating = false,
    this.showError = false,
  });

  bool get _hasLocation => latitude != null && longitude != null;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final error = showError && !_hasLocation;
    final borderColor = error ? scheme.error : scheme.outlineVariant;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _hasLocation
                ? scheme.primaryContainer.withValues(alpha: 0.5)
                : scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Icon(
                _hasLocation
                    ? Icons.check_circle_rounded
                    : Icons.location_off_outlined,
                color: _hasLocation ? scheme.primary : scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr(_hasLocation ? 'loc_set_title' : 'loc_none_title'),
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _hasLocation
                          ? '${latitude!.toStringAsFixed(5)}, ${longitude!.toStringAsFixed(5)}'
                          : context.tr('loc_none_msg'),
                      style: TextStyle(
                          fontSize: 12.5, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (error)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(context.tr('loc_required'),
                style: TextStyle(fontSize: 12.5, color: scheme.error)),
          ),
        const SizedBox(height: 10),
        AppButton(
          label: context.tr(_hasLocation ? 'loc_change' : 'map_pick'),
          icon: Icons.map_rounded,
          style: AppButtonStyle.tonal,
          onPressed: onPickMap,
        ),
        const SizedBox(height: 4),
        Center(
          child: TextButton.icon(
            onPressed: locating ? null : onMyLocation,
            icon: locating
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.my_location_rounded, size: 18),
            label: Text(context.tr('use_my_location')),
          ),
        ),
      ],
    );
  }
}
