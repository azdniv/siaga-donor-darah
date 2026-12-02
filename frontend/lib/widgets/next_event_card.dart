import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../models/donor_event.dart';
import '../screens/event_detail_screen.dart';
import '../screens/events_screen.dart';
import '../services/api_client.dart';
import '../services/event_service.dart';
import '../theme/app_theme.dart';
import '../utils/event_format.dart';
import 'app_widgets.dart';
import 'motion.dart';

/// Kartu di beranda: acara donor terdekat berikutnya, atau ajakan melihat semua.
class NextEventCard extends StatefulWidget {
  const NextEventCard({super.key});

  @override
  State<NextEventCard> createState() => _NextEventCardState();
}

class _NextEventCardState extends State<NextEventCard> {
  DonorEvent? _event;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await EventService(context.read<ApiClient>()).upcoming();
      if (!mounted) return;
      setState(() {
        _event = list.isEmpty ? null : list.first;
        _loaded = true;
      });
    } on ApiException catch (_) {
      if (mounted) setState(() => _loaded = true);
    }
  }

  Future<void> _open() async {
    final e = _event;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => e == null
          ? const EventsScreen()
          : EventDetailScreen(event: e),
    ));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final e = _event;
    final start = e?.startsAt.toLocal();

    return AppCard(
      onTap: _open,
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: e == null ? scheme.primaryContainer : null,
              gradient: e == null
                  ? null
                  : LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [palette.heroStart, palette.heroEnd],
                    ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: e == null
                ? Icon(Icons.event_available_rounded, color: scheme.primary)
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('${start!.day}',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              height: 1.05)),
                      Text(context.tr('mon_${start.month}').toUpperCase(),
                          style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800)),
                    ],
                  ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('next_event_title'),
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: e == null
                            ? scheme.onSurfaceVariant
                            : scheme.primary)),
                const SizedBox(height: 2),
                if (!_loaded)
                  const SkeletonBox(width: 160, height: 14)
                else if (e == null)
                  Text(context.tr('next_event_none'),
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 15))
                else ...[
                  Text(e.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 15)),
                  Text(
                    '${eventTimeRange(context, e)} • ${e.locationName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 13, color: scheme.onSurfaceVariant),
                  ),
                ],
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
        ],
      ),
    );
  }
}
