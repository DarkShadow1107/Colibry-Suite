import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/note.dart';

/// A small, dependency-free ink surface for finger, stylus, and mouse input.
/// It keeps the drawing vector-like so the note can be edited again later.
class InkCanvas extends StatefulWidget {
  final List<NoteStroke> strokes;
  final Color inkColor;
  final double strokeWidth;
  final bool highlighter;
  final bool eraser;
  final String paperStyle;
  final ValueChanged<List<NoteStroke>> onChanged;

  const InkCanvas({
    super.key,
    required this.strokes,
    required this.inkColor,
    required this.strokeWidth,
    required this.highlighter,
    required this.eraser,
    required this.paperStyle,
    required this.onChanged,
  });

  @override
  State<InkCanvas> createState() => _InkCanvasState();
}

class _InkCanvasState extends State<InkCanvas> {
  late List<NoteStroke> _strokes;
  List<NoteStrokePoint> _activePoints = const [];

  @override
  void initState() {
    super.initState();
    _strokes = List<NoteStroke>.from(widget.strokes);
  }

  @override
  void didUpdateWidget(covariant InkCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.strokes, widget.strokes)) {
      _strokes = List<NoteStroke>.from(widget.strokes);
    }
  }

  NoteStrokePoint _pointFor(Offset position, Size size) {
    return NoteStrokePoint(
      x: position.dx.clamp(0, size.width).toDouble(),
      y: position.dy.clamp(0, size.height).toDouble(),
    );
  }

  void _startStroke(DragStartDetails details, Size size) {
    final point = _pointFor(details.localPosition, size);
    if (widget.eraser) {
      _eraseAt(point);
      return;
    }
    setState(() => _activePoints = [point]);
  }

  void _updateStroke(DragUpdateDetails details, Size size) {
    final point = _pointFor(details.localPosition, size);
    if (widget.eraser) {
      _eraseAt(point);
      return;
    }
    if (_activePoints.isEmpty) return;
    final previous = _activePoints.last;
    final distance = math.sqrt(
      math.pow(point.x - previous.x, 2) + math.pow(point.y - previous.y, 2),
    );
    if (distance < 1.2) return;
    setState(() => _activePoints = [..._activePoints, point]);
  }

  void _endStroke(DragEndDetails details) {
    if (widget.eraser || _activePoints.isEmpty) return;
    final stroke = NoteStroke(
      points: _activePoints,
      colorValue: widget.inkColor.toARGB32(),
      width: widget.strokeWidth,
      opacity: widget.highlighter ? 0.42 : 1,
      isHighlighter: widget.highlighter,
    );
    final next = [..._strokes, stroke];
    setState(() {
      _strokes = next;
      _activePoints = const [];
    });
    widget.onChanged(next);
  }

  void _eraseAt(NoteStrokePoint point) {
    final threshold = math.max(12, widget.strokeWidth * 2.4);
    final index = _strokes.lastIndexWhere(
      (stroke) => stroke.points.any(
        (candidate) =>
            math.sqrt(
              math.pow(candidate.x - point.x, 2) +
                  math.pow(candidate.y - point.y, 2),
            ) <=
            threshold,
      ),
    );
    if (index == -1) return;
    final next = [..._strokes]..removeAt(index);
    setState(() => _strokes = next);
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(
          constraints.hasBoundedWidth ? constraints.maxWidth : 320,
          constraints.hasBoundedHeight ? constraints.maxHeight : 520,
        );
        return RepaintBoundary(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onPanStart: (details) => _startStroke(details, size),
            onPanUpdate: (details) => _updateStroke(details, size),
            onPanEnd: _endStroke,
            child: CustomPaint(
              size: size,
              painter: _InkCanvasPainter(
                strokes: _strokes,
                activePoints: _activePoints,
                activeColor: widget.inkColor,
                activeWidth: widget.strokeWidth,
                activeOpacity: widget.highlighter ? 0.42 : 1,
                activeHighlighter: widget.highlighter,
                paperStyle: widget.paperStyle,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _InkCanvasPainter extends CustomPainter {
  final List<NoteStroke> strokes;
  final List<NoteStrokePoint> activePoints;
  final Color activeColor;
  final double activeWidth;
  final double activeOpacity;
  final bool activeHighlighter;
  final String paperStyle;

  const _InkCanvasPainter({
    required this.strokes,
    required this.activePoints,
    required this.activeColor,
    required this.activeWidth,
    required this.activeOpacity,
    required this.activeHighlighter,
    required this.paperStyle,
  });

  bool get _isDarkPaper => paperStyle == 'midnight';

  @override
  void paint(Canvas canvas, Size size) {
    final background = Paint()
      ..color = _isDarkPaper
          ? const Color(0xFF171A21)
          : const Color(0xFFFAF8F2);
    canvas.drawRect(Offset.zero & size, background);
    _paintPaper(canvas, size);

    for (final stroke in strokes) {
      _paintStroke(
        canvas,
        stroke.points,
        Color(stroke.colorValue),
        stroke.width,
        stroke.opacity,
        stroke.isHighlighter,
      );
    }
    if (activePoints.isNotEmpty) {
      _paintStroke(
        canvas,
        activePoints,
        activeColor,
        activeWidth,
        activeOpacity,
        activeHighlighter,
      );
    }
  }

  void _paintPaper(Canvas canvas, Size size) {
    if (paperStyle == 'plain') return;
    final guide = Paint()
      ..color = _isDarkPaper
          ? Colors.white.withValues(alpha: 0.08)
          : const Color(0xFFBEB7A6).withValues(alpha: 0.35)
      ..strokeWidth = 0.7;

    if (paperStyle == 'ruled') {
      for (double y = 28; y < size.height; y += 30) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), guide);
      }
    } else if (paperStyle == 'grid') {
      for (double x = 20; x < size.width; x += 22) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), guide);
      }
      for (double y = 20; y < size.height; y += 22) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), guide);
      }
    } else if (paperStyle == 'dots') {
      final dot = Paint()..color = guide.color;
      for (double x = 18; x < size.width; x += 24) {
        for (double y = 18; y < size.height; y += 24) {
          canvas.drawCircle(Offset(x, y), 1.2, dot);
        }
      }
    } else if (paperStyle == 'midnight') {
      for (double y = 32; y < size.height; y += 32) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), guide);
      }
    }
  }

  void _paintStroke(
    Canvas canvas,
    List<NoteStrokePoint> points,
    Color color,
    double width,
    double opacity,
    bool highlighter,
  ) {
    if (points.isEmpty) return;
    final paint = Paint()
      ..color = color.withValues(alpha: opacity)
      ..strokeWidth = highlighter ? width * 2.4 : width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    if (points.length == 1) {
      canvas.drawCircle(
        Offset(points.first.x, points.first.y),
        paint.strokeWidth / 2,
        paint,
      );
      return;
    }
    final path = Path()..moveTo(points.first.x, points.first.y);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(points[i].x, points[i].y);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _InkCanvasPainter oldDelegate) {
    return oldDelegate.strokes != strokes ||
        oldDelegate.activePoints != activePoints ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.activeWidth != activeWidth ||
        oldDelegate.activeHighlighter != activeHighlighter ||
        oldDelegate.paperStyle != paperStyle;
  }
}
