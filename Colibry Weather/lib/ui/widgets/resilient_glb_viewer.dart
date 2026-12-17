import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

import '../../utils/glb_asset_validator.dart';

enum GlbViewerFailureKind {
  missingAsset,
  invalidAsset,
  loadTimeout,
  renderError,
}

class GlbViewerFailure {
  final GlbViewerFailureKind kind;
  final String message;

  const GlbViewerFailure(this.kind, this.message);
}

/// Keeps the number of live model-viewer WebViews low when a sheet opens over
/// a page that already contains a model. A waiting viewer resumes after the
/// active viewer releases its lease.
class GlbViewerCoordinator {
  GlbViewerCoordinator._();

  static final instance = GlbViewerCoordinator._();

  Object? _owner;
  final List<VoidCallback> _listeners = <VoidCallback>[];

  bool get isAvailable => _owner == null;

  bool isOwner(Object owner) => identical(_owner, owner);

  bool tryAcquire(Object owner) {
    if (_owner != null && !identical(_owner, owner)) return false;
    if (!identical(_owner, owner)) {
      _owner = owner;
      _notifyListeners();
    }
    return true;
  }

  void release(Object owner) {
    if (!identical(_owner, owner)) return;
    _owner = null;
    _notifyListeners();
  }

  void addListener(VoidCallback listener) {
    _listeners.add(listener);
  }

  void removeListener(VoidCallback listener) {
    _listeners.remove(listener);
  }

  void _notifyListeners() {
    for (final listener in List<VoidCallback>.of(_listeners)) {
      listener();
    }
  }
}

class ResilientGlbViewer extends StatefulWidget {
  final String assetPath;
  final String alt;
  final Widget fallback;
  final bool enabled;
  final bool reduceMotion;
  final bool autoRotate;
  final bool cameraControls;
  final int? autoRotateDelay;
  final String? rotationPerSecond;
  final String? cameraOrbit;
  final String? cameraTarget;
  final String? fieldOfView;
  final String? environmentImage;
  final double? exposure;
  final double? shadowIntensity;
  final double? shadowSoftness;
  final Color backgroundColor;
  final Duration validationTimeout;
  final Duration renderTimeout;
  final AssetBundle? assetBundle;

  const ResilientGlbViewer({
    super.key,
    required this.assetPath,
    required this.alt,
    required this.fallback,
    this.enabled = true,
    this.reduceMotion = false,
    this.autoRotate = false,
    this.cameraControls = true,
    this.autoRotateDelay,
    this.rotationPerSecond,
    this.cameraOrbit,
    this.cameraTarget,
    this.fieldOfView,
    this.environmentImage,
    this.exposure,
    this.shadowIntensity,
    this.shadowSoftness,
    this.backgroundColor = Colors.transparent,
    this.validationTimeout = const Duration(seconds: 4),
    this.renderTimeout = const Duration(seconds: 12),
    this.assetBundle,
  });

  @override
  State<ResilientGlbViewer> createState() => _ResilientGlbViewerState();
}

enum _ViewerStatus {
  idle,
  validating,
  waitingForLease,
  rendering,
  ready,
  error,
  suspended
}

