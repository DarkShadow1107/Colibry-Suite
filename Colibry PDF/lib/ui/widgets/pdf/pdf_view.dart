import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../../core/pdf_navigation_policy.dart';

class PdfOutlineItem {
  final String title;
  final int page;
  final int level;

  const PdfOutlineItem({
    required this.title,
    required this.page,
    required this.level,
  });
}

class PdfDocumentState {
  final String? path;
  final int pageCount;
  final int currentPage;
  final String title;
  final String author;

  const PdfDocumentState({
    required this.path,
    required this.pageCount,
    required this.currentPage,
    required this.title,
    required this.author,
  });

  const PdfDocumentState.empty()
    : path = null,
      pageCount = 0,
      currentPage = 0,
      title = '',
      author = '';
}

/// First-page previews used on the start screen. The native renderer keeps
/// this work off Flutter's UI isolate and the cache avoids repeated decoding.
class PdfThumbnailService {
  static const MethodChannel _channel = MethodChannel('zenith/pdf/thumbnails');
  static const int _maxCacheEntries = 32;
  static const int _maxThumbnailBytes = 1024 * 1024;
  static final LinkedHashMap<String, Future<Uint8List?>> _cache =
      LinkedHashMap<String, Future<Uint8List?>>();

  static Future<Uint8List?> forSource(String source, {int maxDimension = 180}) {
    if (source.trim().isEmpty || source.length > 4096) {
      return Future<Uint8List?>.value(null);
    }
    final dimension = maxDimension.clamp(96, 320).toInt();
    final key = '$source:$dimension';
    final cached = _cache.remove(key);
    if (cached != null) {
      _cache[key] = cached;
      return cached;
    }
    final future = () async {
      try {
        final value = await _channel.invokeMethod<dynamic>('render', {
          'source': source,
          'maxDimension': dimension,
        });
        if (value is Uint8List && value.length <= _maxThumbnailBytes) {
          return value;
        }
        if (value is List<int> && value.length <= _maxThumbnailBytes) {
          return Uint8List.fromList(value);
        }
      } catch (_) {
        // Missing recent files and providers that revoke access use the
        // placeholder tile instead of interrupting the start screen.
      }
      return null;
    }();
    _cache[key] = future;
    while (_cache.length > _maxCacheEntries) {
      _cache.remove(_cache.keys.first);
    }
    unawaited(
      future.then((value) {
        if (value == null && identical(_cache[key], future)) {
          _cache.remove(key);
        }
      }),
    );
    return future;
  }

  static void clear() => _cache.clear();
}

/// Dart bridge for the PDFBox-backed Android view.
///
/// Commands wait until the platform view is created. This fixes the common
/// start-screen race where a picked PDF was sent before the Android view had
/// a registered method channel.
class PdfController {
  PdfController();

  static const int _maxDocumentBytes = 128 * 1024 * 1024;

  MethodChannel? _channel;
  Completer<void> _viewReady = Completer<void>();
  Future<void>? _closeFuture;
  bool _disposed = false;
  bool _ready = false;
  final ValueNotifier<int> revision = ValueNotifier(0);
  bool isDirty = false;
  int _viewGeneration = 0;
  int _pageCount = 0;
  int _currentPage = 0;
  String _title = '';
  String _author = '';
  String? _currentPath;

  final StreamController<int> _onPageRendered =
      StreamController<int>.broadcast();
  final StreamController<int> _onPageChanged =
      StreamController<int>.broadcast();
  final StreamController<PdfDocumentState> _onDocumentState =
      StreamController<PdfDocumentState>.broadcast();
  final StreamController<String> _onError =
      StreamController<String>.broadcast();
  final StreamController<({int matchCount, String query})> _onSearchComplete =
      StreamController<({int matchCount, String query})>.broadcast();
  final StreamController<({int matchIndex, int matchCount, int page})>
  _onMatchChanged = StreamController.broadcast();
  final StreamController<void> _onSearchCleared =
      StreamController<void>.broadcast();
  final StreamController<List<PdfOutlineItem>> _onOutlines =
      StreamController<List<PdfOutlineItem>>.broadcast();
  final StreamController<double> _onZoomChanged =
      StreamController<double>.broadcast();
  final StreamController<int> _onTextSelectionRequested =
      StreamController<int>.broadcast();

