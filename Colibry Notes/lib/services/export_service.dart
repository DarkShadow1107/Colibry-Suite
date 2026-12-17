import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../models/note.dart';

enum ExportFormat {
  txt('Plain Text', 'txt', ['text/plain']),
  markdown('Markdown', 'md', ['text/markdown']),
  html('HTML', 'html', ['text/html']),
  json('JSON', 'json', ['application/json']),
  pdf('PDF', 'pdf', ['application/pdf']),
  csv('CSV', 'csv', ['text/csv']),
  rtf('Rich Text', 'rtf', ['application/rtf']),
  org('Org-mode', 'org', ['text/org']),
  adoc('AsciiDoc', 'adoc', ['text/asciidoc']),
  zip('Zip Archive', 'zip', ['application/zip']);

  final String label;
  final String extension;
  final List<String> mimeTypes;

  const ExportFormat(this.label, this.extension, this.mimeTypes);
}

class ExportResult {
  final bool success;
  final String? filePath;
  final String? message;
  final int byteSize;

  const ExportResult({
    required this.success,
    this.filePath,
    this.message,
    this.byteSize = 0,
  });

  static ExportResult failure(String msg) =>
      ExportResult(success: false, message: msg);

  static ExportResult ok(String path, int size) =>
      ExportResult(success: true, filePath: path, byteSize: size);
}

class ExportService {
  static const int _maxExportBytes = 64 * 1024 * 1024;

  static String _safeFileName(String name) {
    final cleaned = name.replaceAll(RegExp(r'[^A-Za-z0-9 _\-]'), '').trim();
    if (cleaned.isEmpty) return 'note';
    return cleaned.length > 80 ? cleaned.substring(0, 80) : cleaned;
  }

  static String _formatDate(DateTime d) {
    return DateFormat('yyyy-MM-dd HH:mm').format(d);
  }

  static String _escapeHtml(String input) {
    return input
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#39;');
  }

  static String _escapeRtf(String input) {
    return input
        .replaceAll('\\', '\\\\')
        .replaceAll('{', '\\{')
        .replaceAll('}', '\\}')
        .replaceAll('\n', '\\par\n');
  }

  static String _safeOutputFileName(String fileName) {
    final leaf = fileName.replaceAll('\\', '/').split('/').last;
    final dot = leaf.lastIndexOf('.');
    final base = _safeFileName(dot > 0 ? leaf.substring(0, dot) : leaf);
    final extension = dot > 0 && dot < leaf.length - 1
        ? leaf.substring(dot + 1).replaceAll(RegExp(r'[^A-Za-z0-9]'), '')
        : '';
    return extension.isEmpty ? base : '$base.$extension';
  }

