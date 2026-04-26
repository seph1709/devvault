import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'controllers/settings_controller.dart';

class DevVaultWatermark extends StatelessWidget {
  final Widget child;
  const DevVaultWatermark({super.key, required this.child});

  @override
  Widget build(BuildContext context) => GetX<SettingsController>(
    builder: (s) => Stack(
      children: [
        if (s.watermark.value) const Positioned.fill(child: _WatermarkCanvas()),
        child,
      ],
    ),
  );
}

class _WatermarkCanvas extends StatelessWidget {
  const _WatermarkCanvas();
  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _StampPainter(), child: const SizedBox.expand());
}

class _StampPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final tp = TextPainter(
      text: const TextSpan(
        text: 'DevVault',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: Color(0x16000000),
          letterSpacing: 1.5,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    const spacingX = 110.0;
    const spacingY = 70.0;
    const angle = -0.5;

    for (double y = -spacingY; y < size.height + spacingY; y += spacingY) {
      for (double x = -spacingX; x < size.width + spacingX; x += spacingX) {
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(angle);
        tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