  Stream<int> get onPageRendered => _onPageRendered.stream;
  Stream<int> get onPageChanged => _onPageChanged.stream;
  Stream<PdfDocumentState> get onDocumentState => _onDocumentState.stream;
  Stream<String> get onError => _onError.stream;
  Stream<({int matchCount, String query})> get onSearchComplete =>
      _onSearchComplete.stream;
  Stream<({int matchIndex, int matchCount, int page})> get onMatchChanged =>
      _onMatchChanged.stream;
  Stream<void> get onSearchCleared => _onSearchCleared.stream;
  Stream<List<PdfOutlineItem>> get onOutlines => _onOutlines.stream;
  Stream<double> get onZoomChanged => _onZoomChanged.stream;
  Stream<int> get onTextSelectionRequested => _onTextSelectionRequested.stream;

  int get pageCount => _pageCount;
  int get currentPage => _currentPage;
  String get title => _title;
  String get author => _author;
  String? get currentPath => _currentPath;
  int get viewGeneration => _viewGeneration;

  /// Call before rebuilding the reader for a different document.
  void prepareForView({bool force = false}) {
    if (_disposed || (!force && _ready && _channel != null)) return;
    _invalidateView();
  }

  void _invalidateView() {
    if (!_viewReady.isCompleted) {
      // Wake commands waiting on the old view. They will fail the generation
      // check below instead of waiting forever for a disposed platform view.
      _viewReady.complete();
    }
    _channel?.setMethodCallHandler(null);
    _ready = false;
    _channel = null;
    _viewGeneration++;
    _viewReady = Completer<void>();
  }

  void bindView(int viewId, [int? generation]) {
    if (_disposed) return;
    if (generation != null && generation != _viewGeneration) return;
    _channel = MethodChannel('zenith/pdf/view/$viewId')
      ..setMethodCallHandler(_onMethodCall);
    _ready = true;
    if (!_viewReady.isCompleted) _viewReady.complete();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    revision.dispose();
    if (!_viewReady.isCompleted) _viewReady.complete();
    _viewGeneration++;
    _channel?.setMethodCallHandler(null);
    _onPageRendered.close();
    _onPageChanged.close();
    _onDocumentState.close();
    _onError.close();
    _onSearchComplete.close();
    _onMatchChanged.close();
    _onSearchCleared.close();
    _onOutlines.close();
    _onZoomChanged.close();
    _onTextSelectionRequested.close();
  }

  Future<dynamic> _call(
    String method, [
    Map<String, dynamic>? args,
    bool requireActiveView = false,
  ]) async {
    if (_disposed) {
      if (requireActiveView) {
        throw StateError('The PDF reader has been disposed.');
      }
      return null;
    }
    final generation = _viewGeneration;
    await _viewReady.future;
    if (_disposed || generation != _viewGeneration) {
      if (requireActiveView) {
        throw StateError(
          'The PDF reader changed before the operation completed.',
        );
      }
      return null;
    }
    final channel = _channel;
    if (!_ready || channel == null) {
      if (requireActiveView) {
        throw StateError('The PDF reader is not available.');
      }
      return null;
    }
    try {
      final result = await channel.invokeMethod(method, args);
      if (_disposed || generation != _viewGeneration) {
        if (requireActiveView) {
          throw StateError(
            'The PDF reader changed before the operation completed.',
          );
        }
        return null;
      }
      return result;
    } catch (e) {
      if (kDebugMode) debugPrint('PdfController[$method] error: $e');
      rethrow;
    }
  }

  Future<void> loadPath(String path) async {
    if (path.isEmpty) return;
    await _call('loadPath', {'path': path});
  }

  Future<void> loadUri(String uri) async {
    if (uri.isEmpty) return;
    await _call('loadUri', {'uri': uri});
  }

  Future<void> loadBytes(Uint8List bytes) async {
    if (bytes.isEmpty) return;
    if (bytes.length > _maxDocumentBytes) {
      throw ArgumentError('PDF exceeds the 128 MB limit');
    }
    await _call('loadBytes', {'bytes': bytes});
  }

  Future<void> close() {
    if (_disposed) return Future<void>.value();
    final existing = _closeFuture;
    if (existing != null) return existing;

    late Future<void> trackedOperation;
    trackedOperation = _closeInternal().whenComplete(() {
      if (identical(_closeFuture, trackedOperation)) _closeFuture = null;
    });
    _closeFuture = trackedOperation;
    return trackedOperation;
  }

