import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../models/app_settings.dart';

/// Spectrum engine that generates smooth, "spectrum-like" bar values.
///
/// The visual output is a procedural generation (no live PCM data is available
/// through `media_kit`/libmpv from Dart), but the engine now exposes:
///   * [pushFftSample] - call this whenever real FFT samples are available
///     (from a future audio_flux/flutter_soloud integration) to override the
///     procedural output with real spectrum data.
///   * 5 draw styles - bars, mirror, wave, dots, particles.
///   * Sensitivity setting that scales the engine output (clamped 0.1..3.0).
///   * Smooth inter-frame transitions with attack/decay envelope.
class SpectrumEngine extends ChangeNotifier {
  SpectrumEngine({int barCount = 64, SpectrumStyle style = SpectrumStyle.bars})
    : _barCount = barCount,
      _style = style {
    _allocate();
  }

  late List<double> _amplitudes;
  late List<double> _targets;
  late List<double> _baseLevels;
  late List<double> _bandPhases;
  late List<double> _bandFreqs;
  late List<double> _decayRates;
  late List<double> _logWeights;
  late List<double> _prevTargets;
  late List<double> _peaks;
  late List<double> _peakVelocities;

  /// Last amplitudes in [0,1] - real FFT data if [pushFftSample] was called,
  /// otherwise procedurally generated.
  final List<double> _fftBuffer = List<double>.filled(160, 0.04);
  bool _hasRealFft = false;

  math.Random _rng = math.Random(0);
  int _barCount;
  SpectrumStyle _style;
  double _smoothing = 0.78;
  double _sensitivity = 1.0;
  double _bitrateGain = 1.0;
  bool _active = false;
  double _activityLevel = 0.0;
  double _clock = 0.0;
  Duration _position = Duration.zero;
  String _seedKey = 'idle';
  int _audioBitrate = 0;

  double _tempoFactor = 1.0;
  double _chaos = 0.45;
  double _kickPhase = 0;
  double _highEnergy = 0.6;
  double _bassPower = 0.5;
  double _midPresence = 0.5;
  double _trebleSparkle = 0.5;
  double _songWeight = 0.5;
  int _signatureStyle = 0;

  int get barCount => _barCount;
  SpectrumStyle get style => _style;
  List<double> get amplitudes => _amplitudes;
  List<double> get baseLevels => List<double>.unmodifiable(_baseLevels);
  List<double> get logWeights => List<double>.unmodifiable(_logWeights);
  List<double> get peaks => List<double>.unmodifiable(_peaks);
  bool get hasRealFft => _hasRealFft;
  double get sensitivity => _sensitivity;
  double get smoothing => _smoothing;
  bool get needsAnimation => _active || _activityLevel > 0.001 || _hasRealFft;

  set barCount(int value) {
    final clamped = value.clamp(4, 160);
    if (clamped == _barCount) return;
    _barCount = clamped;
    _allocate();
    _reseed();
    notifyListeners();
  }

  set style(SpectrumStyle value) {
    if (value == _style) return;
    _style = value;
    notifyListeners();
  }

  set smoothing(double value) => _smoothing = value.clamp(0.0, 0.98);
  set sensitivity(double value) => _sensitivity = value.clamp(0.1, 3.0);

  /// Feed real FFT magnitudes to the engine. [fft] is the per-bin magnitude
  /// (any length, will be mapped to [_barCount] via linear interpolation).
  /// The values should be in the [0,1] range; values outside are clamped.
  void pushFftSample(List<double> fft) {
    if (fft.isEmpty) {
      _hasRealFft = false;
      return;
    }
    final n = math.min(fft.length, _fftBuffer.length);
    for (int i = 0; i < n; i++) {
      _fftBuffer[i] = fft[i].clamp(0.0, 1.0);
    }
    _hasRealFft = true;
  }

  void clearFft() {
    _hasRealFft = false;
    for (int i = 0; i < _fftBuffer.length; i++) {
      _fftBuffer[i] = 0;
    }
    if (!_active && _activityLevel <= 0.001) notifyListeners();
  }

  void setActive(bool active, {String? seedKey, int? audioBitrate}) {
    _active = active;
    final seedChanged = seedKey != null && seedKey != _seedKey;
    if (seedChanged) {
      _seedKey = seedKey;
      if (audioBitrate != null) _audioBitrate = audioBitrate;
      _reseed();
      _hasRealFft = false;
    } else if (audioBitrate != null && audioBitrate != _audioBitrate) {
      _audioBitrate = audioBitrate;
      _applyBitrate();
    }
  }

  void setPosition(Duration position) => _position = position;

