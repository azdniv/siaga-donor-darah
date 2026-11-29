import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../models/blood_request.dart';
import '../theme/app_theme.dart';
import 'motion.dart';

/// Warna penanda tingkat urgensi.
Color urgencyColor(BuildContext context, String urgency) {
  final scheme = Theme.of(context).colorScheme;
  switch (urgency) {
    case 'critical':
      return scheme.primary;
    case 'urgent':
      return context.palette.warning;
    default:
      return scheme.onSurfaceVariant;
  }
}

/// Teks sisa waktu, misalnya "2 jam 15 mnt".
String formatRemaining(BuildContext context, Duration d) {
  final days = d.inDays;
  final hours = d.inHours % 24;
  final mins = d.inMinutes % 60;
  String u(String key, int n) => context.tr(key, {'n': n});

  if (days > 0) {
    return hours > 0
        ? '${u('unit_day', days)} ${u('unit_hour', hours)}'
        : u('unit_day', days);
  }
  if (d.inHours > 0) {
    return mins > 0
        ? '${u('unit_hour', d.inHours)} ${u('unit_min', mins)}'
        : u('unit_hour', d.inHours);
  }
  if (d.inMinutes > 0) return u('unit_min', d.inMinutes);
  return context.tr('unit_lt_min');
}

/// Label tingkat urgensi (Kritis / Segera / Biasa).
class UrgencyBadge extends StatelessWidget {
  final String urgency;

  const UrgencyBadge(this.urgency, {super.key});

  @override
  Widget build(BuildContext context) {
    final color = urgencyColor(context, urgency);
    final critical = urgency == 'critical';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: critical ? color : color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            critical ? Icons.priority_high_rounded : Icons.bolt_rounded,
            size: 14,
            color: critical ? Theme.of(context).colorScheme.onPrimary : color,
          ),
          const SizedBox(width: 3),
          Text(
            context.tr('urg_$urgency'),
            style: TextStyle(
              color:
                  critical ? Theme.of(context).colorScheme.onPrimary : color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Hitung mundur menuju batas waktu. Diperbarui tiap 30 detik.
class DueCountdown extends StatefulWidget {
  final DateTime neededBy;
  final Color? color;

  const DueCountdown({super.key, required this.neededBy, this.color});

  @override
  State<DueCountdown> createState() => _DueCountdownState();
}

class _DueCountdownState extends State<DueCountdown> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final diff = widget.neededBy.difference(DateTime.now());
    final overdue = diff.isNegative;
    final soon = !overdue && diff.inMinutes < 60;
    final color = widget.color ??
        (overdue
            ? scheme.error
            : soon
                ? scheme.primary
                : scheme.onSurfaceVariant);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.timer_outlined, size: 15, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            overdue
                ? context.tr('due_overdue')
                : context.tr('due_in', {
                    'time': formatRemaining(context, diff),
                  }),
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                color: color, fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

/// Lingkaran bergradien berisi golongan darah.
class BloodBadge extends StatelessWidget {
  final String label;
  final double size;

  const BloodBadge(this.label, {super.key, this.size = 50});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.heroStart, palette.heroEnd],
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: size * 0.32,
        ),
      ),
    );
  }
}

/// Teks status permintaan yang sudah diterjemahkan.
String requestStatusText(BuildContext context, String status) =>
    context.tr('status_$status');

/// Ringkasan permintaan sebagai teks siap bagikan.
String buildShareText(BuildContext context, BloodRequest r, String dateText) {
  return context.tr('share_text', {
    'urgency': context.tr('urg_${r.urgency}'),
    'blood': r.bloodLabel,
    'patient': r.patientName,
    'units': r.unitsNeeded,
    'hospital': r.hospitalName,
    'deadline': r.neededBy == null
        ? context.tr('due_none')
        : context.tr('due_at', {'date': dateText}),
  });
}

/// Pesan galat dengan tombol coba lagi, dipakai di dalam daftar yang bisa ditarik.
class LoadError extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const LoadError({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 96),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_rounded, size: 52, color: scheme.outline),
          const SizedBox(height: 14),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 14),
          OutlinedButton(
              onPressed: onRetry, child: Text(context.tr('retry'))),
        ],
      ),
    );
  }
}

/// Kerangka kartu saat daftar sedang dimuat.
class CardSkeletonList extends StatelessWidget {
  const CardSkeletonList({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: 4,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, __) => Card(
        margin: EdgeInsets.zero,
        child: const Padding(
          padding: EdgeInsets.all(16),
          child: Row(
            children: [
              SkeletonBox(width: 50, height: 50, radius: 25),
              SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 160, height: 16),
                    SizedBox(height: 10),
                    SkeletonBox(height: 12),
                    SizedBox(height: 8),
                    SkeletonBox(width: 100, height: 12),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
