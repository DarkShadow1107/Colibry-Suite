import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image/image.dart' as img;
import 'package:lucide_icons/lucide_icons.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:provider/provider.dart';

import '../../models/media_item.dart';
import '../../providers/gallery_provider.dart';
import '../../providers/theme_settings.dart';
import '../../services/image_preview_service.dart';
import '../../services/media_service.dart';
import '../../services/original_bytes_cache.dart';
import '../../services/settings_service.dart';
import '../../services/thumbnail_cache.dart';
import '../../ui/theme/colors.dart';
import '../../ui/theme/text_styles.dart';
import '../../ui/widgets/glass_container.dart';

enum _EditTab { filters, adjust, color, detail, transform, crop }

/// Each filter is just a label + a key that maps to a branch inside
/// `_applyFilter`. We keep them as data so the filter list is easy to
/// extend.
class _FilterDef {
  final String key;
  final String label;
  const _FilterDef(this.key, this.label);
}

class EditScreen extends StatefulWidget {
  final MediaItem media;

  const EditScreen({super.key, required this.media});

  @override
  State<EditScreen> createState() => _EditScreenState();
}

mixin class _EditSettings {
  // Filters
  String _filter = 'none';
  double _filterStrength = 1.0; // 0..1, blended against the original

  // Light
  double _brightness = 0.0; // -1..1
  double _contrast = 0.0; // -1..1
  double _exposure = 0.0; // -2..2 EV
  double _highlights = 0.0; // -1..1
  double _shadows = 0.0; // -1..1
  double _whites = 0.0; // -1..1
  double _blacks = 0.0; // -1..1

  // Color
  double _saturation = 0.0; // -1..1
  double _vibrance = 0.0; // -1..1
  double _hue = 0.0; // -180..180 deg
  double _temperature = 0.0; // -1..1 (cool..warm)
  double _tint = 0.0; // -1..1 (green..magenta)
  double _gamma = 1.0; // 0.3..2.5

  // Detail
  double _sharpen = 0.0; // 0..1
  double _blur = 0.0; // 0..1
  double _vignette = 0.0; // 0..1
  double _grain = 0.0; // 0..1
  double _fade = 0.0; // 0..1 (lift blacks)
  bool _autoEnhanced = false;

  // Transform
  int _rotationTurns = 0; // multiples of 90 deg
  bool _flipH = false;
  bool _flipV = false;

  // Crop
  String _aspect = 'free';
  Rect _cropRect = const Rect.fromLTWH(0, 0, 1, 1);

  void _copyFrom(_EditSettings other) {
    _filter = other._filter;
    _filterStrength = other._filterStrength;
    _brightness = other._brightness;
    _contrast = other._contrast;
    _exposure = other._exposure;
    _highlights = other._highlights;
    _shadows = other._shadows;
    _whites = other._whites;
    _blacks = other._blacks;
    _saturation = other._saturation;
    _vibrance = other._vibrance;
    _hue = other._hue;
    _temperature = other._temperature;
    _tint = other._tint;
    _gamma = other._gamma;
    _sharpen = other._sharpen;
    _blur = other._blur;
    _vignette = other._vignette;
    _grain = other._grain;
    _fade = other._fade;
    _autoEnhanced = other._autoEnhanced;
    _rotationTurns = other._rotationTurns;
    _flipH = other._flipH;
    _flipV = other._flipV;
    _aspect = other._aspect;
    _cropRect = other._cropRect;
  }
}

// Keep the widget, timers and original photo out of preview isolate messages.
Future<Uint8List> _renderPhoto(_EditSettings settings, Uint8List bytes) =>
    Isolate.run(() => settings._render(bytes));

abstract class _EditorBase extends State<EditScreen> with _EditSettings {
  _EditTab _activeTab = _EditTab.filters;
  final _undo = <_EditSettings>[];
  final _redo = <_EditSettings>[];
  _EditSettings _previous = _EditSettings();
  bool _editing = false;
  double _sourceRatio = 1;

  void _restore(List<_EditSettings> from, List<_EditSettings> to) {
    if (from.isEmpty || _isSaving) return;
    setState(() {
      to.add(_EditSettings().._copyFrom(this));
      _previous = from.removeLast();
      _copyFrom(_previous);
      _editing = false;
    });
    _scheduleRebuild(record: false);
  }

  Future<Uint8List> _runPipeline(Uint8List bytes) =>
      _renderPhoto(_EditSettings().._copyFrom(this), bytes);

  // Source + processed
  Uint8List? _originalBytes;
  Uint8List? _previewBytes;
  Uint8List? _processedBytes;
  int _rebuildRevision = 0;
  bool _rebuildQueued = false;
  bool _isLoading = true;
  bool _isProcessing = false;
  bool _isSaving = false;

  Timer? _debounce;
  final _mediaService = MediaService(SettingsService());

