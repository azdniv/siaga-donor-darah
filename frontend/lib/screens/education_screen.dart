import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/motion.dart';
import 'eligibility_check_screen.dart';

/// Pusat edukasi donor: syarat, persiapan, kecocokan golongan darah, dan FAQ.
class EducationScreen extends StatelessWidget {
  const EducationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.tr('edu_title')),
          bottom: TabBar(
            labelPadding: const EdgeInsets.symmetric(horizontal: 4),
            labelStyle:
                const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
            unselectedLabelStyle:
                const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
            tabs: [
              Tab(text: context.tr('edu_tab_req')),
              Tab(text: context.tr('edu_tab_prep')),
              Tab(text: context.tr('edu_tab_types')),
              Tab(text: context.tr('edu_tab_faq')),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _RequirementsTab(),
            _PreparationTab(),
            _BloodTypesTab(),
            _FaqTab(),
          ],
        ),
      ),
    );
  }
}

EdgeInsets _pagePadding = const EdgeInsets.fromLTRB(16, 16, 16, 28);

Widget _heading(BuildContext context, String text, {IconData? icon, Color? color}) {
  final scheme = Theme.of(context).colorScheme;
  return Padding(
    padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
    child: Row(
      children: [
        if (icon != null) ...[
          Icon(icon, size: 20, color: color ?? scheme.primary),
          const SizedBox(width: 8),
        ],
        Expanded(
          child: Text(
            text,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    ),
  );
}

Widget _note(BuildContext context, String text) {
  final scheme = Theme.of(context).colorScheme;
  return Padding(
    padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline_rounded,
            size: 16, color: scheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
          ),
        ),
      ],
    ),
  );
}

/// Daftar butir dengan ikon kecil di depan tiap baris.
class _Bullets extends StatelessWidget {
  final List<String> keys;
  final IconData icon;
  final Color color;

  const _Bullets({required this.keys, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final k in keys)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(icon, size: 18, color: color),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(context.tr(k))),
              ],
            ),
          ),
      ],
    );
  }
}

class _RequirementsTab extends StatelessWidget {
  const _RequirementsTab();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final scheme = Theme.of(context).colorScheme;
    const rows = [
      (Icons.cake_outlined, 'edu_r_age'),
      (Icons.monitor_weight_outlined, 'edu_r_weight'),
      (Icons.water_drop_outlined, 'edu_r_hb'),
      (Icons.monitor_heart_outlined, 'edu_r_bp'),
      (Icons.favorite_border_rounded, 'edu_r_pulse'),
      (Icons.event_repeat_rounded, 'edu_r_gap'),
    ];
    return ListView(
      padding: _pagePadding,
      children: [
        FadeSlideIn(
          child: AppCard(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                  builder: (_) => const EligibilityCheckScreen()),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(Icons.fact_check_rounded,
                      color: scheme.primary, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.tr('edu_check_title'),
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 15.5)),
                      const SizedBox(height: 2),
                      Text(context.tr('edu_check_sub'),
                          style: TextStyle(
                              fontSize: 13,
                              color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded,
                    color: scheme.onSurfaceVariant),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        _heading(context, context.tr('edu_req_title'),
            icon: Icons.checklist_rounded),
        FadeSlideIn(
          delay: const Duration(milliseconds: 80),
          child: AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0) const Divider(height: 1, indent: 68),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(rows[i].$1,
                              color: scheme.primary, size: 22),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(context.tr('${rows[i].$2}_t'),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800)),
                              const SizedBox(height: 2),
                              Text(context.tr('${rows[i].$2}_v'),
                                  style: TextStyle(
                                      color: scheme.onSurfaceVariant)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        _heading(context, context.tr('edu_defer_title'),
            icon: Icons.schedule_rounded, color: palette.warning),
        FadeSlideIn(
          delay: const Duration(milliseconds: 140),
          child: AppCard(
            child: _Bullets(
              keys: const ['edu_d1', 'edu_d2', 'edu_d3', 'edu_d4'],
              icon: Icons.schedule_rounded,
              color: palette.warning,
            ),
          ),
        ),
        const SizedBox(height: 18),
        _heading(context, context.tr('edu_never_title'),
            icon: Icons.block_rounded, color: scheme.error),
        FadeSlideIn(
          delay: const Duration(milliseconds: 200),
          child: AppCard(
            child: _Bullets(
              keys: const [
                'edu_n1',
                'edu_n2',
                'edu_n3',
                'edu_n4',
                'edu_n5',
                'edu_n6',
              ],
              icon: Icons.block_rounded,
              color: scheme.error,
            ),
          ),
        ),
        const SizedBox(height: 14),
        _note(context, context.tr('edu_req_note')),
        const SizedBox(height: 8),
        _note(context, context.tr('edu_sources')),
      ],
    );
  }
}

class _PreparationTab extends StatelessWidget {
  const _PreparationTab();

