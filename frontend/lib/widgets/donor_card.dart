import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'blood_drop.dart';

/// Kartu donor digital yang digambar langsung di aplikasi
/// (gradien, pola tetesan, dan kilau yang bergerak pelan).
class DonorCard extends StatefulWidget {
  final String name;
  final String bloodLabel;
  final int memberId;
  final String levelName;
  final int levelNumber;
  final int donations;
  final DateTime? lastDonation;

  const DonorCard({
    super.key,
    required this.name,
    required this.bloodLabel,
    required this.memberId,
    required this.levelName,
    required this.levelNumber,
    required this.donations,
    required this.lastDonation,
  });

  @override
  State<DonorCard> createState() => _DonorCardState();
}

class _DonorCardState extends State<DonorCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shine = AnimationController(
      vsync: this, duration: const Duration(seconds: 4))
    ..repeat();

  @override
  void dispose() {
    _shine.dispose();
    super.dispose();
  }

  Widget _stat(String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.75), fontSize: 11)),
          const SizedBox(height: 2),
          Text(value,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 15)),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final memberNo = 'SD-${widget.memberId.toString().padLeft(6, '0')}';

    return AspectRatio(
      aspectRatio: 1.62,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [palette.heroStart, palette.heroEnd],
                ),
              ),
            ),
            CustomPaint(painter: _CardPatternPainter()),
            // Kilau yang bergerak melintasi kartu.
            AnimatedBuilder(
              animation: _shine,
              builder: (_, __) {
                final t = _shine.value * 3 - 1; // -1 .. 2
                return DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment(-1 + t, -1),
                      end: Alignment(0 + t, 1),
                      colors: [
                        Colors.white.withValues(alpha: 0),
                        Colors.white.withValues(alpha: 0.14),
                        Colors.white.withValues(alpha: 0),
                      ],
                    ),
                  ),
                );
              },
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SiagaLogo(size: 30, pulse: palette.heroStart),
                      const SizedBox(width: 8),
                      Text(context.tr('app_name'),
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 16)),
                      const Spacer(),
                      Text(context.tr('card_label'),
                          style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              letterSpacing: 1.6,
                              fontSize: 11,
                              fontWeight: FontWeight.w700)),
                    ],
                  ),
                  const Spacer(),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (widget.bloodLabel == '-' ||
                          widget.bloodLabel == '?' ||
                          widget.bloodLabel.isEmpty)
                        const Icon(Icons.water_drop_rounded,
                            color: Colors.white, size: 44)
                      else
                        Text(widget.bloodLabel,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 46,
                                height: 1,
                                fontWeight: FontWeight.w900)),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(widget.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 17)),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                context.tr('ach_level',
                                        {'n': widget.levelNumber}) +
                                    ' • ' +
                                    widget.levelName,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                          child: _stat(context.tr('card_member'), memberNo)),
                      Expanded(
                          child: _stat(context.tr('card_donations'),
                              '${widget.donations}x')),
                      Expanded(
                        child: _stat(
                          context.tr('card_last'),
                          widget.lastDonation == null
                              ? context.tr('card_never')
                              : formatDate(widget.lastDonation!),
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
    );
  }
}

/// Pola tetesan dan garis denyut samar di latar kartu.
class _CardPatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = Colors.white.withValues(alpha: 0.07);
    canvas.drawCircle(Offset(size.width * 0.92, size.height * 0.1),
        size.height * 0.55, fill);
    canvas.drawCircle(Offset(size.width * 1.02, size.height * 0.95),
        size.height * 0.45, fill);
    canvas.drawCircle(Offset(size.width * 0.05, size.height * 1.05),
        size.height * 0.35, fill);

    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final y = size.height * 0.36;
    final path = Path()
      ..moveTo(0, y)
      ..lineTo(size.width * 0.28, y)
      ..lineTo(size.width * 0.34, y - size.height * 0.12)
      ..lineTo(size.width * 0.41, y + size.height * 0.14)
      ..lineTo(size.width * 0.47, y)
      ..lineTo(size.width, y);
    canvas.drawPath(path, line);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
