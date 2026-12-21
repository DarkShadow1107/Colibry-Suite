import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class GraniteController {
  GraniteController({MethodChannel? channel}) : _channel = channel;

  MethodChannel? _channel;
  bool _ready = false;
  bool _disposed = false;
  bool? _active;
  void Function(String? failedUrl)? onInterrupted;
  String? _pendingUrl;
  Future<bool> Function(String url)? navigationPolicy;
  Future<bool> Function(Map<String, dynamic> request)? sitePermission;
  Future<bool> Function(List<String> permissions)? androidPermissions;
  Future<void> Function(Map<String, dynamic> request)?
  externalNavigationRequest;
  Future<void> Function(String url)? newWindowRequest;
  Future<bool> Function(Map<String, dynamic> download)? downloadRequest;
  Future<void> Function(Map<String, dynamic> update)? downloadUpdate;
  bool _canGoBack = false;
  bool _canGoForward = false;
  String _currentUrl = '';
  String _currentTitle = '';

  final StreamController<String> _onTitleChanged =
      StreamController<String>.broadcast();
  final StreamController<String> _onLoadStart =
      StreamController<String>.broadcast();
  final StreamController<String> _onLoadStop =
      StreamController<String>.broadcast();
  final StreamController<int> _onProgressChanged =
      StreamController<int>.broadcast();
  final StreamController<bool> _onCanGoBack =
      StreamController<bool>.broadcast();
  final StreamController<bool> _onCanGoForward =
      StreamController<bool>.broadcast();
  final StreamController<FindResult> _onFindResult =
      StreamController<FindResult>.broadcast();

  Stream<String> get onTitleChanged => _onTitleChanged.stream;
  Stream<String> get onLoadStart => _onLoadStart.stream;
  Stream<String> get onLoadStop => _onLoadStop.stream;
  Stream<int> get onProgressChanged => _onProgressChanged.stream;
  Stream<bool> get onCanGoBackStream => _onCanGoBack.stream;
  Stream<bool> get onCanGoForwardStream => _onCanGoForward.stream;
  Stream<FindResult> get onFindResult => _onFindResult.stream;

  bool get canGoBack => _canGoBack;
  bool get canGoForward => _canGoForward;
  String get currentUrl => _currentUrl;
  String get currentTitle => _currentTitle;
  bool get isReady => _ready;

  /// Sets the MethodChannel used to communicate with the native GeckoView.
  /// Called by [GraniteView] when the platform view is created with its
  /// actual view ID.
  void setChannel(MethodChannel channel, {String? initialUrl}) {
    if (_disposed) return;
    _channel = channel;
    _ready = true;
    _channel!.setMethodCallHandler(_onMethodCall);
    final pending = _pendingUrl ?? initialUrl;
    _pendingUrl = null;
    if (pending != null) _currentUrl = pending;
    // Resolve a pre-attachment URL command into the handshake itself. Loading
    // both the creation URL and the queued URL caused duplicate navigations.
    unawaited(_call('attach', {'url': pending}));
  }

  void detach() {
    _channel?.setMethodCallHandler(null);
    _channel = null;
    _ready = false;
    _active = null;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    onInterrupted = null;
    detach();
    _onTitleChanged.close();
    _onLoadStart.close();
    _onLoadStop.close();
    _onProgressChanged.close();
    _onCanGoBack.close();
    _onCanGoForward.close();
    _onFindResult.close();
  }

  Future<dynamic> _call(String method, [Map<String, dynamic>? args]) async {
    if (!_ready || _channel == null) return null;
    try {
      return await _channel!.invokeMethod(method, args);
    } catch (e) {
      if (!_disposed &&
          (method == 'loadUrl' || method == 'attach' || method == 'reload')) {
        onInterrupted?.call(_currentUrl);
      }
      if (kDebugMode) debugPrint('Granite[$method] error: $e');
      return null;
    }
  }

  Future<void> loadUrl(String url) async {
    if (url.isEmpty || _disposed) return;
    if (!_ready) {
      _pendingUrl = url;
      return;
    }
    _currentUrl = url;
    _onLoadStart.add(url);
    await _call('loadUrl', {'url': url});
  }

  Future<void> reload() => _call('reload');

  Future<void> stopLoading() => _call('stopLoading');

  Future<void> goBack() => _call('goBack');

  Future<void> goForward() => _call('goForward');

  Future<bool> canGoBackAsync() async {
    final v = await _call('canGoBack');
    return v is bool ? v : false;
  }

  Future<bool> canGoForwardAsync() async {
    final v = await _call('canGoForward');
    return v is bool ? v : false;
  }

  Future<String?> evaluateJavascript(String source) async {
    final v = await _call('evaluateJavascript', {'source': source});
    return v?.toString();
  }

  Future<void> setActive(bool active) async {
    if (!_ready || _active == active) return;
    _active = active;
    await _call('setActive', {'active': active});
  }

  Future<void> findAll(String query) => _call('findAll', {'query': query});

  Future<void> findNext({bool forward = true}) =>
      _call('findNext', {'forward': forward});

  Future<void> clearFind() => _call('clearFind');

  Future<({String url, String key, String text})?> readPage() async {
    final value = await _call('readPage');
    if (value is! Map || _disposed || !_ready) return null;
    final url = value['url'];
    final key = value['key'];
    final text = value['text'];
    if (url is! String || key is! String || text is! String || text.isEmpty || text.length > 80000) {
      return null;
    }
    return (url: url, key: key, text: text);
  }

  Future<void> cancelDownload(String id) => _call('cancelDownload', {'id': id});

  Future<dynamic> _onMethodCall(MethodCall call) async {
    if (_disposed) return null;
    switch (call.method) {
      case 'onSitePermission':
        return await sitePermission?.call(
              Map<String, dynamic>.from(call.arguments as Map),
            ) ??
            false;
      case 'onAndroidPermissions':
        return await androidPermissions?.call(
              (call.arguments as List).cast<String>(),
            ) ??
            false;
      case 'onLoadRequest':
        final arguments = call.arguments as Map?;
        final url = arguments?['url'] as String? ?? '';
        final scheme = Uri.tryParse(url)?.scheme.toLowerCase();
        if (scheme != 'http' && scheme != 'https' && scheme != 'about') {
          if (arguments != null && externalNavigationRequest != null) {
            await externalNavigationRequest!(
              Map<String, dynamic>.from(arguments),
            );
          }
          return false;
        }
        return navigationPolicy == null ? true : await navigationPolicy!(url);
      case 'onNewSession':
        final url = call.arguments as String?;
        if (url != null && newWindowRequest != null) {
          await newWindowRequest!(url);
        }
        break;
      case 'onExternalResponse':
        final arguments = call.arguments;
        if (arguments is! Map || downloadRequest == null) return false;
        return await downloadRequest!(Map<String, dynamic>.from(arguments));
      case 'onDownloadUpdate':
        final arguments = call.arguments;
        if (arguments is Map && downloadUpdate != null) {
          await downloadUpdate!(Map<String, dynamic>.from(arguments));
        }
        break;
      case 'onTitleChanged':
        final t = call.arguments as String?;
        if (t != null) {
          _currentTitle = t;
          _onTitleChanged.add(t);
        }
        break;
      case 'onLoadStart':
        final u = call.arguments as String?;
        if (u != null) {
          _currentTitle = '';
          _currentUrl = u;
          _onLoadStart.add(u);
        }
        break;
      case 'onLoadError':
        onInterrupted?.call(call.arguments as String? ?? _currentUrl);
        break;
      case 'onLoadCancelled':
        onInterrupted?.call(null);
        break;
      case 'onLoadStop':
        final u = call.arguments as String?;
        if (u != null) {
          _currentUrl = u;
          _onLoadStop.add(u);
        }
        break;
      case 'onProgressChanged':
        final p = call.arguments;
        if (p is int) _onProgressChanged.add(p);
        break;
      case 'onCanGoBack':
        final v = call.arguments;
        if (v is bool) {
          _canGoBack = v;
          _onCanGoBack.add(v);
        }
        break;
      case 'onCanGoForward':
        final v = call.arguments;
        if (v is bool) {
          _canGoForward = v;
          _onCanGoForward.add(v);
        }
        break;
      case 'onFindResult':
        final m = call.arguments as Map?;
        if (m != null) {
          _onFindResult.add(
            FindResult(
              active: (m['active'] as int?) ?? 0,
              total: (m['total'] as int?) ?? 0,
            ),
          );
        }
        break;
    }
    return null;
  }
}

