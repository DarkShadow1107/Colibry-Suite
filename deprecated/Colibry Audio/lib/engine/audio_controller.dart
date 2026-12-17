import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math' show log, pow;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'audio_engine_bindings.dart';
import '../ui/theme/colors.dart';

class AudioController extends ChangeNotifier with WidgetsBindingObserver {
  static const _channel = MethodChannel('com.colibry.audio/audio');
  static const _refFrequencies = [32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000];

  int _bandCount = 10;
  List<String> _eqBands = [];
  List<double> _bandGains = [];
  String _currentPreset = 'Flat';

  // Base presets at 10-band reference
  static const Map<String, List<double>> _basePresets = {
    'Flat':          [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
    'Bass Boost':    [3.5, 3.0, 2.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
    'Treble Boost':  [0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 2.5, 4.0, 5.0, 5.5],
    'Powerful':      [3.5, 3.0, 2.0, 1.0,-0.5, 0.5, 2.0, 3.0, 4.0, 4.5],
    'Vocal Boost':   [-2.0,-1.5,-0.5, 1.5, 3.5, 5.0, 4.5, 3.0, 1.0,-0.5],
    'Electronic':    [3.0, 2.5, 1.5, 0.0,-1.0, 1.0, 2.5, 2.0, 4.0, 4.5],
    'Rock':          [3.0, 2.5,-1.0,-1.5,-0.5, 1.5, 2.5, 3.5, 4.0, 4.0],
    'Pop':           [-1.5,-1.0, 0.0, 1.5, 3.0, 4.0, 2.5, 1.0,-0.5,-1.5],
    'Jazz':          [2.5, 2.0, 1.5, 1.5, 0.0, 0.0, 1.0, 2.0, 2.5, 2.5],
    'Classical':     [2.0, 2.0, 1.5, 1.0, 0.0, 0.0, 0.5, 1.5, 2.5, 3.0],
    'Hip Hop':       [4.0, 3.5, 3.0, 2.0, 0.0, 0.5, 1.0, 0.5, 1.5, 2.0],
    'R&B':           [3.5, 3.0, 2.5, 1.5, 0.5, 1.0, 1.5, 1.0, 1.5, 1.5],
    'Latin':         [3.5, 3.0, 2.0, 1.0, 0.0, 0.5, 1.5, 2.0, 3.0, 3.0],
    'Acoustic':      [1.5, 1.5, 1.0, 2.0, 2.0, 1.5, 1.0, 1.5, 1.5, 1.0],
    'Live':          [2.5, 2.0, 1.0, 0.5, 0.0, 0.5, 1.5, 2.5, 3.0, 2.5],
    'Gaming':        [3.0, 2.5, 1.0, 0.0, 0.5, 1.5, 3.0, 3.5, 4.0, 4.5],
    'Movie':         [3.5, 3.0, 2.0, 1.0,-0.5, 0.5, 2.0, 3.0, 3.5, 4.0],
    'Podcast':       [-3.0,-2.0,-1.0, 0.0, 2.0, 3.5, 4.0, 3.5, 2.0, 0.0],
    'Bass Reducer':  [-5.0,-4.0,-3.0,-2.0,-1.0, 0.0, 0.0, 0.0, 0.5, 1.0],
    'Midnight':      [-2.0,-1.5,-1.0, 0.0, 1.0, 2.0, 2.5, 2.0, 1.5, 0.5],
    'Small Spkrs':   [-2.0,-1.0, 1.0, 2.0, 3.0, 3.5, 3.0, 2.0, 1.0, 0.5],
    'Loudness':      [3.5, 3.0, 2.5, 2.0, 1.5, 1.0, 0.5, 1.0, 1.5, 2.0],
  };

  Map<String, List<double>> _customPresets10 = {};
  Map<String, List<double>> _currentPresets = {};
  Map<String, List<double>> get presets => _currentPresets;
  int get bandCount => _bandCount;
  List<String> get eqBands => _eqBands;

  // DSP Controls
  bool _eqEnabled = true;
  double _systemVolume = 0.5;
  double _bassBoostStrength = 0.0;
  double _virtualizerStrength = 0.0;
  double _loudnessStrength = 0.0;
  double _clarityStrength = 0.0;
  double _dynamicBoostStrength = 0.0;
  double _ambianceStrength = 0.0;
  double _bassBoostFreq = 80.0;
  double _bassBoostMaxGain = 15.0;
  double _loudnessMaxGain = 20.0;

  // Theme
  String _currentTheme = 'Midnight Aurora';
  bool _rainbowMode = false;
  Color _customSliderColor = const Color(0xFF00FFE0);
  Color _userThemeColor = const Color(0xFF00FFE0);
  bool _useCustomThemeColor = false;

  // Metadata
  String _detectedTitle = "";
  String _detectedArtist = "";
  bool _detectedIsPlaying = false;

  // Per-app routing: packageName -> preset name (or "Flat", "Default", etc.)
  Map<String, String> _appRouting = {};
  bool _perAppRoutingEnabled = false;

  // Onboarding
  bool _onboardingComplete = false;

  // Audio session info (best-effort, populated by slow poll)
  int _sampleRateHz = 0;
  int _bitrateKbps = 0;
  String _audioFormat = "";
  String _activePackageName = "";

  // Quick action toggles
  String? _boostBassActiveBefore; // preset to restore when toggled off
  String? _vocalClarityActiveBefore;

  // FFT
  final List<double> _fftData = List.filled(64, 0.0);
  List<double> _eqFftData = [];
  Timer? _fftTimer;
  Timer? _slowTimer;
  int _zeroFrameCount = 0;

  // Throttler
  List<int> _lastUpdateTimes = List.filled(10, 0);
  List<Timer?> _throttleTimers = List.filled(10, null);

  // Spectrum & Android
  bool _spectrumEnabled = false;
  int? _androidSdkVersion;

  // FFI + persistence
  AudioEngineBindings? _bindings;
  bool _nativeAvailable = false;
  SharedPreferences? _prefs;
  Timer? _saveTimer;
  Future<void> _saveQueue = Future<void>.value();
  bool _disposed = false;
  bool _foreground = true;
  bool _fftBusy = false;
  bool _metadataBusy = false;

  AudioController() {
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    _foreground = binding.lifecycleState == null ||
        binding.lifecycleState == AppLifecycleState.resumed;
    _initBandArrays();
    _rebuildPresets();
    _initBindings();
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    await _initPrefs();
    if (_disposed || !Platform.isAndroid) return;
    await _initAndroidEffects();
    if (!_disposed && _foreground) _startPolling();
  }

  // --- Getters ---
  List<double> get bandGains => _bandGains;
  String get currentPreset => _currentPreset;
  List<double> get fftData => _fftData;
  List<double> get eqFftData => _eqFftData;
  bool get eqEnabled => _eqEnabled;
  bool get spectrumEnabled => _spectrumEnabled;
  bool get isAndroid10Plus => _androidSdkVersion != null && _androidSdkVersion! >= 29;

  double get systemVolume => _systemVolume;
  double get bassBoostStrength => _bassBoostStrength;
  double get virtualizerStrength => _virtualizerStrength;
  double get loudnessStrength => _loudnessStrength;
  double get clarityStrength => _clarityStrength;
  double get dynamicBoostStrength => _dynamicBoostStrength;
  double get ambianceStrength => _ambianceStrength;
  double get bassBoostFreq => _bassBoostFreq;
  double get bassBoostMaxGain => _bassBoostMaxGain;
  double get loudnessMaxGain => _loudnessMaxGain;
  String get currentTheme => _currentTheme;
  bool get rainbowMode => _rainbowMode;
  Color get customSliderColor => _customSliderColor;
  Color get userThemeColor => _userThemeColor;
  bool get useCustomThemeColor => _useCustomThemeColor;
  Map<String, String> get appRouting => _appRouting;
  bool get perAppRoutingEnabled => _perAppRoutingEnabled;
  String get detectedTitle => _detectedTitle;
  String get detectedArtist => _detectedArtist;
  bool get detectedIsPlaying => _detectedIsPlaying;
  bool get onboardingComplete => _onboardingComplete;
  int get sampleRateHz => _sampleRateHz;
  int get bitrateKbps => _bitrateKbps;
  String get audioFormat => _audioFormat;
  String get activePackageName => _activePackageName;

  bool get boostBassActive => _boostBassActiveBefore != null || _currentPreset == 'Bass Boost';
  bool get vocalClarityActive => _vocalClarityActiveBefore != null || _currentPreset == 'Vocal Boost';

  /// Returns the "effective" theme that the UI should render with.
  /// Respects Nothing theme (no gradients) and the user's custom color override.
  ZenithThemeColors get currentEffectiveTheme {
    final base = GlassColors.themes[_currentTheme] ?? GlassColors.themes['Midnight Aurora']!;
    final withNothing = base.nothingFlattened();
    if (_useCustomThemeColor && !withNothing.isNothing) {
      return withNothing.withUserAccent(_userThemeColor);
    }
    return withNothing;
  }

  static const Map<String, String> presetDescriptions = {
    'Flat': 'Neutral. No coloration. Use as a reference baseline.',
    'Bass Boost': 'Adds warmth and punch to the low end. Great for hip-hop and EDM.',
    'Treble Boost': 'Brightens the highs. Great for vocals and acoustic tracks.',
    'Powerful': 'Loud, full curve for a more energetic sound.',
    'Vocal Boost': 'Lifts midrange for clearer speech and singing.',
    'Electronic': 'Punchy lows and crisp highs for synthesized music.',
    'Rock': 'Scooped mids with boosted lows and highs for guitar-driven tracks.',
    'Pop': 'Lifted vocals and a touch of bass for mainstream pop music.',
    'Jazz': 'Smooth, warm curve for acoustic instruments.',
    'Classical': 'Open, airy curve for orchestral recordings.',
    'Hip Hop': 'Heavy bass and clear highs for rap and beats.',
    'R&B': 'Warm low end with smooth vocals for soulful tracks.',
    'Latin': 'Punchy bass and bright highs for Latin rhythms.',
    'Acoustic': 'Gentle, balanced curve for unplugged instruments.',
    'Live': 'Mimics a live concert feel.',
    'Gaming': 'Boosts important cues like footsteps and explosions.',
    'Movie': 'Adds cinema-style impact to dialogue and effects.',
    'Podcast': 'Boosts speech intelligibility, reduces rumble.',
    'Bass Reducer': 'Cuts low end to tame boomy speakers.',
    'Midnight': 'Quiet-listening curve. Easier on the ears at low volume.',
    'Small Spkrs': 'Compensates for the lack of bass on small speakers.',
    'Loudness': 'Classic loudness compensation curve (Fletcher-Munson).',
    'Custom': 'User-defined curve. Adjust bands manually to taste.',
  };

  static String descriptionFor(String name) => presetDescriptions[name] ?? 'Custom equalizer curve.';

  // --- Init ---
  void _initBindings() {
    if (Platform.isAndroid) {
      // System effects use Android AudioEffect. The independent FFI player
      // otherwise creates an unused OpenSL output continuously processing silence.
      return;
    }
    try {
      final b = AudioEngineBindings();
      b.initAudioEngine();
      b.setEqEnabled(_eqEnabled ? 1 : 0);
      b.setBassBoostFreq(_bassBoostFreq);
      b.setBassBoostGain(_bassBoostMaxGain);
      b.setBassBoostStrength(_bassBoostStrength);
      b.setVirtualizerStrength(_virtualizerStrength);
      b.setLoudnessStrength(_loudnessStrength);
      b.setLoudnessMaxGain(_loudnessMaxGain);
      b.setClarity(_clarityStrength);
      b.setDynamicBass(_dynamicBoostStrength);
      b.setAmbiance(_ambianceStrength);
      for (int i = 0; i < _bandCount; i++) { b.setEqBandGain(i, 0.0); }
      _bindings = b;
      _nativeAvailable = true;
    } catch (e) {
      debugPrint("FFI init failed: $e");
      _bindings = null;
      _nativeAvailable = false;
    }
  }

  Future<void> _initAndroidEffects() async {
    try {
      _androidSdkVersion = await _channel.invokeMethod<int>('getAndroidSdkVersion');
      if (_disposed) return;
      await _channel.invokeMethod('initAndroidEffects');
      if (_disposed) return;
      _applyCurve();
      _sendEffect('setEqEnabled', {'enabled': _eqEnabled});
      _sendEffect('setBassBoostStrength', {'strength': _bassBoostStrength});
      _sendEffect('setVirtualizerStrength', {'strength': _virtualizerStrength});
      _sendEffect('setLoudnessBoostStrength', {'strength': _loudnessStrength, 'maxGain': _loudnessMaxGain});
      _sendEffect('setClarityStrength', {'strength': _clarityStrength});
      _sendEffect('setDynamicBoostStrength', {'strength': _dynamicBoostStrength});
      _sendEffect('setAmbianceStrength', {'strength': _ambianceStrength});
      if (_spectrumEnabled && _foreground) _sendEffect('initVisualizer');
      notifyListeners();
    } catch (e) { debugPrint("Android effects init failed: $e"); }
  }

  void _sendEffect(String method, [Map<String, Object>? arguments]) {
    if (_disposed || !Platform.isAndroid) return;
    unawaited(_channel.invokeMethod<void>(method, arguments).catchError((Object _) {}));
  }

  void _applyCurve() {
    for (final timer in _throttleTimers) {
      timer?.cancel();
    }
    if (_nativeAvailable) {
      for (var index = 0; index < _bandCount; index++) {
        _bindings!.setEqBandGain(index, _bandGains[index]);
      }
    }
    _sendEffect('setBandCount', {'count': _bandCount, 'gains': List<double>.of(_bandGains)});
  }

  // --- Band Count ---
  void _initBandArrays() {
    for (final timer in _throttleTimers) { timer?.cancel(); }
    _computeBandLabels();
    _bandGains = List.filled(_bandCount, 0.0);
    _eqFftData = List.filled(_bandCount, 0.0);
    _lastUpdateTimes = List.filled(_bandCount, 0);
    _throttleTimers = List.filled(_bandCount, null);
  }

  void _computeBandLabels() {
    final freqs = _computeFrequencies(_bandCount);
    _eqBands = freqs.map((f) {
      if (f >= 1000) return '${(f / 1000).toStringAsFixed(f % 1000 == 0 ? 0 : 1)}kHz';
      return '${f}Hz';
    }).toList();
  }

  static List<int> _computeFrequencies(int count) {
    if (count == _refFrequencies.length) return _refFrequencies;
    final freqs = <int>[];
    for (int i = 0; i < count; i++) { freqs.add((32.0 * pow(16000.0 / 32.0, i / (count - 1))).round()); }
    return freqs;
  }

  static List<double> _resampleCurve(
    List<double> gains,
    List<int> source,
    List<int> destination,
  ) {
    final result = <double>[];
    var lower = 0;
    for (final frequency in destination) {
      if (frequency <= source.first) {
        result.add(gains.first);
        continue;
      }
      if (frequency >= source.last) {
        result.add(gains.last);
        continue;
      }
      while (frequency > source[lower + 1]) {
        lower++;
      }
      final fraction = log(frequency / source[lower]) /
          log(source[lower + 1] / source[lower]);
      result.add(gains[lower] + fraction * (gains[lower + 1] - gains[lower]));
    }
    return result;
  }

  void _rebuildPresets() {
    final frequencies = _computeFrequencies(_bandCount);
    _currentPresets = {
      for (final entry in _basePresets.entries.followedBy(_customPresets10.entries))
        entry.key: _resampleCurve(entry.value, _refFrequencies, frequencies),
    };
  }

  Future<void> setBandCount(int count) async {
    if (_disposed || count < 5 || count > 30 || count == _bandCount) return;
    final previousBands = _computeFrequencies(_bandCount);
    final previousGains = _bandGains;
    _bandCount = count;
    _initBandArrays();
    _rebuildPresets();
    final preset = _currentPresets[_currentPreset];
    _bandGains = preset == null
        ? _resampleCurve(previousGains, previousBands, _computeFrequencies(count))
        : List<double>.of(preset);
    _applyCurve();
    _saveSettingsToPrefs();
    notifyListeners();
  }

  // --- Persistence ---
  Future<void> _initPrefs() async {
    try { _prefs = await SharedPreferences.getInstance(); if (!_disposed) _loadSettingsFromPrefs(); } catch (_) {}
  }

  void _loadSettingsFromPrefs() {
    if (_prefs == null) return;
    _currentPreset = _prefs!.getString('current_preset') ?? 'Flat';
    _eqEnabled = _prefs!.getBool('eq_enabled') ?? true;
    final sc = (_prefs!.getInt('band_count') ?? 10).clamp(5, 30);
    if (sc != _bandCount) { _bandCount = sc; _initBandArrays(); _rebuildPresets(); }
    final cj = _prefs!.getString('custom_presets');
    if (cj != null) {
      try {
        final decoded = jsonDecode(cj);
        if (decoded is Map<String, dynamic>) {
          _customPresets10 = {
            for (final entry in decoded.entries)
              if (entry.value is List &&
                  (entry.value as List).length == _refFrequencies.length &&
                  (entry.value as List).every((value) => value is num && value.isFinite))
                entry.key: (entry.value as List).cast<num>().map((value) => value.clamp(-12.0, 12.0).toDouble()).toList(),
          };
          _rebuildPresets();
        }
      } on FormatException {
        // Keep built-in presets available if the saved JSON is malformed.
      }
    }
    _bassBoostStrength = _prefs!.getDouble('bass_boost_strength') ?? 0.0;
    _virtualizerStrength = _prefs!.getDouble('virtualizer_strength') ?? 0.0;
    _loudnessStrength = _prefs!.getDouble('loudness_strength') ?? 0.0;
    _clarityStrength = _prefs!.getDouble('clarity_strength') ?? 0.0;
    _dynamicBoostStrength = _prefs!.getDouble('dynamic_boost_strength') ?? 0.0;
    _ambianceStrength = _prefs!.getDouble('ambiance_strength') ?? 0.0;
    _bassBoostFreq = _prefs!.getDouble('bass_boost_freq') ?? 80.0;
    _bassBoostMaxGain = _prefs!.getDouble('bass_boost_max_gain') ?? 15.0;
    _loudnessMaxGain = _prefs!.getDouble('loudness_max_gain') ?? 20.0;
    _currentTheme = _prefs!.getString('current_theme') ?? 'Midnight Aurora';
    _rainbowMode = _prefs!.getBool('rainbow_mode') ?? false;
    _customSliderColor = Color(_prefs!.getInt('custom_slider_color') ?? 0xFF00FFE0);
    _userThemeColor = Color(_prefs!.getInt('user_theme_color') ?? 0xFF00FFE0);
    _useCustomThemeColor = _prefs!.getBool('use_custom_theme_color') ?? false;
    _perAppRoutingEnabled = _prefs!.getBool('per_app_routing_enabled') ?? false;
    _onboardingComplete = _prefs!.getBool('onboarding_complete') ?? false;
    _sampleRateHz = _prefs!.getInt('sample_rate_hz') ?? 0;
    _bitrateKbps = _prefs!.getInt('bitrate_kbps') ?? 0;
    _audioFormat = _prefs!.getString('audio_format') ?? '';
    _activePackageName = _prefs!.getString('active_package_name') ?? '';
    final ar = _prefs!.getString('app_routing');
    if (ar != null) {
      try {
        final d = jsonDecode(ar);
        if (d is Map) {
          _appRouting = {};
          d.forEach((k, v) { if (k is String && v is String) _appRouting[k] = v; });
        }
      } catch (_) {}
    }
    final gl = _prefs!.getStringList('band_gains');
    if (gl != null && gl.length == _bandCount) {
      _bandGains = gl.map((encoded) {
        final gain = double.tryParse(encoded);
        return gain != null && gain.isFinite ? gain.clamp(-12.0, 12.0) : 0.0;
      }).toList();
    } else {
      if (!_currentPresets.containsKey(_currentPreset)) _currentPreset = 'Flat';
      _bandGains = List<double>.of(_currentPresets[_currentPreset]!);
    }
    if (_nativeAvailable) {
      try {
        _bindings!.setEqEnabled(_eqEnabled ? 1 : 0);
        _bindings!.setBassBoostFreq(_bassBoostFreq);
        _bindings!.setBassBoostGain(_bassBoostMaxGain);
        _bindings!.setBassBoostStrength(_bassBoostStrength);
        _bindings!.setVirtualizerStrength(_virtualizerStrength);
        _bindings!.setLoudnessStrength(_loudnessStrength);
        _bindings!.setLoudnessMaxGain(_loudnessMaxGain);
        _bindings!.setClarity(_clarityStrength);
        _bindings!.setDynamicBass(_dynamicBoostStrength);
        _bindings!.setAmbiance(_ambianceStrength);
        _applyCurve();
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<void> _saveSettingsToPrefs() async {
    if (_disposed) return;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 300), _flushSettings);
  }

  void _flushSettings() {
    _saveTimer?.cancel();
    _saveTimer = null;
    _saveQueue = _saveQueue.catchError((_) {}).then((_) => _writeSettingsToPrefs());
  }

  Future<void> _writeSettingsToPrefs() async {
    if (_prefs == null) return;
    try {
      await _prefs!.setInt('band_count', _bandCount);
      await _prefs!.setString('current_preset', _currentPreset);
      await _prefs!.setBool('eq_enabled', _eqEnabled);
      await _prefs!.setDouble('bass_boost_strength', _bassBoostStrength);
      await _prefs!.setDouble('virtualizer_strength', _virtualizerStrength);
      await _prefs!.setDouble('loudness_strength', _loudnessStrength);
      await _prefs!.setDouble('clarity_strength', _clarityStrength);
      await _prefs!.setDouble('dynamic_boost_strength', _dynamicBoostStrength);
      await _prefs!.setDouble('ambiance_strength', _ambianceStrength);
      await _prefs!.setDouble('bass_boost_freq', _bassBoostFreq);
      await _prefs!.setDouble('bass_boost_max_gain', _bassBoostMaxGain);
      await _prefs!.setDouble('loudness_max_gain', _loudnessMaxGain);
      await _prefs!.setString('current_theme', _currentTheme);
      await _prefs!.setBool('rainbow_mode', _rainbowMode);
      await _prefs!.setInt('custom_slider_color', _customSliderColor.toARGB32());
      await _prefs!.setInt('user_theme_color', _userThemeColor.toARGB32());
      await _prefs!.setBool('use_custom_theme_color', _useCustomThemeColor);
      await _prefs!.setBool('per_app_routing_enabled', _perAppRoutingEnabled);
      await _prefs!.setBool('onboarding_complete', _onboardingComplete);
      await _prefs!.setInt('sample_rate_hz', _sampleRateHz);
      await _prefs!.setInt('bitrate_kbps', _bitrateKbps);
      await _prefs!.setString('audio_format', _audioFormat);
      await _prefs!.setString('active_package_name', _activePackageName);
      await _prefs!.setString('app_routing', jsonEncode(_appRouting));
      await _prefs!.setStringList('band_gains', _bandGains.map((g) => g.toString()).toList());
      await _prefs!.setString('custom_presets', jsonEncode(_customPresets10));
    } catch (_) {}
  }

  // --- EQ Band Gains ---
  void setBandGain(int index, double gain) {
    if (index >= 0 && index < _bandCount) {
      _bandGains[index] = gain.clamp(-12.0, 12.0);
      _currentPreset = 'Custom';
      notifyListeners();
      _setBandGainThrottled(index, _bandGains[index]);
      _saveSettingsToPrefs();
    }
  }

  void _updateBandGainRaw(int index, double gain) {
    try {
      if (_nativeAvailable) _bindings!.setEqBandGain(index, gain);
      _sendEffect('setEqBandGain', {'band': index, 'gain': gain});
    } catch (_) {}
  }

  void _setBandGainThrottled(int index, double gain) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final elapsed = now - _lastUpdateTimes[index];
    _throttleTimers[index]?.cancel(); _throttleTimers[index] = null;
    if (elapsed >= 16) { _lastUpdateTimes[index] = now; _updateBandGainRaw(index, gain); }
    else { _throttleTimers[index] = Timer(Duration(milliseconds: 16 - elapsed), () { _lastUpdateTimes[index] = DateTime.now().millisecondsSinceEpoch; _updateBandGainRaw(index, gain); }); }
  }

  void applyPreset(String presetName) {
    if (_currentPresets.containsKey(presetName)) {
      _currentPreset = presetName;
      // Clear stale quick-action "before" markers if the user picked a preset manually.
      if (presetName != 'Bass Boost') _boostBassActiveBefore = null;
      if (presetName != 'Vocal Boost') _vocalClarityActiveBefore = null;
      _bandGains = List<double>.of(_currentPresets[presetName]!);
      _applyCurve();
      _saveSettingsToPrefs(); notifyListeners();
    }
  }

  void saveCustomPreset(String name) {
    final label = name.trim();
    if (label.isEmpty || _basePresets.containsKey(label)) return;
    _customPresets10[label] =
        _resampleCurve(_bandGains, _computeFrequencies(_bandCount), _refFrequencies);
    _rebuildPresets(); _currentPreset = label;
    _saveSettingsToPrefs(); notifyListeners();
  }

  void deleteCustomPreset(String name) {
    if (_basePresets.containsKey(name)) return;
    _customPresets10.remove(name); _rebuildPresets();
    if (_currentPreset == name) { applyPreset('Flat'); } else { _saveSettingsToPrefs(); notifyListeners(); }
  }

  void renameCustomPreset(String oldName, String newName) {
    newName = newName.trim();
    if (newName.isEmpty) return;
    if (oldName == newName) return;
    if (_currentPresets.containsKey(newName)) return;
    if (!_customPresets10.containsKey(oldName)) return;
    final gains = _customPresets10.remove(oldName);
    if (gains == null) return;
    _customPresets10[newName] = gains;
    _rebuildPresets();
    if (_currentPreset == oldName) {
      _currentPreset = newName;
    }
    _saveSettingsToPrefs();
    notifyListeners();
  }

  void duplicatePreset(String sourceName, String newName) {
    newName = newName.trim();
    if (newName.isEmpty || _currentPresets.containsKey(newName)) return;
    List<double>? gains;
    if (_currentPresets.containsKey(sourceName)) {
      gains = List<double>.from(_currentPresets[sourceName]!);
    } else if (_customPresets10.containsKey(sourceName)) {
      gains = List<double>.from(_customPresets10[sourceName]!);
    }
    if (gains == null) return;
    _customPresets10[newName] =
        _resampleCurve(gains, _computeFrequencies(_bandCount), _refFrequencies);
    _rebuildPresets();
    _saveSettingsToPrefs();
    notifyListeners();
  }

  void resetAllToDefaults() {
    _bandCount = 10;
    _initBandArrays();
    _customPresets10 = {};
    _rebuildPresets();
    _currentPreset = 'Flat';
    _applyCurve();
    _eqEnabled = true;
    _bassBoostStrength = 0.0;
    _virtualizerStrength = 0.0;
    _loudnessStrength = 0.0;
    _clarityStrength = 0.0;
    _dynamicBoostStrength = 0.0;
    _ambianceStrength = 0.0;
    _bassBoostFreq = 80.0;
    _bassBoostMaxGain = 15.0;
    _loudnessMaxGain = 20.0;
    setEqEnabled(_eqEnabled);
    setBassBoostStrength(_bassBoostStrength);
    setVirtualizerStrength(_virtualizerStrength);
    setLoudnessStrength(_loudnessStrength);
    setClarityStrength(_clarityStrength);
    setDynamicBoostStrength(_dynamicBoostStrength);
    setAmbianceStrength(_ambianceStrength);
    setBassBoostFreq(_bassBoostFreq);
    setBassBoostMaxGain(_bassBoostMaxGain);
    setLoudnessMaxGain(_loudnessMaxGain);
    _appRouting = {};
    _perAppRoutingEnabled = false;
    _saveSettingsToPrefs();
    notifyListeners();
  }

  // --- Effects ---
  void setEqEnabled(bool e) { _eqEnabled = e; try { if (_nativeAvailable) _bindings!.setEqEnabled(e?1:0); _sendEffect('setEqEnabled',{'enabled':e}); } catch(_){} _saveSettingsToPrefs(); notifyListeners(); }
  void setBassBoostStrength(double s) { _bassBoostStrength = s.clamp(0.0,1.0); try { if (_nativeAvailable) _bindings!.setBassBoostStrength(_bassBoostStrength); _sendEffect('setBassBoostStrength',{'strength':_bassBoostStrength}); } catch(_){} _saveSettingsToPrefs(); notifyListeners(); }
  void setVirtualizerStrength(double s) { _virtualizerStrength = s.clamp(0.0,1.0); try { if (_nativeAvailable) _bindings!.setVirtualizerStrength(_virtualizerStrength); _sendEffect('setVirtualizerStrength',{'strength':_virtualizerStrength}); } catch(_){} _saveSettingsToPrefs(); notifyListeners(); }
  void setLoudnessStrength(double s) { _loudnessStrength = s.clamp(0.0,1.0); try { if (_nativeAvailable) _bindings!.setLoudnessStrength(_loudnessStrength); _sendEffect('setLoudnessBoostStrength',{'strength':_loudnessStrength,'maxGain':_loudnessMaxGain}); } catch(_){} _saveSettingsToPrefs(); notifyListeners(); }
  void setClarityStrength(double s) { _clarityStrength = s.clamp(0.0,1.0); try { if (_nativeAvailable) _bindings!.setClarity(_clarityStrength); _sendEffect('setClarityStrength',{'strength':_clarityStrength}); } catch(_){} _saveSettingsToPrefs(); notifyListeners(); }
  void setDynamicBoostStrength(double s) { _dynamicBoostStrength = s.clamp(0.0,1.0); try { if (_nativeAvailable) _bindings!.setDynamicBass(_dynamicBoostStrength); _sendEffect('setDynamicBoostStrength',{'strength':_dynamicBoostStrength}); } catch(_){} _saveSettingsToPrefs(); notifyListeners(); }
  void setAmbianceStrength(double s) { _ambianceStrength = s.clamp(0.0,1.0); try { if (_nativeAvailable) _bindings!.setAmbiance(_ambianceStrength); _sendEffect('setAmbianceStrength',{'strength':_ambianceStrength}); } catch(_){} _saveSettingsToPrefs(); notifyListeners(); }
  void setBassBoostFreq(double f) { _bassBoostFreq = f.clamp(40.0,150.0); try { if (_nativeAvailable) _bindings!.setBassBoostFreq(f); } catch(_){} _saveSettingsToPrefs(); notifyListeners(); }
  void setBassBoostMaxGain(double g) { _bassBoostMaxGain = g.clamp(0.0,25.0); try { if (_nativeAvailable) _bindings!.setBassBoostGain(g); } catch(_){} _saveSettingsToPrefs(); notifyListeners(); }
  void setLoudnessMaxGain(double g) { _loudnessMaxGain = g.clamp(0.0,30.0); try { if (_nativeAvailable) _bindings!.setLoudnessMaxGain(_loudnessMaxGain); _sendEffect('setLoudnessBoostStrength',{'strength':_loudnessStrength,'maxGain':_loudnessMaxGain}); } catch(_){} _saveSettingsToPrefs(); notifyListeners(); }
  void setSystemVolume(double v) { _systemVolume = v.clamp(0.0,1.0); _sendEffect('setSystemVolume',{'volume':_systemVolume}); notifyListeners(); }

  // --- Spectrum ---
  void setSpectrumEnabled(bool e) {
    _spectrumEnabled = e;
    _sendEffect('setVisualizerEnabled', {'enabled': e && _foreground});
    if (e) { _startFftPolling(); } else { _fftTimer?.cancel(); _fftTimer = null; }
    notifyListeners();
  }

  void _startFftPolling() {
    if (_disposed || !_foreground || !Platform.isAndroid) return;
    _fftTimer?.cancel();
    _fftTimer = Timer.periodic(const Duration(milliseconds: 32), (t) async {
      if (_disposed || !_foreground || _fftBusy) return;
      _fftBusy = true;
      try {
        final d = await _channel.invokeMethod('getEqBandLevels');
        if (_disposed || t != _fftTimer) return;
        if (d is List && d.isNotEmpty && d[0] is num) {
          for (var i = 0; i < _bandCount; i++) {
            final value = i < d.length ? d[i] : null;
            _eqFftData[i] = value is num && value.isFinite ? value.toDouble().clamp(0.0, 1.0) : 0.0;
          }
          _zeroFrameCount = 0;
        } else if (++_zeroFrameCount > 90) {
          _zeroFrameCount = 0;
          _sendEffect('initVisualizer');
        }
      } catch (_) {
        if (_disposed || t != _fftTimer) return;
        for (var i = 0; i < _eqFftData.length; i++) {
          _eqFftData[i] *= 0.85;
        }
      } finally {
        _fftBusy = false;
      }
      notifyListeners();
    });
  }

  void _startPolling() {
    if (_disposed || !_foreground || !Platform.isAndroid) return;
    if (_spectrumEnabled) _startFftPolling();
    _slowTimer?.cancel();
    _slowTimer = Timer.periodic(const Duration(seconds: 1), (t) async {
      if (_metadataBusy) return;
      _metadataBusy = true;
      try {
        final v = await _channel.invokeMethod('getSystemVolume');
        if (!_foreground || _disposed) return;
        if (v is num && v.isFinite) _systemVolume = v.toDouble().clamp(0.0, 1.0);
        final i = await _channel.invokeMethod('getSystemMediaInfo');
        if (!_foreground || _disposed) return;
        if (i is Map) {
          _detectedTitle = i["title"] ?? "";
          _detectedArtist = i["artist"] ?? "";
          _detectedIsPlaying = i["isPlaying"] ?? false;
          if (i["sampleRate"] is int) _sampleRateHz = i["sampleRate"] as int;
          if (i["bitrate"] is int) _bitrateKbps = i["bitrate"] as int;
          if (i["format"] is String) _audioFormat = i["format"] as String;
          if (i["package"] is String) _activePackageName = i["package"] as String;
        }
      } catch (_) {
        // Effects and metadata are best-effort on Android.
      } finally {
        _metadataBusy = false;
      }
      if (!_disposed) notifyListeners();
    });
  }

  // --- Theme ---
  void setTheme(String t) { _currentTheme = t; _saveSettingsToPrefs(); notifyListeners(); }
  void setRainbowMode(bool e) { _rainbowMode = e; _saveSettingsToPrefs(); notifyListeners(); }
  void setCustomSliderColor(Color c) { _customSliderColor = c; _saveSettingsToPrefs(); notifyListeners(); }
  void setUserThemeColor(Color c) { _userThemeColor = c; _useCustomThemeColor = true; _saveSettingsToPrefs(); notifyListeners(); }
  void clearCustomThemeColor() { _useCustomThemeColor = false; _saveSettingsToPrefs(); notifyListeners(); }

  // --- Per-app routing ---
  void setPerAppRoutingEnabled(bool e) {
    _perAppRoutingEnabled = e;
    _saveSettingsToPrefs();
    notifyListeners();
  }

  void setAppRoute(String packageName, String presetName) {
    _appRouting[packageName] = presetName;
    _saveSettingsToPrefs();
    notifyListeners();
  }

  void removeAppRoute(String packageName) {
    _appRouting.remove(packageName);
    _saveSettingsToPrefs();
    notifyListeners();
  }

  String? getAppRoute(String packageName) => _appRouting[packageName];

  // --- Onboarding ---
  void markOnboardingComplete() {
    _onboardingComplete = true;
    _saveSettingsToPrefs();
    notifyListeners();
  }

  void resetOnboarding() {
    _onboardingComplete = false;
    _saveSettingsToPrefs();
    notifyListeners();
  }

  // --- Quick action toggles ---
  void toggleBoostBass() {
    if (boostBassActive) {
      if (_boostBassActiveBefore != null) {
        applyPreset(_boostBassActiveBefore!);
      } else {
        applyPreset('Flat');
      }
      _boostBassActiveBefore = null;
    } else {
      _boostBassActiveBefore = _currentPreset;
      applyPreset('Bass Boost');
    }
    notifyListeners();
  }

  void toggleVocalClarity() {
    if (vocalClarityActive) {
      if (_vocalClarityActiveBefore != null) {
        applyPreset(_vocalClarityActiveBefore!);
      } else {
        applyPreset('Flat');
      }
      _vocalClarityActiveBefore = null;
    } else {
      _vocalClarityActiveBefore = _currentPreset;
      applyPreset('Vocal Boost');
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _flushSettings();
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _fftTimer?.cancel(); _slowTimer?.cancel();
    for (var t in _throttleTimers) { t?.cancel(); }
    if (_nativeAvailable) { try { _bindings!.disposeAudioEngine(); } catch (_) {} }
    super.dispose();
  }

  @override
  void notifyListeners() { if (!_disposed) super.notifyListeners(); }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) { _startPolling(); } else {
      _flushSettings();
      _fftTimer?.cancel(); _slowTimer?.cancel();
      _fftTimer = null;
    }
    _sendEffect('setVisualizerEnabled', {'enabled': _foreground && _spectrumEnabled});
  }
}
