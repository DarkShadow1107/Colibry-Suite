import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';

class MarkdownBlock {
  final String type;
  final String content;
  final int level;
  final bool isChecked;

  const MarkdownBlock({
    required this.type,
    required this.content,
    this.level = 0,
    this.isChecked = false,
  });
}

class MarkdownParser {
  static List<MarkdownBlock> parse(String text) {
    final lines = text.split('\n');
    final blocks = <MarkdownBlock>[];
    final codeBuffer = StringBuffer();
    bool inCode = false;

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.trimLeft().startsWith('```')) {
        if (inCode) {
          blocks.add(
            MarkdownBlock(
              type: 'code',
              content: codeBuffer.toString().trimRight(),
            ),
          );
          codeBuffer.clear();
          inCode = false;
        } else {
          inCode = true;
        }
        continue;
      }
      if (inCode) {
        if (codeBuffer.isNotEmpty) codeBuffer.writeln();
        codeBuffer.write(line);
        continue;
      }
      if (line.trim().isEmpty) {
        blocks.add(const MarkdownBlock(type: 'blank', content: ''));
        continue;
      }
      final headingMatch = RegExp(r'^(#{1,6})\s+(.+)$').firstMatch(line.trim());
      if (headingMatch != null) {
        blocks.add(
          MarkdownBlock(
            type: 'heading',
            content: headingMatch.group(2) ?? '',
            level: headingMatch.group(1)!.length,
          ),
        );
        continue;
      }
      final checkboxMatch = RegExp(
        r'^(\s*)- \[( |x|X)\] (.+)$',
      ).firstMatch(line);
      if (checkboxMatch != null) {
        blocks.add(
          MarkdownBlock(
            type: 'checkbox',
            content: checkboxMatch.group(3) ?? '',
            isChecked: (checkboxMatch.group(2) ?? '').toLowerCase() == 'x',
          ),
        );
        continue;
      }
      final bulletMatch = RegExp(r'^(\s*)[-*]\s+(.+)$').firstMatch(line);
      if (bulletMatch != null) {
        blocks.add(
          MarkdownBlock(
            type: 'bullet',
            content: bulletMatch.group(2) ?? '',
            level: bulletMatch.group(1)!.length ~/ 2,
          ),
        );
        continue;
      }
      final numberedMatch = RegExp(r'^(\s*)(\d+)\.\s+(.+)$').firstMatch(line);
      if (numberedMatch != null) {
        blocks.add(
          MarkdownBlock(
            type: 'numbered',
            content: numberedMatch.group(3) ?? '',
            level: numberedMatch.group(1)!.length ~/ 2,
          ),
        );
        continue;
      }
      if (line.trim().startsWith('> ')) {
        blocks.add(
          MarkdownBlock(type: 'quote', content: line.trim().substring(2)),
        );
        continue;
      }
      if (line.trim() == '---' || line.trim() == '***') {
        blocks.add(const MarkdownBlock(type: 'divider', content: ''));
        continue;
      }
      blocks.add(MarkdownBlock(type: 'paragraph', content: line));
    }
    if (inCode && codeBuffer.isNotEmpty) {
      blocks.add(
        MarkdownBlock(type: 'code', content: codeBuffer.toString().trimRight()),
      );
    }
    return blocks;
  }

  static bool containsMath(String text) {
    return RegExp(
      r'\$[^$\n]+\$|\\\(.*?\\\)|\\\[.*?\\\]',
      multiLine: true,
    ).hasMatch(text);
  }

  static List<InlineSpan> inlineSpans(String text, TextStyle base) {
    if (!containsMath(text)) {
      return _parseInline(text, base);
    }
    return _parseInlineWithMath(text, base);
  }

  static List<InlineSpan> _parseInline(String text, TextStyle base) {
    final spans = <InlineSpan>[];
    final pattern = RegExp(
      r'(\*\*[^*]+\*\*|\*[^*]+\*|`[^`]+`|\[[^\]]+\]\([^)]+\)|!\[[^\]]*\]\([^)]+\))',
    );
    var idx = 0;
    for (final m in pattern.allMatches(text)) {
      if (m.start > idx) {
        spans.add(TextSpan(text: text.substring(idx, m.start), style: base));
      }
      final seg = m.group(0) ?? '';
      if (seg.startsWith('**') && seg.endsWith('**')) {
        spans.add(
          TextSpan(
            text: seg.substring(2, seg.length - 2),
            style: base.copyWith(fontWeight: FontWeight.bold),
          ),
        );
      } else if (seg.startsWith('*') && seg.endsWith('*') && seg.length > 2) {
        spans.add(
          TextSpan(
            text: seg.substring(1, seg.length - 1),
            style: base.copyWith(fontStyle: FontStyle.italic),
          ),
        );
      } else if (seg.startsWith('`') && seg.endsWith('`')) {
        spans.add(
          TextSpan(
            text: seg.substring(1, seg.length - 1),
            style: base.copyWith(
              fontFamily: 'monospace',
              backgroundColor: base.color?.withValues(alpha: 0.08),
            ),
          ),
        );
      } else if (seg.startsWith('![')) {
        final inner = RegExp(r'!\[(.*?)\]\((.*?)\)').firstMatch(seg);
        if (inner != null) {
          spans.add(
            TextSpan(
              text: '[image: ${inner.group(1)}]',
              style: base.copyWith(color: Colors.blueAccent),
            ),
          );
        }
      } else if (seg.startsWith('[')) {
        final inner = RegExp(r'\[(.*?)\]\((.*?)\)').firstMatch(seg);
        if (inner != null) {
          spans.add(
            TextSpan(
              text: inner.group(1) ?? '',
              style: base.copyWith(
                color: Colors.lightBlueAccent,
                decoration: TextDecoration.underline,
              ),
            ),
          );
        }
      } else {
        spans.add(TextSpan(text: seg, style: base));
      }
      idx = m.end;
    }
    if (idx < text.length) {
      spans.add(TextSpan(text: text.substring(idx), style: base));
    }
    return spans;
  }

  static List<InlineSpan> _parseInlineWithMath(String text, TextStyle base) {
    final spans = <InlineSpan>[];
    final pattern = RegExp(
      r'(\$\$[^$]+\$\$|\$[^$\n]+\$|\\\(.*?\\\)|\\\[.*?\\\])',
    );
    var idx = 0;
    for (final m in pattern.allMatches(text)) {
      if (m.start > idx) {
        spans.addAll(_parseInline(text.substring(idx, m.start), base));
      }
      var expr = m.group(0) ?? '';
      var displayMode = false;
      if (expr.startsWith('\$\$') && expr.endsWith('\$\$')) {
        displayMode = true;
        expr = expr.substring(2, expr.length - 2);
      } else if (expr.startsWith('\$') && expr.endsWith('\$')) {
        expr = expr.substring(1, expr.length - 1);
      } else if (expr.startsWith('\\[') && expr.endsWith('\\]')) {
        displayMode = true;
        expr = expr.substring(2, expr.length - 2);
      } else if (expr.startsWith('\\(') && expr.endsWith('\\)')) {
        expr = expr.substring(2, expr.length - 2);
      }
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Math.tex(
            expr,
            mathStyle: displayMode ? MathStyle.display : MathStyle.text,
            textStyle: base,
            onErrorFallback: (_) => Text(expr, style: base),
          ),
        ),
      );
      idx = m.end;
    }
    if (idx < text.length) {
      spans.addAll(_parseInline(text.substring(idx), base));
    }
    return spans;
  }
}

