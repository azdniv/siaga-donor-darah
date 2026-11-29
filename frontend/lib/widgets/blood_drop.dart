import 'package:flutter/material.dart';

/// Menggambar tetesan darah. Bila [pulse] diisi, garis denyut ikut digambar.
class DropPainter extends CustomPainter {
  final Color color;
  final Color? pulse;

  const DropPainter({required this.color, this.pulse});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final r = w / 2;
    final cy = h - r; // pusat lingkaran bagian bawah

    final path = Path()
      ..moveTo(w / 2, 0)
      ..cubicTo(w * 0.72, cy * 0.45, w, cy * 0.62, w, cy)
      ..arcToPoint(Offset(0, cy), radius: Radius.circular(r), clockwise: true)
      ..cubicTo(0, cy * 0.62, w * 0.28, cy * 0.45, w / 2, 0)
      ..close();

    canvas.drawPath(path, Paint()..color = color..isAntiAlias = true);

    if (pulse != null) {
      const points = [
        Offset(-1, 0.1),
        Offset(-0.45, 0.1),
        Offset(-0.25, -0.25),
        Offset(0, 0.85),
        Offset(0.25, -0.6),
        Offset(0.42, 0.1),
        Offset(1, 0.1),
      ];
      final center = Offset(w / 2, cy + r * 0.1);
      final line = Path();
      for (var i = 0; i < points.length; i++) {
        final p = Offset(
          center.dx + points[i].dx * r * 0.78,
          center.dy + points[i].dy * r * 0.62,
        );
        if (i == 0) {
          line.moveTo(p.dx, p.dy);
        } else {
          line.lineTo(p.dx, p.dy);
        }
      }
      canvas.drawPath(
        line,
        Paint()
          ..color = pulse!
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.065
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..isAntiAlias = true,
      );
    }
  }

  @override
  bool shouldRepaint(DropPainter old) =>
      old.color != color || old.pulse != pulse;
}

/// Logo SiagaDarah: tetesan dengan garis denyut.
class SiagaLogo extends StatelessWidget {
  final double size;
  final Color drop;
  final Color pulse;

  const SiagaLogo({
    super.key,
    this.size = 64,
    this.drop = Colors.white,
    required this.pulse,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size * 0.64, size),
      painter: DropPainter(color: drop, pulse: pulse),
    );
  }
}

/// Tetesan darah dengan golongan darah di tengahnya.
class BloodDrop extends StatelessWidget {
  final String label;
  final double height;
  final Color fill;
  final Color textColor;

  const BloodDrop({
    super.key,
    required this.label,
    this.height = 88,
    required this.fill,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    final width = height * 0.64;
    final cy = height - width / 2;
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        children: [
          CustomPaint(
            size: Size(width, height),
            painter: DropPainter(color: fill),
          ),
          Align(
            alignment: Alignment(0, (2 * cy / height) - 1),
            child: Text(
              label,
              style: TextStyle(
                color: textColor,
                fontWeight: FontWeight.w800,
                fontSize: width * 0.34,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
