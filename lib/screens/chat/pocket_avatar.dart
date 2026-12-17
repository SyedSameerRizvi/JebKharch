import 'package:material_ui/material_ui.dart';

/// A stitched pocket with a coin peeking over the lip.
class PocketAvatar extends CustomPainter {
  const PocketAvatar(this.mint, this.ink);
  final Color mint;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = mint;
    final line = Paint()
      ..color = ink
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2;
    canvas.drawCircle(const Offset(24, 12), 10, fill);
    canvas.drawLine(const Offset(24, 8), const Offset(24, 13), line);
    final pocket = Path()
      ..moveTo(3, 13)
      ..lineTo(37, 13)
      ..lineTo(36, 29)
      ..quadraticBezierTo(36, 33, 20, 39)
      ..quadraticBezierTo(4, 33, 4, 29)
      ..close();
    canvas.drawPath(pocket, fill);
    canvas.drawLine(const Offset(5, 13), const Offset(35, 13), line);
    for (final x in [14.0, 26.0]) {
      canvas.drawLine(Offset(x, 21), Offset(x, 24), line);
    }
    canvas.drawPath(
      Path()
        ..moveTo(17, 27)
        ..quadraticBezierTo(20, 30, 23, 27),
      line..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(PocketAvatar oldDelegate) =>
      mint != oldDelegate.mint || ink != oldDelegate.ink;
}
