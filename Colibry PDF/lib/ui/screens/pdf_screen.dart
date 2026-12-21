import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:zenith_ui/support.dart';

import '../../core/pdf_navigation_policy.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/text_styles.dart';
import '../../providers/settings_controller.dart';
import '../../providers/theme_controller.dart';
import '../widgets/glass_container.dart';
import '../widgets/pdf/pdf_view.dart';
import '../widgets/pdf/pdf_ink_sheet.dart';

class PdfScreen extends StatefulWidget {
  const PdfScreen({super.key});

  @override
  State<PdfScreen> createState() => _PdfScreenState();
}

class _PdfScreenState extends State<PdfScreen> {
  final PdfController _controller = PdfController();
  final MethodChannel _intentChannel = const MethodChannel(
    'zenith/pdf/intents',
  );
  final TextEditingController _searchController = TextEditingController();

  void _onEdited() {
    if (mounted) setState(() {});
  }

  StreamSubscription<int>? _pageSub;
  StreamSubscription<PdfDocumentState>? _documentSub;
  StreamSubscription<int>? _renderedSub;
  StreamSubscription<String>? _errorSub;
  StreamSubscription<List<PdfOutlineItem>>? _outlineSub;
  StreamSubscription<({int matchCount, String query})>? _searchCompleteSub;
  StreamSubscription<({int matchIndex, int matchCount, int page})>? _matchSub;
  StreamSubscription<void>? _searchClearedSub;
  StreamSubscription<int>? _textSelectionSub;
  StreamSubscription<double>? _zoomSub;
  Timer? _searchDebounce;
  Timer? _rememberPageTimer;
  String? _pendingPageSource;
  int? _pendingPage;

  String? _currentPath;
  String? _historySource;
  String _title = '';
  int _pageCount = 0;
  int _currentPage = 0;
  double _zoom = 1.0;
  String? _errorMessage;
  bool _loading = false;
  bool _openingDocument = false;
  bool _closing = false;
  bool _confirmingUnsaved = false;
  int _loadGeneration = 0;
  String? _retrySource;
  bool _retryIsUri = false;
  bool _searchVisible = false;
  bool _searching = false;
  bool _noResults = false;
  int _searchMatchCount = 0;
  int _searchMatchIndex = 0;
  List<PdfOutlineItem> _outlines = const [];

