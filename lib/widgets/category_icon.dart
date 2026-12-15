import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/aircraft_types.dart';
import 'category_style.dart';

/// A category's icon in its colour, for the list, filters and details.
///
/// Use this instead of `Icon(category.icon)`: helicopters have no Material
/// icon and are drawn by [HelicopterIcon].
class CategoryIcon extends StatelessWidget {
  const CategoryIcon(this.category, {super.key, this.size});

  final AircraftCategory category;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final icon = category.icon;
    return icon == null
        ? HelicopterIcon(color: category.color, size: size)
        : Icon(icon, color: category.color, size: size);
  }
}

/// A helicopter seen from above, nose up, so the map can rotate it to the
/// track just like the plane icon.
class HelicopterIcon extends StatelessWidget {
  const HelicopterIcon({
    super.key,
    required this.color,
    this.size,
    this.halo = false,
  });

  final Color color;

  /// Null: the surrounding icon size, like [Icon].
  final double? size;

  /// White glow that keeps it readable on the map.
  final bool halo;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size ?? IconTheme.of(context).size ?? 24),
      painter: _HelicopterPainter(color, halo: halo),
    );
  }
}

class _HelicopterPainter extends CustomPainter {
  const _HelicopterPainter(this.color, {required this.halo});

  final Color color;
  final bool halo;

  @override
  void paint(Canvas canvas, Size size) {
    // Coordinates below are on a 24 x 24 grid, like Material icons.
    canvas.scale(size.width / 24);
    if (halo) {
      _draw(
        canvas,
        Paint()
          ..color = Colors.white
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
      );
    }
    _draw(canvas, Paint()..color = color);
  }

  void _draw(Canvas canvas, Paint paint) {
    const hub = Offset(12, 9.5);
    paint.strokeCap = StrokeCap.round;

    canvas.drawOval(Rect.fromCenter(center: hub, width: 6, height: 10), paint);
    paint.strokeWidth = 1.8;
    canvas.drawLine(hub, const Offset(12, 22), paint); // tail
    canvas.drawLine(const Offset(9.5, 21.5), const Offset(14.5, 21.5), paint);
    paint.strokeWidth = 1.5;
    for (final angle in [math.pi / 4, 3 * math.pi / 4]) {
      final blade = Offset.fromDirection(angle, 9.5);
      canvas.drawLine(hub - blade, hub + blade, paint);
    }
  }

  @override
  bool shouldRepaint(_HelicopterPainter old) =>
      old.color != color || old.halo != halo;
}
