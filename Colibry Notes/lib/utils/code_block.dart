import 'package:flutter/material.dart';
import 'package:flutter_highlight/flutter_highlight.dart';
import 'package:flutter_highlight/themes/atom-one-dark.dart';
import 'package:flutter_highlight/themes/atom-one-light.dart';

class CodeBlock {
  final String language;
  final String code;

  const CodeBlock({required this.language, required this.code});
}

class CodeExtractor {
  static final RegExp _codePattern = RegExp(
    r'```([\w+#-]*)\n?([\s\S]*?)```',
    multiLine: true,
  );

  static List<CodeBlock> extract(String text) {
    final matches = _codePattern.allMatches(text).toList();
    return matches
        .map(
          (m) => CodeBlock(
            language: m.group(1)?.trim().toLowerCase() ?? 'plaintext',
            code: m.group(2) ?? '',
          ),
        )
        .toList();
  }
}

class CodeBlockWidget extends StatelessWidget {
  final String language;
  final String code;
  final bool isDark;

  const CodeBlockWidget({
    super.key,
    required this.language,
    required this.code,
    this.isDark = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF5F5F5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: isDark ? Colors.white10 : Colors.black12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.04)
                  : Colors.black.withValues(alpha: 0.04),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(10),
              ),
            ),
            child: Text(
              language.isEmpty ? 'code' : language,
              style: TextStyle(
                fontSize: 10,
                color: isDark ? Colors.white60 : Colors.black54,
                fontFamily: 'monospace',
                letterSpacing: 1.0,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: HighlightView(
                code,
                language: language.isEmpty ? 'plaintext' : language,
                theme: isDark ? atomOneDarkTheme : atomOneLightTheme,
                padding: EdgeInsets.zero,
                textStyle: const TextStyle(
                  fontSize: 13,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
