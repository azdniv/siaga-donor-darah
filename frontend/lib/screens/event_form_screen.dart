import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../models/donor_event.dart';
import '../services/api_client.dart';
import '../services/event_service.dart';
import '../utils/event_format.dart';
import '../widgets/app_widgets.dart';
import '../widgets/osm_map.dart';
import 'location_picker_screen.dart';

/// Admin: buat atau ubah acara donor. Menutup dengan true bila tersimpan.
class EventFormScreen extends StatefulWidget {
  final List<DonationSite> sites;
  final DonorEvent? event;

  const EventFormScreen({super.key, required this.sites, this.event});

  @override
  State<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends State<EventFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _desc;
  late final TextEditingController _organizer;
  late final TextEditingController _quota;
  late final TextEditingController _placeName;
  late final TextEditingController _address;

  int? _siteId; // null = lokasi manual
  LatLng? _point;
  DateTime? _start;
  DateTime? _end;
  bool _loading = false;
  bool _showErrors = false;
  String? _error;

  bool get _editing => widget.event != null;

  @override
  void initState() {
    super.initState();
    final e = widget.event;
    _title = TextEditingController(text: e?.title ?? '');
    _desc = TextEditingController(text: e?.description ?? '');
    _organizer = TextEditingController(text: e?.organizer ?? '');
    _quota = TextEditingController(text: e?.quota?.toString() ?? '');
    _placeName = TextEditingController(text: e?.locationName ?? '');
    _address = TextEditingController(text: e?.address ?? '');
    if (e != null) {
      _start = e.startsAt.toLocal();
      _end = e.endsAt.toLocal();
      _point = LatLng(e.latitude, e.longitude);
      final known = widget.sites.any((s) => s.id == e.siteId);
      _siteId = known ? e.siteId : null;
    } else if (widget.sites.isNotEmpty) {
      _siteId = widget.sites.first.id;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _organizer.dispose();
    _quota.dispose();
    _placeName.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<DateTime?> _pickDateTime(DateTime? current) async {
    final now = DateTime.now();
    final first = DateTime(now.year, now.month, now.day);
    var initial = current ?? now.add(const Duration(days: 1));
    if (initial.isBefore(first)) initial = first;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current ?? DateTime(2000, 1, 1, 9)),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  Future<void> _pickStart() async {
    final d = await _pickDateTime(_start);
    if (d == null) return;
    setState(() {
      _start = d;
      if (_end == null || !_end!.isAfter(d)) {
        _end = d.add(const Duration(hours: 4));
      }
    });
  }

  Future<void> _pickEnd() async {
    final d = await _pickDateTime(_end ?? _start);
    if (d != null) setState(() => _end = d);
  }

  Future<void> _pickPoint() async {
    final p = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(builder: (_) => LocationPickerScreen(initial: _point)),
    );
    if (p != null) setState(() => _point = p);
  }

  String? _quotaError(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return null;
    final n = int.tryParse(t);
    return (n == null || n < 1 || n > 10000)
        ? context.tr('ev_f_quota_invalid')
        : null;
  }

  Future<void> _save() async {
    final valid = _formKey.currentState!.validate();
    setState(() => _showErrors = true);
    final manual = _siteId == null;
    final timesOk = _start != null && _end != null && _end!.isAfter(_start!);
    if (!valid || !timesOk || (manual && _point == null)) return;

    final service = EventService(context.read<ApiClient>());
    final navigator = Navigator.of(context);
    final body = <String, dynamic>{
      'title': _title.text.trim(),
      'description': _desc.text.trim(),
      'organizer': _organizer.text.trim(),
      'quota': _quota.text.trim().isEmpty ? null : int.parse(_quota.text.trim()),
      'starts_at': _start!.toUtc().toIso8601String(),
      'ends_at': _end!.toUtc().toIso8601String(),
      if (!manual) 'site_id': _siteId,
      if (manual) ...{
        'location_name': _placeName.text.trim(),
        'address': _address.text.trim(),
        'latitude': _point!.latitude,
        'longitude': _point!.longitude,
      },
    };
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_editing) {
        await service.update(widget.event!.id, body);
      } else {
        await service.create(body);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.tr('ev_saved'))));
      navigator.pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _dateButton(String label, DateTime? value, VoidCallback onTap,
      {required bool error}) {
    final scheme = Theme.of(context).colorScheme;
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 56),
        side: BorderSide(color: error ? scheme.error : scheme.outline),
        alignment: Alignment.centerLeft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: const TextStyle(fontSize: 11.5)),
          Text(
            value == null
                ? context.tr('ev_f_pick_date')
                : '${eventDay(context, value)}  ${eventHm(value)}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final manual = _siteId == null;
    final timeError = _showErrors &&
        (_start == null || _end == null || !_end!.isAfter(_start!));
    return Scaffold(
      appBar: AppBar(title: Text(context.tr(_editing ? 'ev_edit' : 'ev_new'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: context.tr('ev_f_title'),
                  prefixIcon: const Icon(Icons.event_rounded),
                ),
                validator: (v) => (v ?? '').trim().length < 3
                    ? context.tr('v_required', {'field': context.tr('ev_f_title')})
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _organizer,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: context.tr('ev_f_org'),
                  prefixIcon: const Icon(Icons.apartment_rounded),
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _desc,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: context.tr('ev_f_desc'),
                  alignLabelWithHint: true,
                  prefixIcon: const Padding(
                    padding: EdgeInsets.only(bottom: 44),
                    child: Icon(Icons.notes_rounded),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: _dateButton(context.tr('ev_f_start'), _start,
                        _pickStart,
                        error: timeError && _start == null),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _dateButton(context.tr('ev_f_end'), _end, _pickEnd,
                        error: timeError),
                  ),
                ],
              ),
              if (timeError)
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 12),
                  child: Text(context.tr('ev_f_time_required'),
                      style: TextStyle(color: scheme.error, fontSize: 12.5)),
                ),
              const SizedBox(height: 18),
              DropdownButtonFormField<int?>(
                initialValue: _siteId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: context.tr('ev_f_site'),
                  prefixIcon: const Icon(Icons.place_outlined),
                ),
                items: [
                  for (final s in widget.sites)
                    DropdownMenuItem<int?>(
                      value: s.id,
                      child: Text(s.name, overflow: TextOverflow.ellipsis),
                    ),
                  DropdownMenuItem<int?>(
                    value: null,
                    child: Text(context.tr('ev_f_site_manual')),
                  ),
                ],
                onChanged: (v) => setState(() => _siteId = v),
              ),
              if (manual) ...[
                const SizedBox(height: 14),
                TextFormField(
                  controller: _placeName,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: context.tr('ev_f_loc_name'),
                    prefixIcon: const Icon(Icons.storefront_outlined),
                  ),
                  validator: (v) => manual && (v ?? '').trim().isEmpty
                      ? context.tr(
                          'v_required', {'field': context.tr('ev_f_loc_name')})
                      : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _address,
                  decoration: InputDecoration(
                    labelText: context.tr('ev_f_address'),
                    prefixIcon: const Icon(Icons.signpost_outlined),
                  ),
                ),
                const SizedBox(height: 14),
                if (_point != null) ...[
                  MiniMap(point: _point!, height: 140, onTap: _pickPoint),
                  const SizedBox(height: 10),
                ],
                AppButton(
                  label: context.tr(
                      _point == null ? 'ev_f_pick_map' : 'ev_f_picked'),
                  icon: Icons.map_outlined,
                  style: AppButtonStyle.tonal,
                  onPressed: _pickPoint,
                ),
                if (_showErrors && _point == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6, left: 12),
                    child: Text(context.tr('ev_f_loc_required'),
                        style: TextStyle(color: scheme.error, fontSize: 12.5)),
                  ),
              ],
              const SizedBox(height: 14),
              TextFormField(
                controller: _quota,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: context.tr('ev_f_quota'),
                  helperText: context.tr('ev_f_quota_help'),
                  prefixIcon: const Icon(Icons.groups_outlined),
                ),
                validator: _quotaError,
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