class MarkdownPreviewView extends StatefulWidget {
  final String text;
  final TextStyle baseStyle;
  final bool isDark;

  const MarkdownPreviewView({
    super.key,
    required this.text,
    required this.baseStyle,
    this.isDark = true,
  });

  @override
  State<MarkdownPreviewView> createState() => _MarkdownPreviewViewState();
}

class _MarkdownPreviewViewState extends State<MarkdownPreviewView> {
  // Cache the parsed block widgets so parent rebuilds (e.g. theme/scroll
  // updates) don't force a full re-parse of the markdown text.
  String? _cachedText;
  TextStyle? _cachedStyle;
  bool? _cachedDark;
  Widget? _cachedWidget;

  Widget _buildWidgets() {
    if (_cachedWidget != null &&
        _cachedText == widget.text &&
        _cachedStyle == widget.baseStyle &&
        _cachedDark == widget.isDark) {
      return _cachedWidget!;
    }
    final blocks = MarkdownParser.parse(widget.text);
    final baseStyle = widget.baseStyle;
    final isDark = widget.isDark;
    final widgets = <Widget>[];
    for (final b in blocks) {
      switch (b.type) {
        case 'heading':
          double size = 22;
          if (b.level == 1) {
            size = 26;
          } else if (b.level == 2) {
            size = 22;
          } else if (b.level == 3) {
            size = 18;
          } else {
            size = 16;
          }
          widgets.add(
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 6),
              child: Text.rich(
                TextSpan(
                  children: MarkdownParser.inlineSpans(
                    b.content,
                    baseStyle.copyWith(
                      fontSize: size,
                      fontWeight: FontWeight.bold,
                      height: 1.3,
                    ),
                  ),
                ),
              ),
            ),
          );
          break;
        case 'paragraph':
          widgets.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text.rich(
                TextSpan(
                  children: MarkdownParser.inlineSpans(b.content, baseStyle),
                ),
              ),
            ),
          );
          break;
        case 'bullet':
          widgets.add(
            Padding(
              padding: EdgeInsets.only(
                left: 8.0 + b.level * 12.0,
                top: 2,
                bottom: 2,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2, right: 6),
                    child: Text('•', style: baseStyle.copyWith(fontSize: 16)),
                  ),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: MarkdownParser.inlineSpans(
                          b.content,
                          baseStyle,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
          break;
        case 'numbered':
          widgets.add(
            Padding(
              padding: EdgeInsets.only(
                left: 8.0 + b.level * 12.0,
                top: 2,
                bottom: 2,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: MarkdownParser.inlineSpans(
                          b.content,
                          baseStyle,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
          break;
        case 'checkbox':
          widgets.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2, right: 6),
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: b.isChecked
                            ? baseStyle.color?.withValues(alpha: 0.4)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(
                          color: baseStyle.color ?? Colors.grey,
                          width: 1,
                        ),
                      ),
                      child: b.isChecked
                          ? const Icon(
                              Icons.check,
                              size: 10,
                              color: Colors.white,
                            )
                          : null,
                    ),
                  ),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: MarkdownParser.inlineSpans(
                          b.content,
                          baseStyle.copyWith(
                            decoration: b.isChecked
                                ? TextDecoration.lineThrough
                                : TextDecoration.none,
                            color: b.isChecked
                                ? baseStyle.color?.withValues(alpha: 0.5)
                                : baseStyle.color,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
          break;
        case 'quote':
          widgets.add(
            Container(
              margin: const EdgeInsets.symmetric(vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                border: Border(
                  left: BorderSide(
                    color:
                        baseStyle.color?.withValues(alpha: 0.4) ?? Colors.grey,
                    width: 3,
                  ),
                ),
              ),
              child: Text.rich(
                TextSpan(
                  children: MarkdownParser.inlineSpans(
                    b.content,
                    baseStyle.copyWith(fontStyle: FontStyle.italic),
                  ),
                ),
              ),
            ),
          );
          break;
        case 'divider':
          widgets.add(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Container(
                height: 1,
                color: baseStyle.color?.withValues(alpha: 0.2) ?? Colors.grey,
              ),
            ),
          );
          break;
        case 'code':
          widgets.add(
            Container(
              margin: const EdgeInsets.symmetric(vertical: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF1E1E1E)
                    : const Color(0xFFF5F5F5),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isDark ? Colors.white10 : Colors.black12,
                ),
              ),
              child: Text(
                b.content,
                style: baseStyle.copyWith(
                  fontFamily: 'monospace',
                  fontSize: 13,
                ),
              ),
            ),
          );
          break;
        case 'blank':
          widgets.add(const SizedBox(height: 6));
          break;
      }
    }
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
    _cachedText = widget.text;
    _cachedStyle = widget.baseStyle;
    _cachedDark = widget.isDark;
    _cachedWidget = column;
    return column;
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(child: _buildWidgets());
  }
}