  static String _safeUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        !const {'http', 'https', 'mailto'}.contains(uri.scheme.toLowerCase())) {
      return '#';
    }
    return value.trim();
  }

  static String toPlainText(Note note) {
    final buf = StringBuffer();
    if (note.title.isNotEmpty) {
      buf.writeln(note.title);
      buf.writeln('=' * note.title.length);
      buf.writeln();
    }
    if (note.isChecklist && note.checklistItems.isNotEmpty) {
      for (final item in note.checklistItems) {
        buf.writeln('[${item.isDone ? 'x' : ' '}] ${item.text}');
      }
      buf.writeln();
    } else if (note.content.isNotEmpty) {
      buf.writeln(note.content);
      buf.writeln();
    }
    if (note.labels.isNotEmpty) {
      buf.writeln('Labels: ${note.labels.join(', ')}');
    }
    if (note.attachments.isNotEmpty) {
      buf.writeln('Attachments: ${note.attachments.length}');
    }
    if (note.inkStrokes.isNotEmpty) {
      buf.writeln(
        'Ink drawing: ${note.inkStrokes.length} stroke(s) on ${note.pageStyle} paper',
      );
    }
    buf.writeln();
    buf.writeln('Created: ${_formatDate(note.createdAt)}');
    buf.writeln('Modified: ${_formatDate(note.updatedAt)}');
    return buf.toString();
  }

  static String toMarkdown(Note note) {
    final buf = StringBuffer();
    buf.writeln('# ${note.title.isEmpty ? 'Untitled' : note.title}');
    buf.writeln();
    if (note.isChecklist && note.checklistItems.isNotEmpty) {
      for (final item in note.checklistItems) {
        buf.writeln('- [${item.isDone ? 'x' : ' '}] ${item.text}');
      }
      buf.writeln();
    } else if (note.content.isNotEmpty) {
      buf.writeln(note.content);
      buf.writeln();
    }
    if (note.labels.isNotEmpty) {
      buf.writeln('**Labels:** ${note.labels.map((l) => '`$l`').join(', ')}');
      buf.writeln();
    }
    if (note.attachments.isNotEmpty) {
      buf.writeln('**Attachments:** ${note.attachments.length}');
      buf.writeln();
    }
    if (note.inkStrokes.isNotEmpty) {
      buf.writeln(
        '**Ink drawing:** ${note.inkStrokes.length} stroke(s) on `${note.pageStyle}` paper',
      );
      buf.writeln();
    }
    buf.writeln(
      '*Created: ${_formatDate(note.createdAt)} • Modified: ${_formatDate(note.updatedAt)}*',
    );
    return buf.toString();
  }

  static String toHtml(Note note) {
    final buf = StringBuffer();
    buf.writeln('<!DOCTYPE html>');
    buf.writeln('<html lang="en">');
    buf.writeln('<head>');
    buf.writeln('<meta charset="UTF-8">');
    buf.writeln(
      '<meta name="viewport" content="width=device-width, initial-scale=1.0">',
    );
    buf.writeln(
      '<title>${_escapeHtml(note.title.isEmpty ? 'Untitled' : note.title)}</title>',
    );
    buf.writeln('<style>');
    buf.writeln('''
      body { font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
             max-width: 760px; margin: 40px auto; padding: 0 20px;
             line-height: 1.6; color: #1a1a1a; background: #fafafa; }
      h1 { color: #111; border-bottom: 2px solid #eee; padding-bottom: 8px; }
      .meta { color: #666; font-size: 0.9em; margin-bottom: 24px; }
      .label { display: inline-block; background: #e0e7ff; color: #3730a3;
               border-radius: 4px; padding: 2px 8px; font-size: 0.85em;
               margin-right: 4px; }
      ul { padding-left: 20px; }
      li.done { text-decoration: line-through; color: #888; }
      pre { background: #f4f4f4; padding: 12px; border-radius: 6px; overflow-x: auto; }
      code { background: #f4f4f4; padding: 2px 4px; border-radius: 3px; }
      blockquote { border-left: 4px solid #ccc; margin: 0; padding-left: 12px; color: #555; }
      .footer { margin-top: 40px; padding-top: 16px; border-top: 1px solid #eee;
                color: #888; font-size: 0.85em; }
    ''');
    buf.writeln('</style>');
    buf.writeln('</head>');
    buf.writeln('<body>');
    buf.writeln(
      '<h1>${_escapeHtml(note.title.isEmpty ? 'Untitled' : note.title)}</h1>',
    );
    buf.writeln('<div class="meta">');
    if (note.labels.isNotEmpty) {
      buf.write('<div>');
      for (final l in note.labels) {
        buf.write('<span class="label">${_escapeHtml(l)}</span>');
      }
      buf.writeln('</div>');
    }
    if (note.attachments.isNotEmpty) {
      buf.writeln('<div>${note.attachments.length} attachment(s)</div>');
    }
    if (note.inkStrokes.isNotEmpty) {
      buf.writeln(
        '<div>${note.inkStrokes.length} ink stroke(s) · ${_escapeHtml(note.pageStyle)} paper</div>',
      );
    }
    buf.writeln('</div>');
    buf.writeln('<main>');
    if (note.isChecklist && note.checklistItems.isNotEmpty) {
      buf.writeln('<ul>');
      for (final item in note.checklistItems) {
        final cls = item.isDone ? ' class="done"' : '';
        buf.writeln('  <li$cls>${_escapeHtml(item.text)}</li>');
      }
      buf.writeln('</ul>');
    } else {
      buf.writeln(_markdownToHtml(note.content));
    }
    buf.writeln('</main>');
    buf.writeln('<div class="footer">');
    buf.writeln(
      'Created: ${_formatDate(note.createdAt)} • Modified: ${_formatDate(note.updatedAt)}',
    );
    buf.writeln('</div>');
    buf.writeln('</body>');
    buf.writeln('</html>');
    return buf.toString();
  }

  static String _markdownToHtml(String md) {
    final lines = md.split('\n');
    final buf = StringBuffer();
    bool inCode = false;
    final codeBuf = StringBuffer();
    final codeLang = StringBuffer();
    final ulBuf = StringBuffer();
    final olBuf = StringBuffer();
    final blockquoteBuf = StringBuffer();
    bool inUl = false;
    bool inOl = false;
    bool inBq = false;

    void flushLists() {
      if (inUl) {
        buf.writeln(ulBuf.toString());
        ulBuf.clear();
        inUl = false;
      }
      if (inOl) {
        buf.writeln(olBuf.toString());
        olBuf.clear();
        inOl = false;
      }
      if (inBq) {
        buf.writeln('<blockquote>${blockquoteBuf.toString()}</blockquote>');
        blockquoteBuf.clear();
        inBq = false;
      }
    }

    for (final rawLine in lines) {
      final line = rawLine;
      if (line.trimLeft().startsWith('```')) {
        if (inCode) {
          buf.writeln(
            '<pre><code class="language-${codeLang.toString().trim()}">${_escapeHtml(codeBuf.toString().trimRight())}</code></pre>',
          );
          codeBuf.clear();
          codeLang.clear();
          inCode = false;
        } else {
          flushLists();
          inCode = true;
          codeLang.write(line.trimLeft().substring(3));
        }
        continue;
      }
      if (inCode) {
        codeBuf.writeln(line);
        continue;
      }
      if (line.trim().startsWith('# ')) {
        flushLists();
        buf.writeln('<h1>${_inlineMarkdown(line.substring(2))}</h1>');
      } else if (line.trim().startsWith('## ')) {
        flushLists();
        buf.writeln('<h2>${_inlineMarkdown(line.substring(3))}</h2>');
      } else if (line.trim().startsWith('### ')) {
        flushLists();
        buf.writeln('<h3>${_inlineMarkdown(line.substring(4))}</h3>');
      } else if (line.trim().startsWith('> ')) {
        if (!inBq) inBq = true;
        blockquoteBuf.writeln(_inlineMarkdown(line.substring(2)));
        blockquoteBuf.writeln('<br>');
      } else if (line.trim().startsWith('- [ ] ') ||
          line.trim().startsWith('- [x] ')) {
        if (inOl) {
          buf.writeln(olBuf.toString());
          olBuf.clear();
          inOl = false;
        }
        if (!inUl) inUl = true;
        final checked = line.trim().startsWith('- [x] ');
        final text = line.trim().substring(6);
        ulBuf.writeln(
          '  <li${checked ? ' style="text-decoration:line-through;color:#888;"' : ''}>${_inlineMarkdown(text)}</li>',
        );
      } else if (line.trim().startsWith('- ') || line.trim().startsWith('* ')) {
        if (inOl) {
          buf.writeln(olBuf.toString());
          olBuf.clear();
          inOl = false;
        }
        if (!inUl) inUl = true;
        ulBuf.writeln(
          '  <li>${_inlineMarkdown(line.trim().substring(2))}</li>',
        );
      } else if (RegExp(r'^\d+\.\s').hasMatch(line.trim())) {
        if (inUl) {
          buf.writeln(ulBuf.toString());
          ulBuf.clear();
          inUl = false;
        }
        if (!inOl) inOl = true;
        olBuf.writeln(
          '  <li>${_inlineMarkdown(line.trim().replaceFirst(RegExp(r'^\d+\.\s'), ''))}</li>',
        );
      } else if (line.trim().isEmpty) {
        flushLists();
        buf.writeln();
      } else {
        flushLists();
        buf.writeln('<p>${_inlineMarkdown(line)}</p>');
      }
    }
    flushLists();
    if (inCode) {
      buf.writeln(
        '<pre><code>${_escapeHtml(codeBuf.toString().trimRight())}</code></pre>',
      );
    }
    return buf.toString();
  }

  static String _inlineMarkdown(String s) {
    var r = _escapeHtml(s);
    r = r.replaceAllMapped(
      RegExp(r'\*\*(.+?)\*\*'),
      (m) => '<strong>${m.group(1)}</strong>',
    );
    r = r.replaceAllMapped(
      RegExp(r'\*(.+?)\*'),
      (m) => '<em>${m.group(1)}</em>',
    );
    r = r.replaceAllMapped(
      RegExp(r'`(.+?)`'),
      (m) => '<code>${m.group(1)}</code>',
    );
    r = r.replaceAllMapped(
      RegExp(r'!\[(.+?)\]\((.+?)\)'),
      (m) =>
          '<img alt="${m.group(1)}" src="${_escapeHtml(_safeUrl(m.group(2)!))}">',
    );
    r = r.replaceAllMapped(
      RegExp(r'\[(.+?)\]\((.+?)\)'),
      (m) =>
          '<a href="${_escapeHtml(_safeUrl(m.group(2)!))}">${m.group(1)}</a>',
    );
    return r;
  }

  static String toJson(Note note) {
    final map = note.toMap();
    return const JsonEncoder.withIndent('  ').convert(map);
  }

  static String toCsv(Note note) {
    if (!note.isChecklist) {
      final rows = <List<dynamic>>[
        ['Field', 'Value'],
        ['Title', note.title],
        ['Content', note.content],
        ['Folder', note.folderId],
        ['Color', note.color],
        ['Labels', note.labels.join(';')],
        ['Pinned', note.isPinned.toString()],
        ['Archived', note.isArchived.toString()],
        ['Created', note.createdAt.toIso8601String()],
        ['Modified', note.updatedAt.toIso8601String()],
      ];
      return const ListToCsvConverter().convert(rows);
    }
    final rows = <List<dynamic>>[
      ['Index', 'Item', 'Done', 'Created At'],
      for (var i = 0; i < note.checklistItems.length; i++)
        [
          i,
          note.checklistItems[i].text,
          note.checklistItems[i].isDone,
          note.createdAt.toIso8601String(),
        ],
    ];
    return const ListToCsvConverter().convert(rows);
  }

  static String toRtf(Note note) {
    final buf = StringBuffer();
    buf.writeln(r'{\rtf1\ansi\ansicpg1252\deff0');
    buf.writeln(r'{\fonttbl{\f0\fnil\fcharset0 Arial;}}');
    buf.writeln(
      r'\fs32\b ' +
          _escapeRtf(note.title.isEmpty ? 'Untitled' : note.title) +
          r'\par',
    );
    buf.writeln(r'\fs24\b0\par');
    if (note.isChecklist && note.checklistItems.isNotEmpty) {
      for (final item in note.checklistItems) {
        final box = item.isDone ? r'\u9746' : r'\u9744';
        buf.writeln('$box ${_escapeRtf(item.text)}\\par');
      }
    } else if (note.content.isNotEmpty) {
      for (final line in note.content.split('\n')) {
        if (line.trim().startsWith('# ')) {
          buf.writeln(r'\fs28\b ' + _escapeRtf(line.substring(2)) + r'\par');
        } else {
          buf.writeln('${_escapeRtf(line)}\\par');
        }
      }
    }
    if (note.labels.isNotEmpty) {
      buf.writeln(r'\par\b Labels: \b0 ' + _escapeRtf(note.labels.join(', ')));
    }
    buf.writeln(
      r'\par\fs18 Created: ' + _escapeRtf(_formatDate(note.createdAt)),
    );
    buf.writeln(r'\par Modified: ' + _escapeRtf(_formatDate(note.updatedAt)));
    buf.writeln('}');
    return buf.toString();
  }

  static String toOrg(Note note) {
    final buf = StringBuffer();
    buf.writeln('#+TITLE: ${note.title.isEmpty ? 'Untitled' : note.title}');
    buf.writeln('#+CREATED: <${note.createdAt.toIso8601String()}>');
    buf.writeln('#+MODIFIED: <${note.updatedAt.toIso8601String()}>');
    if (note.labels.isNotEmpty) {
      buf.writeln('#+LABELS: ${note.labels.join(' ')}');
    }
    buf.writeln('* ${note.title.isEmpty ? 'Untitled' : note.title}');
    buf.writeln('  :PROPERTIES:');
    if (note.color.isNotEmpty) buf.writeln('  :CUSTOM_ID: ${note.id}');
    if (note.color.isNotEmpty) buf.writeln('  :COLOR: ${note.color}');
    buf.writeln('  :END:');
    buf.writeln();
    if (note.isChecklist && note.checklistItems.isNotEmpty) {
      for (final item in note.checklistItems) {
        final marker = item.isDone ? 'DONE' : 'TODO';
        buf.writeln('  - [$marker] ${item.text}');
      }
    } else {
      buf.writeln(note.content);
    }
    return buf.toString();
  }

  static String toAsciiDoc(Note note) {
    final buf = StringBuffer();
    buf.writeln('= ${note.title.isEmpty ? 'Untitled' : note.title}');
    buf.writeln(':author: Notes');
    buf.writeln(':revdate: ${_formatDate(note.updatedAt)}');
    if (note.labels.isNotEmpty) {
      buf.writeln(':keywords: ${note.labels.join(', ')}');
    }
    buf.writeln();
    if (note.isChecklist && note.checklistItems.isNotEmpty) {
      buf.writeln('[checklist]');
      for (final item in note.checklistItems) {
        final marker = item.isDone ? '[\u2713]' : '[ ]';
        buf.writeln('* $marker ${item.text}');
      }
    } else if (note.content.isNotEmpty) {
      buf.writeln(note.content);
    }
    buf.writeln();
    buf.writeln('*Created:* ${_formatDate(note.createdAt)}  ');
    buf.writeln('*Modified:* ${_formatDate(note.updatedAt)}');
    return buf.toString();
  }

  static Future<Uint8List> toPdfBytes(Note note) async {
    final doc = pw.Document(
      title: note.title.isEmpty ? 'Untitled' : note.title,
      author: 'Notes',
    );
    final theme = pw.ThemeData.withFont(
      base: await PdfGoogleFonts.notoSansRegular(),
      bold: await PdfGoogleFonts.notoSansBold(),
      italic: await PdfGoogleFonts.notoSansItalic(),
    );

    doc.addPage(
      pw.MultiPage(
        theme: theme,
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        header: (ctx) => pw.Container(
          alignment: pw.Alignment.centerRight,
          padding: const pw.EdgeInsets.only(bottom: 8),
          child: pw.Text(
            'Notes',
            style: pw.TextStyle(
              color: PdfColors.grey600,
              fontSize: 9,
              fontStyle: pw.FontStyle.italic,
            ),
          ),
        ),
        footer: (ctx) => pw.Container(
          alignment: pw.Alignment.center,
          child: pw.Text(
            'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
            style: const pw.TextStyle(color: PdfColors.grey, fontSize: 9),
          ),
        ),
        build: (ctx) {
          return [
            pw.Container(
              padding: const pw.EdgeInsets.only(bottom: 12),
              decoration: const pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(color: PdfColors.grey400, width: 1),
                ),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    note.title.isEmpty ? 'Untitled' : note.title,
                    style: pw.TextStyle(
                      fontSize: 24,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 6),
                  pw.Text(
                    'Created: ${_formatDate(note.createdAt)}  •  Modified: ${_formatDate(note.updatedAt)}',
                    style: const pw.TextStyle(
                      fontSize: 9,
                      color: PdfColors.grey700,
                    ),
                  ),
                  if (note.labels.isNotEmpty) ...[
                    pw.SizedBox(height: 6),
                    pw.Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: note.labels
                          .map(
                            (l) => pw.Container(
                              padding: const pw.EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: pw.BoxDecoration(
                                color: PdfColors.blue50,
                                borderRadius: pw.BorderRadius.circular(3),
                              ),
                              child: pw.Text(
                                l,
                                style: const pw.TextStyle(
                                  fontSize: 9,
                                  color: PdfColors.blue800,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
            pw.SizedBox(height: 16),
            if (note.isChecklist && note.checklistItems.isNotEmpty)
              ...note.checklistItems.map(
                (item) => pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Container(
                      width: 12,
                      height: 12,
                      margin: const pw.EdgeInsets.only(top: 3, right: 8),
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: PdfColors.grey700),
                        borderRadius: pw.BorderRadius.circular(2),
                        color: item.isDone
                            ? PdfColors.grey600
                            : PdfColors.white,
                      ),
                      child: item.isDone
                          ? pw.Center(
                              child: pw.Text(
                                '\u2713',
                                style: const pw.TextStyle(
                                  fontSize: 8,
                                  color: PdfColors.white,
                                ),
                              ),
                            )
                          : null,
                    ),
                    pw.Expanded(
                      child: pw.Text(
                        item.text,
                        style: pw.TextStyle(
                          fontSize: 11,
                          color: item.isDone
                              ? PdfColors.grey600
                              : PdfColors.black,
                          decoration: item.isDone
                              ? pw.TextDecoration.lineThrough
                              : pw.TextDecoration.none,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              pw.Text(
                note.content.isEmpty ? '(no content)' : note.content,
                style: const pw.TextStyle(fontSize: 11, lineSpacing: 4),
              ),
            if (note.attachments.isNotEmpty) ...[
              pw.SizedBox(height: 16),
              pw.Container(
                padding: const pw.EdgeInsets.all(8),
                decoration: pw.BoxDecoration(
                  color: PdfColors.grey200,
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Text(
                  'Attachments: ${note.attachments.length}',
                  style: const pw.TextStyle(fontSize: 9),
                ),
              ),
            ],
          ];
        },
      ),
    );

    return doc.save();
  }

  static String _fileName(Note note, ExportFormat format) {
    final base = _safeFileName(note.title.isEmpty ? 'note' : note.title);
    return '$base.${format.extension}';
  }

  static Future<Directory> _defaultExportDir() async {
    Directory base;
    try {
      base = await getApplicationDocumentsDirectory();
    } catch (_) {
      base = Directory.systemTemp;
    }
    final exports = Directory('${base.path}/ZenithNotes Exports');
    if (!await exports.exists()) {
      await exports.create(recursive: true);
    }
    return exports;
  }

  static Future<File> _writeBytes(String fileName, Uint8List bytes) async {
    if (bytes.length > _maxExportBytes) {
      throw StateError('Export exceeds the 64 MB limit');
    }
    final dir = await _defaultExportDir();
    final file = File('${dir.path}/${_safeOutputFileName(fileName)}');
    final temporary = File(
      '${file.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
    );
    try {
      await temporary.writeAsBytes(bytes, flush: true);
      try {
        await temporary.rename(file.path);
      } catch (_) {
        if (await file.exists()) await file.delete();
        await temporary.rename(file.path);
      }
      return file;
    } finally {
      if (await temporary.exists()) {
        try {
          await temporary.delete();
        } catch (_) {}
      }
    }
  }

  static Future<File> _writeString(String fileName, String content) async {
    final bytes = Uint8List.fromList(utf8.encode(content));
    return _writeBytes(fileName, bytes);
  }

  static Future<ExportResult> export(Note note, ExportFormat format) async {
    try {
      final fileName = _fileName(note, format);
      File file;
      switch (format) {
        case ExportFormat.txt:
          file = await _writeString(fileName, toPlainText(note));
          break;
        case ExportFormat.markdown:
          file = await _writeString(fileName, toMarkdown(note));
          break;
        case ExportFormat.html:
          file = await _writeString(fileName, toHtml(note));
          break;
        case ExportFormat.json:
          file = await _writeString(fileName, toJson(note));
          break;
        case ExportFormat.pdf:
          final bytes = await toPdfBytes(note);
          file = await _writeBytes(fileName, bytes);
          break;
        case ExportFormat.csv:
          file = await _writeString(fileName, toCsv(note));
          break;
        case ExportFormat.rtf:
          file = await _writeString(fileName, toRtf(note));
          break;
        case ExportFormat.org:
          file = await _writeString(fileName, toOrg(note));
          break;
        case ExportFormat.adoc:
          file = await _writeString(fileName, toAsciiDoc(note));
          break;
        case ExportFormat.zip:
          file = await _writeBytes(fileName, await _buildZip(note));
          break;
      }
      return ExportResult.ok(file.path, await file.length());
    } catch (e) {
      return ExportResult.failure('Export failed: $e');
    }
  }

  static Future<ExportResult> exportAll(
    List<Note> notes,
    ExportFormat format, {
    String? customFileName,
  }) async {
    try {
      final archive = Archive();
      for (final note in notes) {
        String content;
        String ext;
        switch (format) {
          case ExportFormat.txt:
            content = toPlainText(note);
            ext = 'txt';
            break;
          case ExportFormat.markdown:
            content = toMarkdown(note);
            ext = 'md';
            break;
          case ExportFormat.html:
            content = toHtml(note);
            ext = 'html';
            break;
          case ExportFormat.json:
            content = toJson(note);
            ext = 'json';
            break;
          case ExportFormat.csv:
            content = toCsv(note);
            ext = 'csv';
            break;
          case ExportFormat.rtf:
            content = toRtf(note);
            ext = 'rtf';
            break;
          case ExportFormat.org:
            content = toOrg(note);
            ext = 'org';
            break;
          case ExportFormat.adoc:
            content = toAsciiDoc(note);
            ext = 'adoc';
            break;
          case ExportFormat.pdf:
            final bytes = await toPdfBytes(note);
            final safeName = _safeFileName(
              note.title.isEmpty ? note.id : note.title,
            );
            archive.addFile(ArchiveFile('$safeName.pdf', bytes.length, bytes));
            continue;
          case ExportFormat.zip:
            return ExportResult.failure(
              'Zip export cannot be combined with zip format',
            );
        }
        final safeName = _safeFileName(
          note.title.isEmpty ? note.id : note.title,
        );
        final bytes = utf8.encode(content);
        archive.addFile(ArchiveFile('$safeName.$ext', bytes.length, bytes));
      }
      final zipBytes = ZipEncoder().encode(archive);
      if (zipBytes.length > _maxExportBytes) {
        return ExportResult.failure('Bulk export exceeds the 64 MB limit');
      }
      final fileName = customFileName ?? 'zenith-notes-bundle.zip';
      final file = await _writeBytes(fileName, Uint8List.fromList(zipBytes));
      return ExportResult.ok(file.path, file.lengthSync());
    } catch (e) {
      return ExportResult.failure('Bulk export failed: $e');
    }
  }

  static Future<Uint8List> _buildZip(Note note) async {
    final archive = Archive();
    final formats = [
      ExportFormat.markdown,
      ExportFormat.txt,
      ExportFormat.html,
      ExportFormat.json,
    ];
    for (final f in formats) {
      String content;
      switch (f) {
        case ExportFormat.txt:
          content = toPlainText(note);
          break;
        case ExportFormat.markdown:
          content = toMarkdown(note);
          break;
        case ExportFormat.html:
          content = toHtml(note);
          break;
        case ExportFormat.json:
          content = toJson(note);
          break;
        default:
          continue;
      }
      final bytes = utf8.encode(content);
      archive.addFile(
        ArchiveFile(
          '${_safeFileName(note.title)}.${f.extension}',
          bytes.length,
          bytes,
        ),
      );
    }
    final pdfBytes = await toPdfBytes(note);
    archive.addFile(
      ArchiveFile(
        '${_safeFileName(note.title)}.pdf',
        pdfBytes.length,
        pdfBytes,
      ),
    );
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  static Future<ExportResult> share(Note note, ExportFormat format) async {
    final result = await export(note, format);
    if (!result.success || result.filePath == null) {
      return result;
    }
    try {
      await Share.shareXFiles(
        [XFile(result.filePath!)],
        subject: note.title.isEmpty ? 'Note' : note.title,
        text: note.title.isEmpty ? 'Note export' : note.title,
      );
      return result;
    } catch (e) {
      return ExportResult.failure('Share failed: $e');
    } finally {
      try {
        await File(result.filePath!).delete();
      } catch (_) {}
    }
  }

  static Future<ExportResult> saveWithPicker(
    Note note,
    ExportFormat format, {
    List<String> allowedExtensions = const [],
  }) async {
    try {
      final bytes = await _formatToBytes(note, format);
      if (bytes.length > _maxExportBytes) {
        return const ExportResult(
          success: false,
          message: 'Export exceeds the 64 MB limit',
        );
      }
      final defaultName = _fileName(note, format);
      final path = await FilePicker.platform.saveFile(
        dialogTitle: 'Save ${format.label}',
        fileName: defaultName,
        type: FileType.custom,
        allowedExtensions: allowedExtensions.isEmpty
            ? [format.extension]
            : allowedExtensions,
        bytes: bytes,
      );
      if (path == null) {
        return const ExportResult(success: false, message: 'Save cancelled');
      }
      return ExportResult.ok(path, bytes.length);
    } catch (e) {
      return ExportResult.failure('Save failed: $e');
    }
  }

  static Future<Uint8List> _formatToBytes(
    Note note,
    ExportFormat format,
  ) async {
    switch (format) {
      case ExportFormat.txt:
        return Uint8List.fromList(utf8.encode(toPlainText(note)));
      case ExportFormat.markdown:
        return Uint8List.fromList(utf8.encode(toMarkdown(note)));
      case ExportFormat.html:
        return Uint8List.fromList(utf8.encode(toHtml(note)));
      case ExportFormat.json:
        return Uint8List.fromList(utf8.encode(toJson(note)));
      case ExportFormat.pdf:
        return await toPdfBytes(note);
      case ExportFormat.csv:
        return Uint8List.fromList(utf8.encode(toCsv(note)));
      case ExportFormat.rtf:
        return Uint8List.fromList(utf8.encode(toRtf(note)));
      case ExportFormat.org:
        return Uint8List.fromList(utf8.encode(toOrg(note)));
      case ExportFormat.adoc:
        return Uint8List.fromList(utf8.encode(toAsciiDoc(note)));
      case ExportFormat.zip:
        return await _buildZip(note);
    }
  }
}
