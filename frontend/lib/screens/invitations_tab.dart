import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../config.dart';
import '../models/donor_profile.dart';
import '../models/invitation.dart';
import '../providers/auth_provider.dart';
import '../providers/notification_provider.dart';
import '../services/api_client.dart';
import '../services/invitation_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/app_widgets.dart';
import '../widgets/eta_sheet.dart';
import '../widgets/motion.dart';
import '../widgets/request_widgets.dart';
import 'donor_profile_screen.dart';
import 'map_view_screen.dart';

/// Tab Undangan: undangan donor yang masuk, dan riwayat donor.
class InvitationsTab extends StatefulWidget {
  const InvitationsTab({super.key});

  @override
  State<InvitationsTab> createState() => _InvitationsTabState();
}

class _InvitationsTabState extends State<InvitationsTab> {
  late final InvitationService _service;
  late final NotificationProvider _notif;
  List<Invitation> _invitations = [];
  List<DonationRecord> _history = [];
  final Set<int> _busy = {};
  DonorProfile? _profile;
  int _segment = 0; // 0 undangan, 1 jadwal, 2 riwayat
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
    _service = InvitationService(context.read<ApiClient>());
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
      _loading = _invitations.isEmpty && _history.isEmpty;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _service.invitations(),
        _service.history(),
        _service.profile(),
      ]);
      if (!mounted) return;
      setState(() {
        _invitations = results[0] as List<Invitation>;
        _history = results[1] as List<DonationRecord>;
        _profile = results[2] as DonorProfile?;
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

  Future<void> _respond(Invitation inv, bool accept) async {
    DateTime? eta;
    if (accept) {
      eta = await showEtaSheet(context, neededBy: inv.neededBy);
      if (eta == null || !mounted) return;
    }
    setState(() => _busy.add(inv.requestId));
    try {
      await _service.respond(inv.requestId, accept: accept, eta: eta);
      if (!mounted) return;
      _snack(context.tr(accept ? 'iv_accepted_thanks' : 'iv_declined'));
      await _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      _snack(e.message);
      await _load();
    } finally {
      if (mounted) setState(() => _busy.remove(inv.requestId));
    }
  }

  Future<void> _changeEta(Invitation inv) async {
    final eta = await showEtaSheet(context,
        neededBy: inv.neededBy, initial: inv.etaAt, isUpdate: true);
    if (eta == null || !mounted) return;
    setState(() => _busy.add(inv.requestId));
    try {
      await _service.updateEta(inv.requestId, eta);
      if (!mounted) return;
      _snack(context.tr('eta_saved'));
      await _load();
    } on ApiException catch (e) {
      if (mounted) _snack(e.message);
    } finally {
      if (mounted) setState(() => _busy.remove(inv.requestId));
    }
  }

  Future<void> _withdraw(Invitation inv) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.tr('eta_withdraw_title')),
        content: Text(ctx.tr('eta_withdraw_msg')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(ctx.tr('cancel'))),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(ctx.tr('eta_withdraw_yes'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy.add(inv.requestId));
    try {
      await _service.withdraw(inv.requestId);
      if (!mounted) return;
      _snack(context.tr('eta_withdrawn'));
      await _load();
    } on ApiException catch (e) {
      if (mounted) _snack(e.message);
    } finally {
      if (mounted) setState(() => _busy.remove(inv.requestId));
    }
  }

  Widget _statusPill(Invitation inv) {
    final palette = context.palette;
    final scheme = Theme.of(context).colorScheme;
    final closedPending = inv.requestClosed && (inv.status == 'notified' || inv.status == 'accepted');
    final color = closedPending
        ? scheme.onSurfaceVariant
        : switch (inv.status) {
            'notified' => palette.warning,
            'accepted' => palette.info,
            'donated' => palette.success,
            _ => scheme.onSurfaceVariant,
          };
    final label =
        closedPending ? context.tr('iv_closed') : context.tr('iv_s_${inv.status}');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(label,
          style: TextStyle(
              color: color, fontSize: 12, fontWeight: FontWeight.w700)),
    );
  }

  Widget _invitationCard(Invitation inv) {
    final scheme = Theme.of(context).colorScheme;
    final busy = _busy.contains(inv.requestId);
    final stripe = inv.canRespond
        ? urgencyColor(context, inv.urgency)
        : scheme.outlineVariant;

    return AppCard(
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 5, color: stripe),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        BloodBadge(inv.bloodLabel),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(inv.hospitalName,
                                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700)),
                              Text(
                                '${context.tr('iv_distance', {
                                      'km': inv.distanceKm.toStringAsFixed(1)
                                    })} • ${context.tr('req_units', {
                                      'n': inv.unitsNeeded
                                    })}',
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
                        if (inv.urgency != 'normal') UrgencyBadge(inv.urgency),
                        if (inv.neededBy != null && !inv.requestClosed)
                          DueCountdown(neededBy: inv.neededBy!),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(context.tr('iv_patient', {'name': inv.patientName}),
                        style: const TextStyle(fontSize: 13)),
                    if (inv.note != null && inv.note!.isNotEmpty)
                      Text(context.tr('iv_note', {'note': inv.note!}),
                          style: const TextStyle(fontSize: 13)),
                    Text(
                      context.tr('iv_invited_at',
                          {'date': formatDateTime(inv.notifiedAt)}),
                      style: TextStyle(
                          fontSize: 12, color: scheme.onSurfaceVariant),
                    ),
                    TextButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => MapViewScreen(
                            point: LatLng(inv.latitude, inv.longitude),
                            title: inv.hospitalName,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.map_outlined, size: 18),
                      label: Text(context.tr('map_view')),
                      style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(0, 36),
                          alignment: Alignment.centerLeft),
                    ),
                    const SizedBox(height: 8),
                    if (inv.canRespond)
                      Row(
                        children: [
                          Expanded(
                            child: AppButton(
                              label: context.tr('iv_decline'),
                              style: AppButtonStyle.outlined,
                              onPressed:
                                  busy ? null : () => _respond(inv, false),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: AppButton(
                              label: context.tr('iv_accept'),
                              icon: Icons.favorite_rounded,
                              loading: busy,
                              onPressed:
                                  busy ? null : () => _respond(inv, true),
                            ),
                          ),
                        ],
                      )
                    else
                      _statusPill(inv),
                    if (inv.status == 'accepted' && !inv.requestClosed) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.event_available_rounded,
                                size: 20, color: scheme.onPrimaryContainer),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                inv.etaAt == null
                                    ? context.tr('eta_none')
                                    : context.tr('eta_arrive',
                                        {'time': formatWhen(inv.etaAt!)}),
                                style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: scheme.onPrimaryContainer),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: AppButton(
                              label: context.tr('eta_withdraw'),
                              style: AppButtonStyle.outlined,
                              onPressed: busy ? null : () => _withdraw(inv),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: AppButton(
                              label: context.tr('eta_change'),
                              icon: Icons.edit_calendar_rounded,
                              style: AppButtonStyle.tonal,
                              onPressed: busy ? null : () => _changeEta(inv),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _historyCard(DonationRecord d) {
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          BloodBadge(d.bloodLabel, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(d.hospitalName,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(formatDate(d.donatedAt),
                    style: TextStyle(
                        fontSize: 12.5,
                        color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
          Icon(Icons.favorite_rounded, color: context.palette.success),
        ],
      ),
    );
  }

  /// Kartu ringkas: kapan boleh donor lagi.
  Widget _eligibilityCard() {
    final scheme = Theme.of(context).colorScheme;
    final p = _profile;
    final palette = context.palette;
    String title;
    String? sub;
    bool ready = true;
    if (p == null || p.lastDonationDate == null) {
      title = context.tr('sc_can_now');
      sub = context.tr('sc_never');
    } else {
      final next = p.nextEligibleDate(AppConfig.donorIntervalDays)!;
      final today = DateTime.now();
      final days = next
          .difference(DateTime(today.year, today.month, today.day))
          .inDays;
      ready = days <= 0;
      title = ready
          ? context.tr('sc_can_now')
          : context.tr('sc_can_on', {'date': formatDate(next)});
      sub = ready ? null : context.tr('sc_days_left', {'n': days});
    }
    final color = ready ? palette.success : palette.warning;
    return AppCard(
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: color.withValues(alpha: 0.16),
            child: Icon(
                ready ? Icons.favorite_rounded : Icons.hourglass_bottom_rounded,
                color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('sc_next_title'),
                    style: TextStyle(
                        fontSize: 12.5, color: scheme.onSurfaceVariant)),
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15.5)),
                if (sub != null)
                  Text(sub,
                      style: TextStyle(
                          color: color, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Invitation> get _schedule {
    final list = _invitations
        .where((i) => i.status == 'accepted' && !i.requestClosed)
        .toList();
    list.sort((a, b) {
      final x = a.etaAt ?? DateTime.now().add(const Duration(days: 365));
      final y = b.etaAt ?? DateTime.now().add(const Duration(days: 365));
      return x.compareTo(y);
    });
    return list;
  }

  Widget _list() {
    if (_loading) return const CardSkeletonList();
    if (_error != null && _invitations.isEmpty && _history.isEmpty) {
      return ListView(children: [LoadError(message: _error!, onRetry: _load)]);
    }

    if (_segment == 1) {
      final items = _schedule;
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _eligibilityCard(),
          const SizedBox(height: 16),
          if (items.isEmpty)
            EmptyState(
              icon: Icons.event_busy_rounded,
              title: context.tr('sc_empty'),
              message: context.tr('sc_empty_msg'),
            )
          else ...[
            Text(context.tr('sc_upcoming'),
                style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 10),
            for (final inv in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FadeSlideIn(child: _invitationCard(inv)),
              ),
          ],
        ],
      );
    }

    final showHistory = _segment == 2;
    final count = showHistory ? _history.length : _invitations.length;
    if (count == 0) {
      final profile = context.watch<AuthProvider>().user?.donor;
      final needsProfile = !showHistory && (profile == null || !profile.bloodKnown);
      return ListView(children: [
        EmptyState(
          icon: showHistory ? Icons.history_rounded : Icons.mail_outline_rounded,
          title: context.tr(showHistory ? 'iv_history_empty' : 'iv_empty'),
          message: context.tr(showHistory
              ? 'iv_history_empty_msg'
              : (profile != null && !profile.bloodKnown
                  ? 'iv_empty_unknown_msg'
                  : 'iv_empty_msg')),
          action: needsProfile
              ? AppButton(
                  label: context.tr('iv_complete_profile'),
                  icon: Icons.volunteer_activism_rounded,
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const DonorProfileScreen()),
                  ),
                )
              : null,
        ),
      ]);
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: count + (showHistory ? 1 : 0),
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        if (showHistory) {
          if (i == 0) {
            return Text(context.tr('iv_total', {'n': _history.length}),
                style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 15));
          }
          return FadeSlideIn(child: _historyCard(_history[i - 1]));
        }
        return FadeSlideIn(
          key: ValueKey(_invitations[i].matchId),
          delay: Duration(milliseconds: 40 * (i > 6 ? 6 : i)),
          child: _invitationCard(_invitations[i]),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: 0,
                  label: Text(
                      context.tr('iv_tab_invites', {'n': _invitations.length}),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
                ButtonSegment(
                  value: 1,
                  label: Text(
                      context.tr('iv_tab_schedule', {'n': _schedule.length}),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
                ButtonSegment(
                  value: 2,
                  label: Text(
                      context.tr('iv_tab_history', {'n': _history.length}),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
              ],
              selected: {_segment},
              onSelectionChanged: (s) => setState(() => _segment = s.first),
            ),
          ),
        ),
        Expanded(child: RefreshIndicator(onRefresh: _load, child: _list())),
      ],
    );
  }
}