  void _allocate() {
    _amplitudes = List<double>.filled(_barCount, 0.04);
    _targets = List<double>.filled(_barCount, 0.04);
    _prevTargets = List<double>.filled(_barCount, 0.04);
    _baseLevels = List<double>.filled(_barCount, 0.20);
    _bandPhases = List<double>.filled(_barCount, 0);
    _bandFreqs = List<double>.filled(_barCount, 1);
    _decayRates = List<double>.filled(_barCount, 0.95);
    _logWeights = List<double>.filled(_barCount, 1.0);
    _peaks = List<double>.filled(_barCount, 0.04);
    _peakVelocities = List<double>.filled(_barCount, 0);
    _computeLogWeights();
  }

  void _computeLogWeights() {
    for (int i = 0; i < _barCount; i++) {
      final t = i / math.max(1, _barCount - 1);
      _logWeights[i] = 1.0 - 0.65 * t;
    }
  }

  void _applyBitrate() {
    if (_audioBitrate > 0) {
      final brNorm = ((_audioBitrate - 64000) / (320000 - 64000)).clamp(
        0.0,
        1.0,
      );
      _bitrateGain = 0.85 + brNorm * 0.4;
    } else {
      _bitrateGain = 1.0;
    }
  }

  void _reseed() {
    int h = 5381;
    for (int i = 0; i < _seedKey.length; i++) {
      h = ((h * 33) ^ _seedKey.codeUnitAt(i)) & 0x7fffffff;
    }
    final seed = h == 0 ? 1 : h;
    _rng = math.Random(seed);

    _signatureStyle = _rng.nextInt(7);
    _tempoFactor = 0.55 + _rng.nextDouble() * 1.1;
    _chaos = 0.15 + _rng.nextDouble() * 0.60;
    _kickPhase = _rng.nextDouble() * math.pi * 2;
    _highEnergy = 0.10 + _rng.nextDouble() * 0.75;
    _songWeight = 0.25 + _rng.nextDouble() * 0.75;

    switch (_signatureStyle) {
      case 0:
        _bassPower = 0.6 + _rng.nextDouble() * 0.35;
        _midPresence = 0.2 + _rng.nextDouble() * 0.35;
        _trebleSparkle = 0.1 + _rng.nextDouble() * 0.25;
        break;
      case 1:
        _bassPower = 0.15 + _rng.nextDouble() * 0.3;
        _midPresence = 0.55 + _rng.nextDouble() * 0.4;
        _trebleSparkle = 0.1 + _rng.nextDouble() * 0.25;
        break;
      case 2:
        _bassPower = 0.1 + _rng.nextDouble() * 0.25;
        _midPresence = 0.15 + _rng.nextDouble() * 0.3;
        _trebleSparkle = 0.55 + _rng.nextDouble() * 0.4;
        break;
      case 3:
        _bassPower = 0.45 + _rng.nextDouble() * 0.3;
        _midPresence = 0.45 + _rng.nextDouble() * 0.3;
        _trebleSparkle = 0.45 + _rng.nextDouble() * 0.3;
        break;
      case 4:
        _bassPower = 0.5 + _rng.nextDouble() * 0.4;
        _midPresence = 0.1 + _rng.nextDouble() * 0.25;
        _trebleSparkle = 0.4 + _rng.nextDouble() * 0.4;
        break;
      case 5:
        final r = _rng.nextDouble();
        _bassPower = r > 0.6
            ? 0.6 + _rng.nextDouble() * 0.35
            : 0.1 + _rng.nextDouble() * 0.25;
        _midPresence = 0.25 + _rng.nextDouble() * 0.5;
        _trebleSparkle = 0.25 + _rng.nextDouble() * 0.5;
        break;
      case 6:
        _bassPower = 0.05 + _rng.nextDouble() * 0.15;
        _midPresence = 0.05 + _rng.nextDouble() * 0.15;
        _trebleSparkle = 0.05 + _rng.nextDouble() * 0.15;
        _songWeight = 0.06 + _rng.nextDouble() * 0.10;
        break;
    }

    _applyBitrate();

    for (int i = 0; i < _barCount; i++) {
      final logT = _logT(i);
      final bassBias = math.exp(-logT * 4.5);
      final trebleBias = math.pow(logT, 3.2).toDouble();
      final midBias = 1.0 - (logT - 0.5).abs() * 2.2;
      final jitter = 0.35 + _rng.nextDouble() * 0.9;

      final bassContrib = bassBias * _bassPower * jitter;
      final midContrib = midBias.clamp(0.0, 1.0) * _midPresence * jitter * 0.55;
      final trebleContrib = trebleBias * _trebleSparkle * jitter;

      var base =
          (0.06 + bassContrib + midContrib + trebleContrib) * _songWeight;
      base = math.pow(base, 0.55).toDouble();
      _baseLevels[i] = base.clamp(0.04, 0.96);
      _bandPhases[i] = _rng.nextDouble() * math.pi * 2;
      _bandFreqs[i] = 0.4 + _rng.nextDouble() * 2.8;

      final freqFactor = 0.90 + logT * 0.18;
      _decayRates[i] = (0.85 + freqFactor * 0.12).clamp(0.80, 0.97);
    }
  }

