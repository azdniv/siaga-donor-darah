import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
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
import '../widgets/status_chip.dart';
import 'map_view_screen.dart';

/// Daftar permintaan yang menunggu verifikasi admin (kritis di atas).
class AdminVerifyTab extends StatefulWidget {
  const AdminVerifyTab({super.key});

  @override
  State<AdminVerifyTab> createState() => _AdminVerifyTabState();
}

class _AdminVerifyTabState extends State<AdminVerifyTab> {
  late final RequestService _service;
  late final ApiClient _api;
  late final NotificationProvider _notif;
  final _search = TextEditingController();
  Timer? _debounce;
  String _group = 'pending'; // pending | approved | rejected
  String _urgency = 'all'; // all | critical | urgent | normal
  Map<String, int> _summary = const {};
  List<Map<String, dynamic>> _raw = [];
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
    _api = context.read<ApiClient>();
    _service = RequestService(_api);
    _load();
  }

  @override
  void dispose() {
    _notif.removeListener(_onNotif);
    _debounce?.cancel();
    _search.dispose();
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
      final params = <String, String>{'group': _group};
      if (_urgency != 'all') params['urgency'] = _urgency;
      final q = _search.text.trim();
      if (q.isNotEmpty) params['q'] = q;
      final raw = await _api
          .get('/admin/requests?${Uri(queryParameters: params).query}') as List<dynamic>;
      final sum =
          await _api.get('/admin/requests-summary') as Map<String, dynamic>;
      if (!mounted) return;
      final rows = raw.cast<Map<String, dynamic>>();
      setState(() {
        _raw = rows;
        _items = rows.map(BloodRequest.fromJson).toList();
        _summary = {
          'pending': (sum['pending'] as num).toInt(),
          'approved': (sum['approved'] as num).toInt(),
          'rejected': (sum['rejected'] as num).toInt(),
        };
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
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _RejectDialog(),
    );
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
                    TextButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => MapViewScreen(
                            point: LatLng(r.latitude, r.longitude),
                            title: r.hospitalName,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.map_outlined, size: 18),
                      label: Text(context.tr('map_view')),
                      style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(0, 34),
                          alignment: Alignment.centerLeft),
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
          title: context.tr(_group == 'pending' ? 'av_empty' : 'av_empty_group'),
          message: context.tr(_group == 'pending' ? 'av_empty_msg' : 'av_empty_group_msg'),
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
        child: _group == 'pending'
            ? _card(_items[i])
            : _historyCard(_items[i], _raw[i]),
      ),
    );
  }

  Widget _historyCard(BloodRequest r, Map<String, dynamic> raw) {
    final scheme = Theme.of(context).colorScheme;
    final verifier = raw['verifier_name'] as String?;
    final verifiedAt = DateTime.tryParse('${raw['verified_at']}')?.toLocal();
    final accepted = (raw['accepted_count'] as num?)?.toInt() ?? 0;
    final rejected = _group == 'rejected';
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
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700)),
                              Text(
                                '${r.hospitalName} • ${context.tr('req_units', {
                                      'n': r.unitsNeeded
                                    })}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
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
                        StatusChip(r.status),
                        UrgencyBadge(r.urgency),
                        if (!rejected)
                          Text(context.tr('av_accepted_n', {'n': accepted}),
                              style: TextStyle(
                                  fontSize: 12.5,
                                  color: scheme.onSurfaceVariant)),
                      ],
                    ),
                    if (rejected && (r.rejectReason ?? '').isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                          context.tr('av_reason_line',
                              {'reason': r.rejectReason!}),
                          style: const TextStyle(fontSize: 13)),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      context.tr('av_verified_by', {
                        'name': verifier ?? '-',
                        'date': verifiedAt == null ? '-' : formatDateTime(verifiedAt),
                      }),
                      style: TextStyle(
                          fontSize: 12, color: scheme.onSurfaceVariant),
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

  void _setGroup(String g) {
    if (g == _group) return;
    setState(() {
      _group = g;
      _loading = true;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    String count(String k) => _summary[k] == null ? '' : ' (${_summary[k]})';
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                    value: 'pending',
                    label: Text('${context.tr('av_tab_pending')}${count('pending')}',
                        maxLines: 1, overflow: TextOverflow.ellipsis)),
                ButtonSegment(
                    value: 'approved',
                    label: Text('${context.tr('av_tab_approved')}${count('approved')}',
                        maxLines: 1, overflow: TextOverflow.ellipsis)),
                ButtonSegment(
                    value: 'rejected',
                    label: Text('${context.tr('av_tab_rejected')}${count('rejected')}',
                        maxLines: 1, overflow: TextOverflow.ellipsis)),
              ],
              selected: {_group},
              onSelectionChanged: (v) => _setGroup(v.first),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onChanged: (_) {
              setState(() {});
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 350), _load);
            },
            decoration: InputDecoration(
              hintText: context.tr('av_search_hint'),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _search.clear();
                        setState(() {});
                        _load();
                      },
                    ),
            ),
          ),
        ),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            children: [
              for (final u in const ['all', 'critical', 'urgent', 'normal'])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(u == 'all'
                        ? context.tr('au_filter_all')
                        : context.tr('urg_$u')),
                    selected: _urgency == u,
                    selectedColor: u == 'all'
                        ? scheme.primaryContainer
                        : urgencyColor(context, u).withValues(alpha: 0.18),
                    onSelected: (_) {
                      setState(() {
                        _urgency = u;
                        _loading = true;
                      });
                      _load();
                    },
                  ),
                ),
            ],
          ),
        ),
        Expanded(child: RefreshIndicator(onRefresh: _load, child: _body())),
      ],
    );
  }
}

/// Dialog alasan penolakan. Controller dimiliki dialog sendiri supaya baru dibuang
/// setelah animasi tutup selesai (membuang di luar dialog menyebabkan layar error merah).
class _RejectDialog extends StatefulWidget {
  const _RejectDialog();

  @override
  State<_RejectDialog> createState() => _RejectDialogState();
}

class _RejectDialogState extends State<_RejectDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.tr('av_reject_title')),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLines: 2,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(labelText: context.tr('av_reason')),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.tr('cancel'))),
        FilledButton(
          onPressed: _submit,
          child: Text(context.tr('av_reject')),
        ),
      ],
    );
  }
}