  Widget _stage(BuildContext context, int step, String titleKey,
      List<String> keys, IconData icon, int delay) {
    final scheme = Theme.of(context).colorScheme;
    return FadeSlideIn(
      delay: Duration(milliseconds: delay),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: scheme.primary,
                  child: Text('$step',
                      style: TextStyle(
                          color: scheme.onPrimary,
                          fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(context.tr(titleKey),
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 16)),
                ),
                Icon(icon, color: scheme.primary),
              ],
            ),
            const SizedBox(height: 8),
            _Bullets(
                keys: keys,
                icon: Icons.check_circle_rounded,
                color: scheme.primary),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: _pagePadding,
      children: [
        _stage(context, 1, 'edu_before',
            const ['edu_b1', 'edu_b2', 'edu_b3', 'edu_b4', 'edu_b5'],
            Icons.event_available_rounded, 0),
        const SizedBox(height: 14),
        _stage(context, 2, 'edu_during',
            const ['edu_s1', 'edu_s2', 'edu_s3', 'edu_s4'],
            Icons.water_drop_rounded, 80),
        const SizedBox(height: 14),
        _stage(context, 3, 'edu_after',
            const ['edu_a1', 'edu_a2', 'edu_a3', 'edu_a4', 'edu_a5'],
            Icons.self_improvement_rounded, 160),
        const SizedBox(height: 14),
        _note(context, context.tr('edu_prep_note')),
      ],
    );
  }
}

class _BloodTypesTab extends StatelessWidget {
  const _BloodTypesTab();

  /// Penerima -> golongan yang boleh menjadi pendonor sel darah merah.
  static const Map<String, List<String>> _canReceive = {
    'O-': ['O-'],
    'O+': ['O+', 'O-'],
    'A-': ['A-', 'O-'],
    'A+': ['A+', 'A-', 'O+', 'O-'],
    'B-': ['B-', 'O-'],
    'B+': ['B+', 'B-', 'O+', 'O-'],
    'AB-': ['AB-', 'A-', 'B-', 'O-'],
    'AB+': ['AB+', 'AB-', 'A+', 'A-', 'B+', 'B-', 'O+', 'O-'],
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: _pagePadding,
      children: [
        _heading(context, context.tr('edu_types_title'),
            icon: Icons.water_drop_rounded),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
          child: Text(context.tr('edu_types_sub'),
              style: TextStyle(color: scheme.onSurfaceVariant)),
        ),
        for (final e in _canReceive.entries)
          FadeSlideIn(
            delay: Duration(milliseconds: 40 * _canReceive.keys.toList().indexOf(e.key)),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                child: Row(
                  children: [
                    _TypeDot(e.key),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.tr('edu_can_receive'),
                              style: TextStyle(
                                  fontSize: 12,
                                  color: scheme.onSurfaceVariant)),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final d in e.value)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: scheme.primaryContainer,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    d,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: scheme.onPrimaryContainer,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        _note(context, context.tr('edu_t_fact1')),
        const SizedBox(height: 6),
        _note(context, context.tr('edu_t_fact2')),
        const SizedBox(height: 6),
        _note(context, context.tr('edu_types_note')),
      ],
    );
  }
}

class _TypeDot extends StatelessWidget {
  final String label;

  const _TypeDot(this.label);

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: 54,
      height: 54,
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
        style: const TextStyle(
            color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17),
      ),
    );
  }
}

class _FaqTab extends StatelessWidget {
  const _FaqTab();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    return ListView(
      padding: _pagePadding,
      children: [
        _heading(context, context.tr('edu_faq_title'),
            icon: Icons.help_outline_rounded),
        FadeSlideIn(
          child: AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 1; i <= 7; i++) ...[
                  if (i > 1) const Divider(height: 1),
                  Theme(
                    data: Theme.of(context)
                        .copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      tilePadding:
                          const EdgeInsets.symmetric(horizontal: 16),
                      childrenPadding:
                          const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      title: Text(context.tr('faq_q$i'),
                          style: const TextStyle(
                              fontWeight: FontWeight.w700)),
                      children: [
                        Text(context.tr('faq_a$i'),
                            style:
                                TextStyle(color: scheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        _heading(context, context.tr('edu_myths_title'),
            icon: Icons.fact_check_outlined),
        for (var i = 1; i <= 4; i++)
          FadeSlideIn(
            delay: Duration(milliseconds: 60 * i),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _MythLine(
                      label: context.tr('edu_myth'),
                      text: context.tr('myth_$i'),
                      color: scheme.error,
                      icon: Icons.close_rounded,
                    ),
                    const SizedBox(height: 10),
                    _MythLine(
                      label: context.tr('edu_fact'),
                      text: context.tr('fact_$i'),
                      color: palette.success,
                      icon: Icons.check_rounded,
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _MythLine extends StatelessWidget {
  final String label;
  final String text;
  final Color color;
  final IconData icon;

  const _MythLine({
    required this.label,
    required this.text,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$label: ',
                  style: TextStyle(fontWeight: FontWeight.w800, color: color),
                ),
                TextSpan(text: text),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