class _ResilientGlbViewerState extends State<ResilientGlbViewer>
    with WidgetsBindingObserver {
  late final Object _leaseToken;
  _ViewerStatus _status = _ViewerStatus.idle;
  GlbViewerFailure? _failure;
  Timer? _renderTimer;
  Timer? _visibilityDwell;
  int _generation = 0;
  bool _hasLease = false;
  bool _isForeground = true;
  bool? _lastSystemReducedMotion;
  bool _motionRestartScheduled = false;
  final _visibilityKey = GlobalKey();
  final _scrollPositions = <ScrollPosition>[];
  bool _onScreen = false;
  bool _visibilityScheduled = false;
  bool _routeVisible = true;

  void _scheduleVisibility({bool requestFrame = true}) {
    if (_visibilityScheduled) return;
    _visibilityScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _visibilityScheduled = false;
      if (!mounted) return;
      final box = _visibilityKey.currentContext?.findRenderObject();
      var visible = widget.enabled &&
          _isForeground &&
          _routeVisible &&
          TickerMode.of(context) &&
          box is RenderBox &&
          box.hasSize &&
          box.attached;
      if (visible) {
        final renderBox = box;
        var rect = MatrixUtils.transformRect(
            renderBox.getTransformTo(null), Offset.zero & renderBox.size);
        rect = rect.intersect(Offset.zero & MediaQuery.sizeOf(context));
        RenderObject child = renderBox;
        RenderObject? ancestor = renderBox.parent;
        while (ancestor != null && !rect.isEmpty) {
          if (ancestor is RenderOffstage && ancestor.offstage) {
            rect = Rect.zero;
            break;
          }
          final clip = ancestor.describeApproximatePaintClip(child);
          if (clip != null) {
            rect = rect.intersect(
                MatrixUtils.transformRect(ancestor.getTransformTo(null), clip));
          }
          if (ancestor is RenderAbstractViewport && ancestor is RenderBox) {
            final viewport = ancestor as RenderBox;
            if (viewport.hasSize)
              rect = rect.intersect(MatrixUtils.transformRect(
                  viewport.getTransformTo(null), Offset.zero & viewport.size));
          }
          child = ancestor;
          ancestor = ancestor.parent;
        }
        visible = rect.width > 1 && rect.height > 1;
      }
      if (visible == _onScreen) {
        // On resume the previous visibility may be stale. Recheck geometry
        // before restarting, even if the result is unchanged.
        if (visible && _isForeground && _status == _ViewerStatus.suspended) {
          _beginAttempt();
        }
        _watchVisibilityOnFrames();
        return;
      }
      _onScreen = visible;
      if (visible) {
        // A quick fling can expose several models for a frame or two.
        _visibilityDwell = Timer(const Duration(milliseconds: 120), () {
          _visibilityDwell = null;
          _beginAttempt();
        });
      } else {
        _visibilityDwell?.cancel();
        _visibilityDwell = null;
        _suspendForDisabled3d();
      }
      setState(() {});
      _watchVisibilityOnFrames();
    });
    if (requestFrame) WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _watchVisibilityOnFrames() {
    if (_isForeground && widget.enabled) {
      // Observe frames that already occur, including the frame that brings an
      // Offstage model back. Never request frames solely for visibility.
      _scheduleVisibility(requestFrame: false);
    }
  }

  @override
  void didChangeMetrics() => _scheduleVisibility();

  GlbViewerCoordinator get _coordinator => GlbViewerCoordinator.instance;

  @override
  void initState() {
    super.initState();
    _leaseToken = Object();
    WidgetsBinding.instance.addObserver(this);
    _coordinator.addListener(_onCoordinatorChanged);
    _isForeground = WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  }

  @override
  void didUpdateWidget(ResilientGlbViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final assetChanged = oldWidget.assetPath != widget.assetPath ||
        oldWidget.assetBundle != widget.assetBundle;
    final viewerSettingsChanged = oldWidget.autoRotate != widget.autoRotate ||
        oldWidget.reduceMotion != widget.reduceMotion ||
        oldWidget.cameraControls != widget.cameraControls ||
        oldWidget.autoRotateDelay != widget.autoRotateDelay ||
        oldWidget.rotationPerSecond != widget.rotationPerSecond ||
        oldWidget.cameraOrbit != widget.cameraOrbit ||
        oldWidget.cameraTarget != widget.cameraTarget ||
        oldWidget.fieldOfView != widget.fieldOfView ||
        oldWidget.environmentImage != widget.environmentImage ||
        oldWidget.exposure != widget.exposure ||
        oldWidget.shadowIntensity != widget.shadowIntensity ||
        oldWidget.shadowSoftness != widget.shadowSoftness;

    if (!widget.enabled) {
      _suspendForDisabled3d();
    } else if (!oldWidget.enabled || assetChanged || viewerSettingsChanged) {
      _beginAttempt();
    }
    _scheduleVisibility();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _routeVisible = ModalRoute.isCurrentOf(context) ?? true;
    for (final position in _scrollPositions) {
      position.removeListener(_scheduleVisibility);
    }
    _scrollPositions.clear();
    context.visitAncestorElements((element) {
      if (element is StatefulElement && element.state is ScrollableState) {
        final position = (element.state as ScrollableState).position;
        if (!_scrollPositions.contains(position)) {
          _scrollPositions.add(position);
          position.addListener(_scheduleVisibility);
        }
      }
      return true;
    });
    _scheduleVisibility();
    final systemReducedMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final changed = _lastSystemReducedMotion != null &&
        _lastSystemReducedMotion != systemReducedMotion;
    _lastSystemReducedMotion = systemReducedMotion;
    if (changed &&
        widget.enabled &&
        (_status == _ViewerStatus.rendering ||
            _status == _ViewerStatus.ready)) {
      _scheduleMotionRestart();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (_isForeground == foreground) return;
    _isForeground = foreground;

    if (!foreground) {
      _visibilityDwell?.cancel();
      _visibilityDwell = null;
      _generation++;
      _renderTimer?.cancel();
      _renderTimer = null;
      _releaseLease();
      if (mounted) {
        setState(() {
          _status = _ViewerStatus.suspended;
        });
      }
    } else if (widget.enabled) {
      // The layout or scroll position can change while backgrounded. Never
      // start a renderer using the pre-background visibility snapshot.
      _scheduleVisibility();
    }
  }

  @override
  void dispose() {
    for (final position in _scrollPositions) {
      position.removeListener(_scheduleVisibility);
    }
    _generation++;
    _visibilityDwell?.cancel();
    _renderTimer?.cancel();
    _releaseLease();
    _coordinator.removeListener(_onCoordinatorChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _beginAttempt() {
    if (!mounted ||
        !widget.enabled ||
        !_isForeground ||
        !_onScreen ||
        _visibilityDwell != null ||
        !_routeVisible) return;

    _renderTimer?.cancel();
    _renderTimer = null;
    _releaseLease();
    final generation = ++_generation;
    setState(() {
      _status = _ViewerStatus.validating;
      _failure = null;
    });
    unawaited(_validateAndStart(generation));
  }

  Future<void> _validateAndStart(int generation) async {
    final GlbAssetValidation validation;
    try {
      validation = await validateGlbAsset(
        widget.assetPath,
        bundle: widget.assetBundle,
      ).timeout(widget.validationTimeout);
    } on TimeoutException {
      _fail(
        generation,
        const GlbViewerFailure(
          GlbViewerFailureKind.loadTimeout,
          'The model took too long to validate.',
        ),
      );
      return;
    } on Object catch (error) {
      _fail(
        generation,
        GlbViewerFailure(
          GlbViewerFailureKind.invalidAsset,
          'The model could not be validated: $error',
        ),
      );
      return;
    }

    if (!mounted ||
        generation != _generation ||
        !widget.enabled ||
        !_isForeground ||
        !_onScreen ||
        !_routeVisible) {
      return;
    }
    if (!validation.isValid) {
      _fail(
        generation,
        GlbViewerFailure(
          validation.exists
              ? GlbViewerFailureKind.invalidAsset
              : GlbViewerFailureKind.missingAsset,
          validation.error ?? 'The bundled model is unavailable.',
        ),
      );
      return;
    }

    if (!_coordinator.tryAcquire(_leaseToken)) {
      setState(() {
        _status = _ViewerStatus.waitingForLease;
      });
      return;
    }
    _hasLease = true;
    _renderTimer = Timer(widget.renderTimeout, () {
      _fail(
        generation,
        const GlbViewerFailure(
          GlbViewerFailureKind.loadTimeout,
          'The 3D viewer did not finish loading.',
        ),
      );
    });
    setState(() {
      _status = _ViewerStatus.rendering;
    });
  }

  void _fail(int generation, GlbViewerFailure failure) {
    if (!mounted || generation != _generation) return;
    _renderTimer?.cancel();
    _renderTimer = null;
    _releaseLease();
    setState(() {
      _status = _ViewerStatus.error;
      _failure = failure;
    });
  }

  void _onViewerMessage(int generation, String message) {
    if (!mounted ||
        generation != _generation ||
        _status != _ViewerStatus.rendering) {
      return;
    }
    if (message == 'loaded') {
      _renderTimer?.cancel();
      _renderTimer = null;
      setState(() {
        _status = _ViewerStatus.ready;
      });
    } else if (message.startsWith('error')) {
      _fail(
        _generation,
        const GlbViewerFailure(
          GlbViewerFailureKind.renderError,
          'The device WebView could not render this model.',
        ),
      );
    }
  }

  void _onCoordinatorChanged() {
    if (!mounted) return;
    if (_hasLease && !_coordinator.isOwner(_leaseToken)) {
      _hasLease = false;
      _renderTimer?.cancel();
      _renderTimer = null;
      if (_status == _ViewerStatus.rendering ||
          _status == _ViewerStatus.ready) {
        setState(() {
          _status = _ViewerStatus.waitingForLease;
        });
      }
      return;
    }

    if (!_hasLease &&
        _coordinator.isAvailable &&
        _status == _ViewerStatus.waitingForLease &&
        widget.enabled &&
        _isForeground) {
      _beginAttempt();
    }
  }

  void _releaseLease() {
    if (!_hasLease) return;
    _hasLease = false;
    _coordinator.release(_leaseToken);
  }

  void _suspendForDisabled3d() {
    _generation++;
    _renderTimer?.cancel();
    _renderTimer = null;
    _releaseLease();
    if (mounted && _status != _ViewerStatus.idle) {
      setState(() {
        _status = _ViewerStatus.idle;
        _failure = null;
      });
    }
  }

  void _retry() {
    _beginAttempt();
  }

  void _scheduleMotionRestart() {
    if (_motionRestartScheduled) return;
    _motionRestartScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _motionRestartScheduled = false;
      if (!mounted || !widget.enabled || !_isForeground) return;
      _beginAttempt();
    });
  }

  bool _autoRotate(BuildContext context) {
    final systemReducedMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return widget.enabled &&
        widget.autoRotate &&
        !widget.reduceMotion &&
        !systemReducedMotion &&
        _isForeground;
  }

  Widget _fallback(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        widget.fallback,
        if (_status == _ViewerStatus.error && _failure != null)
          _errorOverlay(context, _failure!),
        if (_status == _ViewerStatus.validating ||
            _status == _ViewerStatus.rendering)
          _loadingOverlay(context),
      ],
    );
  }

  Widget _loadingOverlay(BuildContext context) {
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.16),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(height: 8),
            Text(
              'Loading 3D',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.9),
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorOverlay(BuildContext context, GlbViewerFailure failure) {
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.62),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.view_in_ar_outlined,
                  color: Colors.white70, size: 24),
              const SizedBox(height: 5),
              const Text(
                '3D unavailable',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                failure.message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 9),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: _retry,
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  minimumSize: const Size(56, 30),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _modelViewer(BuildContext context) {
    final autoRotate = _autoRotate(context);
    final generation = _generation;
    return ModelViewer(
      key: ValueKey<String>(
        '${widget.assetPath}-$generation',
      ),
      src: widget.assetPath,
      alt: widget.alt,
      ar: false,
      loading: Loading.eager,
      autoRotate: autoRotate,
      autoRotateDelay: widget.autoRotateDelay,
      rotationPerSecond: widget.rotationPerSecond,
      cameraControls: widget.cameraControls,
      cameraOrbit: widget.cameraOrbit,
      cameraTarget: widget.cameraTarget,
      fieldOfView: widget.fieldOfView,
      environmentImage: widget.environmentImage,
      exposure: widget.exposure,
      shadowIntensity: widget.shadowIntensity,
      shadowSoftness: widget.shadowSoftness,
      backgroundColor: widget.backgroundColor,
      debugLogging: false,
      javascriptChannels: <JavascriptChannel>{
        JavascriptChannel(
          'zenithGlbStatus',
          onMessageReceived: (message) =>
              _onViewerMessage(generation, message.message),
        ),
      },
      relatedJs: r'''
(function () {
  var complete = false;
  var checksRemaining = 48;
  function notify(status) {
    if (complete) return;
    if (window.zenithGlbStatus) {
      complete = true;
      window.zenithGlbStatus.postMessage(status);
    }
  }
  var viewer = document.querySelector('model-viewer');
  if (!viewer) {
    notify('error:viewer-missing');
    return;
  }
  viewer.addEventListener('load', function () { notify('loaded'); });
  viewer.addEventListener('error', function () { notify('error:model'); });
  function checkLoaded() {
    if (viewer.loaded) notify('loaded');
    if (!complete && --checksRemaining > 0) window.setTimeout(checkLoaded, 250);
  }
  checkLoaded();
})();
''',
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(key: _visibilityKey, child: _buildVisibleContent(context));
  }

  Widget _buildVisibleContent(BuildContext context) {
    if (!widget.enabled || !_isForeground || !_onScreen || !_routeVisible)
      return widget.fallback;

    switch (_status) {
      case _ViewerStatus.idle:
      case _ViewerStatus.waitingForLease:
      case _ViewerStatus.suspended:
      case _ViewerStatus.error:
        return _fallback(context);
      case _ViewerStatus.validating:
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            widget.fallback,
            _loadingOverlay(context),
          ],
        );
      case _ViewerStatus.rendering:
      case _ViewerStatus.ready:
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            _modelViewer(context),
            if (_status == _ViewerStatus.rendering) _loadingOverlay(context),
          ],
        );
    }
  }
}