  @override
  void initState() {
    super.initState();
    _controller.revision.addListener(_onEdited);
    _pageSub = _controller.onPageChanged.listen((page) {
      if (!mounted || _closing || !_nativeStateMatchesVisibleDocument()) return;
      final historySource = _historySource;
      if (historySource != null) {
        _scheduleRememberPage(historySource, page);
      }
      setState(() {
        _currentPage = page;
        _pageCount = _controller.pageCount;
        _title = _controller.title.isNotEmpty
            ? _controller.title
            : _displayName(_currentPath);
        _loading = false;
        _errorMessage = null;
      });
    });
    _documentSub = _controller.onDocumentState.listen((state) {
      if (!mounted || _closing) return;
      if (state.pageCount > 0 && !_nativeStateMatchesVisibleDocument()) return;
      setState(() {
        _pageCount = state.pageCount;
        _currentPage = state.pageCount > 0
            ? state.currentPage.clamp(0, state.pageCount - 1).toInt()
            : 0;
        if (state.pageCount == 0) {
          _currentPath = null;
          _title = '';
        } else {
          if (state.path != null) _currentPath = state.path;
          _title = state.title.isNotEmpty
              ? state.title
              : _displayName(_currentPath);
          _errorMessage = null;
          _retrySource = null;
        }
      });
    });
    _renderedSub = _controller.onPageRendered.listen((page) {
      if (!mounted || _closing || !_nativeStateMatchesVisibleDocument()) return;
      setState(() {
        _currentPage = page;
        _pageCount = _controller.pageCount;
        _title = _controller.title.isNotEmpty
            ? _controller.title
            : _displayName(_currentPath);
        _loading = false;
        _errorMessage = null;
      });
    });
    _errorSub = _controller.onError.listen((message) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _errorMessage = message;
        if (_retrySource == null && _currentPath != null) {
          _retrySource = _currentPath;
          _retryIsUri =
              _currentPath!.startsWith('content://') ||
              _currentPath!.startsWith('file://');
        }
      });
    });
    _outlineSub = _controller.onOutlines.listen((items) {
      if (!mounted) return;
      setState(() => _outlines = items);
    });
    _searchCompleteSub = _controller.onSearchComplete.listen((event) {
      if (!mounted ||
          !_searchVisible ||
          event.query != _searchController.text.trim()) {
        return;
      }
      setState(() {
        _searching = false;
        _noResults = event.matchCount == 0;
        _searchMatchCount = event.matchCount;
        _searchMatchIndex = 0;
      });
    });
    _matchSub = _controller.onMatchChanged.listen((event) {
      if (!mounted || !_searchVisible || _searching) return;
      setState(() {
        _searchMatchIndex = event.matchIndex;
        _searchMatchCount = event.matchCount;
      });
    });
    _searchClearedSub = _controller.onSearchCleared.listen((_) {
      if (!mounted) return;
      setState(() {
        _searchMatchCount = 0;
        _searchMatchIndex = 0;
      });
    });

    _textSelectionSub = _controller.onTextSelectionRequested.listen(
      _showTextSelection,
    );
    _zoomSub = _controller.onZoomChanged.listen((zoom) {
      if (!mounted) return;
      setState(() => _zoom = zoom);
    });

    _intentChannel.setMethodCallHandler((call) async {
      if (call.method == 'openPdf') {
        final uri = (call.arguments as Map?)?['uri'] as String?;
        if (uri != null) await _loadSource(uri, isUri: true);
      }
      return null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _openInitialIntent());
  }

  Future<void> _openInitialIntent() async {
    try {
      final uri = await _intentChannel.invokeMethod<String>('getInitialUri');
      if (uri != null && uri.isNotEmpty && mounted) {
        await _loadSource(uri, isUri: true);
      }
    } on PlatformException catch (error) {
      if (mounted) setState(() => _errorMessage = error.message);
    }
  }

  @override
  void dispose() {
    _loadGeneration++;
    _searchDebounce?.cancel();
    _rememberPageTimer?.cancel();
    _pageSub?.cancel();
    _documentSub?.cancel();
    _renderedSub?.cancel();
    _errorSub?.cancel();
    _outlineSub?.cancel();
    _searchCompleteSub?.cancel();
    _matchSub?.cancel();
    _searchClearedSub?.cancel();
    _textSelectionSub?.cancel();
    _zoomSub?.cancel();
    _searchController.dispose();
    _intentChannel.setMethodCallHandler(null);
    _controller.dispose();
    super.dispose();
  }

  Future<void> _openFile() async {
    if (_closing || _openingDocument) return;
    try {
      String? path;
      if (Platform.isAndroid) {
        path = await _intentChannel.invokeMethod<String>('pickDocument');
      } else {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: const ['pdf'],
          allowMultiple: false,
          withData: false,
        );
        path = result?.files.single.path;
      }
      if (path == null || path.isEmpty) return;
      if (mounted) await _openRecent(path);
    } on PlatformException catch (error) {
      if (mounted)
        setState(() => _errorMessage = error.message ?? 'Could not open file');
    }
  }

  Future<void> _openRecent(String path) async {
    if (_closing) return;
    final isUri = path.startsWith('content://') || path.startsWith('file://');
    if (!isUri && !await File(path).exists()) {
      if (mounted)
        setState(() => _errorMessage = 'File no longer exists: $path');
      return;
    }
    if (mounted) await _loadSource(path, isUri: isUri);
  }

  Future<void> _showRecentDocuments(SettingsController settings) async {
    final sources = settings.recent;
    final source = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (context) => Column(
        children: [
          const ListTile(title: Text('Recent documents')),
          if (sources.isEmpty)
            const ListTile(subtitle: Text('Documents you open appear here.')),
          Expanded(
            child: ListView.builder(
              itemCount: sources.length,
              itemBuilder: (context, index) {
                final source = sources[index];
                final page = settings.readingPage(source);
                return ListTile(
                  leading: const Icon(LucideIcons.fileText),
                  title: Text(
                    _displayName(source),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: page > 0
                      ? Text('Continue on page ${page + 1}')
                      : null,
                  onTap: () => Navigator.pop(context, source),
                );
              },
            ),
          ),
        ],
      ),
    );
    if (mounted && source != null) await _openRecent(source);
  }

  bool _nativeStateMatchesVisibleDocument() {
    final nativePath = _controller.currentPath;
    return nativePath == null ||
        _currentPath == null ||
        nativePath == _currentPath;
  }

  Future<void> _loadSource(String source, {bool isUri = false}) async {
    if (_closing || _openingDocument || source.trim().isEmpty) return;
    if (_currentPath != null && !await _confirmUnsaved()) return;
    if (!mounted || _closing || _openingDocument) return;
    _searchDebounce?.cancel();
    final generation = ++_loadGeneration;
    final settings = context.read<SettingsController>();
    final previousPath = _currentPath;
    final previousHistorySource = _historySource;
    _historySource = null;
    final previousTitle = _title;
    final previousPageCount = _pageCount;
    final previousPage = _currentPage;
    final previousZoom = _zoom;
    final previousOutlines = _outlines;
    _controller.prepareForView();
    _openingDocument = true;
    if (mounted) {
      setState(() {
        _currentPath = source;
        _title = _displayName(source);
        _pageCount = 0;
        _currentPage = 0;
        _outlines = const [];
        _zoom = settings.zoomDefault;
        _loading = true;
        _errorMessage = null;
        _retrySource = source;
        _retryIsUri = isUri;
      });
    }

    var nativeDocumentLoaded = false;
    try {
      if (isUri && source.startsWith('content://')) {
        // Providers may revoke the grant after the picker returns. Persisting
        // it here makes recent documents survive process death when supported.
        await _intentChannel.invokeMethod<bool>('persistUri', {'uri': source});
      }
      if (generation != _loadGeneration) return;
      if (isUri) {
        await _controller.loadUri(source);
      } else {
        await _controller.loadPath(source);
      }
      if (generation != _loadGeneration) return;
      nativeDocumentLoaded = true;
      _controller.isDirty = false;
      await _controller.setDpi(settings.dpiDefault);
      if (generation != _loadGeneration || _closing) return;
      await _controller.setZoom(settings.zoomDefault);
      if (generation != _loadGeneration || _closing) return;
      final page = settings.readingPage(source);
      if (page > 0 && _controller.pageCount > 0) {
        await _controller.gotoPage(
          page.clamp(0, _controller.pageCount - 1).toInt(),
        );
      }
      if (generation != _loadGeneration || _closing) return;
      _historySource = source;
      await settings.addRecent(source);
      await _controller.getOutlines();
      if (generation != _loadGeneration || _closing) return;
      if (mounted) {
        setState(() {
          _loading = false;
          if (_pageCount == 0 && _controller.pageCount > 0) {
            _pageCount = _controller.pageCount;
            _currentPage = _controller.currentPage;
          }
        });
      }
    } catch (error) {
      if (generation != _loadGeneration) return;
      if (!mounted) return;
      _historySource = nativeDocumentLoaded ? source : previousHistorySource;
      setState(() {
        _loading = false;
        _errorMessage = _friendlyError(error);
        _retrySource = source;
        _retryIsUri = isUri;
        if (!nativeDocumentLoaded) {
          _currentPath = previousPath;
          _title = previousTitle;
          _pageCount = previousPageCount;
          _currentPage = previousPage;
          _zoom = previousZoom;
          _outlines = previousOutlines;
        } else {
          _currentPath = _controller.currentPath ?? source;
          _title = _controller.title.isNotEmpty
              ? _controller.title
              : _displayName(_currentPath);
          _pageCount = _controller.pageCount;
          _currentPage = _controller.currentPage;
        }
      });
    } finally {
      if (generation == _loadGeneration) _openingDocument = false;
    }
  }

  Future<void> _rememberPage(String source, int page) async {
    try {
      await context.read<SettingsController>().saveReadingPage(source, page);
    } catch (error) {
      // Reading history is optional; failed persistence must not stop navigation.
      debugPrint(
        'Could not save the PDF reading position: ${error.runtimeType}',
      );
    }
  }

  /// Reading position writes are debounced: flipping through pages should not
  /// hit shared preferences on every page render.
  void _scheduleRememberPage(String source, int page) {
    _pendingPageSource = source;
    _pendingPage = page;
    _rememberPageTimer?.cancel();
    _rememberPageTimer = Timer(const Duration(milliseconds: 500), () {
      final pendingSource = _pendingPageSource;
      final pendingPage = _pendingPage;
      _pendingPageSource = null;
      _pendingPage = null;
      if (pendingSource != null && pendingPage != null) {
        unawaited(_rememberPage(pendingSource, pendingPage));
      }
    });
  }

  Future<void> _closeDocument() async {
    if (_closing || (_currentPath == null && !_loading)) return;
    if (!await _confirmUnsaved()) return;
    if (!mounted || _closing) return;
    _searchDebounce?.cancel();
    _closing = true;
    _historySource = null;
    _loadGeneration++;
    _openingDocument = false;
    if (mounted) {
      setState(() {
        _loading = true;
        _errorMessage = null;
      });
    }
    Object? closeError;
    try {
      await _controller.close();
    } catch (error) {
      closeError = error;
    }
    if (!mounted) return;
    setState(() {
      _currentPath = null;
      _title = '';
      _pageCount = 0;
      _currentPage = 0;
      _outlines = const [];
      _searchVisible = false;
      _searchDebounce?.cancel();
      _searching = _noResults = false;
      _searchController.clear();
      _searchMatchCount = 0;
      _loading = false;
      _retrySource = null;
      _retryIsUri = false;
      _errorMessage = closeError == null ? null : _friendlyError(closeError);
      _closing = false;
    });
  }

  Future<void> _retryLastLoad() async {
    final source = _retrySource;
    if (_closing || source == null) return;
    await _loadSource(source, isUri: _retryIsUri);
  }

  Future<bool> _confirmUnsaved() async {
    if (_confirmingUnsaved) return false;
    if (!_controller.isDirty) return true;
    _confirmingUnsaved = true;
    try {
      return await _showUnsavedPrompt();
    } finally {
      _confirmingUnsaved = false;
    }
  }

  Future<bool> _showUnsavedPrompt() async {
    final choice = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Save your changes?'),
        content: const Text('This document has unsaved edits.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'discard'),
            child: const Text('Discard'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, 'save'),
            child: const Text('Save copy'),
          ),
        ],
      ),
    );
    if (!mounted) return false;
    if (choice == 'discard') {
      _controller.isDirty = false;
      return true;
    }
    return choice == 'save' && await _saveCopy();
  }

  Future<bool> _saveCopy() async {
    if (_currentPath == null || _pageCount == 0) return false;
    final base = _displayName(
      _currentPath,
    ).replaceFirst(RegExp(r'\.pdf$', caseSensitive: false), '');
    try {
      final path = Platform.isAndroid
          ? await _intentChannel.invokeMethod<String>('createDocument', {
              'name': '${base.isEmpty ? 'document' : base}_edited.pdf',
            })
          : await FilePicker.platform.saveFile(
              dialogTitle: 'Save edited PDF',
              fileName: '${base.isEmpty ? 'document' : base}_edited.pdf',
              type: FileType.custom,
              allowedExtensions: const ['pdf'],
            );
      if (path == null || path.isEmpty) return false;
      if (path.startsWith('content://')) {
        await _intentChannel.invokeMethod<bool>('persistUri', {'uri': path});
      }
      await _controller.saveAs(path);
      if (mounted) _showMessage('Saved edited PDF');
      return true;
    } catch (error) {
      if (mounted) setState(() => _errorMessage = _friendlyError(error));
      return false;
    }
  }

  Future<void> _shareDocument() async {
    final path = await _controller.exportCopy();
    if (path == null || path.isEmpty) {
      if (mounted) _showMessage('Could not prepare PDF for sharing');
      return;
    }
    try {
      await Share.shareXFiles([XFile(path)], text: _title);
    } finally {
      try {
        await File(path).delete();
      } catch (_) {}
    }
  }

  Future<void> _rotateCurrentPage() async {
    await _controller.rotatePage();
    if (mounted) _showMessage('Page rotated. Save a copy to keep the change.');
  }

  Future<void> _addBlankPage() async {
    await _controller.addBlankPage();
    if (mounted)
      _showMessage('Blank page added. Save a copy to keep the change.');
  }

  Future<void> _deleteCurrentPage() async {
    if (_pageCount <= 1) {
      if (mounted) _showMessage('A PDF must contain at least one page.');
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete current page?'),
        content: const Text(
          'This change is kept in memory until you save a copy.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _controller.deletePage();
    if (mounted) _showMessage('Page deleted. Save a copy to keep the change.');
  }

  Future<void> _addHighlight() async {
    final text = await _textDialog(
      'Highlight text',
      'Text to highlight on the current page',
    );
    if (text == null || text.trim().isEmpty) return;
    try {
      await _controller.edit('addHighlight', {
        'page': _currentPage,
        'text': text.trim(),
      });
      if (mounted)
        _showMessage('Highlight added to this page. Save a copy to keep it.');
    } catch (error) {
      if (mounted) setState(() => _errorMessage = _friendlyError(error));
    }
  }

  Future<void> _addText() async {
    final text = await _textDialog('Add text', 'Text to place on this page');
    if (text == null || text.trim().isEmpty) return;
    try {
      await _controller.addText(_currentPage, text.trim());
      if (mounted)
        _showMessage('Text added to this page. Save a copy to keep it.');
    } catch (error) {
      if (mounted) setState(() => _errorMessage = _friendlyError(error));
    }
  }

  Future<void> _addNote() async {
    final text = await _textDialog('Add note', 'Note content');
    if (text == null || text.trim().isEmpty) return;
    try {
      await _controller.addNote(_currentPage, text.trim());
      if (mounted)
        _showMessage('Note added to this page. Save a copy to keep it.');
    } catch (error) {
      if (mounted) setState(() => _errorMessage = _friendlyError(error));
    }
  }

  Future<String?> _textDialog(String title, String hint) {
    final input = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: input,
          autofocus: true,
          maxLines: 4,
          decoration: InputDecoration(hintText: hint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, input.text),
            child: const Text('Add'),
          ),
        ],
      ),
    ).whenComplete(input.dispose);
  }

  Future<void> _showTextSelection([int? requestedPage]) async {
    if (_pageCount == 0) return;
    final page = (requestedPage ?? _currentPage)
        .clamp(0, _pageCount - 1)
        .toInt();
    try {
      final text = await _controller.pageText(page);
      if (!mounted) return;
      if (text == null || text.trim().isEmpty) {
        _showMessage('This page has no selectable text.');
        return;
      }
      var selectedText = '';
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: GlassColors.backgroundCard,
        showDragHandle: true,
        builder: (_) => FractionallySizedBox(
          heightFactor: 0.78,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
              child: StatefulBuilder(
                builder: (sheetContext, setSheetState) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Page ${page + 1} text',
                      style: GlassTextStyles.titleMedium(),
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: SingleChildScrollView(
                        child: SelectableText(
                          text,
                          onSelectionChanged: (selection, _) =>
                              setSheetState(() {
                                selectedText = selection.isValid
                                    ? selection.textInside(text)
                                    : '';
                              }),
                          style: GlassTextStyles.bodyMedium(),
                        ),
                      ),
                    ),
                    FilledButton.icon(
                      icon: const Icon(Icons.highlight),
                      label: const Text('Highlight selected text'),
                      onPressed: selectedText.trim().isEmpty
                          ? null
                          : () async {
                              final selection = selectedText;
                              Navigator.pop(sheetContext);
                              try {
                                await _controller.edit('addHighlight', {
                                  'page': page,
                                  'text': selection,
                                });
                              } catch (error) {
                                if (mounted)
                                  setState(
                                    () => _errorMessage = _friendlyError(error),
                                  );
                              }
                            },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    } catch (error) {
      if (mounted) setState(() => _errorMessage = _friendlyError(error));
    }
  }

  Future<void> _showEditor() async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: GlassColors.backgroundCard,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .75,
          child: ListView(
            children: [
              const ListTile(
                title: Text(
                  'Comment · Organize · Fill & Sign',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              ListTile(
                leading: const Icon(LucideIcons.highlighter),
                title: const Text('Highlight text on this page'),
                onTap: () => Navigator.pop(sheetContext, 'highlight'),
              ),
              ListTile(
                leading: const Icon(LucideIcons.type),
                title: const Text('Add text'),
                onTap: () => Navigator.pop(sheetContext, 'text'),
              ),
              ListTile(
                leading: const Icon(LucideIcons.messageSquare),
                title: const Text('Add note'),
                onTap: () => Navigator.pop(sheetContext, 'note'),
              ),
              ListTile(
                leading: const Icon(LucideIcons.rotateCw),
                title: const Text('Rotate current page'),
                onTap: () => Navigator.pop(sheetContext, 'rotate'),
              ),
              ListTile(
                leading: const Icon(LucideIcons.filePlus),
                title: const Text('Add blank page'),
                onTap: () => Navigator.pop(sheetContext, 'blank'),
              ),
              ListTile(
                leading: const Icon(LucideIcons.trash2),
                title: const Text('Delete current page'),
                onTap: () => Navigator.pop(sheetContext, 'delete'),
              ),
              ListTile(
                leading: const Icon(LucideIcons.save),
                title: const Text('Save edited copy'),
                onTap: () => Navigator.pop(sheetContext, 'save'),
              ),
              for (final tool in <(String, String)>[
                ('undo', 'Undo edit'),
                ('redo', 'Redo edit'),
                ('forms', 'Fill form fields'),
                ('ink', 'Draw / handwritten signature'),
                ('comments', 'Review comments and annotations'),
                ('move', 'Move current page'),
                ('merge', 'Append another PDF'),
                ('extract', 'Extract pages'),
                ('split', 'Split into multiple PDFs'),
                ('flatten', 'Flatten form fields'),
              ])
                ListTile(
                  title: Text(tool.$2),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pop(sheetContext, tool.$1),
                ),
            ],
          ),
        ),
      ),
    );
    switch (action) {
      case 'undo':
      case 'redo':
        final history = await _controller.inspect('historyState');
        if (history.isNotEmpty && (history.first[action] as int? ?? 0) > 0) {
          await _controller.edit(action!);
        } else {
          _showMessage('No $action available');
        }
        return;
      case 'forms':
        await _reviewFields();
        return;
      case 'comments':
        await _reviewComments();
        return;
      case 'ink':
        final preview = await _controller.renderThumbnail(
          _currentPage,
          maxDimension: 320,
        );
        final aspect = await _controller.pageAspect();
        if (!mounted) return;
        final result = await showModalBottomSheet<PdfInkResult>(
          context: context,
          isScrollControlled: true,
          builder: (_) => FractionallySizedBox(
            heightFactor: .92,
            child: PdfInkSheet(preview: preview, aspect: aspect),
          ),
        );
        if (result == null) return;
        try {
          await _controller.edit('addInk', {
            'page': _currentPage,
            'strokes': result.strokes,
          });
          if (result.stampDate) {
            final now = DateTime.now();
            final stamp =
                '${now.day.toString().padLeft(2, '0')}.${now.month.toString().padLeft(2, '0')}.${now.year}';
            await _controller.addText(_currentPage, stamp);
          }
          if (mounted) _showMessage('Signature added. Save a copy to keep it.');
        } catch (error) {
          if (mounted) setState(() => _errorMessage = _friendlyError(error));
        }
        return;
      case 'move':
        final input = await _textDialog(
          'Move page ${_currentPage + 1}',
          'New page number (1–$_pageCount)',
        );
        final target = int.tryParse(input?.trim() ?? '');
        if (target != null && target >= 1 && target <= _pageCount)
          await _controller.edit('movePage', {
            'from': _currentPage,
            'to': target - 1,
          });
        return;
      case 'merge':
        final file = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['pdf'],
        );
        final path = file?.files.single.path;
        if (path != null)
          await _controller.edit('mergeDocument', {'source': path});
        return;
      case 'extract':
        final input = await _textDialog(
          'Extract pages',
          'Page range, for example 1-3 or 2',
        );
        if (input == null) return;
        final bounds = input
            .trim()
            .split('-')
            .map((part) => int.tryParse(part.trim()))
            .toList();
        if (bounds.isEmpty ||
            bounds.length > 2 ||
            bounds.any((value) => value == null)) {
          _showMessage('Enter a valid page range');
          return;
        }
        final first = bounds.first!;
        final last = bounds.last!;
        if (first < 1 || last > _pageCount || first > last) {
          _showMessage('Page range is outside this document');
          return;
        }
        final path = await _controller.extractPages(
          List.generate(last - first + 1, (index) => first - 1 + index),
        );
        if (path != null) {
          try {
            await Share.shareXFiles([XFile(path)], text: 'Extracted pages');
          } finally {
            try {
              await File(path).delete();
            } catch (_) {}
          }
        }
        return;
      case 'split':
        await _splitPdf();
        return;
      case 'flatten':
        if (!mounted) return;
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Flatten form fields?'),
            content: const Text(
              'Fields become page content in the saved copy and can no longer be filled.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Flatten'),
              ),
            ],
          ),
        );
        if (confirmed == true) await _controller.edit('flattenForms');
        return;
      case 'highlight':
        await _addHighlight();
        return;
      case 'text':
        await _addText();
        return;
      case 'note':
        await _addNote();
        return;
      case 'rotate':
        await _rotateCurrentPage();
        return;
      case 'blank':
        await _addBlankPage();
        return;
      case 'delete':
        await _deleteCurrentPage();
        return;
      case 'save':
        await _saveCopy();
        return;
    }
  }

  Future<void> _splitPdf() async {
    final pageCount = _pageCount;
    final revision = _controller.revision.value;
    if (pageCount < 2) {
      _showMessage('This PDF has only one page');
      return;
    }
    final input = await _textDialog(
      'Split PDF',
      'Start a new PDF at these page numbers, e.g. 3, 7',
    );
    if (input == null || !mounted) return;
    final starts = input
        .split(',')
        .map((part) => int.tryParse(part.trim()))
        .toList();
    if (starts.length > 19 ||
        starts.any((page) => page == null || page < 2 || page > pageCount)) {
      _showMessage('Enter up to 19 page numbers between 2 and $pageCount');
      return;
    }
    final pages = starts.cast<int>().toSet().toList()..sort();
    final boundaries = [1, ...pages, pageCount + 1];
    final outputs = <XFile>[];
    try {
      for (var index = 0; index + 1 < boundaries.length; index++) {
        if (!mounted || revision != _controller.revision.value) {
          throw StateError('PDF changed while splitting');
        }
        final first = boundaries[index];
        final last = boundaries[index + 1] - 1;
        final path = await _controller.extractPages(
          List.generate(last - first + 1, (offset) => first - 1 + offset),
        );
        if (path == null)
          throw StateError('Could not export pages $first–$last');
        outputs.add(XFile(path, mimeType: 'application/pdf'));
      }
      if (mounted && revision == _controller.revision.value) {
        await Share.shareXFiles(outputs, text: 'Split PDF');
      }
    } catch (_) {
      if (mounted) _showMessage('Could not split the PDF');
    } finally {
      for (final output in outputs) {
        try {
          await File(output.path).delete();
        } catch (_) {}
      }
    }
  }

  Future<void> _reviewFields() async {
    final fields = await _controller.inspect('formFields');
    if (!mounted) return;
    if (fields.isEmpty) {
      _showMessage('This PDF has no supported AcroForm fields');
      return;
    }
    final field = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => ListView.builder(
        itemCount: fields.length,
        itemBuilder: (_, index) {
          final field = fields[index];
          return ListTile(
            title: Text('${field['name']}'),
            subtitle: Text('${field['value']}'),
            enabled: field['readOnly'] != true,
            onTap: () => Navigator.pop(sheetContext, field),
          );
        },
      ),
    );
    if (field == null || !mounted) return;
    final choices = (field['options'] as List? ?? [])
        .map((value) => '$value')
        .toList();
    final String? value;
    if (choices.isNotEmpty) {
      value = await showModalBottomSheet<String>(
        context: context,
        builder: (sheetContext) => ListView(
          children: choices
              .map(
                (choice) => ListTile(
                  title: Text(choice),
                  onTap: () => Navigator.pop(sheetContext, choice),
                ),
              )
              .toList(),
        ),
      );
    } else {
      value = await _textDialog(
        '${field['name']}',
        'Current value: ${field['value']}',
      );
    }
    if (value != null)
      await _controller.edit('setFormField', {
        'name': field['name'],
        'value': value,
      });
  }

  Future<void> _reviewComments() async {
    final comments = await _controller.inspect('comments');
    if (!mounted) return;
    if (comments.isEmpty) {
      _showMessage('No comments or ink annotations');
      return;
    }
    final selected = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => ListView.builder(
        itemCount: comments.length,
        itemBuilder: (_, index) {
          final comment = comments[index];
          return ListTile(
            title: Text(
              '${comment['type']} · Page ${(comment['page'] as int) + 1}',
            ),
            subtitle: Text('${comment['text']}'),
            onTap: () {
              Navigator.pop(sheetContext);
              _controller.gotoPage(comment['page'] as int);
            },
            trailing: IconButton(
              tooltip: 'Remove annotation',
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.pop(sheetContext, comment),
            ),
          );
        },
      ),
    );
    if (selected != null)
      await _controller.edit('deleteComment', {
        'page': selected['page'],
        'index': selected['index'],
      });
  }

  Future<void> _toggleBookmark(SettingsController settings) async {
    if (_currentPath == null) return;
    final path = _currentPath!;
    final wasBookmarked = settings.isBookmarked(path, _currentPage);
    await settings.toggleBookmark(path, _currentPage);
    if (mounted)
      _showMessage(wasBookmarked ? 'Bookmark removed' : 'Bookmark added');
  }

  void _showOutlines() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: GlassColors.backgroundCard,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.65,
          child: _outlines.isEmpty
              ? const Center(child: Text('This document has no outline'))
              : ListView.builder(
                  itemCount: _outlines.length,
                  itemBuilder: (_, index) {
                    final item = _outlines[index];
                    return ListTile(
                      contentPadding: EdgeInsets.only(
                        left: 20.0 + item.level * 18.0,
                        right: 12,
                      ),
                      title: Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: item.page >= 0
                          ? Text('${item.page + 1}')
                          : null,
                      onTap: item.page < 0
                          ? null
                          : () {
                              Navigator.pop(sheetContext);
                              _controller.gotoPage(item.page);
                            },
                    );
                  },
                ),
        ),
      ),
    );
  }

  void _onSearchChanged(String value, {bool submit = false}) {
    _searchDebounce?.cancel();
    final query = value.trim();
    if (_searching || _searchMatchCount > 0 || _noResults) {
      _controller.clearSearch();
    }
    setState(() {
      _searchMatchCount = 0;
      _noResults = false;
      _searching = query.isNotEmpty && (submit || query.length >= 2);
    });
    if (!_searching) return;
    _searchDebounce = Timer(
      submit ? Duration.zero : const Duration(milliseconds: 250),
      () async {
        await _controller.search(query);
        if (mounted && _searchController.text.trim() == query && _searching) {
          setState(() => _searching = false);
        }
      },
    );
  }

  Future<void> _showMatches() async {
    final pages = _controller.searchPages;
    final query = _searchController.text.trim();
    final total = _searchMatchCount;
    FocusScope.of(context).unfocus();
    final index = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => ListView.builder(
        itemCount: pages.length,
        itemBuilder: (context, i) {
          final hit = pages[i];
          final end = i + 1 < pages.length ? pages[i + 1].index : total;
          final count = end - hit.index;
          return ListTile(
            selected: _searchMatchIndex >= hit.index && _searchMatchIndex < end,
            title: Text(
              'Page ${hit.page + 1} · $count ${count == 1 ? 'match' : 'matches'}',
            ),
            subtitle: Text(
              hit.snippet,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: () => Navigator.pop(context, hit.index),
          );
        },
      ),
    );
    if (mounted && index != null && identical(pages, _controller.searchPages)) {
      await _controller.selectMatch(query, index);
    }
  }

  Future<void> _showJumpDialog() async {
    final input = TextEditingController(text: '${_currentPage + 1}');
    final page = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Jump to page'),
        content: TextField(
          controller: input,
          autofocus: true,
          keyboardType: TextInputType.number,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, int.tryParse(input.text)),
            child: const Text('Go'),
          ),
        ],
      ),
    );
    input.dispose();
    if (page != null && page >= 1 && page <= _pageCount) {
      await _controller.gotoPage(page - 1);
    }
  }

  Future<void> _showPreviewLayout(SettingsController settings) async {
    final selected = await showModalBottomSheet<PdfPreviewLayout>(
      context: context,
      backgroundColor: GlassColors.backgroundCard,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'Page previews',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                'Choose how page thumbnails are shown in the reader.',
              ),
            ),
            for (final mode in PdfPreviewLayout.values)
              RadioListTile<PdfPreviewLayout>(
                value: mode,
                groupValue: settings.pdfPreviewLayout,
                title: Text(_previewLayoutLabel(mode)),
                subtitle: Text(_previewLayoutDescription(mode)),
                onChanged: (value) {
                  if (value != null) Navigator.pop(sheetContext, value);
                },
              ),
          ],
        ),
      ),
    );
    if (selected != null) {
      await settings.setPdfPreviewLayout(selected);
    }
  }

  String _previewLayoutLabel(PdfPreviewLayout mode) {
    switch (mode) {
      case PdfPreviewLayout.hidden:
        return 'Hidden';
      case PdfPreviewLayout.row:
        return 'Row';
      case PdfPreviewLayout.column:
        return 'Column';
    }
  }

  String _previewLayoutDescription(PdfPreviewLayout mode) {
    switch (mode) {
      case PdfPreviewLayout.hidden:
        return 'Use the full reader surface';
      case PdfPreviewLayout.row:
        return 'Show thumbnails below the page';
      case PdfPreviewLayout.column:
        return 'Show thumbnails beside the page';
    }
  }

  void _showThemeSheet() {
    final controller = context.read<ThemeController>();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: GlassColors.backgroundCard,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: GlassColors.themes.entries.map((entry) {
            final theme = entry.value;
            return ListTile(
              leading: CircleAvatar(backgroundColor: theme.primary, radius: 14),
              title: Text(entry.key),
              trailing: controller.currentTheme == entry.key
                  ? const Icon(LucideIcons.check)
                  : null,
              onTap: () {
                controller.setTheme(entry.key);
                Navigator.pop(sheetContext);
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
  }

  String _friendlyError(Object error) {
    if (error is PlatformException && error.message != null)
      return error.message!;
    return error.toString().replaceFirst('Exception: ', '');
  }

  String _displayName(String? source) {
    if (source == null || source.isEmpty) return 'PDF';
    if ((source.startsWith('content://') || source.startsWith('file://'))) {
      final segments = Uri.tryParse(source)?.pathSegments ?? const [];
      return segments.isEmpty ? 'PDF document' : segments.last.split('/').last;
    }
    final segments = File(source).uri.pathSegments;
    return segments.isEmpty ? 'PDF document' : segments.last;
  }

  void _handleBack() {
    final action = PdfNavigationPolicy.backAction(
      hasOpenDocument: _currentPath != null,
    );
    if (action == PdfBackAction.closeDocument) {
      unawaited(_closeDocument());
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    final settings = context.watch<SettingsController>();
    final hasSource = _currentPath != null;
    final hasDocument = hasSource && _pageCount > 0;
    final bookmarked =
        hasSource && settings.isBookmarked(_currentPath!, _currentPage);

    return PopScope(
      canPop: !hasSource && !_closing,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (PdfNavigationPolicy.backAction(hasOpenDocument: hasSource) ==
            PdfBackAction.closeDocument) {
          unawaited(_closeDocument());
        }
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              _TopBar(
                title:
                    '${_title.isNotEmpty ? _title : 'PDF'}${_controller.isDirty ? ' •' : ''}',
                pageText: hasDocument
                    ? 'Page ${_currentPage + 1} of $_pageCount'
                    : '',
                hasDocument: hasDocument,
                bookmarked: bookmarked,
                onBack: _handleBack,
                onOpen: _openFile,
                onSearch: hasDocument
                    ? () {
                        if (_searchVisible) {
                          _searchController.clear();
                          _onSearchChanged('');
                        }
                        setState(() => _searchVisible = !_searchVisible);
                      }
                    : null,
                onTheme: _showThemeSheet,
                onBookmark: hasDocument
                    ? () => _toggleBookmark(settings)
                    : null,
                onMenu: (action) async {
                  switch (action) {
                    case 'recent':
                      await _showRecentDocuments(settings);
                      return;
                    case 'edit':
                      await _showEditor();
                      return;
                    case 'save':
                      await _saveCopy();
                      return;
                    case 'share':
                      await _shareDocument();
                      return;
                    case 'preview':
                      await _showPreviewLayout(settings);
                      return;
                    case 'outline':
                      _showOutlines();
                      return;
                    case 'text':
                      await _showTextSelection();
                      return;
                    case 'close':
                      await _closeDocument();
                      return;
                    case 'theme':
                      _showThemeSheet();
                      return;
                    case 'support':
                      _showSupport();
                      return;
                    case 'privacy':
                      _showLegal(ZenithLegalDocument.privacy);
                      return;
                    case 'terms':
                      _showLegal(ZenithLegalDocument.terms);
                      return;
                  }
                },
              ),
              if (_searchVisible && hasDocument) _buildSearchBar(),
              if (_errorMessage != null)
                _ErrorBar(
                  message: _errorMessage!,
                  onDismiss: () => setState(() => _errorMessage = null),
                  onRetry: _retrySource == null
                      ? null
                      : () => unawaited(_retryLastLoad()),
                ),
              Expanded(
                child: hasSource
                    ? _ReaderView(
                        controller: _controller,
                        currentPath: _currentPath!,
                        viewGeneration: _controller.viewGeneration,
                        previewLayout: settings.pdfPreviewLayout,
                        currentPage: _currentPage,
                        pageCount: _pageCount,
                        loading: _loading,
                        onPrev: _controller.prevPage,
                        onNext: _controller.nextPage,
                        onZoomIn: () async {
                          final value = (_zoom + 0.25)
                              .clamp(0.5, 4.0)
                              .toDouble();
                          setState(() => _zoom = value);
                          await settings.setZoomDefault(value);
                          await _controller.setZoom(value);
                        },
                        onFit: _controller.resetView,
                        onZoomOut: () async {
                          final value = (_zoom - 0.25)
                              .clamp(0.5, 4.0)
                              .toDouble();
                          setState(() => _zoom = value);
                          await settings.setZoomDefault(value);
                          await _controller.setZoom(value);
                        },
                      )
                    : _StartView(
                        recent: settings.recent,
                        onOpen: _openFile,
                        onPickRecent: _openRecent,
                        theme: theme,
                      ),
              ),
              if (hasDocument)
                _BottomBar(
                  page: _currentPage,
                  pageCount: _pageCount,
                  onJump: _showJumpDialog,
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSupport() {
    ZenithSupportSheet.show(context, profile: ZenithSupportProfiles.pdf);
  }

  void _showLegal(ZenithLegalDocument document) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ZenithLegalDocumentScreen(
          profile: ZenithSupportProfiles.pdf,
          document: document,
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: GlassColors.glassBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              autofocus: true,
              style: GlassTextStyles.bodySmall(),
              decoration: const InputDecoration(
                hintText: 'Find in document…',
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(horizontal: 8),
                isDense: true,
              ),
              onChanged: _onSearchChanged,
              textInputAction: TextInputAction.search,
              onSubmitted: (value) => _onSearchChanged(value, submit: true),
            ),
          ),
          if (_searching)
            const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          if (_noResults) const Text('No matches'),
          if (_searchMatchCount > 0)
            TextButton(
              onPressed: _showMatches,
              child: Text(
                '${_searchMatchIndex + 1}/$_searchMatchCount',
                style: GlassTextStyles.labelSmall().copyWith(
                  color: GlassColors.textMuted,
                ),
              ),
            ),
          if (_searchMatchCount > 0)
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(LucideIcons.chevronUp, size: 16),
              onPressed: _controller.prevMatch,
            ),
          if (_searchMatchCount > 0)
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(LucideIcons.chevronDown, size: 16),
              onPressed: _controller.nextMatch,
            ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(LucideIcons.x, size: 16),
            onPressed: () {
              _searchController.clear();
              _onSearchChanged('');
              setState(() => _searchVisible = false);
            },
          ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  final String title;
  final String pageText;
  final bool hasDocument;
  final bool bookmarked;
  final VoidCallback onBack;
  final VoidCallback onOpen;
  final VoidCallback? onSearch;
  final VoidCallback onTheme;
  final VoidCallback? onBookmark;
  final ValueChanged<String> onMenu;

  const _TopBar({
    required this.title,
    required this.pageText,
    required this.hasDocument,
    required this.bookmarked,
    required this.onBack,
    required this.onOpen,
    required this.onSearch,
    required this.onTheme,
    required this.onBookmark,
    required this.onMenu,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
        child: Row(
          children: [
            IconButton(
              icon: const Icon(LucideIcons.arrowLeft),
              onPressed: onBack,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GlassTextStyles.titleMedium(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (pageText.isNotEmpty)
                    Text(
                      pageText,
                      style: GlassTextStyles.bodySmall().copyWith(
                        color: GlassColors.textMuted,
                      ),
                    ),
                ],
              ),
            ),
            if (onSearch != null)
              IconButton(
                icon: const Icon(LucideIcons.search, size: 19),
                tooltip: 'Search',
                onPressed: onSearch,
              ),
            if (onBookmark != null)
              IconButton(
                icon: Icon(
                  bookmarked ? LucideIcons.bookmark : LucideIcons.bookmark,
                  size: 19,
                ),
                tooltip: 'Bookmark page',
                onPressed: onBookmark,
              ),
            IconButton(
              icon: const Icon(LucideIcons.folderOpen, size: 19),
              tooltip: 'Open PDF',
              onPressed: onOpen,
            ),
            PopupMenuButton<String>(
              icon: const Icon(LucideIcons.moreVertical, size: 20),
              onSelected: onMenu,
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'recent',
                  child: Text('Recent documents'),
                ),
                if (hasDocument)
                  const PopupMenuItem(
                    value: 'outline',
                    child: Text('Document outline'),
                  ),
                if (hasDocument)
                  const PopupMenuItem(
                    value: 'text',
                    child: Text('Select/copy page text'),
                  ),
                if (hasDocument)
                  const PopupMenuItem(value: 'edit', child: Text('Edit PDF')),
                if (hasDocument)
                  const PopupMenuItem(
                    value: 'save',
                    child: Text('Save edited copy'),
                  ),
                if (hasDocument)
                  const PopupMenuItem(value: 'share', child: Text('Share PDF')),
                if (hasDocument) const PopupMenuDivider(),
                if (hasDocument)
                  const PopupMenuItem(
                    value: 'close',
                    child: Text('Close document'),
                  ),
                const PopupMenuItem(
                  value: 'preview',
                  child: Text('Page preview layout'),
                ),
                const PopupMenuItem(value: 'theme', child: Text('Theme')),
                const PopupMenuItem(
                  value: 'support',
                  child: Text('Help & Feedback'),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem(
                  value: 'privacy',
                  child: Text('Privacy Policy'),
                ),
                const PopupMenuItem(
                  value: 'terms',
                  child: Text('Terms of Use'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReaderView extends StatelessWidget {
  final PdfController controller;
  final String currentPath;
  final int viewGeneration;
  final PdfPreviewLayout previewLayout;
  final int currentPage;
  final int pageCount;
  final bool loading;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onFit;

  const _ReaderView({
    required this.controller,
    required this.currentPath,
    required this.viewGeneration,
    required this.previewLayout,
    required this.currentPage,
    required this.pageCount,
    required this.loading,
    required this.onPrev,
    required this.onNext,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onFit,
  });

  @override
  Widget build(BuildContext context) {
    final reader = Container(
      decoration: BoxDecoration(
        color: const Color(0xFF181320),
        borderRadius: BorderRadius.circular(8),
      ),
      clipBehavior: Clip.antiAlias,
      child: PdfView(
        controller: controller,
        initialPath: currentPath,
        generation: viewGeneration,
      ),
    );

    final column = pageCount > 0 && previewLayout == PdfPreviewLayout.column;
    final row = pageCount > 0 && previewLayout == PdfPreviewLayout.row;
    // The native view always occupies the same element slot. Moving it into
    // Row/Column conditionally used to dispose the document (including edits).
    final content = Stack(
      children: [
        Positioned.fill(
          left: column ? 104 : 0,
          bottom: row ? 120 : 0,
          child: reader,
        ),
        if (column || row)
          Positioned(
            left: 0,
            bottom: 0,
            top: column ? 0 : null,
            right: row ? 0 : null,
            width: column ? 96 : null,
            height: row ? 112 : null,
            child: _PdfPreviewRail(
              key: ValueKey('${controller.revision.value}:$previewLayout'),
              controller: controller,
              currentPath: currentPath,
              currentPage: currentPage,
              pageCount: pageCount,
              layout: previewLayout,
            ),
          ),
      ],
    );

    return Stack(
      children: [
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: content,
          ),
        ),
        if (loading) const Center(child: CircularProgressIndicator()),
        Positioned(
          right: 16,
          bottom: previewLayout == PdfPreviewLayout.row && pageCount > 0
              ? 128
              : 16,
          child: _ReaderControls(
            onPrev: onPrev,
            onNext: onNext,
            onZoomIn: onZoomIn,
            onZoomOut: onZoomOut,
            onFit: onFit,
          ),
        ),
      ],
    );
  }
}

class _PdfPreviewRail extends StatefulWidget {
  final PdfController controller;
  final String currentPath;
  final int currentPage;
  final int pageCount;
  final PdfPreviewLayout layout;

  const _PdfPreviewRail({
    super.key,
    required this.controller,
    required this.currentPath,
    required this.currentPage,
    required this.pageCount,
    required this.layout,
  });

  @override
  State<_PdfPreviewRail> createState() => _PdfPreviewRailState();
}

class _PdfPreviewRailState extends State<_PdfPreviewRail> {
  static const int _maxThumbnailCacheEntries = 48;
  final LinkedHashMap<int, Future<Uint8List?>> _thumbnailCache =
      LinkedHashMap<int, Future<Uint8List?>>();

  @override
  void didUpdateWidget(covariant _PdfPreviewRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentPath != widget.currentPath ||
        oldWidget.pageCount != widget.pageCount) {
      _thumbnailCache.clear();
    }
  }

  Future<Uint8List?> _thumbnailFor(int page) {
    final cached = _thumbnailCache.remove(page);
    if (cached != null) {
      _thumbnailCache[page] = cached;
      return cached;
    }
    final future = widget.controller.renderThumbnail(page);
    _thumbnailCache[page] = future;
    while (_thumbnailCache.length > _maxThumbnailCacheEntries) {
      _thumbnailCache.remove(_thumbnailCache.keys.first);
    }
    unawaited(
      future.then((value) {
        if (!mounted || value != null) return;
        if (identical(_thumbnailCache[page], future)) {
          _thumbnailCache.remove(page);
          setState(() {});
        }
      }),
    );
    return future;
  }

  @override
  Widget build(BuildContext context) {
    final horizontal = widget.layout == PdfPreviewLayout.row;
    return SizedBox(
      width: horizontal ? double.infinity : 82,
      height: double.infinity,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 5),
        decoration: BoxDecoration(
          color: GlassColors.glassWhite,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: GlassColors.glassBorder),
        ),
        child: ListView.separated(
          scrollDirection: horizontal ? Axis.horizontal : Axis.vertical,
          itemCount: widget.pageCount,
          padding: EdgeInsets.zero,
          separatorBuilder: (_, __) =>
              SizedBox(width: horizontal ? 5 : 0, height: horizontal ? 0 : 5),
          itemBuilder: (context, page) {
            final selected = page == widget.currentPage;
            return SizedBox(
              width: horizontal ? 70 : double.infinity,
              height: 96,
              child: InkWell(
                borderRadius: BorderRadius.circular(7),
                onTap: () => unawaited(widget.controller.gotoPage(page)),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: selected
                        ? GlassColors.glassWhiteSelected
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(
                      color: selected
                          ? GlassColors.accentCyan
                          : GlassColors.glassBorder,
                      width: selected ? 1.2 : 0.6,
                    ),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: FutureBuilder<Uint8List?>(
                          future: _thumbnailFor(page),
                          builder: (_, snapshot) {
                            if (snapshot.connectionState !=
                                ConnectionState.done) {
                              return const Center(
                                child: SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 1.5,
                                  ),
                                ),
                              );
                            }
                            final bytes = snapshot.data;
                            if (bytes == null || bytes.isEmpty) {
                              return const Icon(
                                LucideIcons.fileText,
                                size: 18,
                                color: GlassColors.textMuted,
                              );
                            }
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: Image.memory(
                                bytes,
                                fit: BoxFit.contain,
                                width: double.infinity,
                                height: double.infinity,
                                filterQuality: FilterQuality.low,
                                gaplessPlayback: true,
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        (page + 1).toString(),
                        style: GlassTextStyles.labelSmall().copyWith(
                          color: selected
                              ? GlassColors.accentCyan
                              : GlassColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ReaderControls extends StatelessWidget {
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onFit;
  const _ReaderControls({
    required this.onPrev,
    required this.onNext,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onFit,
  });

  @override
  Widget build(BuildContext context) {
    return GlassContainer(
      padding: const EdgeInsets.all(5),
      radius: 22,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(LucideIcons.zoomOut, size: 18),
            onPressed: onZoomOut,
            tooltip: 'Zoom out',
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(LucideIcons.zoomIn, size: 18),
            onPressed: onZoomIn,
            tooltip: 'Zoom in',
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: Text('Fit', style: GlassTextStyles.labelSmall()),
            onPressed: onFit,
            tooltip: 'Fit page',
          ),
          Container(
            width: 1,
            height: 18,
            color: GlassColors.glassBorder,
            margin: const EdgeInsets.symmetric(horizontal: 4),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(LucideIcons.arrowLeft, size: 18),
            onPressed: onPrev,
            tooltip: 'Previous page',
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(LucideIcons.arrowRight, size: 18),
            onPressed: onNext,
            tooltip: 'Next page',
          ),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  final int page;
  final int pageCount;
  final VoidCallback onJump;
  const _BottomBar({
    required this.page,
    required this.pageCount,
    required this.onJump,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: GestureDetector(
        onTap: onJump,
        child: Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: GlassColors.glassWhite,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: GlassColors.glassBorder),
          ),
          child: Row(
            children: [
              const Icon(
                LucideIcons.bookOpen,
                size: 14,
                color: GlassColors.textMuted,
              ),
              const SizedBox(width: 8),
              Text(
                'Page ${page + 1} of $pageCount',
                style: GlassTextStyles.labelMedium(),
              ),
              const Spacer(),
              const Icon(
                LucideIcons.chevronUp,
                size: 14,
                color: GlassColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorBar extends StatelessWidget {
  final String message;
  final VoidCallback onDismiss;
  final VoidCallback? onRetry;
  const _ErrorBar({
    required this.message,
    required this.onDismiss,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: GlassColors.accentPink.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: GlassColors.accentPink.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            LucideIcons.alertTriangle,
            size: 14,
            color: GlassColors.accentPink,
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: GlassTextStyles.bodySmall())),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(LucideIcons.x, size: 14),
            onPressed: onDismiss,
          ),
        ],
      ),
    );
  }
}

class _StartView extends StatelessWidget {
  final List<String> recent;
  final VoidCallback onOpen;
  final ValueChanged<String> onPickRecent;
  final ZenithThemeColors theme;
  const _StartView({
    required this.recent,
    required this.onOpen,
    required this.onPickRecent,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      children: [
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient:
                  theme.gradientPrimaryToSecondary() ??
                  LinearGradient(colors: [theme.primary, theme.secondary]),
              boxShadow: [
                BoxShadow(
                  color: theme.secondary.withValues(alpha: 0.45),
                  blurRadius: 22,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: const Icon(
              LucideIcons.fileText,
              size: 28,
              color: GlassColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Center(child: Text('Open a PDF', style: GlassTextStyles.titleLarge())),
        const SizedBox(height: 6),
        Center(
          child: Text(
            'Open, read, search, annotate, and save PDFs locally on your device.',
            style: GlassTextStyles.bodyMedium().copyWith(
              color: GlassColors.textMuted,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 24),
        Center(
          child: GlassContainer(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: SizedBox(
              width: 220,
              height: 44,
              child: TextButton.icon(
                onPressed: onOpen,
                icon: const Icon(LucideIcons.folderOpen, size: 18),
                label: Text('Choose PDF', style: GlassTextStyles.bodyMedium()),
              ),
            ),
          ),
        ),
        const SizedBox(height: 32),
        if (recent.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Text(
              'RECENT',
              style: GlassTextStyles.labelSmall().copyWith(letterSpacing: 1.4),
            ),
          ),
          ...recent.map(
            (path) => _RecentRow(path: path, onTap: () => onPickRecent(path)),
          ),
        ],
      ],
    );
  }
}

class _RecentRow extends StatefulWidget {
  final String path;
  final VoidCallback onTap;

  const _RecentRow({required this.path, required this.onTap});

  @override
  State<_RecentRow> createState() => _RecentRowState();
}

class _RecentRowState extends State<_RecentRow> {
  String get _filename {
    final path = widget.path;
    final filename =
        (path.startsWith('content://') || path.startsWith('file://'))
        ? (Uri.tryParse(path)?.pathSegments.last ?? 'PDF document')
        : File(path).uri.pathSegments.last;
    return Uri.decodeComponent(filename);
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: widget.onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            SizedBox(
              width: 48,
              height: 64,
              child: FutureBuilder<Uint8List?>(
                future: PdfThumbnailService.forSource(widget.path),
                builder: (_, snapshot) {
                  final bytes = snapshot.data;
                  if (bytes == null || bytes.isEmpty) {
                    return Container(
                      decoration: BoxDecoration(
                        color: GlassColors.glassWhite,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: GlassColors.glassBorder),
                      ),
                      child: const Icon(
                        LucideIcons.fileText,
                        size: 18,
                        color: GlassColors.textMuted,
                      ),
                    );
                  }
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: Image.memory(
                      bytes,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.low,
                      gaplessPlayback: true,
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _filename,
                style: GlassTextStyles.bodyMedium(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(
              LucideIcons.chevronRight,
              size: 14,
              color: GlassColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
