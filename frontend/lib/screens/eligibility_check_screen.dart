import 'package:flutter/material.dart';

import '../config.dart';
import '../l10n/strings.dart';
import '../models/eligibility.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_widgets.dart';
import '../widgets/motion.dart';

/// Cek kelayakan donor mandiri. Hanya perkiraan awal, bukan diagnosis.
class EligibilityCheckScreen extends StatefulWidget {
  const EligibilityCheckScreen({super.key});

  @override
  State<EligibilityCheckScreen> createState() => _EligibilityCheckScreenState();
}

class _EligibilityCheckScreenState extends State<EligibilityCheckScreen> {
  final _formKey = GlobalKey<FormState>();
  final _ageCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();

  bool _donatedBefore = false;
  DateTime? _lastDonation;
  bool _sick = false;
  bool _pregnant = false;
  bool _serious = false;
  bool _medication = false;
  EligibilityResult? _result;

  @override
  void dispose() {
    _ageCtrl.dispose();
    _weightCtrl.dispose();
    super.dispose();
  }

  String? _numberError(String? v, String fieldKey, num min, num max) {
    final field = context.tr(fieldKey);
    final text = (v ?? '').trim().replaceAll(',', '.');
    if (text.isEmpty) return context.tr('v_required', {'field': field});
    final n = num.tryParse(text);
    if (n == null) return context.tr('v_number', {'field': field});
    if (n < min || n > max) {
      return context.tr('v_range', {'field': field, 'min': min, 'max': max});
    }
    return null;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _lastDonation ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
    );
    if (picked != null) setState(() => _lastDonation = picked);
  }

  void _check() {
    if (!_formKey.currentState!.validate()) return;
    final input = EligibilityInput(
      age: int.tryParse(_ageCtrl.text.trim()),
      weightKg: double.tryParse(_weightCtrl.text.trim().replaceAll(',', '.')),
      donatedBefore: _donatedBefore,
      lastDonation: _donatedBefore ? _lastDonation : null,
      feverOrFlu: _sick,
      pregnantOrNursing: _pregnant,
      seriousCondition: _serious,
      onMedication: _medication,
    );
    setState(() {
      _result = evaluateEligibility(input,
          intervalDays: AppConfig.donorIntervalDays);
    });
  }

  void _reset() => setState(() => _result = null);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('ec_title'))),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 280),
        child: _result == null
            ? _form(context)
            : _resultView(context, _result!),
      ),
    );
  }

  Widget _switchTile(String key, bool value, ValueChanged<bool> onChanged) {
    return SwitchListTile(
      value: value,
      onChanged: onChanged,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      title: Text(context.tr(key), style: const TextStyle(fontSize: 14.5)),
    );
  }

  Widget _form(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      key: const ValueKey('form'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text(context.tr('ec_intro'),
            style: TextStyle(color: scheme.onSurfaceVariant)),
        const SizedBox(height: 16),
        Form(
          key: _formKey,
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _ageCtrl,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: context.tr('ec_age'),
                    prefixIcon: const Icon(Icons.cake_outlined),
                  ),
                  validator: (v) => _numberError(v, 'ec_age', 1, 99),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _weightCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: context.tr('ec_weight'),
                    prefixIcon: const Icon(Icons.monitor_weight_outlined),
                  ),
                  validator: (v) => _numberError(v, 'ec_weight', 20, 250),
                ),
                const SizedBox(height: 18),
                Text(context.tr('ec_donated'),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(
                        value: false, label: Text(context.tr('ec_no'))),
                    ButtonSegment(
                        value: true, label: Text(context.tr('ec_yes'))),
                  ],
                  selected: {_donatedBefore},
                  onSelectionChanged: (s) =>
                      setState(() => _donatedBefore = s.first),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  child: !_donatedBefore
                      ? const SizedBox(width: double.infinity)
                      : Padding(
                          padding: const EdgeInsets.only(top: 14),
                          child: Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _pickDate,
                                  icon: const Icon(
                                      Icons.event_rounded, size: 20),
                                  label: Text(_lastDonation == null
                                      ? context.tr('ec_last_pick')
                                      : '${context.tr('ec_last')}: ${formatDate(_lastDonation!)}'),
                                ),
                              ),
                              if (_lastDonation != null)
                                IconButton(
                                  tooltip: context.tr('ec_last_clear'),
                                  onPressed: () =>
                                      setState(() => _lastDonation = null),
                                  icon: const Icon(Icons.close_rounded),
                                ),
                            ],
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text(context.tr('ec_q_title'),
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800)),
        ),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _switchTile('ec_q_sick', _sick, (v) => setState(() => _sick = v)),
              const Divider(height: 1),
              _switchTile(
                  'ec_q_preg', _pregnant, (v) => setState(() => _pregnant = v)),
              const Divider(height: 1),
              _switchTile('ec_q_serious', _serious,
                  (v) => setState(() => _serious = v)),
              const Divider(height: 1),
              _switchTile('ec_q_med', _medication,
                  (v) => setState(() => _medication = v)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
          child: Text(
            context.tr('ec_other_hint'),
            style: TextStyle(
                fontSize: 12.5,
                color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ),
        const SizedBox(height: 22),
        AppButton(
          label: context.tr('ec_check'),
          icon: Icons.fact_check_rounded,
          onPressed: _check,
        ),
      ],
    );
  }

  Widget _resultView(BuildContext context, EligibilityResult r) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final (Color color, IconData icon, String key) = switch (r.status) {
      EligibilityStatus.eligible => (
          palette.success,
          Icons.check_circle_rounded,
          'eligible'
        ),
      EligibilityStatus.consult => (
          palette.info,
          Icons.support_agent_rounded,
          'consult'
        ),
      EligibilityStatus.postponed => (
          palette.warning,
          Icons.schedule_rounded,
          'postponed'
        ),
      EligibilityStatus.notAllowed => (
          scheme.error,
          Icons.block_rounded,
          'notallowed'
        ),
    };

    String issueText(EligibilityIssue i) => context.tr(i.key, i.args);

    return ListView(
      key: const ValueKey('result'),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        FadeSlideIn(
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: color.withValues(alpha: 0.35)),
            ),
            child: Column(
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.5, end: 1),
                  duration: const Duration(milliseconds: 600),
                  curve: Curves.elasticOut,
                  builder: (_, v, child) =>
                      Transform.scale(scale: v, child: child),
                  child: Icon(icon, size: 64, color: color),
                ),
                const SizedBox(height: 12),
                Text(
                  context.tr('ec_res_$key'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  context.tr('ec_desc_$key'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
        if (r.issues.isNotEmpty) ...[
          const SizedBox(height: 18),
          FadeSlideIn(
            delay: const Duration(milliseconds: 100),
            child: _ReasonCard(
              title: context.tr('ec_reasons'),
              lines: [for (final i in r.issues) issueText(i)],
              icon: Icons.error_outline_rounded,
              color: color,
            ),
          ),
        ],
        if (r.notes.isNotEmpty) ...[
          const SizedBox(height: 14),
          FadeSlideIn(
            delay: const Duration(milliseconds: 160),
            child: _ReasonCard(
              title: context.tr('ec_notes'),
              lines: [for (final i in r.notes) issueText(i)],
              icon: Icons.info_outline_rounded,
              color: palette.info,
            ),
          ),
        ],
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline_rounded,
                size: 16, color: scheme.onSurfaceVariant),
            const SizedBox(width: 8),
            Expanded(
              child: Text(context.tr('ec_disclaimer'),
                  style: TextStyle(
                      fontSize: 12.5, color: scheme.onSurfaceVariant)),
            ),
          ],
        ),
        const SizedBox(height: 22),
        AppButton(
          label: context.tr('ec_again'),
          icon: Icons.refresh_rounded,
          style: AppButtonStyle.outlined,
          onPressed: _reset,
        ),
      ],
    );
  }
}

class _ReasonCard extends StatelessWidget {
  final String title;
  final List<String> lines;
  final IconData icon;
  final Color color;

  const _ReasonCard({
    required this.title,
    required this.lines,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 15.5)),
          const SizedBox(height: 8),
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(icon, size: 18, color: color),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(l)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
