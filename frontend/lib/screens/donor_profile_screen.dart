import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../providers/auth_provider.dart';
import '../services/api_client.dart';
import '../services/location_service.dart';
import '../utils/coordinates.dart';
import '../utils/formatters.dart';
import '../widgets/app_widgets.dart';

/// Form profil pendonor: golongan darah, lokasi, donor terakhir, ketersediaan.
class DonorProfileScreen extends StatefulWidget {
  const DonorProfileScreen({super.key});

  @override
  State<DonorProfileScreen> createState() => _DonorProfileScreenState();
}

class _DonorProfileScreenState extends State<DonorProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _latCtrl = TextEditingController();
  final _lngCtrl = TextEditingController();

  String? _bloodType;
  String? _rhesus;
  bool _bloodUnknown = false;
  bool _available = true;
  DateTime? _lastDonation;

  bool _saving = false;
  bool _locating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final profile = context.read<AuthProvider>().user?.donor;
    if (profile != null) {
      _bloodType = profile.bloodType;
      _rhesus = profile.rhesus;
      _bloodUnknown = !profile.bloodKnown;
      _available = profile.isAvailable;
      _lastDonation = profile.lastDonationDate;
      _latCtrl.text = profile.latitude.toString();
      _lngCtrl.text = profile.longitude.toString();
    }
  }

  @override
  void dispose() {
    _latCtrl.dispose();
    _lngCtrl.dispose();
    super.dispose();
  }

  String? _coordError(String? v, double min, double max, String labelKey) {
    final label = context.tr(labelKey);
    final value = parseCoordinate(v);
    if (value == null) return context.tr('v_number', {'field': label});
    if (value < min || value > max) {
      return context.tr('v_range', {'field': label, 'min': min, 'max': max});
    }
    return null;
  }

  Future<void> _useMyLocation() async {
    setState(() {
      _locating = true;
      _error = null;
    });
    try {
      final p = await LocationService.current();
      if (!mounted) return;
      _latCtrl.text = p.latitude.toStringAsFixed(6);
      _lngCtrl.text = p.longitude.toStringAsFixed(6);
    } on LocationException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _lastDonation ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
      helpText: context.tr('dp_pick_help'),
    );
    if (picked != null && mounted) setState(() => _lastDonation = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_bloodUnknown && (_bloodType == null || _rhesus == null)) {
      setState(() => _error = context.tr('dp_pick_blood'));
      return;
    }

    final api = context.read<ApiClient>();
    final auth = context.read<AuthProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final savedText = context.tr('dp_saved');

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await api.put('/donors/me', {
        'blood_type': _bloodUnknown ? null : _bloodType,
        'rhesus': _bloodUnknown ? null : _rhesus,
        'latitude': parseCoordinate(_latCtrl.text),
        'longitude': parseCoordinate(_lngCtrl.text),
        'is_available': _available,
        'last_donation_date':
            _lastDonation == null ? null : toApiDate(_lastDonation!),
      });
      await auth.refreshUser();
      messenger.showSnackBar(SnackBar(content: Text(savedText)));
      navigator.pop();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _label(String key) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          context.tr(key),
          style: Theme.of(context)
              .textTheme
              .titleSmall
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
      );

  Widget _choices(
    List<String> values,
    String? selected,
    ValueChanged<String> onPick, {
    String Function(String)? label,
  }) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final v in values)
          ChoiceChip(
            label: Text(label?.call(v) ?? v),
            selected: v == selected,
            showCheckmark: false,
            labelStyle: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: v == selected
                  ? Theme.of(context).colorScheme.onPrimaryContainer
                  : Theme.of(context).colorScheme.onSurface,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            onSelected: (_) => onPick(v),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('dp_title'))),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Text(
              context.tr('dp_intro'),
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('dp_blood_type'),
                  if (!_bloodUnknown) ...[
                    _choices(['A', 'B', 'AB', 'O'], _bloodType,
                        (v) => setState(() => _bloodType = v)),
                    const SizedBox(height: 20),
                    _label('dp_rhesus'),
                    _choices(
                      ['+', '-'],
                      _rhesus,
                      (v) => setState(() => _rhesus = v),
                      label: (v) => v == '+'
                          ? context.tr('dp_positive')
                          : context.tr('dp_negative'),
                    ),
                  ],
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _bloodUnknown,
                    title: Text(context.tr('dp_unknown_blood')),
                    onChanged: (v) => setState(() {
                      _bloodUnknown = v == true;
                      if (_bloodUnknown) {
                        _bloodType = null;
                        _rhesus = null;
                      }
                    }),
                  ),
                  if (_bloodUnknown)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline_rounded,
                              size: 20, color: scheme.onPrimaryContainer),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(context.tr('dp_unknown_note'),
                                style: TextStyle(
                                    color: scheme.onPrimaryContainer,
                                    height: 1.4)),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('dp_location'),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _latCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true, signed: true),
                          decoration: InputDecoration(
                              labelText: context.tr('latitude')),
                          validator: (v) =>
                              _coordError(v, -90, 90, 'latitude'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextFormField(
                          controller: _lngCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true, signed: true),
                          decoration: InputDecoration(
                              labelText: context.tr('longitude')),
                          validator: (v) =>
                              _coordError(v, -180, 180, 'longitude'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AppButton(
                    label: context.tr('use_my_location'),
                    icon: Icons.my_location,
                    style: AppButtonStyle.outlined,
                    loading: _locating,
                    onPressed: _useMyLocation,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('dp_last_donation'),
                  AppButton(
                    label: _lastDonation == null
                        ? context.tr('dp_never')
                        : formatDate(_lastDonation!),
                    icon: Icons.event,
                    style: AppButtonStyle.outlined,
                    onPressed: _pickDate,
                  ),
                  if (_lastDonation != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => setState(() => _lastDonation = null),
                        child: Text(context.tr('dp_clear_date')),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                title: Text(context.tr('dp_available'),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(context.tr('dp_available_sub')),
                value: _available,
                onChanged: (v) => setState(() => _available = v),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              child: _error == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: ErrorBox(_error!),
                    ),
            ),
            const SizedBox(height: 22),
            AppButton(
              label: context.tr('dp_save'),
              loading: _saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
