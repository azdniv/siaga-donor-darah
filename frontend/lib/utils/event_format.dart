import 'package:flutter/widgets.dart';

import '../l10n/strings.dart';
import '../models/donor_event.dart';

String _two(int n) => n.toString().padLeft(2, '0');

/// Jam lokal: 09.00
String eventHm(DateTime d) {
  final l = d.toLocal();
  return '${_two(l.hour)}.${_two(l.minute)}';
}

/// Tanggal lokal dengan nama hari: Sab, 5 Des 2026
String eventDay(BuildContext context, DateTime d) {
  final l = d.toLocal();
  return '${context.tr('dow_${l.weekday}')}, ${l.day} '
      '${context.tr('mon_${l.month}')} ${l.year}';
}

/// Rentang waktu acara. Bila beda hari, tanggal akhir ikut ditulis.
String eventTimeRange(BuildContext context, DonorEvent e) {
  final s = e.startsAt.toLocal();
  final f = e.endsAt.toLocal();
  final sameDay = s.year == f.year && s.month == f.month && s.day == f.day;
  if (sameDay) return '${eventHm(s)} - ${eventHm(f)}';
  return '${eventHm(s)} - ${f.day} ${context.tr('mon_${f.month}')} ${eventHm(f)}';
}

String kmText(BuildContext context, double km) =>
    context.tr('ev_km', {'km': km.toStringAsFixed(km < 10 ? 1 : 0)});