class FindResult {
  final int active;
  final int total;
  const FindResult({required this.active, required this.total});
}

class GraniteView extends StatefulWidget {
  final String initialUrl;
  final bool privateMode;
  final Map<String, dynamic> engineSettings;
  final GraniteController? controller;
  final void Function(GraniteController controller)? onAttach;
  final void Function(String url)? onLoadStart;
  final void Function(String url)? onLoadStop;
  final void Function(int progress)? onProgressChanged;
  final void Function(String title)? onTitleChanged;
  final void Function(bool canGoBack)? onCanGoBack;
  final void Function(bool canGoForward)? onCanGoForward;

  const GraniteView({
    super.key,
    required this.initialUrl,
    this.privateMode = false,
    this.engineSettings = const {},
    this.controller,
    this.onAttach,
    this.onLoadStart,
    this.onLoadStop,
    this.onProgressChanged,
    this.onTitleChanged,
    this.onCanGoBack,
    this.onCanGoForward,
  });

  @override
  State<GraniteView> createState() => _GraniteViewState();
}

class _GraniteViewState extends State<GraniteView> {
  late GraniteController _controller;
  bool _ownsController = false;
  final List<StreamSubscription> _subscriptions = [];
  bool _attached = false;

  @override
  void initState() {
    super.initState();
    if (widget.controller != null) {
      _controller = widget.controller!;
    } else {
      _controller = GraniteController();
      _ownsController = true;
    }
  }

