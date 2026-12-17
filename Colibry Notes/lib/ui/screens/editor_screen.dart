import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../../models/note.dart';
import '../../providers/notes_provider.dart';
import '../../providers/folders_provider.dart';
import '../../providers/theme_settings.dart';
import '../../services/export_service.dart';
import '../../utils/markdown.dart';
import '../../utils/dictation_buffer.dart';
import '../theme/colors.dart';
import '../theme/text_styles.dart';
import '../widgets/glass_container.dart';
import '../widgets/checklist_item_widget.dart';
import '../widgets/color_picker_row.dart';
import '../widgets/ink_canvas.dart';
import '../widgets/label_chip.dart';
import '../widgets/attachment_thumbnail.dart';

enum _EditorMode { write, ink }

enum _InkTool { pen, highlighter, eraser }

class EditorScreen extends StatefulWidget {
  final String? noteId;
  final String? templateName;
  final bool startInInk;

  const EditorScreen({
    super.key,
    this.noteId,
    this.templateName,
    this.startInInk = false,
  });

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen>
    with WidgetsBindingObserver {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();
  final TextEditingController _checklistController = TextEditingController();
  final FocusNode _titleFocus = FocusNode();
  final FocusNode _contentFocus = FocusNode();

  late Note _note;
  late final NotesProvider _notesProvider;
  bool _isNew = true;
  Timer? _autoSaveTimer;
  Future<void> _saveTail = Future<void>.value();
  int _editGeneration = 0;
  int? _queuedGeneration;
  bool _saveFailed = false;
  bool _disposing = false;
  bool _closing = false;
  bool _showColorPicker = false;
  bool _showLabelSelector = false;
  bool _showFolderSelector = false;
  bool _showStats = false;
  bool _showFindBar = false;
  bool _isPreviewMode = false;
  bool _savedValue = true;
  _EditorMode _editorMode = _EditorMode.write;
  _InkTool _inkTool = _InkTool.pen;
  Color _inkColor = GlassColors.accentCyan;
  double _inkWidth = 3;
  String _pageStyle = 'plain';
  String _textColor = '';
  bool _showWritingPalette = false;

  bool get _saved => _savedValue;

  set _saved(bool value) {
    if (!value) {
      _editGeneration++;
      _saveFailed = false;
    }
    _savedValue = value;
  }

  final TextEditingController _findController = TextEditingController();
  final TextEditingController _replaceController = TextEditingController();
  String _lastFindQuery = '';
  int _findCount = 0;

  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _speechAvailable = false;
  bool _isListening = false;
  bool _speechEnabled = false;
  final DictationBuffer _dictationBuffer = DictationBuffer();
  double _editorFontSize = 16.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _editorMode = widget.startInInk ? _EditorMode.ink : _EditorMode.write;
    final notesProvider = _notesProvider = context.read<NotesProvider>();
    _editorFontSize = notesProvider.settingsService.getEditorFontSizeSync();
    if (widget.noteId != null) {
      final existing = notesProvider.getNote(widget.noteId!);
      if (existing != null) {
        _note = Note.fromMap(existing.toMap());
        _titleController.text = _note.title;
        _contentController.text = _note.content;
        _isNew = false;
      } else {
        _note = Note();
      }
    } else if (widget.templateName != null) {
      final tpl = NoteTemplates.all.firstWhere(
        (t) => t.name == widget.templateName,
        orElse: () => NoteTemplates.all.first,
      );
      _note = Note(
        title: tpl.name == 'Blank' ? '' : tpl.name,
        content: tpl.build(),
        isChecklist: tpl.name == 'Todo List',
        checklistItems: tpl.name == 'Todo List'
            ? (tpl
                  .build()
                  .split('\n')
                  .where((l) => l.trim().startsWith('- [ ]'))
                  .map(
                    (l) => ChecklistItem(
                      text: l.replaceFirst(RegExp(r'^\s*-\s*\[\s*\]\s*'), ''),
                    ),
                  )
                  .toList())
            : [],
        template: tpl.name,
        wordGoal: notesProvider.defaultWordGoal > 0
            ? notesProvider.defaultWordGoal
            : null,
      );
      _titleController.text = _note.title;
      _contentController.text = _note.content;
    } else {
      final foldersProvider = context.read<FoldersProvider>();
      _note = Note(folderId: foldersProvider.currentFolder);
    }
    _inkColor = _colorFromKey(_note.inkColor);
    _inkWidth = _note.inkWidth.clamp(1.0, 16.0).toDouble();
    _pageStyle = _validPageStyles.contains(_note.pageStyle)
        ? _note.pageStyle
        : 'plain';
    _textColor = _note.textColor;
    _findController.addListener(_onFindChanged);
    _initSpeech();
    _startAutoSave();
  }

  Future<void> _initSpeech() async {
    try {
      _speechAvailable = await _speech.initialize(
        onError: (e) => debugPrint('Speech error: $e'),
        onStatus: (s) {
          if (mounted && (s == 'done' || s == 'notListening')) {
            setState(() => _isListening = false);
          }
        },
      );
      _speechEnabled = _speechAvailable;
    } catch (e) {
      _speechEnabled = false;
    }
  }

  void _startAutoSave() {
    _autoSaveTimer?.cancel();
    final interval = context.read<NotesProvider>().autoSaveInterval;
    final enabled = context.read<NotesProvider>().autoSaveEnabled;
    if (!enabled) return;
    _autoSaveTimer = Timer.periodic(Duration(seconds: interval), (_) {
      if (!_saved && mounted) unawaited(_save());
    });
  }

