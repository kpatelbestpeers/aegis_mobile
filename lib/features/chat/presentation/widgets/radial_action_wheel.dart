import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_theme.dart';

enum RadialActionType { reply, forward, vault, report, copy, delete }

class RadialItem {
  final RadialActionType type;
  final String label;
  final IconData icon;
  final Color color;

  const RadialItem({
    required this.type,
    required this.label,
    required this.icon,
    required this.color,
  });
}

class RadialActionWheel extends StatefulWidget {
  final Offset touchPosition;
  final Function(RadialActionType) onActionSelected;
  final VoidCallback onDismiss;

  const RadialActionWheel({
    super.key,
    required this.touchPosition,
    required this.onActionSelected,
    required this.onDismiss,
  });

  @override
  State<RadialActionWheel> createState() => _RadialActionWheelState();
}

class _RadialActionWheelState extends State<RadialActionWheel> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  int? _hoveredIndex;

  static const List<RadialItem> _items = [
    RadialItem(type: RadialActionType.reply, label: 'Reply', icon: Icons.reply_rounded, color: AppTheme.accentCyan),
    RadialItem(type: RadialActionType.forward, label: 'Forward', icon: Icons.shortcut_rounded, color: AppTheme.accentNeonGreen),
    RadialItem(type: RadialActionType.vault, label: 'Vault', icon: Icons.lock_outline_rounded, color: AppTheme.accentPurple),
    RadialItem(type: RadialActionType.copy, label: 'Copy', icon: Icons.copy_rounded, color: Colors.amber),
    RadialItem(type: RadialActionType.report, label: 'Report Abuse', icon: Icons.flag_rounded, color: AppTheme.accentRed),
    RadialItem(type: RadialActionType.delete, label: 'Delete', icon: Icons.delete_outline_rounded, color: Colors.grey),
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _scaleAnimation = CurvedAnimation(parent: _controller, curve: Curves.easeOutBack);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleDragUpdate(Offset localPos) {
    final center = widget.touchPosition;
    final dx = localPos.dx - center.dx;
    final dy = localPos.dy - center.dy;
    final distance = sqrt(dx * dx + dy * dy);

    if (distance < 30 || distance > 140) {
      if (_hoveredIndex != null) {
        setState(() => _hoveredIndex = null);
      }
      return;
    }

    // Angle in radians from -pi to pi
    double angle = atan2(dy, dx);
    if (angle < 0) angle += 2 * pi;

    final sectorAngle = (2 * pi) / _items.length;
    final newIndex = ((angle + (sectorAngle / 2)) % (2 * pi) ~/ sectorAngle).clamp(0, _items.length - 1);

    if (newIndex != _hoveredIndex) {
      HapticFeedback.lightImpact();
      setState(() => _hoveredIndex = newIndex);
    }
  }

  void _handleDragEnd() {
    if (_hoveredIndex != null) {
      HapticFeedback.mediumImpact();
      widget.onActionSelected(_items[_hoveredIndex!].type);
    } else {
      widget.onDismiss();
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onPanUpdate: (details) => _handleDragUpdate(details.globalPosition),
      onPanEnd: (_) => _handleDragEnd(),
      onTap: widget.onDismiss,
      behavior: HitTestBehavior.opaque,
      child: Stack(
        children: [
          // Background blur / darkening
          Container(color: Colors.black.withOpacity(0.55)),
          // Animated Radial Wheel Centered at Thumb Touch Position
          Positioned(
            left: widget.touchPosition.dx - 130,
            top: widget.touchPosition.dy - 130,
            child: ScaleTransition(
              scale: _scaleAnimation,
              child: SizedBox(
                width: 260,
                height: 260,
                child: CustomPaint(
                  painter: _RadialWheelPainter(
                    items: _items,
                    hoveredIndex: _hoveredIndex,
                  ),
                  child: Center(
                    child: Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceElevated,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _hoveredIndex != null ? _items[_hoveredIndex!].color : AppTheme.border,
                          width: 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.4),
                            blurRadius: 10,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Icon(
                        _hoveredIndex != null ? _items[_hoveredIndex!].icon : Icons.touch_app,
                        color: _hoveredIndex != null ? _items[_hoveredIndex!].color : AppTheme.textSecondary,
                        size: 24,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RadialWheelPainter extends CustomPainter {
  final List<RadialItem> items;
  final int? hoveredIndex;

  _RadialWheelPainter({required this.items, required this.hoveredIndex});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const innerRadius = 42.0;
    const outerRadius = 110.0;
    const activeOuterRadius = 125.0;

    final sectorAngle = (2 * pi) / items.length;

    for (int i = 0; i < items.length; i++) {
      final isHovered = hoveredIndex == i;
      final startAngle = i * sectorAngle - (sectorAngle / 2);
      final rOuter = isHovered ? activeOuterRadius : outerRadius;

      // Draw Sector Arc
      final path = Path();
      path.arcTo(
        Rect.fromCircle(center: center, radius: rOuter),
        startAngle,
        sectorAngle - 0.05,
        false,
      );
      path.arcTo(
        Rect.fromCircle(center: center, radius: innerRadius),
        startAngle + sectorAngle - 0.05,
        -(sectorAngle - 0.05),
        false,
      );
      path.close();

      final paint = Paint()
        ..color = isHovered ? items[i].color.withOpacity(0.35) : AppTheme.surfaceElevated.withOpacity(0.9)
        ..style = PaintingStyle.fill;

      canvas.drawPath(path, paint);

      // Draw border
      final borderPaint = Paint()
        ..color = isHovered ? items[i].color : AppTheme.border.withOpacity(0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isHovered ? 2.0 : 1.0;

      canvas.drawPath(path, borderPaint);

      // Draw Icon position
      final iconAngle = i * sectorAngle;
      final iconDist = (innerRadius + rOuter) / 2;
      final iconX = center.dx + iconDist * cos(iconAngle);
      final iconY = center.dy + iconDist * sin(iconAngle);

      final textPainter = TextPainter(
        text: TextSpan(
          text: String.fromCharCode(items[i].icon.codePoint),
          style: TextStyle(
            fontSize: isHovered ? 22 : 18,
            fontFamily: items[i].icon.fontFamily,
            package: items[i].icon.fontPackage,
            color: isHovered ? items[i].color : AppTheme.textPrimary,
          ),
        ),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(iconX - textPainter.width / 2, iconY - textPainter.height / 2),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RadialWheelPainter oldDelegate) {
    return oldDelegate.hoveredIndex != hoveredIndex;
  }
}
