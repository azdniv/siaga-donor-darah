import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../models/blood_request.dart';
import '../providers/notification_provider.dart';
import '../services/api_client.dart';
import '../services/request_service.dart';
import '../utils/formatters.dart';
import '../widgets/app_widgets.dart';
import '../widgets/motion.dart';
import '../widgets/request_widgets.dart';

/// Daftar permintaan yang menunggu verifikasi admin (kritis di atas).
class AdminVerifyTab extends StatefulWidget {
  const AdminVerifyTab({super.key});

  @override
  State<AdminVerifyTab> createState() => _AdminVerifyTabState();
}

class _AdminVerifyTabState extends State<AdminVerifyTab> {
  late final RequestService _service;
  late final NotificationProvider _notif;
  List<BloodRequest> _items = [];
  final Set<int> _busy = {};
  bool _loading = true;
  String? _error;
  int _notifVersion = 0;

  void _onNotif() {
    if (_notif.version != _notifVersion) {
      _notifVersion = _notif.version;
      _load();
    }
  }

  @override
  void initState() {
    super.initState();
    _notif = context.read<NotificationProvider>();
    _notifVersion = _notif.version;
    _notif.addListener(_onNotif);
    _service = RequestService(context.read<ApiClient>());
    _load();
  }

  @override
  void dispose() {
    _notif.removeListener(_onNotif);
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _load() async {
    setState(() {
      _loading = _items.isEmpty;
      _error = null;
    });
    try {
      final data = await _service.pendingForAdmin();
      if (!mounted) return;
      setState(() {
        _items = data;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _approve(BloodRequest r) async {
    setState(() => _busy.add(r.id));
    try {
      final invited = await _service.verify(r.id, approve: true);
      if (!mounted) return;
      _snack(invited > 0
          ? context.tr('av_approved_n', {'n': invited})
          : context.tr('av_approved_0'));
      await _load();
    } on ApiException catch (e) {
      if (mounted) _snack(e.message);
    } finally {
      if (mounted) setState(() => _busy.remove(r.id));
    }
  }

  Future<void> _reject(BloodRequest r) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('av_reject_title')),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 2,
          decoration: InputDecoration(labelText: ctx.tr('av_reason')),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(ctx.tr('cancel'))),
          FilledButton(
            onPressed: () {
              final text = controller.text.trim();
              if (text.isEmpty) return;
              Navigator.pop(ctx, text);
            },
            child: Text(ctx.tr('av_reject')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reason == null || !mounted) return;

    setState(() => _busy.add(r.id));
    try {
      await _service.verify(r.id, approve: false, reason: reason);
      if (!mounted) return;
      _snack(context.tr('av_rejected'));
      await _load();
    } on ApiException catch (e) {
      if (mounted) _snack(e.message);
    } finally {
      if (mounted) setState(() => _busy.remove(r.id));
    }
  }

  Widget _card(BloodRequest r) {
    final busy = _busy.contains(r.id);
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 5, color: urgencyColor(context, r.urgency)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        BloodBadge(r.bloodLabel),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r.patientName,
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700)),
                              Text(
                                '${context.tr('req_units', {
                                      'n': r.unitsNeeded
                                    })} • ${r.hospitalName}',
                                style: TextStyle(
                                    fontSize: 12.5,
                                    color: scheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        UrgencyBadge(r.urgency),
                        if (r.neededBy != null)
                          DueCountdown(neededBy: r.neededBy!),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      context.tr('av_requester', {
                        'name': '${r.requesterName ?? '-'}'
                            '${r.requesterPhone != null ? ' (${r.requesterPhone})' : ''}'
                      }),
                      style: const TextStyle(fontSize: 13),
                    ),
                    Text(
                      '${context.tr('dt_coords')}: ${r.latitude.toStringAsFixed(5)}, ${r.longitude.toStringAsFixed(5)}',
                      style: const TextStyle(fontSize: 13),
                    ),
                    if (r.note != null && r.note!.isNotEmpty)
                      Text('${context.tr('dt_note')}: ${r.note}',
                          style: const TextStyle(fontSize: 13)),
                    Text(
                      context.tr('av_created',
                          {'date': formatDateTime(r.createdAt)}),
                      style: TextStyle(
                          fontSize: 12, color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: AppButton(
                            label: context.tr('av_reject'),
                            style: AppButtonStyle.outlined,
                            onPressed: busy ? null : () => _reject(r),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: AppButton(
                            label: context.tr('av_approve'),
                            icon: Icons.check_rounded,
                            loading: busy,
                            onPressed: busy ? null : () => _approve(r),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (_loading) return const CardSkeletonList();
    if (_error != null && _items.isEmpty) {
      return ListView(children: [LoadError(message: _error!, onRetry: _load)]);
    }
    if (_items.isEmpty) {
      return ListView(children: [
        EmptyState(
          icon: Icons.task_alt_rounded,
          title: context.tr('av_empty'),
          message: context.tr('av_empty_msg'),
        ),
      ]);
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, i) => FadeSlideIn(
        key: ValueKey(_items[i].id),
        delay: Duration(milliseconds: 40 * (i > 6 ? 6 : i)),
        child: _card(_items[i]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      RefreshIndicator(onRefresh: _load, child: _body());
}