  Future<void> _toggleListening() async {
    if (!_speechEnabled) return;
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }
    _dictationBuffer.reset();
    setState(() => _isListening = true);
    await _speech.listen(
      onResult: (result) {
        if (!mounted) return;
        _contentController.value = _dictationBuffer.apply(
          _contentController.value,
          result.recognizedWords,
        );
        setState(() {
          _saved = false;
        });
        if (result.finalResult) {
          _dictationBuffer.reset();
          setState(() => _isListening = false);
        }
      },
      listenOptions: stt.SpeechListenOptions(
        listenMode: stt.ListenMode.dictation,
        listenFor: const Duration(minutes: 1),
        pauseFor: const Duration(seconds: 3),
        partialResults: true,
      ),
    );
  }

  void _onFindChanged() {
    final q = _findController.text;
    if (q.isEmpty) {
      setState(() {
        _lastFindQuery = '';
        _findCount = 0;
      });
      return;
    }
    final liveText = _note.copyWith(
      title: _titleController.text,
      content: _contentController.text,
    );
    final count = _notesProvider.findInNote(liveText, q);
    setState(() {
      _lastFindQuery = q;
      _findCount = count;
    });
  }

  void _doReplace() {
    final find = _findController.text;
    final replace = _replaceController.text;
    if (find.isEmpty) return;
    _note.title = _titleController.text;
    _note.content = _contentController.text;
    final count = _notesProvider.replaceInNote(_note, find, replace);
    _titleController.text = _note.title;
    _contentController.text = _note.content;
    setState(() {
      _saved = false;
      _findCount = 0;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Replaced $count occurrence${count == 1 ? '' : 's'}'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _save() async {
    if (_saved) return;
    if (_queuedGeneration == _editGeneration) {
      await _saveTail;
      return;
    }
    _note.title = _titleController.text;
    _note.content = _contentController.text;
    _note.pageStyle = _pageStyle;
    _note.inkColor = _colorKey(_inkColor);
    _note.inkWidth = _inkWidth;
    _note.textColor = _textColor;
    _note.updatedAt = DateTime.now();
    final isMeaningful =
        _note.title.trim().isNotEmpty ||
        _note.content.trim().isNotEmpty ||
        _note.checklistItems.any((item) => item.text.trim().isNotEmpty) ||
        _note.attachments.isNotEmpty ||
        _note.inkStrokes.isNotEmpty ||
        _note.reminderAt != null ||
        _note.labels.isNotEmpty;
    if (_isNew && _queuedGeneration == null && !isMeaningful) {
      if (mounted && !_disposing) setState(() => _saved = true);
      return;
    }
    final snapshot = Note.fromMap(_note.toMap());
    final editGeneration = _editGeneration;
    _queuedGeneration = editGeneration;
    if (mounted && !_disposing) setState(() => _saveFailed = false);
    final result = _saveTail.then<void>((_) async {
      try {
        await _notesProvider.createNote(snapshot);
        _isNew = false;
        if (mounted && !_disposing && editGeneration == _editGeneration) {
          setState(() => _saved = true);
        }
      } catch (error) {
        debugPrint('Note save failed: $error');
        if (mounted && !_disposing && editGeneration == _editGeneration) {
          setState(() => _saveFailed = true);
        }
      } finally {
        if (_queuedGeneration == editGeneration) _queuedGeneration = null;
      }
    });
    _saveTail = result.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {
        debugPrint('Note save queue failed: $error\n$stack');
      },
    );
    await result;
  }

  Future<void> _closeEditor() async {
    if (_closing) return;
    _closing = true;
    try {
      await _save();
      if (mounted && _saved && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop();
      }
    } finally {
      _closing = false;
    }
  }

  void _onTextChanged(String _) {
    setState(() {
      _note.title = _titleController.text;
      _note.content = _contentController.text;
      _saved = false;
      if (_showFindBar) {
        _findCount = _notesProvider.findInNote(_note, _findController.text);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive && _notesProvider.autoSaveEnabled) {
      unawaited(_save());
    }
  }

  @override
  void dispose() {
    _disposing = true;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_save());
    _autoSaveTimer?.cancel();
    _titleController.dispose();
    _contentController.dispose();
    _checklistController.dispose();
    _titleFocus.dispose();
    _contentFocus.dispose();
    _findController.dispose();
    _replaceController.dispose();
    if (_isListening) {
      _speech.stop();
    }
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    try {
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.length > NoteStorageLimits.maxAttachmentBytes) {
        throw StateError('Attachments are limited to 8 MB');
      }
      if (_note.attachments.length >= NoteStorageLimits.maxAttachmentsPerNote) {
        throw StateError('A note can contain at most 20 attachments');
      }
      final b64 = base64Encode(bytes);
      final attachment = NoteAttachment(
        name: picked.name,
        mimeType: 'image/${picked.name.split('.').last.toLowerCase()}',
        dataBase64: b64,
      );
      final candidate = _note.copyWith(
        attachments: [..._note.attachments, attachment],
      );
      if (!noteAttachmentsFitStorage(candidate)) {
        throw StateError('The note attachment storage limit was reached');
      }
      _note.attachments.add(attachment);
      _saved = false;
      await _save();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Image attach failed: $e')));
      }
    }
  }

  Future<void> _showTemplatePicker(ZenithThemeColors theme) async {
    final result = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.6,
          ),
          decoration: BoxDecoration(
            color: theme.backgroundCard,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'TEMPLATES',
                style: GlassTextStyles.titleSmall.copyWith(
                  color: theme.secondary,
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: NoteTemplates.all.length,
                  itemBuilder: (_, i) {
                    final t = NoteTemplates.all[i];
                    return GestureDetector(
                      onTap: () => Navigator.pop(ctx, t.name),
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 3),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: GlassColors.glassWhite,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: GlassColors.glassBorder,
                            width: 0.6,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                gradient: theme.gradientPrimaryToSecondary(),
                                color: theme.isNothing ? theme.primary : null,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                LucideIcons.fileText,
                                size: 16,
                                color: GlassColors.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    t.name,
                                    style: GlassTextStyles.bodyMedium.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    t.description,
                                    style: GlassTextStyles.bodySmall.copyWith(
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              LucideIcons.chevronRight,
                              size: 16,
                              color: GlassColors.textMuted,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
    if (result != null && mounted) {
      final tpl = NoteTemplates.all.firstWhere(
        (t) => t.name == result,
        orElse: () => NoteTemplates.all.first,
      );
      final newContent = tpl.build();
      final currentText = _contentController.text;
      _contentController.text = currentText.isEmpty
          ? newContent
          : '$currentText\n\n$newContent';
      if (tpl.name == 'Todo List') {
        _note.isChecklist = true;
        for (final line in newContent.split('\n')) {
          if (line.trim().startsWith('- [ ] ')) {
            _note.checklistItems.add(
              ChecklistItem(
                text: line.replaceFirst(RegExp(r'^\s*-\s*\[\s*\]\s*'), ''),
              ),
            );
          }
        }
      }
      setState(() => _saved = false);
    }
  }

  Future<void> _showExportMenu(ZenithThemeColors theme) async {
    await _save();
    if (!mounted || !_saved) return;
    const formats = ExportFormat.values;
    final result = await showModalBottomSheet<ExportFormat>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.7,
          ),
          decoration: BoxDecoration(
            color: theme.backgroundCard,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'EXPORT',
                style: GlassTextStyles.titleSmall.copyWith(
                  color: theme.secondary,
                ),
              ),
              const SizedBox(height: 4),
              Text('Choose a format', style: GlassTextStyles.bodySmall),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: formats.length,
                  itemBuilder: (_, i) {
                    final f = formats[i];
                    return Container(
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: GlassColors.glassWhite,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: GlassColors.glassBorder,
                          width: 0.6,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  f.label,
                                  style: GlassTextStyles.bodyMedium.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '.${f.extension}',
                                  style: GlassTextStyles.bodySmall.copyWith(
                                    fontSize: 11,
                                    color: theme.secondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _actionIcon(LucideIcons.save, 'Save', () {
                            Navigator.pop(ctx);
                            _saveAndDo(
                              () => context
                                  .read<NotesProvider>()
                                  .saveNoteWithPicker(_note.id, f),
                            );
                          }, theme),
                          const SizedBox(width: 4),
                          _actionIcon(LucideIcons.share2, 'Share', () {
                            Navigator.pop(ctx);
                            _saveAndDo(
                              () => context.read<NotesProvider>().shareNote(
                                _note.id,
                                f,
                              ),
                            );
                          }, theme),
                          const SizedBox(width: 4),
                          _actionIcon(LucideIcons.folder, 'Documents', () {
                            Navigator.pop(ctx);
                            _saveAndDo(
                              () => context
                                  .read<NotesProvider>()
                                  .exportNoteToFile(_note.id, f),
                            );
                          }, theme),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
    if (result != null && mounted) {
      await context.read<NotesProvider>().exportNoteToFile(_note.id, result);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Exported as ${result.label}')));
      }
    }
  }

  Widget _actionIcon(
    IconData icon,
    String label,
    VoidCallback onTap,
    ZenithThemeColors theme,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: theme.secondary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, size: 14, color: theme.secondary),
      ),
    );
  }

  Future<void> _saveAndDo(Future<ExportResult> Function() action) async {
    final res = await action();
    if (!mounted) return;
    if (res.success) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Done (${res.byteSize} bytes)')));
    } else if (res.message != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(res.message!)));
    }
  }

  Future<void> _showReminderSheet(ZenithThemeColors theme) async {
    DateTime? picked =
        _note.reminderAt ?? DateTime.now().add(const Duration(hours: 1));
    RecurringInterval recurring = _note.recurring;
    final result =
        await showModalBottomSheet<
          ({DateTime? when, RecurringInterval recurring})
        >(
          context: context,
          backgroundColor: Colors.transparent,
          isScrollControlled: true,
          builder: (ctx) {
            return StatefulBuilder(
              builder: (ctx, setModalState) {
                return Container(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.7,
                  ),
                  decoration: BoxDecoration(
                    color: theme.backgroundCard,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                  ),
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.white24,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'REMINDER',
                        style: GlassTextStyles.titleSmall.copyWith(
                          color: theme.secondary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'WHEN',
                        style: GlassTextStyles.labelSmall.copyWith(
                          color: GlassColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      GestureDetector(
                        onTap: () async {
                          final date = await showDatePicker(
                            context: ctx,
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now().add(
                              const Duration(days: 365 * 5),
                            ),
                            initialDate: picked ?? DateTime.now(),
                          );
                          if (date == null) return;
                          if (!ctx.mounted) return;
                          final time = await showTimePicker(
                            context: ctx,
                            initialTime: TimeOfDay.fromDateTime(
                              picked ?? DateTime.now(),
                            ),
                          );
                          if (time == null) return;
                          setModalState(() {
                            picked = DateTime(
                              date.year,
                              date.month,
                              date.day,
                              time.hour,
                              time.minute,
                            );
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: GlassColors.glassWhite,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: GlassColors.glassBorder),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                LucideIcons.bell,
                                size: 16,
                                color: theme.secondary,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                picked == null
                                    ? 'Pick date and time'
                                    : DateFormat(
                                        'EEE, MMM d \u00B7 HH:mm',
                                      ).format(picked!),
                                style: GlassTextStyles.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'REPEAT',
                        style: GlassTextStyles.labelSmall.copyWith(
                          color: GlassColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        children: RecurringInterval.values.map((r) {
                          final selected = recurring == r;
                          return GestureDetector(
                            onTap: () => setModalState(() => recurring = r),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? theme.secondary.withValues(alpha: 0.2)
                                    : GlassColors.glassWhite,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: selected
                                      ? theme.secondary
                                      : GlassColors.glassBorder,
                                ),
                              ),
                              child: Text(
                                r.label,
                                style: GlassTextStyles.bodySmall.copyWith(
                                  color: selected
                                      ? theme.secondary
                                      : GlassColors.textSecondary,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                Navigator.pop(ctx, (
                                  when: null,
                                  recurring: RecurringInterval.none,
                                ));
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: GlassColors.glassWhite,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: GlassColors.glassBorder,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    'CLEAR',
                                    style: GlassTextStyles.labelSmall,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                if (picked != null) {
                                  Navigator.pop(ctx, (
                                    when: picked,
                                    recurring: recurring,
                                  ));
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  gradient: theme.gradientPrimaryToSecondary(),
                                  color: theme.isNothing ? theme.primary : null,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Center(
                                  child: Text(
                                    'SET REMINDER',
                                    style: GlassTextStyles.labelSmall.copyWith(
                                      color: GlassColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
    if (result != null && mounted) {
      _note.reminderAt = result.when;
      _note.recurring = result.recurring;
      _note.reminderFired = false;
      _note.updatedAt = DateTime.now();
      _saved = false;
      await _save();
      if (mounted) {
        await context.read<NotesProvider>().setReminder(
          _note.id,
          result.when,
          result.recurring,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeSettings = context.watch<ThemeSettings>();
    final foldersProvider = context.watch<FoldersProvider>();
    final theme = themeSettings.currentTheme;
    final wordGoal = _note.wordGoal;

    return PopScope(
      canPop: _saved,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_closeEditor());
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildToolbar(context, theme, foldersProvider),
                  _buildEditorModeSwitcher(theme),
                  if (_showFindBar) _buildFindBar(theme),
                  Expanded(
                    child: _editorMode == _EditorMode.ink
                        ? _buildInkWorkspace(theme)
                        : SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 16,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (wordGoal != null && wordGoal > 0) ...[
                                  _buildWordGoalIndicator(theme, wordGoal),
                                  const SizedBox(height: 12),
                                ],
                                _buildTitleField(theme),
                                const SizedBox(height: 8),
                                if (_showWritingPalette) ...[
                                  _buildWritingPalette(theme),
                                  const SizedBox(height: 12),
                                ],
                                if (_note.isChecklist)
                                  _buildChecklistEditor(theme)
                                else if (_isPreviewMode)
                                  _buildPreview(theme)
                                else
                                  _buildContentField(theme),
                                if (_note.attachments.isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  _buildAttachments(theme),
                                ],
                                if (_isListening) ...[
                                  const SizedBox(height: 8),
                                  _buildListeningIndicator(theme),
                                ],
                                const SizedBox(height: 16),
                                if (_showStats) _buildStats(theme),
                                if (_showColorPicker) ...[
                                  ColorPickerRow(
                                    selectedColor: _note.color,
                                    onColorSelected: (c) {
                                      setState(() {
                                        _note.color = c;
                                        _saved = false;
                                      });
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                if (_showLabelSelector) ...[
                                  _buildLabelSelector(context, theme),
                                  const SizedBox(height: 12),
                                ],
                                if (_showFolderSelector) ...[
                                  _buildFolderSelector(
                                    context,
                                    theme,
                                    foldersProvider,
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                if (_note.labels.isNotEmpty) ...[
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: _note.labels
                                        .map(
                                          (l) => LabelChip(
                                            label: l,
                                            isSelected: true,
                                            color: theme.secondary,
                                            removable: true,
                                            onRemove: () {
                                              setState(() {
                                                _note.labels.remove(l);
                                                _saved = false;
                                              });
                                            },
                                          ),
                                        )
                                        .toList(),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                if (_note.reminderAt != null) ...[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: theme.secondary.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: theme.secondary.withValues(
                                          alpha: 0.3,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          LucideIcons.bell,
                                          size: 14,
                                          color: theme.secondary,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Reminder: ${DateFormat('EEE, MMM d \u00B7 HH:mm').format(_note.reminderAt!)}'
                                            '${_note.recurring != RecurringInterval.none ? ' (${_note.recurring.label})' : ''}',
                                            style: GlassTextStyles.bodySmall
                                                .copyWith(
                                                  color: theme.secondary,
                                                  fontSize: 11,
                                                ),
                                          ),
                                        ),
                                        GestureDetector(
                                          onTap: () async {
                                            final notesProvider = context
                                                .read<NotesProvider>();
                                            await _save();
                                            if (!mounted) return;
                                            await notesProvider.setReminder(
                                              _note.id,
                                              null,
                                              RecurringInterval.none,
                                            );
                                            if (mounted) {
                                              setState(() {
                                                _note.reminderAt = null;
                                                _note.recurring =
                                                    RecurringInterval.none;
                                              });
                                            }
                                          },
                                          child: const Icon(
                                            LucideIcons.x,
                                            size: 14,
                                            color: GlassColors.textMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                              ],
                            ),
                          ),
                  ),
                  _buildBottomBar(context, theme),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static const Set<String> _validPageStyles = {
    'plain',
    'ruled',
    'grid',
    'dots',
    'midnight',
  };

  static const List<MapEntry<String, Color>> _inkPalette = [
    MapEntry('cyan', GlassColors.accentCyan),
    MapEntry('purple', GlassColors.accentPurple),
    MapEntry('pink', GlassColors.accentPink),
    MapEntry('blue', GlassColors.accentBlue),
    MapEntry('mint', GlassColors.accentMint),
    MapEntry('orange', GlassColors.accentOrange),
    MapEntry('yellow', GlassColors.accentYellow),
    MapEntry('white', Colors.white),
    MapEntry('black', Color(0xFF20242C)),
  ];

  Color _colorFromKey(String key) {
    for (final entry in _inkPalette) {
      if (entry.key == key) return entry.value;
    }
    return GlassColors.accentCyan;
  }

  String _colorKey(Color color) {
    for (final entry in _inkPalette) {
      if (entry.value.toARGB32() == color.toARGB32()) return entry.key;
    }
    return 'cyan';
  }

  Color _textColorValue() {
    if (_textColor.isEmpty) return GlassColors.textPrimary;
    return _colorFromKey(_textColor);
  }

  Widget _buildEditorModeSwitcher(ZenithThemeColors theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: GlassColors.glassWhite,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: GlassColors.glassBorder),
        ),
        child: Row(
          children: [
            _modeButton(
              theme,
              _EditorMode.write,
              Icons.edit_note_rounded,
              'Write',
            ),
            _modeButton(
              theme,
              _EditorMode.ink,
              Icons.draw_rounded,
              'Ink & draw',
            ),
            if (_editorMode == _EditorMode.ink) ...[
              const SizedBox(width: 8),
              Icon(Icons.touch_app_rounded, size: 13, color: theme.secondary),
              const SizedBox(width: 4),
              Text(
                'Finger ready',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: theme.secondary,
                  letterSpacing: 0.2,
                  fontSize: 9,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _modeButton(
    ZenithThemeColors theme,
    _EditorMode mode,
    IconData icon,
    String label,
  ) {
    final selected = _editorMode == mode;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (selected) return;
          FocusScope.of(context).unfocus();
          setState(() => _editorMode = mode);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
          decoration: BoxDecoration(
            color: selected
                ? theme.primary.withValues(alpha: 0.22)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: selected
                ? Border.all(color: theme.primary.withValues(alpha: 0.55))
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? theme.secondary : GlassColors.textMuted,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: GlassTextStyles.bodySmall.copyWith(
                  color: selected
                      ? GlassColors.textPrimary
                      : GlassColors.textMuted,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInkWorkspace(ZenithThemeColors theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 4),
          child: _buildTitleField(theme),
        ),
        _buildInkControls(theme),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: GlassColors.glassBorderFocused),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: const [
                    BoxShadow(
                      color: GlassColors.glassShadow,
                      blurRadius: 18,
                      offset: Offset(0, 8),
                    ),
                  ],
                ),
                child: InkCanvas(
                  strokes: _note.inkStrokes,
                  inkColor: _inkColor,
                  strokeWidth: _inkWidth,
                  highlighter: _inkTool == _InkTool.highlighter,
                  eraser: _inkTool == _InkTool.eraser,
                  paperStyle: _pageStyle,
                  onChanged: (strokes) {
                    _note.inkStrokes = List<NoteStroke>.from(strokes);
                    _note.updatedAt = DateTime.now();
                    setState(() => _saved = false);
                  },
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(
            'Draw with your finger or stylus · pinch-friendly paper tools coming next',
            textAlign: TextAlign.center,
            style: GlassTextStyles.bodySmall.copyWith(fontSize: 10),
          ),
        ),
      ],
    );
  }

  Widget _buildInkControls(ZenithThemeColors theme) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 2),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: GlassColors.glassBorder),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                _inkTool == _InkTool.eraser
                    ? Icons.auto_fix_off_rounded
                    : Icons.brush_rounded,
                size: 15,
                color: theme.secondary,
              ),
              const SizedBox(width: 6),
              Text(
                _inkTool == _InkTool.highlighter
                    ? 'Highlighter'
                    : _inkTool == _InkTool.eraser
                    ? 'Eraser'
                    : 'Pen',
                style: GlassTextStyles.bodySmall.copyWith(
                  color: GlassColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                '${_note.inkStrokes.length} stroke${_note.inkStrokes.length == 1 ? '' : 's'}',
                style: GlassTextStyles.labelSmall.copyWith(
                  fontSize: 9,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(width: 6),
              _inkIconButton(
                Icons.undo_rounded,
                _note.inkStrokes.isEmpty ? null : _undoInk,
                theme,
              ),
              _inkIconButton(
                Icons.delete_sweep_rounded,
                _note.inkStrokes.isEmpty ? null : _clearInk,
                theme,
              ),
              _inkIconButton(
                Icons.grid_4x4_rounded,
                () => _showPageStylePicker(theme),
                theme,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _inkToolButton(_InkTool.pen, Icons.edit_rounded, 'Pen', theme),
              const SizedBox(width: 6),
              _inkToolButton(
                _InkTool.highlighter,
                Icons.auto_fix_high_rounded,
                'Highlight',
                theme,
              ),
              const SizedBox(width: 6),
              _inkToolButton(
                _InkTool.eraser,
                Icons.auto_fix_off_rounded,
                'Erase',
                theme,
              ),
              const SizedBox(width: 8),
              Container(width: 1, height: 24, color: GlassColors.glassBorder),
              const SizedBox(width: 8),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 3,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 6,
                    ),
                    overlayShape: const RoundSliderOverlayShape(
                      overlayRadius: 12,
                    ),
                    activeTrackColor: theme.secondary,
                    inactiveTrackColor: GlassColors.glassBorder,
                    thumbColor: theme.secondary,
                    overlayColor: theme.secondary.withValues(alpha: 0.15),
                  ),
                  child: Slider(
                    value: _inkWidth,
                    min: 1,
                    max: 16,
                    divisions: 15,
                    onChanged: (value) => setState(() {
                      _inkWidth = value;
                      _saved = false;
                    }),
                  ),
                ),
              ),
              Text(
                '${_inkWidth.toStringAsFixed(0)}px',
                style: GlassTextStyles.labelSmall.copyWith(
                  fontSize: 9,
                  letterSpacing: 0.1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 30,
            child: ListView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              children: _inkPalette
                  .map(
                    (entry) => _inkColorButton(entry.key, entry.value, theme),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _inkToolButton(
    _InkTool tool,
    IconData icon,
    String label,
    ZenithThemeColors theme,
  ) {
    final selected = _inkTool == tool;
    return GestureDetector(
      onTap: () => setState(() => _inkTool = tool),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? theme.primary.withValues(alpha: 0.2)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          border: selected
              ? Border.all(color: theme.primary.withValues(alpha: 0.45))
              : null,
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 14,
              color: selected ? theme.secondary : GlassColors.textMuted,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: GlassTextStyles.labelSmall.copyWith(
                fontSize: 8,
                letterSpacing: 0.1,
                color: selected ? theme.secondary : GlassColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _inkColorButton(String key, Color color, ZenithThemeColors theme) {
    final selected = _colorKey(_inkColor) == key;
    return GestureDetector(
      onTap: () => setState(() {
        _inkColor = color;
        _inkTool = _inkTool == _InkTool.eraser ? _InkTool.pen : _inkTool;
        _saved = false;
      }),
      child: Container(
        width: 30,
        height: 30,
        margin: const EdgeInsets.only(right: 8),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          border: Border.all(
            color: selected
                ? theme.secondary
                : Colors.black.withValues(alpha: 0.18),
            width: selected ? 2.5 : 1,
          ),
          boxShadow: selected
              ? [BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 8)]
              : null,
        ),
        child: selected
            ? Icon(
                Icons.check_rounded,
                size: 15,
                color: color.computeLuminance() > 0.6
                    ? Colors.black87
                    : Colors.white,
              )
            : null,
      ),
    );
  }

  Widget _inkIconButton(
    IconData icon,
    VoidCallback? onTap,
    ZenithThemeColors theme,
  ) {
    return IconButton(
      onPressed: onTap,
      icon: Icon(icon, size: 16),
      color: onTap == null
          ? GlassColors.textMuted.withValues(alpha: 0.35)
          : GlassColors.textSecondary,
      visualDensity: VisualDensity.compact,
      tooltip: icon == Icons.undo_rounded ? 'Undo stroke' : 'Ink action',
    );
  }

  void _undoInk() {
    if (_note.inkStrokes.isEmpty) return;
    setState(() {
      _note.inkStrokes = [..._note.inkStrokes]..removeLast();
      _saved = false;
    });
  }

  void _clearInk() {
    if (_note.inkStrokes.isEmpty) return;
    setState(() {
      _note.inkStrokes = [];
      _saved = false;
    });
  }

  Future<void> _showPageStylePicker(ZenithThemeColors theme) async {
    final styles = <String, String>{
      'plain': 'Plain paper',
      'ruled': 'Ruled notebook',
      'grid': 'Graph paper',
      'dots': 'Dot grid',
      'midnight': 'Midnight paper',
    };
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
        decoration: BoxDecoration(
          color: theme.backgroundCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'PAPER STYLE',
              style: GlassTextStyles.titleSmall.copyWith(
                color: theme.secondary,
              ),
            ),
            const SizedBox(height: 8),
            ...styles.entries.map(
              (entry) => GestureDetector(
                onTap: () => Navigator.pop(ctx, entry.key),
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 3),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: _pageStyle == entry.key
                        ? theme.primary.withValues(alpha: 0.16)
                        : GlassColors.glassWhite,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _pageStyle == entry.key
                          ? theme.primary
                          : GlassColors.glassBorder,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.grid_4x4_rounded,
                        size: 16,
                        color: theme.secondary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          entry.value,
                          style: GlassTextStyles.bodyMedium,
                        ),
                      ),
                      if (_pageStyle == entry.key)
                        Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: theme.secondary,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _pageStyle = picked;
        _saved = false;
      });
    }
  }

  Widget _buildWritingPalette(ZenithThemeColors theme) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: GlassColors.glassBorder),
      ),
      child: Row(
        children: [
          Icon(
            Icons.format_color_text_rounded,
            size: 16,
            color: theme.secondary,
          ),
          const SizedBox(width: 8),
          Text(
            'Writing color',
            style: GlassTextStyles.bodySmall.copyWith(
              color: GlassColors.textPrimary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SizedBox(
              height: 28,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _textColorButton('', GlassColors.textPrimary, theme),
                  ..._inkPalette
                      .where((entry) => entry.key != 'black')
                      .map(
                        (entry) =>
                            _textColorButton(entry.key, entry.value, theme),
                      ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _textColorButton(String key, Color color, ZenithThemeColors theme) {
    final selected = _textColor == key;
    return GestureDetector(
      onTap: () => setState(() {
        _textColor = key;
        _saved = false;
      }),
      child: Container(
        width: 25,
        height: 25,
        margin: const EdgeInsets.only(right: 7),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color,
          border: Border.all(
            color: selected ? theme.secondary : GlassColors.glassBorderFocused,
            width: selected ? 2 : 1,
          ),
        ),
        child: selected
            ? Icon(
                Icons.check_rounded,
                size: 13,
                color: color.computeLuminance() > 0.6
                    ? Colors.black87
                    : Colors.white,
              )
            : null,
      ),
    );
  }

  Widget _buildWordGoalIndicator(ZenithThemeColors theme, int goal) {
    final progress = _note.wordGoalProgress;
    final done = _note.wordCount >= goal;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: (done ? GlassColors.accentMint : theme.secondary).withValues(
          alpha: 0.1,
        ),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: (done ? GlassColors.accentMint : theme.secondary).withValues(
            alpha: 0.3,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                done ? LucideIcons.trophy : LucideIcons.target,
                size: 14,
                color: done ? GlassColors.accentMint : theme.secondary,
              ),
              const SizedBox(width: 6),
              Text(
                done
                    ? 'Word goal reached: ${_note.wordCount}/$goal'
                    : 'Word goal: ${_note.wordCount}/$goal',
                style: GlassTextStyles.bodySmall.copyWith(
                  color: done ? GlassColors.accentMint : theme.secondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              backgroundColor: GlassColors.glassBorder,
              valueColor: AlwaysStoppedAnimation(
                done ? GlassColors.accentMint : theme.secondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListeningIndicator(ZenithThemeColors theme) {
    return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: GlassColors.accentPink.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: GlassColors.accentPink,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'Listening...',
                style: GlassTextStyles.bodySmall.copyWith(
                  color: GlassColors.accentPink,
                  fontWeight: FontWeight.w600,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        )
        .animate(onPlay: (c) => c.repeat())
        .fadeIn(duration: 600.ms)
        .fadeOut(duration: 600.ms);
  }

  Widget _buildAttachments(ZenithThemeColors theme) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _note.attachments.map((a) {
        final isImage = a.mimeType.startsWith('image/');
        return Stack(
          key: ValueKey(a.id),
          children: [
            GestureDetector(
              onTap: () {
                if (isImage) {
                  showDialog(
                    context: context,
                    builder: (ctx) => Dialog(
                      backgroundColor: Colors.black,
                      child: GestureDetector(
                        onTap: () => Navigator.pop(ctx),
                        child: InteractiveViewer(
                          child: Image.memory(
                            base64Decode(a.dataBase64),
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                  );
                }
              },
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: GlassColors.glassWhite,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: GlassColors.glassBorder),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: isImage
                      ? AttachmentThumbnail(dataBase64: a.dataBase64)
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              LucideIcons.file,
                              size: 20,
                              color: GlassColors.textSecondary,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              a.name.length > 10
                                  ? '${a.name.substring(0, 10)}...'
                                  : a.name,
                              style: GlassTextStyles.bodySmall.copyWith(
                                fontSize: 9,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                ),
              ),
            ),
            Positioned(
              top: -4,
              right: -4,
              child: GestureDetector(
                onTap: () => context.read<NotesProvider>().removeAttachment(
                  _note.id,
                  a.id,
                ),
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: GlassColors.accentPink,
                  ),
                  child: const Icon(
                    LucideIcons.x,
                    size: 12,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        );
      }).toList(),
    );
  }

  Widget _buildStats(ZenithThemeColors theme) {
    final readingTime = (_note.wordCount / 200).ceil();
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: GlassColors.glassBorder),
      ),
      child: Row(
        children: [
          _statChip(LucideIcons.type, '${_note.wordCount}', 'words', theme),
          const SizedBox(width: 8),
          _statChip(LucideIcons.hash, '${_note.charCount}', 'chars', theme),
          const SizedBox(width: 8),
          _statChip(LucideIcons.clock, '${readingTime}m', 'read', theme),
          if (_note.checklistTotalCount > 0) ...[
            const SizedBox(width: 8),
            _statChip(
              LucideIcons.checkSquare,
              '${_note.checklistDoneCount}/${_note.checklistTotalCount}',
              'tasks',
              theme,
            ),
          ],
        ],
      ),
    );
  }

  Widget _statChip(
    IconData icon,
    String value,
    String label,
    ZenithThemeColors theme,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
        decoration: BoxDecoration(
          color: theme.secondary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Icon(icon, size: 12, color: theme.secondary),
            const SizedBox(height: 2),
            Text(
              value,
              style: GlassTextStyles.bodySmall.copyWith(
                fontWeight: FontWeight.bold,
                fontSize: 11,
                color: theme.secondary,
              ),
            ),
            Text(label, style: GlassTextStyles.bodySmall.copyWith(fontSize: 9)),
          ],
        ),
      ),
    );
  }

  Widget _buildFindBar(ZenithThemeColors theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: GlassColors.glassBorder, width: 0.5),
        ),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.search, size: 14, color: theme.secondary),
          const SizedBox(width: 6),
          Expanded(
            child: TextField(
              controller: _findController,
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textPrimary,
              ),
              decoration: const InputDecoration(
                hintText: 'Find...',
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 6),
              ),
              autofocus: true,
            ),
          ),
          if (_lastFindQuery.isNotEmpty)
            Text(
              '$_findCount found',
              style: GlassTextStyles.bodySmall.copyWith(
                fontSize: 10,
                color: theme.secondary,
              ),
            ),
          const SizedBox(width: 6),
          Expanded(
            child: TextField(
              controller: _replaceController,
              style: GlassTextStyles.bodySmall.copyWith(
                color: GlassColors.textPrimary,
              ),
              decoration: const InputDecoration(
                hintText: 'Replace...',
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 6),
              ),
            ),
          ),
          GestureDetector(
            onTap: _doReplace,
            child: Icon(LucideIcons.replace, size: 14, color: theme.secondary),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: () {
              setState(() {
                _showFindBar = false;
                _findController.clear();
                _replaceController.clear();
                _lastFindQuery = '';
                _findCount = 0;
              });
            },
            child: const Icon(
              LucideIcons.x,
              size: 14,
              color: GlassColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreview(ZenithThemeColors theme) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: GlassColors.glassBorder),
      ),
      child: MarkdownPreviewView(
        text: _contentController.text,
        baseStyle: GlassTextStyles.bodyLarge.copyWith(
          height: 1.6,
          color: _textColorValue(),
        ),
        isDark: theme.background.computeLuminance() < 0.5,
      ),
    );
  }

  Widget _buildToolbar(
    BuildContext context,
    ZenithThemeColors theme,
    FoldersProvider foldersProvider,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: GlassColors.glassBorder, width: 0.5),
        ),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: _closeEditor,
            child: const Icon(
              LucideIcons.arrowLeft,
              size: 20,
              color: GlassColors.textSecondary,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  _toolBtn(
                    LucideIcons.bold,
                    () => _insertMarkdown('**', '**'),
                    theme,
                  ),
                  _toolBtn(
                    LucideIcons.italic,
                    () => _insertMarkdown('*', '*'),
                    theme,
                  ),
                  _toolBtn(
                    LucideIcons.heading1,
                    () => _insertMarkdown('# ', ''),
                    theme,
                  ),
                  _toolBtn(
                    LucideIcons.list,
                    () => _insertMarkdown('- ', ''),
                    theme,
                  ),
                  _toolBtn(
                    LucideIcons.checkSquare,
                    () {
                      setState(() {
                        _note.isChecklist = !_note.isChecklist;
                        _saved = false;
                      });
                    },
                    theme,
                    active: _note.isChecklist,
                  ),
                  _toolBtn(
                    LucideIcons.link,
                    () => _insertMarkdown('[', '](url)'),
                    theme,
                  ),
                  _toolBtn(
                    LucideIcons.image,
                    () => _insertMarkdown('![alt](', ')'),
                    theme,
                  ),
                  _toolBtn(
                    LucideIcons.code,
                    () => _insertMarkdown('\n```\n', '\n```\n'),
                    theme,
                  ),
                  _toolBtn(
                    Icons.format_color_text_rounded,
                    () => setState(
                      () => _showWritingPalette = !_showWritingPalette,
                    ),
                    theme,
                    active: _showWritingPalette,
                  ),
                  _toolBtn(
                    LucideIcons.functionSquare,
                    () => _insertMarkdown('\$', '\$'),
                    theme,
                  ),
                ],
              ),
            ),
          ),
          const Spacer(),
          GestureDetector(
            onTap: () {
              setState(() => _showFindBar = !_showFindBar);
            },
            child: Icon(
              LucideIcons.search,
              size: 16,
              color: _showFindBar ? theme.secondary : GlassColors.textMuted,
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: () {
              setState(() => _isPreviewMode = !_isPreviewMode);
            },
            child: Icon(
              _isPreviewMode ? LucideIcons.pencil : LucideIcons.eye,
              size: 16,
              color: _isPreviewMode ? theme.secondary : GlassColors.textMuted,
            ),
          ),
          const SizedBox(width: 6),
          _buildMoreMenu(context, theme),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms).slideY(begin: -0.1);
  }

  Widget _toolBtn(
    IconData icon,
    VoidCallback onTap,
    ZenithThemeColors theme, {
    bool active = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        margin: const EdgeInsets.only(right: 2),
        decoration: BoxDecoration(
          color: active
              ? theme.primary.withValues(alpha: 0.2)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: active
              ? Border.all(
                  color: theme.primary.withValues(alpha: 0.5),
                  width: 0.8,
                )
              : null,
        ),
        child: Icon(
          icon,
          size: 16,
          color: active ? theme.secondary : GlassColors.textMuted,
        ),
      ),
    );
  }

  void _insertMarkdown(String prefix, String suffix) {
    final text = _contentController.text;
    final selection = _contentFocus.hasFocus
        ? _contentController.selection
        : TextSelection.collapsed(offset: text.length);
    final start = selection.start >= 0 ? selection.start : text.length;
    final end = selection.end >= 0 ? selection.end : text.length;
    final selected = text.substring(start, end);
    final replacement = '$prefix$selected$suffix';
    _contentController.text = text.replaceRange(start, end, replacement);
    _contentController.selection = TextSelection.collapsed(
      offset: start + prefix.length + selected.length,
    );
    setState(() => _saved = false);
  }

  Widget _buildTitleField(ZenithThemeColors theme) {
    return TextField(
      controller: _titleController,
      focusNode: _titleFocus,
      style: GlassTextStyles.titleLarge.copyWith(
        fontSize: _editorFontSize + 10,
        color: _textColorValue(),
      ),
      decoration: InputDecoration(
        hintText: 'Note title...',
        hintStyle: GlassTextStyles.titleLarge.copyWith(
          fontSize: _editorFontSize + 10,
          color: GlassColors.textMuted.withValues(alpha: 0.4),
        ),
        border: InputBorder.none,
        isDense: true,
        contentPadding: EdgeInsets.zero,
      ),
      onChanged: _onTextChanged,
      maxLines: null,
    ).animate().fadeIn(duration: 400.ms, delay: 100.ms).slideY(begin: 0.05);
  }

  Widget _buildContentField(ZenithThemeColors theme) {
    return TextField(
      controller: _contentController,
      focusNode: _contentFocus,
      style: GlassTextStyles.bodyLarge.copyWith(
        fontSize: _editorFontSize,
        height: 1.6,
        color: _textColorValue(),
      ),
      decoration: InputDecoration(
        hintText: 'Start writing...',
        hintStyle: GlassTextStyles.bodyLarge.copyWith(
          color: GlassColors.textMuted.withValues(alpha: 0.4),
        ),
        border: InputBorder.none,
        isDense: true,
        contentPadding: EdgeInsets.zero,
      ),
      onChanged: _onTextChanged,
      maxLines: null,
      minLines: 10,
      keyboardType: TextInputType.multiline,
    ).animate().fadeIn(duration: 400.ms, delay: 200.ms).slideY(begin: 0.05);
  }

  Widget _buildChecklistEditor(ZenithThemeColors theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ..._note.checklistItems.map(
          (item) => ChecklistItemWidget(
            item: item,
            themeColor: theme.secondary,
            onChanged: (val) {
              setState(() {
                final idx = _note.checklistItems.indexWhere(
                  (i) => i.id == item.id,
                );
                if (idx != -1) _note.checklistItems[idx].isDone = val ?? false;
                _note.updatedAt = DateTime.now();
                _saved = false;
              });
              unawaited(_save());
            },
            onDelete: () {
              setState(() {
                _note.checklistItems.removeWhere((i) => i.id == item.id);
                _note.updatedAt = DateTime.now();
                _saved = false;
              });
              unawaited(_save());
            },
          ),
        ),
        const SizedBox(height: 8),
        GlassContainer(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          borderRadius: 12,
          blur: 10,
          child: Row(
            children: [
              Icon(LucideIcons.plus, size: 16, color: theme.secondary),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _checklistController,
                  style: GlassTextStyles.bodyMedium.copyWith(
                    color: GlassColors.textPrimary,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Add item...',
                    hintStyle: GlassTextStyles.bodySmall,
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  onSubmitted: (v) {
                    final text = v.trim();
                    if (text.isNotEmpty && _note.checklistItems.length < 1000) {
                      _note.checklistItems.add(ChecklistItem(text: text));
                      _note.isChecklist = true;
                      _checklistController.clear();
                      setState(() => _saved = false);
                      unawaited(_save());
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    ).animate().fadeIn(duration: 400.ms, delay: 200.ms).slideY(begin: 0.05);
  }

  Widget _buildLabelSelector(BuildContext context, ZenithThemeColors theme) {
    final notesProvider = context.read<NotesProvider>();
    final allLabels = notesProvider.allLabels;

    return GlassContainer(
      padding: const EdgeInsets.all(12),
      borderRadius: 14,
      blur: 10,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'LABELS',
            style: GlassTextStyles.labelSmall.copyWith(color: theme.secondary),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ...allLabels.map(
                (l) => LabelChip(
                  label: l,
                  isSelected: _note.labels.contains(l),
                  color: theme.secondary,
                  onTap: () {
                    setState(() {
                      if (_note.labels.contains(l)) {
                        _note.labels.remove(l);
                      } else {
                        _note.labels.add(l);
                      }
                      _saved = false;
                    });
                  },
                ),
              ),
            ],
          ),
          if (allLabels.isEmpty)
            Text(
              'No labels yet. Create labels from the Labels tab.',
              style: GlassTextStyles.bodySmall,
            ),
        ],
      ),
    );
  }

  Widget _buildFolderSelector(
    BuildContext context,
    ZenithThemeColors theme,
    FoldersProvider foldersProvider,
  ) {
    return GlassContainer(
      padding: const EdgeInsets.all(12),
      borderRadius: 14,
      blur: 10,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'FOLDER',
            style: GlassTextStyles.labelSmall.copyWith(color: theme.secondary),
          ),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: () {
              setState(() {
                _note.folderId = '';
                _saved = false;
              });
            },
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 2),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: _note.folderId.isEmpty
                    ? theme.primary.withValues(alpha: 0.15)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _note.folderId.isEmpty
                      ? theme.primary
                      : GlassColors.glassBorder,
                  width: 0.8,
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    LucideIcons.inbox,
                    size: 14,
                    color: GlassColors.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Text('No Folder', style: GlassTextStyles.bodySmall),
                ],
              ),
            ),
          ),
          ...foldersProvider.allFolders.map(
            (f) => GestureDetector(
              onTap: () {
                setState(() {
                  _note.folderId = f.id;
                  _saved = false;
                });
              },
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 2),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: _note.folderId == f.id
                      ? theme.primary.withValues(alpha: 0.15)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _note.folderId == f.id
                        ? theme.primary
                        : GlassColors.glassBorder,
                    width: 0.8,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.folder,
                      size: 14,
                      color: GlassColors.textSecondary,
                    ),
                    const SizedBox(width: 8),
                    Text(f.name, style: GlassTextStyles.bodySmall),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context, ZenithThemeColors theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: const BoxDecoration(
        border: Border(
          top: BorderSide(color: GlassColors.glassBorder, width: 0.5),
        ),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => setState(() => _showStats = !_showStats),
            child: Text(
              '${_note.wordCount}w \u00B7 ${_note.charCount}c',
              style: GlassTextStyles.bodySmall.copyWith(
                fontSize: 11,
                color: _showStats ? theme.secondary : GlassColors.textMuted,
                fontWeight: _showStats ? FontWeight.bold : FontWeight.w400,
              ),
            ),
          ),
          const SizedBox(width: 6),
          if (!_saved)
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.secondary.withValues(alpha: 0.6),
              ),
            )
          else
            const Icon(
              LucideIcons.check,
              size: 12,
              color: GlassColors.accentMint,
            ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: _saved ? null : _save,
            child: Text(
              _saved
                  ? 'Saved'
                  : _saveFailed
                  ? 'Retry save'
                  : _queuedGeneration == _editGeneration
                  ? 'Saving…'
                  : 'Unsaved',
              style: GlassTextStyles.bodySmall.copyWith(
                fontSize: 10,
                color: _saved
                    ? GlassColors.accentMint
                    : _saveFailed
                    ? GlassColors.accentPink
                    : theme.secondary,
              ),
            ),
          ),
          const Spacer(),
          if (_speechEnabled)
            GestureDetector(
              onTap: _toggleListening,
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _isListening
                      ? GlassColors.accentPink.withValues(alpha: 0.3)
                      : Colors.transparent,
                ),
                child: Icon(
                  _isListening ? LucideIcons.micOff : LucideIcons.mic,
                  size: 14,
                  color: _isListening
                      ? GlassColors.accentPink
                      : GlassColors.textMuted,
                ),
              ),
            ),
          if (_speechEnabled) const SizedBox(width: 4),
          GestureDetector(
            onTap: _pickImage,
            child: const Icon(
              LucideIcons.paperclip,
              size: 16,
              color: GlassColors.textMuted,
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () =>
                setState(() => _showWritingPalette = !_showWritingPalette),
            child: Icon(
              Icons.format_color_text_rounded,
              size: 16,
              color: _showWritingPalette
                  ? theme.secondary
                  : GlassColors.textMuted,
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => setState(() => _showColorPicker = !_showColorPicker),
            child: Icon(
              LucideIcons.palette,
              size: 16,
              color: _showColorPicker ? theme.secondary : GlassColors.textMuted,
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () =>
                setState(() => _showLabelSelector = !_showLabelSelector),
            child: Icon(
              LucideIcons.tag,
              size: 16,
              color: _showLabelSelector
                  ? theme.secondary
                  : GlassColors.textMuted,
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () =>
                setState(() => _showFolderSelector = !_showFolderSelector),
            child: Icon(
              LucideIcons.folder,
              size: 16,
              color: _showFolderSelector
                  ? theme.secondary
                  : GlassColors.textMuted,
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () {
              setState(() {
                _note.isPinned = !_note.isPinned;
                _saved = false;
              });
            },
            child: Icon(
              LucideIcons.pin,
              size: 16,
              color: _note.isPinned ? theme.secondary : GlassColors.textMuted,
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () {
              setState(() {
                _note.isArchived = !_note.isArchived;
                _saved = false;
              });
            },
            child: Icon(
              LucideIcons.archive,
              size: 16,
              color: _note.isArchived ? theme.secondary : GlassColors.textMuted,
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => _showReminderSheet(theme),
            child: Icon(
              _note.reminderAt != null ? LucideIcons.bell : LucideIcons.bellOff,
              size: 16,
              color: _note.reminderAt != null
                  ? theme.secondary
                  : GlassColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMoreMenu(BuildContext context, ZenithThemeColors theme) {
    return PopupMenuButton<String>(
      icon: const Icon(
        LucideIcons.moreHorizontal,
        size: 18,
        color: GlassColors.textSecondary,
      ),
      color: theme.backgroundCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: GlassColors.glassBorder),
      ),
      onSelected: (value) async {
        switch (value) {
          case 'duplicate':
            await _save();
            if (mounted && _saved && !_isNew) {
              await _notesProvider.duplicateNote(_note.id);
            }
            break;
          case 'export':
            await _showExportMenu(theme);
            break;
          case 'template':
            await _showTemplatePicker(theme);
            break;
          case 'wordgoal':
            await _setWordGoal(theme);
            break;
          case 'toggle_preview':
            setState(() => _isPreviewMode = !_isPreviewMode);
            break;
          case 'delete':
            final notesProvider = context.read<NotesProvider>();
            final navigator = Navigator.of(context);
            await _save();
            if (!mounted || !_saved) return;
            await notesProvider.deleteNote(_note.id);
            if (navigator.mounted) navigator.pop();
            break;
        }
      },
      itemBuilder: (ctx) => [
        _menuItem(LucideIcons.copy, 'Duplicate', 'duplicate'),
        _menuItem(LucideIcons.download, 'Export', 'export'),
        _menuItem(LucideIcons.layoutTemplate, 'Templates', 'template'),
        _menuItem(LucideIcons.target, 'Set word goal', 'wordgoal'),
        _menuItem(
          _isPreviewMode ? LucideIcons.pencil : LucideIcons.eye,
          _isPreviewMode ? 'Edit' : 'Preview',
          'toggle_preview',
        ),
        const PopupMenuDivider(),
        _menuItem(LucideIcons.trash, 'Delete', 'delete', danger: true),
      ],
    );
  }

  Future<void> _setWordGoal(ZenithThemeColors theme) async {
    int current = _note.wordGoal ?? 0;
    final result = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: theme.backgroundCard,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'WORD GOAL',
                    style: GlassTextStyles.titleSmall.copyWith(
                      color: theme.secondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    current == 0 ? 'No goal set' : 'Goal: $current words',
                    style: GlassTextStyles.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Slider(
                    value: current.toDouble().clamp(0, 5000),
                    min: 0,
                    max: 5000,
                    divisions: 50,
                    label: current == 0 ? 'off' : '$current',
                    onChanged: (v) => setModalState(() => current = v.toInt()),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: GestureDetector(
                      onTap: () => Navigator.pop(ctx, current),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          gradient: theme.gradientPrimaryToSecondary(),
                          color: theme.isNothing ? theme.primary : null,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Center(
                          child: Text(
                            'SAVE',
                            style: GlassTextStyles.labelSmall.copyWith(
                              color: GlassColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
    if (result != null && mounted) {
      _note.wordGoal = result == 0 ? null : result;
      await _save();
      if (mounted) {
        await context.read<NotesProvider>().setWordGoal(
          _note.id,
          _note.wordGoal,
        );
      }
    }
  }

  PopupMenuItem<String> _menuItem(
    IconData icon,
    String label,
    String value, {
    bool danger = false,
  }) {
    final color = danger ? GlassColors.accentPink : GlassColors.textSecondary;
    return PopupMenuItem<String>(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 8),
          Text(
            label,
            style: GlassTextStyles.bodySmall.copyWith(
              color: danger ? GlassColors.accentPink : null,
            ),
          ),
        ],
      ),
    );
  }
}