  @override
  void initState() {
    super.initState();
    _cropRect = const Rect.fromLTWH(0, 0, 1, 1);
    _loadOriginal().catchError((Object error) {
      if (mounted) setState(() => _isLoading = false);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _loadOriginal() async {
    final key = 'original:${widget.media.id}:${widget.media.type.name}';
    final bytes = await OriginalBytesCache.instance.getOrLoad(
      key,
      () => _mediaService.getOriginalBytes(
        widget.media.id,
        isVideo: widget.media.type == MediaType.video,
      ),
    );
    if (!mounted) return;
    if (bytes == null || bytes.isEmpty) {
      setState(() => _isLoading = false);
      return;
    }

    // Keep the original for the final save, but drive all interactive
    // previews from a bounded sample generated off the UI isolate.
    final preview = await ImagePreviewService.downscaleForAnalysis(
      bytes,
      maxDimension: 1024,
      quality: 86,
    );
    if (!mounted) return;
    if (preview == null) {
      setState(() => _isLoading = false);
      return;
    }
    final descriptor = img.JpegDecoder().startDecode(preview);
    setState(() {
      _originalBytes = bytes;
      _previewBytes = preview;
      _processedBytes = preview;
      if (descriptor != null && descriptor.height > 0 && descriptor.width > 0) {
        _sourceRatio = descriptor.width / descriptor.height;
      }
      _isLoading = false;
    });
  }

  void _scheduleRebuild({bool record = true}) {
    _debounce?.cancel();
    if (record) {
      if (!_editing) {
        _undo.add(_previous);
        if (_undo.length > 40) _undo.removeAt(0);
        _redo.clear();
      }
      _editing = true;
      _previous = _EditSettings().._copyFrom(this);
    }
    _rebuildRevision++;
    _debounce = Timer(const Duration(milliseconds: 120), () {
      _editing = false;
      unawaited(_rebuild());
    });
  }

  Future<void> _rebuild() async {
    if (_originalBytes == null || _isSaving) return;
    if (_isProcessing) {
      _rebuildQueued = true;
      return;
    }

    final revision = _rebuildRevision;
    if (mounted) setState(() => _isProcessing = true);
    try {
      final processed = await _runPipeline(_previewBytes ?? _originalBytes!);
      if (mounted && revision == _rebuildRevision) {
        setState(() => _processedBytes = processed);
      }
    } catch (e) {
      debugPrint('Edit rebuild error: $e');
    } finally {
      if (mounted) {
        final rerun = _rebuildQueued && !(_debounce?.isActive ?? false);
        setState(() {
          _isProcessing = false;
          _rebuildQueued = false;
        });
        if (rerun) unawaited(_rebuild());
      }
    }
  }

  // === Auto-enhance ===
  // Single-tap balancing. The actual values are conservative defaults that
  // work on a wide range of consumer photos; the user can then fine-tune.
  Future<void> _autoEnhance() async {
    setState(() {
      _autoEnhanced = true;
      _brightness = 0.05;
      _contrast = 0.12;
      _exposure = 0.15;
      _highlights = -0.1;
      _shadows = 0.15;
      _whites = 0.05;
      _blacks = -0.05;
      _saturation = 0.08;
      _vibrance = 0.18;
      _temperature = 0.02;
      _tint = 0.0;
      _sharpen = 0.2;
      _vignette = 0.0;
      _grain = 0.0;
      _fade = 0.0;
      _hue = 0.0;
      _gamma = 1.0;
    });
    _scheduleRebuild();
  }
}

extension _PhotoPipeline on _EditSettings {
  Uint8List _render(Uint8List source) {
    final src = img.decodeImage(source);
    if (src == null) throw const FormatException('Unsupported image');
    img.Image working = img.bakeOrientation(src);

    // Crop first (in original orientation)
    if (_cropRect != const Rect.fromLTWH(0, 0, 1, 1) || _aspect != 'free') {
      final aspectRatio = _aspectRatio(_aspect);
      Rect rect = _cropRect;
      if (aspectRatio != null) {
        rect = _constrainToAspect(
          rect,
          aspectRatio * working.height / working.width,
        );
      }
      final x = (rect.left * working.width).round().clamp(0, working.width - 1);
      final y = (rect.top * working.height).round().clamp(
        0,
        working.height - 1,
      );
      final w = (rect.width * working.width).round().clamp(
        1,
        working.width - x,
      );
      final h = (rect.height * working.height).round().clamp(
        1,
        working.height - y,
      );
      working = img.copyCrop(working, x: x, y: y, width: w, height: h);
    }

    // Rotate in 90 deg steps
    if (_rotationTurns % 4 != 0) {
      final angle = _rotationTurns * 90;
      working = img.copyRotate(working, angle: angle);
    }

    // Flip
    if (_flipH) {
      working = img.copyFlip(working, direction: img.FlipDirection.horizontal);
    }
    if (_flipV) {
      working = img.copyFlip(working, direction: img.FlipDirection.vertical);
    }

    // Light adjustments via the image package
    if (_brightness != 0.0 || _contrast != 0.0 || _saturation != 0.0) {
      working = img.adjustColor(
        working,
        brightness: 1.0 + _brightness,
        contrast: 1.0 + _contrast,
        saturation: 1.0 + _saturation,
      );
    }

    // Exposure (stops): apply as multiplicative gain
    if (_exposure != 0.0) {
      final gain = math.pow(2.0, _exposure).toDouble();
      working = img.Image.from(working);
      for (final p in working) {
        p
          ..r = (p.r * gain).clamp(0, 255).toInt()
          ..g = (p.g * gain).clamp(0, 255).toInt()
          ..b = (p.b * gain).clamp(0, 255).toInt();
      }
    }

    // Gamma
    if (_gamma != 1.0) {
      final inv = 1.0 / _gamma;
      working = img.Image.from(working);
      for (final p in working) {
        p
          ..r = (math.pow(p.r / 255.0, inv) * 255).round().clamp(0, 255)
          ..g = (math.pow(p.g / 255.0, inv) * 255).round().clamp(0, 255)
          ..b = (math.pow(p.b / 255.0, inv) * 255).round().clamp(0, 255);
      }
    }

    // Highlights / shadows / whites / blacks (PS-style tone curve)
    if (_highlights != 0.0 ||
        _shadows != 0.0 ||
        _whites != 0.0 ||
        _blacks != 0.0) {
      working = _applyToneCurve(working);
    }

    // Hue + temperature + tint + vibrance
    if (_hue != 0.0 ||
        _temperature != 0.0 ||
        _tint != 0.0 ||
        _vibrance != 0.0) {
      working = _applyColorAdjustments(working);
    }

    // Sharpen / blur
    if (_sharpen > 0.0) {
      working = _applySharpen(working, _sharpen);
    }
    if (_blur > 0.0) {
      working = img.gaussianBlur(
        working,
        radius: (_blur * 4).round().clamp(1, 8),
      );
    }

    // Vignette
    if (_vignette > 0.0) {
      working = _applyVignette(working, _vignette);
    }

    // Grain
    if (_grain > 0.0) {
      working = _applyGrain(working, _grain);
    }

    // Fade (lift blacks for a film look)
    if (_fade > 0.0) {
      working = _applyFade(working, _fade);
    }

    // Filter pass (last so it tints the final tone)
    if (_filter != 'none' && _filterStrength > 0.0) {
      final filtered = img.Image.from(working);
      _applyFilter(filtered, _filter);
      if (_filterStrength < 1.0) {
        working = _blend(working, filtered, _filterStrength);
      } else {
        working = filtered;
      }
    }

    return Uint8List.fromList(img.encodeJpg(working, quality: 92));
  }

  img.Image _applyToneCurve(img.Image src) {
    final out = img.Image.from(src);
    for (final p in out) {
      double r = p.r.toDouble();
      double g = p.g.toDouble();
      double b = p.b.toDouble();
      // Convert to HSL-like lightness for highlight/shadow split.
      final l = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0;

      // Shadows affect low l, highlights affect high l. Whites/blacks affect
      // the very top/bottom of the curve.
      double shadowGain = 1.0 + _shadows * (1.0 - l).clamp(0.0, 1.0);
      double highlightGain = 1.0 + _highlights * l.clamp(0.0, 1.0);
      double blackLift = _blacks * 16.0; // up to 16/255 lift
      double whiteCut = _whites * -16.0; // up to 16/255 cut

      r = r * shadowGain * highlightGain + blackLift + whiteCut;
      g = g * shadowGain * highlightGain + blackLift + whiteCut;
      b = b * shadowGain * highlightGain + blackLift + whiteCut;

      p
        ..r = r.clamp(0, 255).toInt()
        ..g = g.clamp(0, 255).toInt()
        ..b = b.clamp(0, 255).toInt();
    }
    return out;
  }

  img.Image _applyColorAdjustments(img.Image src) {
    final out = img.Image.from(src);
    // Pre-compute cos/sin for hue rotation
    final hRad = _hue * math.pi / 180.0;
    final cosH = math.cos(hRad);
    final sinH = math.sin(hRad);
    for (final p in out) {
      double r = p.r.toDouble();
      double g = p.g.toDouble();
      double b = p.b.toDouble();

      // Hue rotation in YIQ-ish space
      if (_hue != 0.0) {
        final y = 0.299 * r + 0.587 * g + 0.114 * b;
        final u = -0.168736 * r - 0.331264 * g + 0.5 * b;
        final v = 0.5 * r - 0.418688 * g - 0.081312 * b;
        final u2 = u * cosH - v * sinH;
        final v2 = u * sinH + v * cosH;
        r = y + 1.402 * v2;
        g = y - 0.344136 * u2 - 0.714136 * v2;
        b = y + 1.772 * u2;
      }

      // Temperature: shift R up and B down (or vice versa)
      if (_temperature != 0.0) {
        r += _temperature * 30;
        b -= _temperature * 30;
      }
      // Tint: shift G and magenta
      if (_tint != 0.0) {
        g += _tint * 20;
        r += -_tint * 10;
        b += -_tint * 10;
      }

      // Saturation already done via adjustColor; vibrance boosts less-saturated
      // pixels more (so skin tones don't go nuclear).
      if (_vibrance != 0.0) {
        final mx = math.max(r, math.max(g, b));
        final mn = math.min(r, math.min(g, b));
        final sat = (mx - mn) / 255.0;
        final amount = 1.0 + _vibrance * (1.0 - sat);
        final l = (0.299 * r + 0.587 * g + 0.114 * b);
        r = l + (r - l) * amount;
        g = l + (g - l) * amount;
        b = l + (b - l) * amount;
      }

      p
        ..r = r.clamp(0, 255).toInt()
        ..g = g.clamp(0, 255).toInt()
        ..b = b.clamp(0, 255).toInt();
    }
    return out;
  }

  img.Image _applySharpen(img.Image src, double amount) {
    // Image package's convolution is a 3x3 unsharp-mask; we wrap it with a
    // stronger center weight for a more aggressive effect.
    final weight = 1.0 + 2.0 * amount;
    final filter = <num>[
      0,
      -amount,
      0,
      -amount,
      weight,
      -amount,
      0,
      -amount,
      0,
    ];
    return img.convolution(src, filter: filter, div: 1.0, offset: 0);
  }

  img.Image _applyVignette(img.Image src, double amount) {
    final out = img.Image.from(src);
    final w = src.width;
    final h = src.height;
    final cx = w / 2;
    final cy = h / 2;
    final maxR = math.sqrt(cx * cx + cy * cy);
    for (final p in out) {
      final dx = p.x - cx;
      final dy = p.y - cy;
      final r = math.sqrt(dx * dx + dy * dy) / maxR;
      final v = (1.0 - r * r * amount).clamp(0.0, 1.0);
      p
        ..r = (p.r * v).round().clamp(0, 255)
        ..g = (p.g * v).round().clamp(0, 255)
        ..b = (p.b * v).round().clamp(0, 255);
    }
    return out;
  }

  img.Image _applyGrain(img.Image src, double amount) {
    final out = img.Image.from(src);
    final rng = math.Random(42);
    final amp = (amount * 30).round();
    for (final p in out) {
      final n = rng.nextInt(amp * 2 + 1) - amp;
      p
        ..r = (p.r + n).clamp(0, 255)
        ..g = (p.g + n).clamp(0, 255)
        ..b = (p.b + n).clamp(0, 255);
    }
    return out;
  }

  img.Image _applyFade(img.Image src, double amount) {
    final out = img.Image.from(src);
    final lift = (amount * 50).round();
    for (final p in out) {
      p
        ..r = (p.r + lift).clamp(0, 255)
        ..g = (p.g + lift).clamp(0, 255)
        ..b = (p.b + lift).clamp(0, 255);
    }
    return out;
  }

  img.Image _blend(img.Image a, img.Image b, double t) {
    assert(a.width == b.width && a.height == b.height);
    final out = img.Image.from(a);
    for (final p in out) {
      final pa = a.getPixel(p.x, p.y);
      final pb = b.getPixel(p.x, p.y);
      p
        ..r = (pa.r * (1 - t) + pb.r * t).round().clamp(0, 255)
        ..g = (pa.g * (1 - t) + pb.g * t).round().clamp(0, 255)
        ..b = (pa.b * (1 - t) + pb.b * t).round().clamp(0, 255);
    }
    return out;
  }

  void _applyFilter(img.Image image, String key) {
    switch (key) {
      case 'grayscale':
        img.grayscale(image);
        break;
      case 'sepia':
        img.sepia(image);
        break;
      case 'invert':
        img.invert(image);
        break;
      case 'noir':
        img.grayscale(image);
        img.adjustColor(image, contrast: 1.4, brightness: 0.95);
        break;
      case 'mono':
        img.grayscale(image);
        img.adjustColor(image, contrast: 1.15);
        break;
      case 'chrome':
        img.adjustColor(image, contrast: 1.35, saturation: 1.2);
        break;
      case 'vivid':
        img.adjustColor(image, saturation: 1.5, contrast: 1.2);
        break;
      case 'dramatic':
        img.adjustColor(image, contrast: 1.5, saturation: 0.9);
        break;
      case 'vintage':
        img.sepia(image);
        img.adjustColor(image, saturation: 0.85, contrast: 0.95);
        break;
      case 'cool':
        img.adjustColor(image, saturation: 1.15);
        _shiftHue(image, -20);
        break;
      case 'warm':
        img.adjustColor(image, saturation: 1.15);
        _shiftHue(image, 20);
        break;
      case 'cinematic':
        img.adjustColor(image, contrast: 1.2, saturation: 0.85);
        _applyToneCurveInline(image, shadows: 0.2, highlights: -0.2);
        break;
      case 'matte':
        img.adjustColor(image, saturation: 0.8, contrast: 0.9);
        _applyToneCurveInline(image, blacks: 0.3, whites: -0.1);
        break;
      case 'fade-film':
        _applyToneCurveInline(image, blacks: 0.4);
        img.adjustColor(image, saturation: 0.9, contrast: 0.95);
        break;
      case 'process':
        img.adjustColor(image, contrast: 1.3, saturation: 1.4);
        break;
      case 'cyberpunk':
        img.adjustColor(image, contrast: 1.3, saturation: 1.4);
        _shiftHue(image, 15);
        break;
    }
  }

  void _shiftHue(img.Image image, double degrees) {
    final rad = degrees * math.pi / 180.0;
    final cosH = math.cos(rad);
    final sinH = math.sin(rad);
    for (final p in image) {
      final r = p.r.toDouble();
      final g = p.g.toDouble();
      final b = p.b.toDouble();
      final y = 0.299 * r + 0.587 * g + 0.114 * b;
      final u = -0.168736 * r - 0.331264 * g + 0.5 * b;
      final v = 0.5 * r - 0.418688 * g - 0.081312 * b;
      final u2 = u * cosH - v * sinH;
      final v2 = u * sinH + v * cosH;
      p
        ..r = (y + 1.402 * v2).clamp(0, 255).toInt()
        ..g = (y - 0.344136 * u2 - 0.714136 * v2).clamp(0, 255).toInt()
        ..b = (y + 1.772 * u2).clamp(0, 255).toInt();
    }
  }

  void _applyToneCurveInline(
    img.Image image, {
    double shadows = 0,
    double highlights = 0,
    double blacks = 0,
    double whites = 0,
  }) {
    final whiteCut = whites * -16.0;
    final blackLift = blacks * 16.0;
    for (final p in image) {
      final l = (0.299 * p.r + 0.587 * p.g + 0.114 * p.b) / 255.0;
      final sg = 1.0 + shadows * (1.0 - l).clamp(0.0, 1.0);
      final hg = 1.0 + highlights * l.clamp(0.0, 1.0);
      p
        ..r = (p.r * sg * hg + blackLift + whiteCut).clamp(0, 255).toInt()
        ..g = (p.g * sg * hg + blackLift + whiteCut).clamp(0, 255).toInt()
        ..b = (p.b * sg * hg + blackLift + whiteCut).clamp(0, 255).toInt();
    }
  }

  // === Crop helpers ===

  double? _aspectRatio(String key) {
    switch (key) {
      case '1:1':
        return 1.0;
      case '4:3':
        return 4 / 3;
      case '3:4':
        return 3 / 4;
      case '16:9':
        return 16 / 9;
      case '9:16':
        return 9 / 16;
      case '3:2':
        return 3 / 2;
      case '2:3':
        return 2 / 3;
      default:
        return null;
    }
  }

  Rect _constrainToAspect(Rect r, double aspect) {
    final cx = r.center.dx;
    final cy = r.center.dy;
    double w = r.width;
    double h = r.height;
    if (w / h > aspect) {
      w = h * aspect;
    } else {
      h = w / aspect;
    }
    final left = (cx - w / 2).clamp(0.0, 1.0 - w);
    final top = (cy - h / 2).clamp(0.0, 1.0 - h);
    return Rect.fromLTWH(left, top, w, h);
  }
}

class _EditScreenState extends _EditorBase {
  void _onAspectChange(String aspect) {
    setState(() {
      _aspect = aspect;
      if (aspect != 'free') {
        final ratio = _aspectRatio(aspect);
        if (ratio != null) {
          _cropRect = _constrainToAspect(
            const Rect.fromLTWH(0, 0, 1, 1),
            ratio / _sourceRatio,
          );
        }
      }
    });
    _scheduleRebuild();
  }

  void _rotate() {
    setState(() => _rotationTurns = (_rotationTurns + 1) % 4);
    _scheduleRebuild();
  }

  void _rotateCCW() {
    setState(() => _rotationTurns = (_rotationTurns + 3) % 4);
    _scheduleRebuild();
  }

  void _flip(String axis) {
    setState(() {
      if (axis == 'h') {
        _flipH = !_flipH;
      } else {
        _flipV = !_flipV;
      }
    });
    _scheduleRebuild();
  }

  void _resetAll() {
    setState(() {
      _filter = 'none';
      _filterStrength = 1.0;
      _brightness = 0.0;
      _contrast = 0.0;
      _exposure = 0.0;
      _highlights = 0.0;
      _shadows = 0.0;
      _whites = 0.0;
      _blacks = 0.0;
      _saturation = 0.0;
      _vibrance = 0.0;
      _hue = 0.0;
      _temperature = 0.0;
      _tint = 0.0;
      _gamma = 1.0;
      _sharpen = 0.0;
      _blur = 0.0;
      _vignette = 0.0;
      _grain = 0.0;
      _fade = 0.0;
      _rotationTurns = 0;
      _flipH = false;
      _flipV = false;
      _aspect = 'free';
      _cropRect = const Rect.fromLTWH(0, 0, 1, 1);
      _autoEnhanced = false;
    });
    _scheduleRebuild();
  }

  Future<void> _save() async {
    if (_isSaving || _originalBytes == null) return;
    _debounce?.cancel();
    _editing = false;
    setState(() => _isSaving = true);
    try {
      // Preview output is intentionally bounded for smooth editing. Re-run
      // the exact current settings against the original only when saving.
      final output = await _runPipeline(_originalBytes!);
      if (!mounted) return;
      final baseName = widget.media.name;
      final dot = baseName.lastIndexOf('.');
      final stem = dot > 0 ? baseName.substring(0, dot) : baseName;
      final filename =
          '${stem}_edited_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final newAsset = await PhotoManager.editor.saveImage(
        output,
        filename: filename,
        title: filename,
      );
      ThumbnailCache.instance.invalidate(newAsset.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: GlassColors.backgroundCard,
          content: Text(
            'Saved as ${newAsset.title ?? filename}',
            style: GlassTextStyles.bodySmall.copyWith(
              color: GlassColors.textPrimary,
            ),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
      // Refresh the gallery so the new image shows up everywhere.
      context.read<GalleryProvider>().refresh();
      Navigator.pop(context, newAsset);
    } catch (e) {
      debugPrint('Save error: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: GlassColors.backgroundCard,
          content: Text(
            'Failed to save: $e',
            style: GlassTextStyles.bodySmall.copyWith(
              color: GlassColors.accentPink,
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
        if (ModalRoute.isCurrentOf(context) == true) _scheduleRebuild(record: false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeSettings>().currentTheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth > 540
            ? 540.0
            : constraints.maxWidth;
        return Center(
          child: SizedBox(
            width: maxWidth,
            child: Scaffold(
              backgroundColor: Colors.transparent,
              body: AbsorbPointer(
                absorbing: _isSaving,
                child: SafeArea(
                  child: Column(
                    children: [
                      _buildHeader(theme),
                      _buildTabBar(theme),
                      Expanded(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                          child: Column(
                            children: [
                              _buildPreview(theme),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  IconButton(
                                    tooltip: 'Undo edit',
                                    onPressed: _undo.isEmpty
                                        ? null
                                        : () => _restore(_undo, _redo),
                                    icon: const Icon(Icons.undo),
                                  ),
                                  IconButton(
                                    tooltip: 'Redo edit',
                                    onPressed: _redo.isEmpty
                                        ? null
                                        : () => _restore(_redo, _undo),
                                    icon: const Icon(Icons.redo),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              _buildToolPanel(theme),
                              const SizedBox(height: 14),
                              _buildSaveButton(theme),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(ZenithThemeColors theme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Icon(
              LucideIcons.arrowLeft,
              size: 20,
              color: theme.secondary,
            ),
          ),
          const SizedBox(width: 12),
          Icon(LucideIcons.slidersHorizontal, size: 20, color: theme.secondary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'EDIT',
              style: GlassTextStyles.titleSmall.copyWith(
                color: theme.secondary,
                letterSpacing: 1.5,
                fontSize: 15,
              ),
            ),
          ),
          GestureDetector(
            onTap: _autoEnhance,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              margin: const EdgeInsets.only(right: 6),
              decoration: BoxDecoration(
                color: _autoEnhanced
                    ? theme.primary.withValues(alpha: 0.3)
                    : GlassColors.glassWhite,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _autoEnhanced
                      ? theme.primary
                      : GlassColors.glassBorder,
                  width: 0.5,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.sparkles, size: 12, color: theme.secondary),
                  const SizedBox(width: 4),
                  Text(
                    'AUTO',
                    style: GlassTextStyles.labelSmall.copyWith(
                      color: theme.secondary,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ),
          GestureDetector(
            onTap: _resetAll,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: GlassColors.glassWhite,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: GlassColors.glassBorder, width: 0.5),
              ),
              child: Text(
                'RESET',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: theme.secondary,
                  fontSize: 10,
                ),
              ),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.1);
  }

  Widget _buildTabBar(ZenithThemeColors theme) {
    final entries = <_TabEntry>[
      _TabEntry(_EditTab.filters, LucideIcons.sparkles, 'FILTERS'),
      _TabEntry(_EditTab.adjust, LucideIcons.sun, 'LIGHT'),
      _TabEntry(_EditTab.color, LucideIcons.palette, 'COLOR'),
      _TabEntry(_EditTab.detail, LucideIcons.zap, 'DETAIL'),
      _TabEntry(_EditTab.transform, LucideIcons.rotateCw, 'TRANSFORM'),
      _TabEntry(_EditTab.crop, LucideIcons.crop, 'CROP'),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: SizedBox(
        height: 64,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: entries.length,
          separatorBuilder: (_, _) => const SizedBox(width: 6),
          itemBuilder: (_, i) {
            final entry = entries[i];
            final selected = entry.tab == _activeTab;
            return GestureDetector(
              onTap: () => setState(() => _activeTab = entry.tab),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 72,
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: selected
                      ? theme.primary.withValues(alpha: 0.18)
                      : GlassColors.glassWhite,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: selected ? theme.primary : GlassColors.glassBorder,
                    width: selected ? 1.2 : 0.5,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      entry.icon,
                      size: 18,
                      color: selected ? theme.secondary : GlassColors.textMuted,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      entry.label,
                      style: GlassTextStyles.labelSmall.copyWith(
                        color: selected
                            ? theme.secondary
                            : GlassColors.textMuted,
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPreview(ZenithThemeColors theme) {
    return GlassContainer(
      padding: EdgeInsets.zero,
      borderRadius: 16,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: 300,
          width: double.infinity,
          color: Colors.black,
          alignment: Alignment.center,
          child: _isLoading
              ? CircularProgressIndicator(
                  color: theme.secondary,
                  strokeWidth: 1.5,
                )
              : _processedBytes == null
              ? const Icon(
                  LucideIcons.imageOff,
                  color: GlassColors.textMuted,
                  size: 32,
                )
              : Stack(
                  fit: StackFit.expand,
                  alignment: Alignment.center,
                  children: [
                    if (_activeTab == _EditTab.crop)
                      Center(
                        child: AspectRatio(
                          aspectRatio: _sourceRatio,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.memory(_previewBytes!, fit: BoxFit.contain),
                              _CropOverlay(
                                cropRect: _cropRect,
                                onChanged: (rect) {
                                  setState(() {
                                    _cropRect = _constrainToAspect(
                                      rect,
                                      (_aspectRatio(_aspect) ??
                                              (_sourceRatio *
                                                  rect.width /
                                                  math.max(
                                                    rect.height,
                                                    0.0001,
                                                  ))) /
                                          _sourceRatio,
                                    );
                                  });
                                  _scheduleRebuild();
                                },
                                color: theme.secondary,
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      Image.memory(
                        _processedBytes!,
                        fit: BoxFit.contain,
                        gaplessPlayback: true,
                        filterQuality: FilterQuality.medium,
                      ),
                    if (_isProcessing)
                      Positioned(
                        right: 10,
                        top: 10,
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            color: theme.secondary,
                            strokeWidth: 1.4,
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ),
    ).animate().fadeIn(delay: 100.ms).slideY(begin: 0.05);
  }

  Widget _buildToolPanel(ZenithThemeColors theme) {
    switch (_activeTab) {
      case _EditTab.filters:
        return _buildFilters(theme);
      case _EditTab.adjust:
        return _buildAdjustments(theme);
      case _EditTab.color:
        return _buildColor(theme);
      case _EditTab.detail:
        return _buildDetail(theme);
      case _EditTab.transform:
        return _buildTransform(theme);
      case _EditTab.crop:
        return _buildCrop(theme);
    }
  }

  static const _filterEntries = <_FilterDef>[
    _FilterDef('none', 'Original'),
    _FilterDef('vivid', 'Vivid'),
    _FilterDef('chrome', 'Chrome'),
    _FilterDef('process', 'Process'),
    _FilterDef('dramatic', 'Drama'),
    _FilterDef('cinematic', 'Cinema'),
    _FilterDef('matte', 'Matte'),
    _FilterDef('fade-film', 'Fade'),
    _FilterDef('vintage', 'Vintage'),
    _FilterDef('cool', 'Cool'),
    _FilterDef('warm', 'Warm'),
    _FilterDef('cyberpunk', 'Cyber'),
    _FilterDef('mono', 'Mono'),
    _FilterDef('noir', 'Noir'),
    _FilterDef('sepia', 'Sepia'),
    _FilterDef('grayscale', 'B&W'),
    _FilterDef('invert', 'Invert'),
  ];

  Widget _buildFilters(ZenithThemeColors theme) {
    return GlassContainer(
      padding: const EdgeInsets.all(12),
      borderRadius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'FILTERS',
                style: GlassTextStyles.labelSmall.copyWith(
                  color: theme.secondary,
                  letterSpacing: 1.2,
                  fontSize: 10,
                ),
              ),
              const Spacer(),
              if (_filter != 'none')
                Text(
                  'INTENSITY ${(_filterStrength * 100).round()}%',
                  style: GlassTextStyles.labelSmall.copyWith(
                    color: GlassColors.textMuted,
                    fontSize: 9,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 90,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _filterEntries.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, i) {
                final f = _filterEntries[i];
                final isSelected = _filter == f.key;
                return GestureDetector(
                  onTap: () {
                    setState(() => _filter = f.key);
                    _scheduleRebuild();
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected
                                ? theme.primary
                                : GlassColors.glassBorder,
                            width: isSelected ? 2 : 0.5,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(9),
                          child: _previewBytes == null
                              ? Container(color: GlassColors.backgroundCard)
                              : ColorFiltered(
                                  colorFilter: _previewFilterFor(f.key),
                                  child: Image.memory(
                                    _previewBytes!,
                                    fit: BoxFit.cover,
                                    gaplessPlayback: true,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        f.label,
                        style: GlassTextStyles.bodySmall.copyWith(
                          fontSize: 9,
                          color: isSelected
                              ? theme.secondary
                              : GlassColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          if (_filter != 'none') ...[
            const SizedBox(height: 8),
            _slider(
              LucideIcons.droplet,
              'Intensity',
              _filterStrength,
              0.0,
              1.0,
              theme,
              (v) {
                setState(() => _filterStrength = v);
                _scheduleRebuild();
              },
              neutral: 1.0,
              displayAsPercent: true,
            ),
          ],
        ],
      ),
    ).animate().fadeIn(delay: 150.ms).slideY(begin: 0.05);
  }

  Widget _buildAdjustments(ZenithThemeColors theme) {
    return GlassContainer(
      padding: const EdgeInsets.all(16),
      borderRadius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'LIGHT',
            style: GlassTextStyles.labelSmall.copyWith(
              color: theme.secondary,
              letterSpacing: 1.2,
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 12),
          _slider(LucideIcons.sun, 'Brightness', _brightness, -1, 1, theme, (
            v,
          ) {
            setState(() => _brightness = v);
            _scheduleRebuild();
          }),
          _slider(LucideIcons.contrast, 'Contrast', _contrast, -1, 1, theme, (
            v,
          ) {
            setState(() => _contrast = v);
            _scheduleRebuild();
          }),
          _slider(LucideIcons.camera, 'Exposure', _exposure, -2, 2, theme, (v) {
            setState(() => _exposure = v);
            _scheduleRebuild();
          }, unit: ' EV'),
          _slider(
            LucideIcons.sunrise,
            'Highlights',
            _highlights,
            -1,
            1,
            theme,
            (v) {
              setState(() => _highlights = v);
              _scheduleRebuild();
            },
          ),
          _slider(LucideIcons.cloud, 'Shadows', _shadows, -1, 1, theme, (v) {
            setState(() => _shadows = v);
            _scheduleRebuild();
          }),
          _slider(LucideIcons.circleDot, 'Whites', _whites, -1, 1, theme, (v) {
            setState(() => _whites = v);
            _scheduleRebuild();
          }),
          _slider(LucideIcons.square, 'Blacks', _blacks, -1, 1, theme, (v) {
            setState(() => _blacks = v);
            _scheduleRebuild();
          }),
          _slider(LucideIcons.activity, 'Gamma', _gamma, 0.3, 2.5, theme, (v) {
            setState(() => _gamma = v);
            _scheduleRebuild();
          }, neutral: 1.0),
        ],
      ),
    ).animate().fadeIn(delay: 150.ms).slideY(begin: 0.05);
  }

  Widget _buildColor(ZenithThemeColors theme) {
    return GlassContainer(
      padding: const EdgeInsets.all(16),
      borderRadius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'COLOR',
            style: GlassTextStyles.labelSmall.copyWith(
              color: theme.secondary,
              letterSpacing: 1.2,
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 12),
          _slider(
            LucideIcons.droplet,
            'Saturation',
            _saturation,
            -1,
            1,
            theme,
            (v) {
              setState(() => _saturation = v);
              _scheduleRebuild();
            },
          ),
          _slider(LucideIcons.heart, 'Vibrance', _vibrance, -1, 1, theme, (v) {
            setState(() => _vibrance = v);
            _scheduleRebuild();
          }),
          _slider(LucideIcons.refreshCw, 'Hue', _hue, -180, 180, theme, (v) {
            setState(() => _hue = v);
            _scheduleRebuild();
          }, unit: '°'),
          _slider(
            LucideIcons.thermometer,
            'Temperature',
            _temperature,
            -1,
            1,
            theme,
            (v) {
              setState(() => _temperature = v);
              _scheduleRebuild();
            },
          ),
          _slider(LucideIcons.lasso, 'Tint', _tint, -1, 1, theme, (v) {
            setState(() => _tint = v);
            _scheduleRebuild();
          }),
        ],
      ),
    ).animate().fadeIn(delay: 150.ms).slideY(begin: 0.05);
  }

  Widget _buildDetail(ZenithThemeColors theme) {
    return GlassContainer(
      padding: const EdgeInsets.all(16),
      borderRadius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DETAIL & EFFECTS',
            style: GlassTextStyles.labelSmall.copyWith(
              color: theme.secondary,
              letterSpacing: 1.2,
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 12),
          _slider(LucideIcons.zap, 'Sharpen', _sharpen, 0, 1, theme, (v) {
            setState(() => _sharpen = v);
            _scheduleRebuild();
          }),
          _slider(LucideIcons.wind, 'Blur', _blur, 0, 1, theme, (v) {
            setState(() => _blur = v);
            _scheduleRebuild();
          }),
          _slider(LucideIcons.circle, 'Vignette', _vignette, 0, 1, theme, (v) {
            setState(() => _vignette = v);
            _scheduleRebuild();
          }),
          _slider(
            LucideIcons.alignVerticalDistributeCenter,
            'Grain',
            _grain,
            0,
            1,
            theme,
            (v) {
              setState(() => _grain = v);
              _scheduleRebuild();
            },
          ),
          _slider(LucideIcons.arrowDown, 'Fade', _fade, 0, 1, theme, (v) {
            setState(() => _fade = v);
            _scheduleRebuild();
          }),
        ],
      ),
    ).animate().fadeIn(delay: 150.ms).slideY(begin: 0.05);
  }

  Widget _slider(
    IconData icon,
    String label,
    double value,
    double min,
    double max,
    ZenithThemeColors theme,
    ValueChanged<double> onChanged, {
    double neutral = 0.0,
    String unit = '',
    bool displayAsPercent = false,
  }) {
    final displayValue = displayAsPercent
        ? '${(value * 100).round()}%'
        : '${value.toStringAsFixed(value.abs() < 10 ? 2 : 1)}$unit';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(icon, size: 14, color: GlassColors.textMuted),
          const SizedBox(width: 8),
          SizedBox(
            width: 78,
            child: Text(
              label,
              style: GlassTextStyles.bodySmall.copyWith(fontSize: 11),
            ),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderThemeData(
                trackHeight: 2,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                activeTrackColor: theme.primary,
                inactiveTrackColor: GlassColors.glassBorder,
                thumbColor: theme.secondary,
                overlayColor: theme.primary.withValues(alpha: 0.2),
              ),
              child: Slider(
                value: value.clamp(min, max),
                min: min,
                max: max,
                onChanged: onChanged,
              ),
            ),
          ),
          SizedBox(
            width: 50,
            child: Text(
              displayValue,
              style: GlassTextStyles.bodySmall.copyWith(
                fontSize: 10,
                color: theme.secondary,
              ),
              textAlign: TextAlign.right,
            ),
          ),
          GestureDetector(
            onTap: () => onChanged(neutral),
            child: const Padding(
              padding: EdgeInsets.only(left: 4),
              child: Icon(
                LucideIcons.rotateCcw,
                size: 12,
                color: GlassColors.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransform(ZenithThemeColors theme) {
    return GlassContainer(
      padding: const EdgeInsets.all(16),
      borderRadius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'TRANSFORM',
            style: GlassTextStyles.labelSmall.copyWith(
              color: theme.secondary,
              letterSpacing: 1.2,
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _transformBtn(
                LucideIcons.rotateCcw,
                'Rotate L',
                theme,
                _rotateCCW,
              ),
              _transformBtn(LucideIcons.rotateCw, 'Rotate R', theme, _rotate),
              _transformBtn(
                LucideIcons.flipHorizontal,
                'Flip H',
                theme,
                () => _flip('h'),
              ),
              _transformBtn(
                LucideIcons.flipVertical,
                'Flip V',
                theme,
                () => _flip('v'),
              ),
            ],
          ),
          if (_rotationTurns != 0 || _flipH || _flipV) ...[
            const SizedBox(height: 10),
            Text(
              'Rotated ${_rotationTurns * 90}°'
              '${_flipH ? " · flipped H" : ""}'
              '${_flipV ? " · flipped V" : ""}',
              style: GlassTextStyles.bodySmall.copyWith(fontSize: 10),
            ),
          ],
        ],
      ),
    ).animate().fadeIn(delay: 150.ms).slideY(begin: 0.05);
  }

  Widget _buildCrop(ZenithThemeColors theme) {
    final aspects = ['free', '1:1', '4:3', '3:4', '16:9', '9:16', '3:2', '2:3'];
    return GlassContainer(
      padding: const EdgeInsets.all(16),
      borderRadius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ASPECT RATIO',
            style: GlassTextStyles.labelSmall.copyWith(
              color: theme.secondary,
              letterSpacing: 1.2,
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: aspects.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final a = aspects[i];
                final selected = _aspect == a;
                return GestureDetector(
                  onTap: () => _onAspectChange(a),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? theme.primary.withValues(alpha: 0.2)
                          : GlassColors.glassWhite,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: selected
                            ? theme.primary
                            : GlassColors.glassBorder,
                        width: selected ? 1.2 : 0.5,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        a.toUpperCase(),
                        style: GlassTextStyles.bodySmall.copyWith(
                          fontSize: 11,
                          color: selected
                              ? theme.secondary
                              : GlassColors.textMuted,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(
                LucideIcons.info,
                size: 12,
                color: GlassColors.textMuted,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Drag the corners in the preview to set your crop region.',
                  style: GlassTextStyles.bodySmall.copyWith(fontSize: 10),
                ),
              ),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(delay: 150.ms).slideY(begin: 0.05);
  }

  Widget _transformBtn(
    IconData icon,
    String label,
    ZenithThemeColors theme,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: GlassColors.glassWhite,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: GlassColors.glassBorder, width: 0.5),
            ),
            child: Icon(icon, size: 20, color: theme.secondary),
          ),
          const SizedBox(height: 6),
          Text(label, style: GlassTextStyles.bodySmall.copyWith(fontSize: 9)),
        ],
      ),
    );
  }

  Widget _buildSaveButton(ZenithThemeColors theme) {
    return SizedBox(
      width: double.infinity,
      child: GestureDetector(
        onTap: _isSaving || _isLoading || _originalBytes == null ? null : _save,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            gradient:
                theme.gradientPrimaryToSecondary() ??
                LinearGradient(colors: [theme.primary, theme.tertiary]),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: theme.primary.withValues(alpha: 0.3),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Center(
            child: _isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 1.6,
                    ),
                  )
                : Text(
                    'APPLY & SAVE',
                    style: GlassTextStyles.labelLarge.copyWith(
                      color: Colors.white,
                      letterSpacing: 1.2,
                    ),
                  ),
          ),
        ),
      ),
    ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.1);
  }

  ColorFilter _previewFilterFor(String key) {
    switch (key) {
      case 'grayscale':
        return const ColorFilter.matrix(<double>[
          0.2126,
          0.7152,
          0.0722,
          0,
          0,
          0.2126,
          0.7152,
          0.0722,
          0,
          0,
          0.2126,
          0.7152,
          0.0722,
          0,
          0,
          0,
          0,
          0,
          1,
          0,
        ]);
      case 'sepia':
        return const ColorFilter.matrix(<double>[
          0.393,
          0.769,
          0.189,
          0,
          0,
          0.349,
          0.686,
          0.168,
          0,
          0,
          0.272,
          0.534,
          0.131,
          0,
          0,
          0,
          0,
          0,
          1,
          0,
        ]);
      case 'invert':
        return const ColorFilter.matrix(<double>[
          -1,
          0,
          0,
          0,
          255,
          0,
          -1,
          0,
          0,
          255,
          0,
          0,
          -1,
          0,
          255,
          0,
          0,
          0,
          1,
          0,
        ]);
      case 'noir':
        return const ColorFilter.matrix(<double>[
          0.2126,
          0.7152,
          0.0722,
          0,
          0,
          0.2126,
          0.7152,
          0.0722,
          0,
          0,
          0.2126,
          0.7152,
          0.0722,
          0,
          0,
          0,
          0,
          0,
          1,
          0,
        ]);
      default:
        return const ColorFilter.mode(Colors.transparent, BlendMode.multiply);
    }
  }
}

class _TabEntry {
  final _EditTab tab;
  final IconData icon;
  final String label;
  _TabEntry(this.tab, this.icon, this.label);
}

class _CropOverlay extends StatelessWidget {
  final Rect cropRect;
  final ValueChanged<Rect> onChanged;
  final Color color;

  const _CropOverlay({
    required this.cropRect,
    required this.onChanged,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onPanUpdate: (details) {
                  final dx = details.delta.dx / constraints.maxWidth;
                  final dy = details.delta.dy / constraints.maxHeight;
                  final next = Rect.fromLTWH(
                    (cropRect.left + dx).clamp(0.0, 1.0 - cropRect.width),
                    (cropRect.top + dy).clamp(0.0, 1.0 - cropRect.height),
                    cropRect.width,
                    cropRect.height,
                  );
                  onChanged(next);
                },
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _CropPainter(rect: cropRect, color: color),
                ),
              ),
            ),
            _handle(const Offset(-1, -1), constraints),
            _handle(const Offset(1, -1), constraints),
            _handle(const Offset(-1, 1), constraints),
            _handle(const Offset(1, 1), constraints),
          ],
        );
      },
    );
  }

  Widget _handle(Offset dir, BoxConstraints constraints) {
    final isLeft = dir.dx < 0;
    final isTop = dir.dy < 0;
    return Positioned(
      left:
          ((isLeft ? cropRect.left : cropRect.right) * constraints.maxWidth -
                  20)
              .clamp(0.0, math.max(0.0, constraints.maxWidth - 40)),
      top:
          ((isTop ? cropRect.top : cropRect.bottom) * constraints.maxHeight -
                  20)
              .clamp(0.0, math.max(0.0, constraints.maxHeight - 40)),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanUpdate: (details) {
          final dx = details.delta.dx / constraints.maxWidth;
          final dy = details.delta.dy / constraints.maxHeight;
          final minWidth = math.min(0.05, cropRect.width);
          final minHeight = math.min(0.05, cropRect.height);
          double newLeft = cropRect.left;
          double newTop = cropRect.top;
          double newRight = cropRect.right;
          double newBottom = cropRect.bottom;
          if (isLeft) {
            newLeft = (cropRect.left + dx).clamp(0.0, cropRect.right - minWidth);
          } else {
            newRight = (cropRect.right + dx).clamp(cropRect.left + minWidth, 1.0);
          }
          if (isTop) {
            newTop = (cropRect.top + dy).clamp(0.0, cropRect.bottom - minHeight);
          } else {
            newBottom = (cropRect.bottom + dy).clamp(cropRect.top + minHeight, 1.0);
          }
          onChanged(Rect.fromLTRB(newLeft, newTop, newRight, newBottom));
        },
        child: Container(
          width: 22,
          height: 22,
          margin: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 6),
            ],
          ),
        ),
      ),
    );
  }
}

class _CropPainter extends CustomPainter {
  final Rect rect; // normalized
  final Color color;
  _CropPainter({required this.rect, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.black.withValues(alpha: 0.55);
    final crop = Rect.fromLTWH(
      rect.left * size.width,
      rect.top * size.height,
      rect.width * size.width,
      rect.height * size.height,
    );
    final full = Path()..addRect(Offset.zero & size);
    final cut = Path()
      ..addRRect(RRect.fromRectAndRadius(crop, const Radius.circular(2)))
      ..close();
    final mask = Path.combine(PathOperation.difference, full, cut);
    canvas.drawPath(mask, paint);

    final border = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(crop, const Radius.circular(2)),
      border,
    );

    final grid = Paint()
      ..color = color.withValues(alpha: 0.5)
      ..strokeWidth = 0.6;
    for (int i = 1; i < 3; i++) {
      final dx = crop.left + crop.width * i / 3;
      canvas.drawLine(Offset(dx, crop.top), Offset(dx, crop.bottom), grid);
      final dy = crop.top + crop.height * i / 3;
      canvas.drawLine(Offset(crop.left, dy), Offset(crop.right, dy), grid);
    }
  }

  @override
  bool shouldRepaint(covariant _CropPainter oldDelegate) =>
      oldDelegate.rect != rect || oldDelegate.color != color;
}
