import 'package:flutter/material.dart';
import '../../../../core/theme/app_theme.dart';

class DrawnLine {
  final List<Offset> points;
  final Color color;
  final double strokeWidth;

  DrawnLine({required this.points, required this.color, required this.strokeWidth});
}

class CoBrowsingCanvas extends StatefulWidget {
  final Function(Map<String, dynamic>) onSyncEvent;

  const CoBrowsingCanvas({super.key, required this.onSyncEvent});

  @override
  State<CoBrowsingCanvas> createState() => _CoBrowsingCanvasState();
}

class _CoBrowsingCanvasState extends State<CoBrowsingCanvas> {
  final List<DrawnLine> _lines = [];
  Color _selectedColor = AppTheme.accentCyan;
  double _strokeWidth = 3.0;

  void _onPanStart(DragStartDetails details) {
    setState(() {
      _lines.add(DrawnLine(
        points: [details.localPosition],
        color: _selectedColor,
        strokeWidth: _strokeWidth,
      ));
    });
  }

  void _onPanUpdate(DragUpdateDetails details) {
    setState(() {
      if (_lines.isNotEmpty) {
        _lines.last.points.add(details.localPosition);
      }
    });
  }

  void _onPanEnd(DragEndDetails details) {
    if (_lines.isNotEmpty) {
      widget.onSyncEvent({
        'action': 'draw_stroke',
        'points': _lines.last.points.map((p) => [p.dx, p.dy]).toList(),
        'color': _selectedColor.value,
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface.withOpacity(0.85),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.accentCyan.withOpacity(0.5)),
      ),
      child: Stack(
        children: [
          // Whiteboard drawing area
          GestureDetector(
            onPanStart: _onPanStart,
            onPanUpdate: _onPanUpdate,
            onPanEnd: _onPanEnd,
            child: CustomPaint(
              painter: _WhiteboardPainter(lines: _lines),
              size: Size.infinite,
            ),
          ),
          // Top Controls Header
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.7),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.cast_connected, size: 14, color: AppTheme.accentCyan),
                      SizedBox(width: 6),
                      Text(
                        'PICTURE-IN-PICTURE CO-BROWSING',
                        style: TextStyle(color: AppTheme.textPrimary, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                Row(
                  children: [
                    _buildColorDot(AppTheme.accentCyan),
                    const SizedBox(width: 6),
                    _buildColorDot(AppTheme.accentNeonGreen),
                    const SizedBox(width: 6),
                    _buildColorDot(AppTheme.accentRed),
                    const SizedBox(width: 10),
                    IconButton(
                      icon: const Icon(Icons.clear, size: 18, color: Colors.white),
                      onPressed: () {
                        setState(() => _lines.clear());
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildColorDot(Color color) {
    final isSelected = _selectedColor == color;
    return GestureDetector(
      onTap: () => setState(() => _selectedColor = color),
      child: Container(
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: isSelected ? Colors.white : Colors.transparent,
            width: 2,
          ),
        ),
      ),
    );
  }
}

class _WhiteboardPainter extends CustomPainter {
  final List<DrawnLine> lines;

  _WhiteboardPainter({required this.lines});

  @override
  void paint(Canvas canvas, Size size) {
    for (final line in lines) {
      final paint = Paint()
        ..color = line.color
        ..strokeWidth = line.strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;

      for (int i = 0; i < line.points.length - 1; i++) {
        canvas.drawLine(line.points[i], line.points[i + 1], paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _WhiteboardPainter oldDelegate) => true;
}