  double _logT(int index) {
    final linear = index / math.max(1, _barCount - 1);
    return (math.exp(linear * 3.0) - 1) / (math.exp(3.0) - 1);
  }

  /// Pick a value from [src] interpolated to index [i] over [count].
  double _interpFft(int i, int count) {
    final t = i / math.max(1, count - 1);
    final idx = t * (_fftBuffer.length - 1);
    final lo = idx.floor();
    final hi = math.min(_fftBuffer.length - 1, lo + 1);
    final frac = idx - lo;
    return _fftBuffer[lo] * (1 - frac) + _fftBuffer[hi] * frac;
  }

  void tick(double dt) {
    if (!needsAnimation) return;
    _clock += dt;
    final targetActivity = _active ? 1.0 : 0.0;
    _activityLevel += (targetActivity - _activityLevel) * 0.06;

    final beatInterval = 0.48 / math.max(0.3, _tempoFactor);
    final posSec = _position.inMilliseconds / 1000.0;
    final beatPhase = ((posSec + _kickPhase) / beatInterval) % 1.0;
    final beatEnvelope = math.exp(-beatPhase * 5.5);

    final dtClamped = dt.clamp(0.0, 0.1);
    final framesInSecond = (1.0 / math.max(0.001, dtClamped)).clamp(1.0, 200.0);

    for (int i = 0; i < _barCount; i++) {
      double raw;
      if (_hasRealFft) {
        // Use real FFT data and apply log-frequency remapping.
        final logT = _logT(i);
        final tLinear = logT;
        final srcIdx = (tLinear * (_barCount - 1)).round();
        final v = _interpFft(srcIdx, _barCount);
        raw = _activityLevel * v * _sensitivity * _bitrateGain;
      } else {
        final logT = _logT(i);

        final bandEnvelope = math.pow(1.0 - logT, 0.48).toDouble();
        final slowOsc =
            0.5 + 0.5 * math.sin(_clock * 2.2 * _tempoFactor + _bandPhases[i]);
        final fastOsc =
            0.5 +
            0.5 * math.sin(_clock * 8.5 * _bandFreqs[i] + _bandPhases[i] * 2.1);
        final subOsc =
            0.5 +
            0.5 * math.sin(_clock * 0.55 * _tempoFactor + _bandPhases[i] * 0.3);

        final noise = 0.55 + _chaos * _rng.nextDouble();
        final kick = beatEnvelope * math.max(0.0, 1.0 - logT * 1.8) * 0.65;
        final highLift = logT * _highEnergy * 0.35;

        final lowFreqBoost = (1.0 - logT).clamp(0.0, 1.0);
        final subBass = math.max(0.0, 1.0 - logT * 3.0);
        final subBoost = subBass * subOsc * 0.25 * _bassPower;

        raw =
            _activityLevel *
                bandEnvelope *
                (0.35 + 0.65 * slowOsc) *
                (0.55 + 0.45 * fastOsc) *
                _baseLevels[i] *
                noise *
                _sensitivity *
                _bitrateGain *
                (0.8 + 0.4 * lowFreqBoost) +
            (kick + highLift + subBoost) * _activityLevel;
      }

      final target = raw.clamp(0.0, 1.0);
      _prevTargets[i] = _targets[i];
      _targets[i] = target;

      if (target >= _amplitudes[i]) {
        final attack = 1.0 - _smoothing;
        _amplitudes[i] += (target - _amplitudes[i]) * attack.clamp(0.01, 0.8);
      } else {
        final decayPerFrame = _decayRates[i];
        final frameCount = math.max(1.0, framesInSecond * dtClamped);
        final singleFrameDecay = math
            .pow(decayPerFrame, 1.0 / frameCount)
            .toDouble();
        _amplitudes[i] =
            (_amplitudes[i] * singleFrameDecay +
            target * (1.0 - singleFrameDecay));
      }

      if (_amplitudes[i] < 0.03) _amplitudes[i] *= 0.92;
      _amplitudes[i] = _amplitudes[i].clamp(0.015, 1.0);

      // Peak indicator: a small dot that falls slowly.
      if (_amplitudes[i] >= _peaks[i]) {
        _peaks[i] = _amplitudes[i];
        _peakVelocities[i] = 0;
      } else {
        final peakFall = 0.6 * dtClamped;
        _peaks[i] = math.max(_amplitudes[i], _peaks[i] - peakFall);
      }
    }
    notifyListeners();
  }
}