  void _subscribe() {
    _subscriptions.add(
      _controller.onLoadStart.listen((url) {
        widget.onLoadStart?.call(url);
      }),
    );
    _subscriptions.add(
      _controller.onLoadStop.listen((url) {
        widget.onLoadStop?.call(url);
      }),
    );
    _subscriptions.add(
      _controller.onProgressChanged.listen((p) {
        widget.onProgressChanged?.call(p);
      }),
    );
    _subscriptions.add(
      _controller.onTitleChanged.listen((t) {
        widget.onTitleChanged?.call(t);
      }),
    );
    _subscriptions.add(
      _controller.onCanGoBackStream.listen((v) {
        widget.onCanGoBack?.call(v);
      }),
    );
    _subscriptions.add(
      _controller.onCanGoForwardStream.listen((v) {
        widget.onCanGoForward?.call(v);
      }),
    );
  }

  void _onPlatformViewCreated(int id) {
    if (!mounted) return;
    final channel = MethodChannel('zenith/granite/gecko/$id');
    _controller.setChannel(channel, initialUrl: widget.initialUrl);
    if (!_attached) {
      _attached = true;
      _subscribe();
      widget.onAttach?.call(_controller);
    }
  }

  @override
  void didUpdateWidget(GraniteView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!mapEquals(oldWidget.engineSettings, widget.engineSettings) &&
        _controller.isReady) {
      unawaited(_controller._call('applySettings', widget.engineSettings));
    }
    // Navigation commands belong to the parent; observed URL changes must not
    // feed back into another load and destroy history/redirect state.
  }

  @override
  void dispose() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    if (_ownsController) {
      _controller.dispose();
    } else {
      _controller.detach();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AndroidView(
      viewType: 'zenith_browser/granite_view',
      creationParams: <String, dynamic>{
        'initialUrl': widget.initialUrl,
        'privateMode': widget.privateMode,
        'settings': widget.engineSettings,
      },
      creationParamsCodec: const StandardMessageCodec(),
      onPlatformViewCreated: _onPlatformViewCreated,
    );
  }
}