  Future<void> _closeInternal() async {
    final oldChannel = _channel;
    final canCloseNative = _ready && oldChannel != null;
    _invalidateView();

    try {
      if (canCloseNative) await oldChannel.invokeMethod('close');
    } finally {
      _pageCount = 0;
      _currentPage = 0;
      _title = '';
      _author = '';
      _currentPath = null;
    }
  }

  Future<void> gotoPage(int page) => _call('gotoPage', {'page': page});

  Future<void> nextPage() {
    if (PdfNavigationPolicy.pageForDelta(
          currentPage: _currentPage,
          pageCount: _pageCount,
          delta: 1,
        ) ==
        null) {
      return Future<void>.value();
    }
    return _call('nextPage');
  }

  Future<void> prevPage() {
    if (PdfNavigationPolicy.pageForDelta(
          currentPage: _currentPage,
          pageCount: _pageCount,
          delta: -1,
        ) ==
        null) {
      return Future<void>.value();
    }
    return _call('prevPage');
  }

  Future<void> setZoom(double zoom) => _call('setZoom', {'zoom': zoom});
  Future<void> resetView() => _call('resetView');
  Future<void> setDpi(int dpi) => _call('setDpi', {'dpi': dpi});
  Future<void> saveAs(String path) async {
    final savingRevision = revision.value;
    await _call('saveAs', {'path': path}, true);
    if (!_disposed && savingRevision == revision.value) isDirty = false;
  }

  Future<void> edit(String method, [Map<String, dynamic>? arguments]) async {
    await _call(method, arguments, true);
    if (_disposed) return;
    isDirty = true;
    revision.value++;
    PdfThumbnailService.clear();
  }

