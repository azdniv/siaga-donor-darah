import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../providers/settings_provider.dart';

/// Hiasan latar hero: tetes dan tanda plus transparan, plus garis detak
/// jantung (ECG) yang pelan-pelan bergerak. Hanya dekorasi, tidak bisa disentuh.
class HeroDecor extends StatefulWidget {
  const HeroDecor({super.key});

  @override
  State<HeroDecor> createState() => _HeroDecorState();
}

class _HeroDecorState extends State<HeroDecor>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 3600))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(painter: _HeroPainter(_c.value)),
        ),
      ),
    );
  }
}

class _HeroPainter extends CustomPainter {
  final double t;

  _HeroPainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final soft = Paint()..color = Colors.white.withValues(alpha: 0.08);

    void drop(double fx, double fy, double r) {
      final c = Offset(size.width * fx, size.height * fy);
      final p = Path()
        ..moveTo(c.dx, c.dy - r * 1.5)
        ..cubicTo(c.dx + r * 0.2, c.dy - r * 0.8, c.dx + r, c.dy - r * 0.2,
            c.dx + r, c.dy + r * 0.4)
        ..arcToPoint(Offset(c.dx - r, c.dy + r * 0.4),
            radius: Radius.circular(r), clockwise: true)
        ..cubicTo(c.dx - r, c.dy - r * 0.2, c.dx - r * 0.2, c.dy - r * 0.8,
            c.dx, c.dy - r * 1.5)
        ..close();
      canvas.drawPath(p, soft);
    }

    void plus(double fx, double fy, double s) {
      final c = Offset(size.width * fx, size.height * fy);
      final w = s * 0.34;
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(center: c, width: s, height: w),
              Radius.circular(w / 2)),
          soft);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(center: c, width: w, height: s),
              Radius.circular(w / 2)),
          soft);
    }

    drop(0.10, 0.28, 16);
    drop(0.90, 0.22, 12);
    drop(0.80, 0.78, 20);
    drop(0.18, 0.80, 10);
    drop(0.52, 0.10, 8);
    plus(0.28, 0.14, 16);
    plus(0.70, 0.40, 12);
    plus(0.06, 0.58, 12);
    plus(0.94, 0.60, 14);

    // Garis ECG: satu siklus tiap 130 px.
    final y = size.height * 0.44;
    const cycle = 130.0;
    final path = Path()..moveTo(0, y);
    for (double x = 0; x < size.width; x += cycle) {
      path
        ..lineTo(x + 32, y)
        ..lineTo(x + 40, y - 6)
        ..lineTo(x + 48, y)
        ..lineTo(x + 60, y)
        ..lineTo(x + 66, y + 8)
        ..lineTo(x + 74, y - 36)
        ..lineTo(x + 82, y + 20)
        ..lineTo(x + 88, y)
        ..lineTo(x + 104, y - 9)
        ..lineTo(x + 114, y)
        ..lineTo(x + cycle, y);
    }
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.white.withValues(alpha: 0.12);
    canvas.drawPath(path, base);

    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final m = metrics.first;
    final len = m.length;
    final head = t * len * 1.3;
    final tail = math.max(0.0, head - len * 0.28);
    final end = math.min(len, head);
    if (end > tail) {
      final glow = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white.withValues(alpha: 0.55);
      canvas.drawPath(m.extractPath(tail, end), glow);
    }
  }

  @override
  bool shouldRepaint(_HeroPainter old) => old.t != t;
}

/// Tombol bulat terang/gelap. Hanya dua pilihan, tanpa "ikuti sistem".
class ThemeToggle extends StatelessWidget {
  /// true bila dipakai di atas latar merah (hero): ikon putih transparan.
  final bool onHero;

  const ThemeToggle({super.key, this.onHero = true});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final dark = settings.themeMode == ThemeMode.dark;
    final scheme = Theme.of(context).colorScheme;
    final fg = onHero ? Colors.white : scheme.onSurfaceVariant;
    final bg = onHero
        ? Colors.white.withValues(alpha: 0.2)
        : scheme.surfaceContainerHighest;
    return Tooltip(
      message: context.tr(dark ? 'theme_light' : 'theme_dark'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () =>
            settings.setThemeMode(dark ? ThemeMode.light : ThemeMode.dark),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            transitionBuilder: (child, anim) => RotationTransition(
              turns: Tween<double>(begin: 0.75, end: 1).animate(anim),
              child: FadeTransition(opacity: anim, child: child),
            ),
            child: Icon(
              dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              key: ValueKey(dark),
              size: 19,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}

/// Penjelasan singkat cara kerja: Minta -> Cocokkan -> Donor.
class HowItWorksStrip extends StatelessWidget {
  const HowItWorksStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    Widget step(IconData icon, String key) => Expanded(
          child: Column(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                    color: scheme.primaryContainer, shape: BoxShape.circle),
                child: Icon(icon, color: scheme.primary, size: 23),
              ),
              const SizedBox(height: 8),
              Text(context.tr(key),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 12.5)),
            ],
          ),
        );

    Widget arrow() => Padding(
          padding: const EdgeInsets.only(bottom: 22),
          child: Icon(Icons.chevron_right_rounded,
              color: scheme.outline, size: 22),
        );

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 8, 28, 28),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                step(Icons.water_drop_rounded, 'hw_request'),
                arrow(),
                step(Icons.hub_rounded, 'hw_match'),
                arrow(),
                step(Icons.volunteer_activism_rounded, 'hw_donate'),
              ],
            ),
            const SizedBox(height: 14),
            Text(context.tr('hw_note'),
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: scheme.onSurfaceVariant, fontSize: 13, height: 1.4)),
          ],
        ),
      ),
    );
  }
}
