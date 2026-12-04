import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../models/app_notification.dart';
import '../providers/notification_provider.dart';
import '../utils/formatters.dart';
import '../widgets/app_widgets.dart';
import '../widgets/motion.dart';

/// Daftar notifikasi dikelompokkan per hari. Ketuk untuk menandai dibaca.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  String _group(BuildContext context, DateTime t) {
    final now = DateTime.now();
    final d = t.toLocal();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = today.difference(day).inDays;
    if (diff <= 0) return context.tr('nt_today');
    if (diff == 1) return context.tr('nt_yesterday');
    return context.tr('nt_older');
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotificationProvider>();
    final items = provider.items;
    final scheme = Theme.of(context).colorScheme;

    // Susun daftar datar: judul kelompok lalu isinya.
    final rows = <Object>[];
    String? last;
    for (final n in items) {
      final g = _group(context, n.createdAt);
      if (g != last) {
        rows.add(g);
        last = g;
      }
      rows.add(n);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('notifications')),
        actions: [
          TextButton(
            onPressed: provider.unread == 0 ? null : provider.markAllRead,
            child: Text(context.tr('nt_mark_all')),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: provider.refresh,
        child: items.isEmpty
            ? ListView(children: [
                EmptyState(
                  icon: Icons.notifications_none_rounded,
                  title: context.tr('nt_empty'),
                  message: context.tr('nt_empty_msg'),
                ),
              ])
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                itemCount: rows.length,
                itemBuilder: (_, i) {
                  final row = rows[i];
                  if (row is String) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
                      child: Text(row,
                          style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurfaceVariant)),
                    );
                  }
                  final n = row as AppNotification;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: FadeSlideIn(
                      key: ValueKey(n.id),
                      child: AppCard(
                        padding: const EdgeInsets.all(12),
                        color: n.isRead
                            ? null
                            : scheme.primaryContainer.withValues(alpha: 0.45),
                        onTap: () => provider.markRead(n),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: n.isRead
                                  ? scheme.surfaceContainerHighest
                                  : scheme.primary,
                              child: Icon(
                                _iconFor(n.title),
                                size: 20,
                                color: n.isRead
                                    ? scheme.onSurfaceVariant
                                    : scheme.onPrimary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(n.text.title,
                                      style: TextStyle(
                                          fontWeight: n.isRead
                                              ? FontWeight.w500
                                              : FontWeight.w800)),
                                  const SizedBox(height: 2),
                                  Text(n.text.message,
                                      style: const TextStyle(fontSize: 13.5)),
                                  const SizedBox(height: 4),
                                  Text(formatDateTime(n.createdAt),
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: scheme.onSurfaceVariant)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}

/// Ikon menurut jenis notifikasi (dikenali dari judul asli dari server).
IconData _iconFor(String title) {
  if (title.contains('Dibutuhkan darah')) return Icons.water_drop_rounded;
  if (title.contains('diperluas')) return Icons.radar_rounded;
  if (title.contains('kedaluwarsa')) return Icons.timer_off_outlined;
  if (title.contains('disetujui')) return Icons.verified_rounded;
  if (title.contains('ditolak')) return Icons.cancel_outlined;
  if (title.contains('menyanggupi')) return Icons.volunteer_activism_rounded;
  if (title.contains('membatalkan')) return Icons.person_off_outlined;
  if (title.contains('Jadwal')) return Icons.schedule_rounded;
  if (title.contains('Terima kasih')) return Icons.favorite_rounded;
  if (title.contains('Acara donor')) return Icons.event_rounded;
  return Icons.notifications_active_rounded;
}