  Future<List<Map<String, dynamic>>> inspect(String method) async {
    final result = await _call(method);
    return (result as List? ?? [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<double> pageAspect() async {
    final result = await _call('pageGeometry');
    return result is Map && result['aspect'] is num
        ? (result['aspect'] as num).toDouble()
        : .707;
  }

  Future<String?> extractPages(List<int> pages) async =>
      await _call('extractPages', {'pages': pages}) as String?;
  Future<String?> exportCopy() async {
    final value = await _call('exportCopy');
    return value is String ? value : null;
  }

  Future<void> rotatePage({int? page, int degrees = 90}) =>
      edit('rotatePage', {'page': page ?? _currentPage, 'degrees': degrees});
  Future<void> deletePage({int? page}) =>
      edit('deletePage', {'page': page ?? _currentPage});
  Future<void> addBlankPage() => edit('addBlankPage');
  Future<void> addHighlight(int page, {required String text}) =>
      edit('addHighlight', {'page': page, 'text': text});
  Future<void> addText(int page, String text) =>
      edit('addText', {'page': page, 'text': text});
  Future<void> addNote(int page, String text) =>
      edit('addNote', {'page': page, 'text': text});
  Future<void> getOutlines() => _call('getOutlines');

  Future<String?> pageText(int page) async {
    final value = await _call('pageText', {'page': page});
    return value is String ? value : null;
  }

  Future<Uint8List?> renderThumbnail(int page, {int maxDimension = 160}) async {
    try {
      final value = await _call('renderThumbnail', {
        'page': page,
        'maxDimension': maxDimension,
      });
      if (value is Uint8List && value.length <= 1024 * 1024) return value;
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<int?> get currentPageAsync async {
    final v = await _call('currentPage');
    return v is int ? v : null;
  }

  Future<int?> get pageCountAsync async {
    final v = await _call('pageCount');
    return v is int ? v : null;
  }

  int? _asInt(dynamic value) => value is num ? value.toInt() : null;

  PdfDocumentState _documentState() {
    return PdfDocumentState(
      path: _currentPath,
      pageCount: _pageCount,
      currentPage: _currentPage,
      title: _title,
      author: _author,
    );
  }

  void _emitPageChangedIfNeeded(int previousPage) {
    if (previousPage != _currentPage) _onPageChanged.add(_currentPage);
  }

  Future<dynamic> _onMethodCall(MethodCall call) async {
    if (_disposed) return null;
    switch (call.method) {
      case 'onDocumentLoaded':
      case 'onDocumentChanged':
        final m = call.arguments as Map?;
        if (m == null) break;
        final nextPageCount = _asInt(m['pageCount']);
        final nextPage = _asInt(m['currentPage']);
        if (nextPageCount == null || nextPageCount < 0 || nextPage == null) {
          break;
        }
        if (nextPage < 0 || (nextPageCount > 0 && nextPage >= nextPageCount)) {
          break;
        }
        final previousPage = _currentPage;
        _pageCount = nextPageCount;
        _currentPage = nextPage;
        if (m['path'] == null || m['path'] is String) {
          _currentPath = m['path'] as String?;
        }
        if (m['title'] is String) _title = m['title'] as String;
        if (m['author'] is String) _author = m['author'] as String;
        _onDocumentState.add(_documentState());
        _emitPageChangedIfNeeded(previousPage);
        break;
      case 'onDocumentClosed':
        final previousPage = _currentPage;
        _pageCount = 0;
        _currentPage = 0;
        _title = '';
        _author = '';
        _currentPath = null;
        _onDocumentState.add(const PdfDocumentState.empty());
        _emitPageChangedIfNeeded(previousPage);
        break;
      case 'onPageRendered':
        final m = call.arguments as Map?;
        if (m == null) break;
        final p = _asInt(m['page']) ?? _currentPage;
        if (p < 0 || (_pageCount > 0 && p >= _pageCount)) break;
        final previousPage = _currentPage;
        _currentPage = p;
        _onPageRendered.add(p);
        _emitPageChangedIfNeeded(previousPage);
        break;
      case 'onError':
        final m = call.arguments as Map?;
        final msg = m != null ? (m['message'] as String?) : null;
        if (msg != null) _onError.add(msg);
        break;
      case 'onSearchComplete':
        final m = call.arguments as Map?;
        if (m != null) {
          searchPages = [
            for (final item
                in (m['pages'] as List? ?? const []).whereType<Map>())
              (
                page: item['page'] as int,
                index: item['index'] as int,
                snippet: item['snippet'] as String,
              ),
          ];
          _onSearchComplete.add((
            matchCount: (m['matchCount'] as int?) ?? 0,
            query: (m['query'] as String?) ?? '',
          ));
        }
        break;
      case 'onMatchChanged':
        final m = call.arguments as Map?;
        if (m != null) {
          _onMatchChanged.add((
            matchIndex: (m['matchIndex'] as int?) ?? 0,
            matchCount: (m['matchCount'] as int?) ?? 0,
            page: (m['page'] as int?) ?? 0,
          ));
        }
        break;
      case 'onSearchCleared':
        searchPages = const [];
        _onSearchCleared.add(null);
        break;
      case 'onOutlines':
        final values = (call.arguments as List?) ?? const [];
        _onOutlines.add(
          values.map((item) {
            final map = item as Map;
            return PdfOutlineItem(
              title: (map['title'] as String?) ?? 'Untitled',
              page: (map['page'] as int?) ?? -1,
              level: (map['level'] as int?) ?? 0,
            );
          }).toList(),
        );
        break;
      case 'onTextSelectionRequested':
        final m = call.arguments as Map?;
        final page = (m?['page'] as num?)?.toInt();
        if (page != null) _onTextSelectionRequested.add(page);
        break;
      case 'onZoomChanged':
        final m = call.arguments as Map?;
        final zoom = (m?['zoom'] as num?)?.toDouble();
        if (zoom != null) _onZoomChanged.add(zoom);
        break;
    }
    return null;
  }

  List<({int page, int index, String snippet})> searchPages = const [];
  Future<void> selectMatch(String query, int index) =>
      _call('selectMatch', {'query': query, 'index': index});
  Future<void> search(String query) => _call('search', {'query': query});
  Future<void> nextMatch() => _call('nextMatch');
  Future<void> prevMatch() => _call('prevMatch');
  Future<void> clearSearch() {
    searchPages = const [];
    return _call('clearSearch');
  }
}

/// Hosts the native PDF page view and binds its per-view method channel.
class PdfView extends StatelessWidget {
  final String? initialPath;
  final PdfController controller;
  final int generation;

  const PdfView({
    super.key,
    this.initialPath,
    required this.controller,
    required this.generation,
  });

  @override
  Widget build(BuildContext context) {
    return AndroidView(
      key: ValueKey<int>(generation),
      viewType: 'zenith_pdf/pdf_view',
      creationParams: <String, dynamic>{'initialPath': initialPath ?? ''},
      creationParamsCodec: const StandardMessageCodec(),
      onPlatformViewCreated: (viewId) =>
          controller.bindView(viewId, generation),
    );
  }
}
