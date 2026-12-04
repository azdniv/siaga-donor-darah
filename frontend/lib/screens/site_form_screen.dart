import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../models/donor_event.dart';
import '../services/api_client.dart';
import '../services/event_service.dart';
import '../widgets/app_widgets.dart';
import '../widgets/osm_map.dart';
import 'location_picker_screen.dart';

/// Admin: tambah atau ubah lokasi donor. Menutup dengan true bila tersimpan.
class SiteFormScreen extends StatefulWidget {
  final DonationSite? site;

  const SiteFormScreen({super.key, this.site});

  @override
  State<SiteFormScreen> createState() => _SiteFormScreenState();
}

class _SiteFormScreenState extends State<SiteFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _address;
  late final TextEditingController _phone;
  late final TextEditingController _hours;
  late String _kind;
  LatLng? _point;
  bool _loading = false;
  bool _pointError = false;
  String? _error;

  bool get _editing => widget.site != null;

  @override
  void initState() {
    super.initState();
    final s = widget.site;
    _name = TextEditingController(text: s?.name ?? '');
    _address = TextEditingController(text: s?.address ?? '');
    _phone = TextEditingController(text: s?.phone ?? '');
    _hours = TextEditingController(text: s?.hours ?? '');
    _kind = s?.kind ?? 'pmi';
    if (s != null) _point = LatLng(s.latitude, s.longitude);
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _phone.dispose();
    _hours.dispose();
    super.dispose();
  }

  Future<void> _pickPoint() async {
    final p = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(builder: (_) => LocationPickerScreen(initial: _point)),
    );
    if (p != null) {
      setState(() {
        _point = p;
        _pointError = false;
      });
    }
  }

  Future<void> _save() async {
    final valid = _formKey.currentState!.validate();
    setState(() => _pointError = _point == null);
    if (!valid || _point == null) return;
    final service = EventService(context.read<ApiClient>());
    final navigator = Navigator.of(context);
    final body = {
      'name': _name.text.trim(),
      'kind': _kind,
      'address': _address.text.trim(),
      'phone': _phone.text.trim(),
      'hours': _hours.text.trim(),
      'latitude': _point!.latitude,
      'longitude': _point!.longitude,
    };
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_editing) {
        await service.updateSite(widget.site!.id, body);
      } else {
        await service.createSite(body);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.tr('site_saved'))));
      navigator.pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('site_delete')),
        content: Text(ctx.tr('site_delete_confirm')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(ctx.tr('cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 44),
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.tr('site_delete')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final service = EventService(context.read<ApiClient>());
    final navigator = Navigator.of(context);
    try {
      await service.deleteSite(widget.site!.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.tr('site_deleted'))));
      navigator.pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr(_editing ? 'site_edit' : 'site_new')),
        actions: [
          if (_editing)
            IconButton(
              tooltip: context.tr('site_delete'),
              onPressed: _delete,
              icon: Icon(Icons.delete_outline_rounded, color: scheme.error),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: context.tr('site_name'),
                  prefixIcon: const Icon(Icons.water_drop_outlined),
                ),
                validator: (v) => (v ?? '').trim().isEmpty
                    ? context.tr('v_required', {'field': context.tr('site_name')})
                    : null,
              ),
              const SizedBox(height: 16),
              Text(context.tr('site_kind'),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                      value: 'pmi', label: Text(context.tr('site_kind_pmi'))),
                  ButtonSegment(
                      value: 'hospital',
                      label: Text(context.tr('site_kind_hospital'))),
                  ButtonSegment(
                      value: 'other',
                      label: Text(context.tr('site_kind_other'))),
                ],
                selected: {_kind},
                onSelectionChanged: (s) => setState(() => _kind = s.first),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _address,
                textInputAction: TextInputAction.next,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: context.tr('site_address'),
                  prefixIcon: const Icon(Icons.place_outlined),
                ),
                validator: (v) => (v ?? '').trim().isEmpty
                    ? context.tr('v_required', {'field': context.tr('site_address')})
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: context.tr('site_phone'),
                  prefixIcon: const Icon(Icons.phone_outlined),
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _hours,
                decoration: InputDecoration(
                  labelText: context.tr('site_hours'),
                  prefixIcon: const Icon(Icons.schedule_rounded),
                ),
              ),
              const SizedBox(height: 18),
              if (_point != null) ...[
                MiniMap(point: _point!, height: 150, onTap: _pickPoint),
                const SizedBox(height: 10),
              ],
              AppButton(
                label: context.tr(_point == null ? 'ev_f_pick_map' : 'ev_f_picked'),
                icon: Icons.map_outlined,
                style: AppButtonStyle.tonal,
                onPressed: _pickPoint,
              ),
              if (_pointError)
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 12),
                  child: Text(context.tr('ev_f_loc_required'),
                      style: TextStyle(color: scheme.error, fontSize: 12.5)),
                ),
              if (_error != null) ...[
                const SizedBox(height: 14),
                ErrorBox(_error!),
              ],
              const SizedBox(height: 22),
              AppButton(
                label: context.tr('save'),
                loading: _loading,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
