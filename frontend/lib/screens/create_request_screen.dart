import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../services/api_client.dart';
import '../services/location_service.dart';
import '../services/request_service.dart';
import '../utils/coordinates.dart';
import '../utils/formatters.dart';
import '../widgets/app_widgets.dart';
import '../widgets/motion.dart';
import '../widgets/request_widgets.dart';
import 'location_picker_screen.dart';

/// Form membuat permintaan darah. Menutup dengan `true` bila berhasil.
class CreateRequestScreen extends StatefulWidget {
  const CreateRequestScreen({super.key});

  @override
  State<CreateRequestScreen> createState() => _CreateRequestScreenState();
}

class _CreateRequestScreenState extends State<CreateRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  final _patient = TextEditingController();
  final _hospital = TextEditingController();
  final _lat = TextEditingController();
  final _lng = TextEditingController();
  final _note = TextEditingController();

  String _bloodType = 'A';
  String _rhesus = '+';
  int _units = 1;
  String _urgency = 'normal';
  DateTime? _neededBy;
  int? _quickHours; // pilihan cepat yang sedang aktif
  bool _locating = false;
  bool _saving = false;

  @override
  void dispose() {
    _patient.dispose();
    _hospital.dispose();
    _lat.dispose();
    _lng.dispose();
    _note.dispose();
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _useMyLocation() async {
    setState(() => _locating = true);
    try {
      final p = await LocationService.current();
      if (!mounted) return;
      _lat.text = p.latitude.toStringAsFixed(6);
      _lng.text = p.longitude.toStringAsFixed(6);
    } on LocationException catch (e) {
      if (mounted) _snack(e.message);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _pickOnMap() async {
    final lat = parseCoordinate(_lat.text);
    final lng = parseCoordinate(_lng.text);
    final picked = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(
          initial: (lat != null && lng != null) ? LatLng(lat, lng) : null,
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _lat.text = picked.latitude.toStringAsFixed(6);
      _lng.text = picked.longitude.toStringAsFixed(6);
    });
  }

  void _quick(int? hours) {
    setState(() {
      _quickHours = hours;
      _neededBy = hours == null
          ? null
          : DateTime.now().add(Duration(hours: hours));
    });
  }

  Future<void> _pickCustom() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _neededBy ?? now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 30)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
          _neededBy ?? now.add(const Duration(hours: 2))),
    );
    if (time == null || !mounted) return;
    setState(() {
      _quickHours = -1;
      _neededBy =
          DateTime(date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_neededBy != null && !_neededBy!.isAfter(DateTime.now())) {
      _snack(context.tr('cr_deadline_past'));
      return;
    }
    setState(() => _saving = true);
    try {
      await RequestService(context.read<ApiClient>()).create(
        patientName: _patient.text.trim(),
        bloodType: _bloodType,
        rhesus: _rhesus,
        unitsNeeded: _units,
        hospitalName: _hospital.text.trim(),
        latitude: parseCoordinate(_lat.text)!,
        longitude: parseCoordinate(_lng.text)!,
        urgency: _urgency,
        neededBy: _neededBy,
        note: _note.text,
      );
      if (!mounted) return;
      _snack(context.tr('cr_sent'));
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) _snack(e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _required(String? v, String label) => (v == null || v.trim().isEmpty)
      ? context.tr('v_required', {'field': label})
      : null;

  String? _coord(String? v, double min, double max, String label) {
    final value = parseCoordinate(v);
    if (value == null) return context.tr('v_number', {'field': label});
    if (value < min || value > max) {
      return context.tr('v_range',
          {'field': label, 'min': min.toInt(), 'max': max.toInt()});
    }
    return null;
  }

  Widget _section(IconData icon, String title) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 10),
        child: Row(
          children: [
            Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            Text(title,
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w700)),
          ],
        ),
      );

  Widget _chipRow(List<String> values, String selected, ValueChanged<String> on,
      {String Function(String)? label}) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final v in values)
          ChoiceChip(
            label: Text(label?.call(v) ?? v,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            selected: selected == v,
            onSelected: (_) => on(v),
          ),
      ],
    );
  }

  Widget _urgencyTile(String value) {
    final color = urgencyColor(context, value);
    final selected = _urgency == value;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PressScale(
        scale: 0.98,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() => _urgency = value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: selected
                  ? color.withValues(alpha: 0.12)
                  : scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: selected ? color : scheme.outlineVariant,
                  width: selected ? 2 : 1),
            ),
            child: Row(
              children: [
                Icon(
                    value == 'critical'
                        ? Icons.emergency_rounded
                        : value == 'urgent'
                            ? Icons.bolt_rounded
                            : Icons.schedule_rounded,
                    color: color),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.tr('urg_$value'),
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 15)),
                      Text(context.tr('urg_${value}_desc'),
                          style: TextStyle(
                              fontSize: 12.5, color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
                if (selected) Icon(Icons.check_circle_rounded, color: color),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _deadlineChips() {
    Widget chip(String label, int? hours, {VoidCallback? onTap}) => ChoiceChip(
          label: Text(label),
          selected: _quickHours == hours,
          onSelected: (_) => onTap != null ? onTap() : _quick(hours),
        );
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        chip(context.tr('cr_no_deadline'), null),
        chip(context.tr('unit_hour', {'n': 3}), 3),
        chip(context.tr('unit_hour', {'n': 6}), 6),
        chip(context.tr('unit_hour', {'n': 12}), 12),
        chip(context.tr('unit_hour', {'n': 24}), 24),
        chip(context.tr('cr_custom'), -1, onTap: _pickCustom),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('cr_title'))),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.verified_user_outlined,
                      color: scheme.onPrimaryContainer),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(context.tr('cr_info'),
                        style: TextStyle(color: scheme.onPrimaryContainer)),
                  ),
                ],
              ),
            ),
            _section(Icons.person_outline_rounded, context.tr('dt_patient')),
            TextFormField(
              controller: _patient,
              textCapitalization: TextCapitalization.words,
              decoration:
                  InputDecoration(labelText: context.tr('cr_patient')),
              validator: (v) => _required(v, context.tr('cr_patient')),
            ),
            _section(Icons.bloodtype_outlined, context.tr('cr_section_need')),
            Text(context.tr('dp_blood_type'),
                style: TextStyle(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 8),
            _chipRow(const ['A', 'B', 'AB', 'O'], _bloodType,
                (v) => setState(() => _bloodType = v)),
            const SizedBox(height: 14),
            Text(context.tr('dp_rhesus'),
                style: TextStyle(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 8),
            _chipRow(const ['+', '-'], _rhesus,
                (v) => setState(() => _rhesus = v),
                label: (v) => v == '+'
                    ? context.tr('dp_positive')
                    : context.tr('dp_negative')),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(context.tr('cr_units'),
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                IconButton.filledTonal(
                  onPressed:
                      _units > 1 ? () => setState(() => _units--) : null,
                  icon: const Icon(Icons.remove_rounded),
                ),
                SizedBox(
                  width: 44,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 150),
                    transitionBuilder: (c, a) =>
                        ScaleTransition(scale: a, child: c),
                    child: Text('$_units',
                        key: ValueKey(_units),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w800)),
                  ),
                ),
                IconButton.filledTonal(
                  onPressed:
                      _units < 20 ? () => setState(() => _units++) : null,
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
            _section(Icons.priority_high_rounded,
                context.tr('cr_section_urgency')),
            _urgencyTile('critical'),
            _urgencyTile('urgent'),
            _urgencyTile('normal'),
            _section(Icons.timer_outlined, context.tr('cr_section_deadline')),
            Text(context.tr('cr_deadline_hint'),
                style: TextStyle(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 10),
            _deadlineChips(),
            if (_neededBy != null) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(Icons.event_available_rounded,
                      size: 18, color: scheme.primary),
                  const SizedBox(width: 6),
                  Text(
                    context.tr(
                        'due_at', {'date': formatDateTime(_neededBy!)}),
                    style: TextStyle(
                        color: scheme.primary, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ],
            _section(Icons.place_outlined, context.tr('cr_section_location')),
            TextFormField(
              controller: _hospital,
              textCapitalization: TextCapitalization.words,
              decoration:
                  InputDecoration(labelText: context.tr('cr_hospital')),
              validator: (v) => _required(v, context.tr('cr_hospital')),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _lat,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true, signed: true),
                    decoration:
                        InputDecoration(labelText: context.tr('latitude')),
                    validator: (v) =>
                        _coord(v, -90, 90, context.tr('latitude')),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _lng,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true, signed: true),
                    decoration:
                        InputDecoration(labelText: context.tr('longitude')),
                    validator: (v) =>
                        _coord(v, -180, 180, context.tr('longitude')),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(context.tr('cr_location_hint'),
                      style: TextStyle(
                          fontSize: 12, color: scheme.onSurfaceVariant)),
                ),
                TextButton.icon(
                  onPressed: _locating ? null : _useMyLocation,
                  icon: _locating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.my_location_rounded, size: 18),
                  label: Text(context.tr('use_my_location')),
                ),
              ],
            ),
            const SizedBox(height: 4),
            AppButton(
              label: context.tr('map_pick'),
              icon: Icons.map_rounded,
              style: AppButtonStyle.tonal,
              onPressed: _pickOnMap,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _note,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: context.tr('cr_note'),
                hintText: context.tr('cr_note_hint'),
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 24),
            AppButton(
              label: context.tr('cr_submit'),
              icon: Icons.send_rounded,
              loading: _saving,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
