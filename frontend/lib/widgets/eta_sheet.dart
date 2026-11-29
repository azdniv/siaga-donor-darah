import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../utils/formatters.dart';
import 'app_widgets.dart';
import 'request_widgets.dart';

/// Lembar bawah untuk memilih perkiraan waktu tiba di rumah sakit.
/// Mengembalikan [DateTime] terpilih, atau null bila dibatalkan.
Future<DateTime?> showEtaSheet(
  BuildContext context, {
  DateTime? neededBy,
  DateTime? initial,
  bool isUpdate = false,
}) {
  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _EtaSheet(
      neededBy: neededBy,
      initial: initial,
      isUpdate: isUpdate,
    ),
  );
}

class _EtaSheet extends StatefulWidget {
  final DateTime? neededBy;
  final DateTime? initial;
  final bool isUpdate;

  const _EtaSheet({this.neededBy, this.initial, required this.isUpdate});

  @override
  State<_EtaSheet> createState() => _EtaSheetState();
}

class _EtaSheetState extends State<_EtaSheet> {
  static const _quickMinutes = [30, 60, 120, 180];

  int? _quick; // menit dari sekarang, atau -1 untuk jam pilihan sendiri
  DateTime? _eta;

  bool _allowed(DateTime t) =>
      widget.neededBy == null || !t.isAfter(widget.neededBy!);

  void _pickQuick(int minutes) {
    setState(() {
      _quick = minutes;
      _eta = DateTime.now().add(Duration(minutes: minutes));
    });
  }

  Future<void> _pickCustom() async {
    final now = DateTime.now();
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
          _eta ?? now.add(const Duration(hours: 1))),
    );
    if (time == null || !mounted) return;
    var t = DateTime(now.year, now.month, now.day, time.hour, time.minute);
    if (t.isBefore(now)) t = t.add(const Duration(days: 1));
    setState(() {
      _quick = -1;
      _eta = t;
    });
  }

  @override
  void initState() {
    super.initState();
    if (widget.initial != null && widget.initial!.isAfter(DateTime.now())) {
      _eta = widget.initial;
      _quick = -1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final valid = _eta != null && _allowed(_eta!);

    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.tr('eta_title'),
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(context.tr('eta_sub'),
                style: TextStyle(color: scheme.onSurfaceVariant)),
            if (widget.neededBy != null) ...[
              const SizedBox(height: 10),
              DueCountdown(neededBy: widget.neededBy!),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in _quickMinutes)
                  ChoiceChip(
                    label: Text(context.tr('eta_in', {
                      'time': formatRemaining(
                          context, Duration(minutes: m)),
                    })),
                    selected: _quick == m,
                    onSelected: _allowed(now.add(Duration(minutes: m)))
                        ? (_) => _pickQuick(m)
                        : null,
                  ),
                ChoiceChip(
                  avatar: const Icon(Icons.schedule_rounded, size: 18),
                  label: Text(context.tr('eta_custom')),
                  selected: _quick == -1,
                  onSelected: (_) => _pickCustom(),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (_eta != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: valid
                      ? scheme.primaryContainer
                      : scheme.errorContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(
                        valid
                            ? Icons.event_available_rounded
                            : Icons.warning_amber_rounded,
                        color: valid
                            ? scheme.onPrimaryContainer
                            : scheme.onErrorContainer),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        valid
                            ? context.tr(
                                'eta_preview', {'time': formatWhen(_eta!)})
                            : context.tr('sv_eta_after'),
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: valid
                                ? scheme.onPrimaryContainer
                                : scheme.onErrorContainer),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            AppButton(
              label:
                  context.tr(widget.isUpdate ? 'eta_save' : 'eta_confirm'),
              icon: Icons.check_rounded,
              onPressed: valid ? () => Navigator.of(context).pop(_eta) : null,
            ),
          ],
        ),
      ),
    );
  }
}
