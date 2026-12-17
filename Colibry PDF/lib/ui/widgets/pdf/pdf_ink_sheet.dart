import 'dart:typed_data';
import 'package:flutter/material.dart';

/// What the signature sheet returns: normalized page-space strokes plus
/// whether the user wants a date stamp next to the signature.
class PdfInkResult {
  const PdfInkResult({required this.strokes, required this.stampDate});

  final List<List<double>> strokes;
  final bool stampDate;
}

/// Captures normalized page-space strokes over the actual page preview.
class PdfInkSheet extends StatefulWidget {
  const PdfInkSheet({super.key, required this.preview, required this.aspect});
  final Uint8List? preview;
  final double aspect;

  @override
  State<PdfInkSheet> createState() => _PdfInkSheetState();
}

class _PdfInkSheetState extends State<PdfInkSheet> {
  /// Kept for the session so a saved signature can be reused on other pages.
  static List<List<Offset>>? _lastSignature;

  final _strokes = <List<Offset>>[];
  final _redo = <List<Offset>>[];
  int _points = 0;
  bool _stampDate = true;

  bool get _canApply => _strokes.any((stroke) => stroke.length >= 2);

  void _undo() {
    if (_strokes.isEmpty) return;
    setState(() {
      final stroke = _strokes.removeLast();
      _points -= stroke.length;
      _redo.add(stroke);
    });
  }

  void _redoStroke() {
    if (_redo.isEmpty) return;
    setState(() {
      final stroke = _redo.removeLast();
      _strokes.add(stroke);
      _points += stroke.length;
    });
  }

  void _clear() {
    setState(() {
      _strokes.clear();
      _redo.clear();
      _points = 0;
    });
  }

  void _reuseLast() {
    final last = _lastSignature;
    if (last == null) return;
    setState(() {
      _strokes
        ..clear()
        ..addAll(last.map(List<Offset>.of));
      _redo.clear();
      _points = _strokes.fold(0, (sum, stroke) => sum + stroke.length);
    });
  }

  void _apply() {
    final usable = _strokes.where((stroke) => stroke.length >= 2).toList();
    if (usable.isEmpty) return;
    _lastSignature = usable.map(List<Offset>.of).toList();
    Navigator.pop(
      context,
      PdfInkResult(
        strokes: usable
            .map((stroke) => stroke.expand((point) => [point.dx, point.dy]).toList())
            .toList(),
        stampDate: _stampDate,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          const Text(
            'Draw or sign',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'Draw directly on the page. This creates an ink annotation, not a digital certificate signature.',
            ),
          ),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: widget.aspect.isFinite && widget.aspect > 0
                    ? widget.aspect
                    : .707,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    Offset normalized(Offset point) => Offset(
                      (point.dx / constraints.maxWidth).clamp(0, 1),
                      (point.dy / constraints.maxHeight).clamp(0, 1),
                    );
                    return GestureDetector(
                      onPanStart: (event) {
                        if (_strokes.length >= 100 || _points >= 10000) return;
                        setState(() {
                          _redo.clear();
                          _strokes.add([normalized(event.localPosition)]);
                          _points++;
                        });
                      },
                      onPanUpdate: (event) {
                        if (_strokes.isEmpty || _points >= 10000) return;
                        setState(() {
                          _strokes.last.add(normalized(event.localPosition));
                          _points++;
                        });
                      },
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            const ColoredBox(color: Colors.white),
                            if (widget.preview != null)
                              Image.memory(widget.preview!, fit: BoxFit.fill),
                            RepaintBoundary(
                              child: CustomPaint(
                                painter: _InkPainter(
                                  _strokes.map(List<Offset>.of).toList(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              TextButton.icon(
                onPressed: _strokes.isEmpty ? null : _undo,
                icon: const Icon(Icons.undo, size: 16),
                label: const Text('Undo'),
              ),
              TextButton.icon(
                onPressed: _redo.isEmpty ? null : _redoStroke,
                icon: const Icon(Icons.redo, size: 16),
                label: const Text('Redo'),
              ),
              TextButton.icon(
                onPressed: _strokes.isEmpty ? null : _clear,
                icon: const Icon(Icons.clear, size: 16),
                label: const Text('Clear'),
              ),
              if (_lastSignature != null)
                TextButton.icon(
                  onPressed: _reuseLast,
                  icon: const Icon(Icons.history, size: 16),
                  label: const Text('Last signature'),
                ),
            ],
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _stampDate,
            onChanged: (value) => setState(() => _stampDate = value ?? true),
            title: const Text('Add today’s date', style: TextStyle(fontSize: 13)),
            controlAffinity: ListTileControlAffinity.leading,
            dense: true,
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: _canApply ? _apply : null,
                child: const Text('Apply'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _InkPainter extends CustomPainter {
  _InkPainter(this.strokes);
  final List<List<Offset>> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF1F3D94)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final stroke in strokes) {
      if (stroke.isEmpty) continue;
      final path = Path()
        ..moveTo(stroke.first.dx * size.width, stroke.first.dy * size.height);
      for (final point in stroke.skip(1)) {
        path.lineTo(point.dx * size.width, point.dy * size.height);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _InkPainter oldDelegate) => true;
}
