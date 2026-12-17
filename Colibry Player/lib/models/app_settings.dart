import 'dart:ui';

enum SpectrumStyle { bars, mirror, wave, dots, particles }

enum LoopModeOption { off, all, one }

enum LibrarySort { title, artist, duration, dateAdded }

enum ReplayGainMode { off, track, album }

enum EqualizerPreset {
  flat,
  rock,
  pop,
  jazz,
  classical,
  bassBoost,
  trebleBoost,
  vocal,
  electronic,
  acoustic,
  hipHop,
  latin,
  lounge,
  piano,
  rb,
  user,
}

class AppSettings {
  AppSettings({
    this.volume = 1.0,
    this.speed = 1.0,
    this.spectrumBars = 64,
    this.spectrumStyle = SpectrumStyle.bars,
    this.spectrumSmoothing = 0.80,
    this.spectrumSensitivity = 1.0,
    this.primaryColor = const Color(0xFF8A2BE2),
    this.secondaryColor = const Color(0xFF00E5FF),
    this.persistLibrary = true,
    this.autoPlayNext = true,
    this.shuffleEnabled = false,
    this.loopMode = LoopModeOption.off,
    this.librarySort = LibrarySort.dateAdded,
    this.showVideo = true,
    this.crossfade = false,
    this.crossfadeDurationMs = 2000,
    this.gaplessPlayback = true,
    this.themeIndex = 0,
    this.equalizerEnabled = false,
    this.equalizerPreset = EqualizerPreset.flat,
    List<double>? equalizerGains,
    this.bassBoost = 0.0,
    this.virtualizer = 0.0,
    this.reverbEnabled = false,
    this.reverbAmount = 0.0,
    this.echoEnabled = false,
    this.echoAmount = 0.0,
    this.normalization = false,
    this.loudnessEnhancer = 0.0,
    this.replayGainMode = ReplayGainMode.off,
    this.replayGainPreamp = 0.0,
    this.sleepTimerMinutes = 0,
    this.autoPlaySimilar = true,
    this.showLyrics = true,
    this.showNotificationMetadata = false,
    this.lastFmScrobbling = false,
    this.lastFmApiKey = '',
    this.lastFmSessionKey = '',
  }) : equalizerGains =
           equalizerGains ??
           const [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0];

  double volume;
  double speed;
  int spectrumBars;
  SpectrumStyle spectrumStyle;
  double spectrumSmoothing;
  double spectrumSensitivity;
  Color primaryColor;
  Color secondaryColor;
  bool persistLibrary;
  bool autoPlayNext;
  bool shuffleEnabled;
  LoopModeOption loopMode;
  LibrarySort librarySort;
  bool showVideo;
  bool crossfade;
  int crossfadeDurationMs;
  bool gaplessPlayback;
  int themeIndex;

  bool equalizerEnabled;
  EqualizerPreset equalizerPreset;
  List<double> equalizerGains;

  double bassBoost;
  double virtualizer;
  bool reverbEnabled;
  double reverbAmount;
  bool echoEnabled;
  double echoAmount;
  bool normalization;
  double loudnessEnhancer;

  ReplayGainMode replayGainMode;
  double replayGainPreamp;

  int sleepTimerMinutes;
  bool autoPlaySimilar;
  bool showLyrics;
  bool showNotificationMetadata;
  bool lastFmScrobbling;
  String lastFmApiKey;
  String lastFmSessionKey;

  AppSettings copy() => AppSettings(
    volume: volume,
    speed: speed,
    spectrumBars: spectrumBars,
    spectrumStyle: spectrumStyle,
    spectrumSmoothing: spectrumSmoothing,
    spectrumSensitivity: spectrumSensitivity,
    primaryColor: primaryColor,
    secondaryColor: secondaryColor,
    persistLibrary: persistLibrary,
    autoPlayNext: autoPlayNext,
    shuffleEnabled: shuffleEnabled,
    loopMode: loopMode,
    librarySort: librarySort,
    showVideo: showVideo,
    crossfade: crossfade,
    crossfadeDurationMs: crossfadeDurationMs,
    gaplessPlayback: gaplessPlayback,
    themeIndex: themeIndex,
    equalizerEnabled: equalizerEnabled,
    equalizerPreset: equalizerPreset,
    equalizerGains: List<double>.from(equalizerGains),
    bassBoost: bassBoost,
    virtualizer: virtualizer,
    reverbEnabled: reverbEnabled,
    reverbAmount: reverbAmount,
    echoEnabled: echoEnabled,
    echoAmount: echoAmount,
    normalization: normalization,
    loudnessEnhancer: loudnessEnhancer,
    replayGainMode: replayGainMode,
    replayGainPreamp: replayGainPreamp,
    sleepTimerMinutes: sleepTimerMinutes,
    autoPlaySimilar: autoPlaySimilar,
    showLyrics: showLyrics,
    showNotificationMetadata: showNotificationMetadata,
    lastFmScrobbling: lastFmScrobbling,
    lastFmApiKey: lastFmApiKey,
    lastFmSessionKey: lastFmSessionKey,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'volume': volume,
    'speed': speed,
    'spectrumBars': spectrumBars,
    'spectrumStyle': spectrumStyle.name,
    'spectrumSmoothing': spectrumSmoothing,
    'spectrumSensitivity': spectrumSensitivity,
    'primaryColor': primaryColor.toARGB32(),
    'secondaryColor': secondaryColor.toARGB32(),
    'persistLibrary': persistLibrary,
    'autoPlayNext': autoPlayNext,
    'shuffleEnabled': shuffleEnabled,
    'loopMode': loopMode.name,
    'librarySort': librarySort.name,
    'showVideo': showVideo,
    'crossfade': crossfade,
    'crossfadeDurationMs': crossfadeDurationMs,
    'gaplessPlayback': gaplessPlayback,
    'themeIndex': themeIndex,
    'equalizerEnabled': equalizerEnabled,
    'equalizerPreset': equalizerPreset.name,
    'equalizerGains': equalizerGains,
    'bassBoost': bassBoost,
    'virtualizer': virtualizer,
    'reverbEnabled': reverbEnabled,
    'reverbAmount': reverbAmount,
    'echoEnabled': echoEnabled,
    'echoAmount': echoAmount,
    'normalization': normalization,
    'loudnessEnhancer': loudnessEnhancer,
    'replayGainMode': replayGainMode.name,
    'replayGainPreamp': replayGainPreamp,
    'sleepTimerMinutes': sleepTimerMinutes,
    'autoPlaySimilar': autoPlaySimilar,
    'showLyrics': showLyrics,
    'showNotificationMetadata': showNotificationMetadata,
    'lastFmScrobbling': lastFmScrobbling,
    'lastFmApiKey': lastFmApiKey,
    'lastFmSessionKey': lastFmSessionKey,
  };

  static AppSettings fromJson(Map<String, dynamic> json) {
    final rawGains =
        (json['equalizerGains'] as List<dynamic>?)
            ?.map((e) => (e as num).toDouble())
            .toList() ??
        const [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0];
    final gains = rawGains.length == 10
        ? rawGains
        : (rawGains.length < 10
              ? [...rawGains, ...List<double>.filled(10 - rawGains.length, 0.0)]
              : rawGains.sublist(0, 10));
    return AppSettings(
      volume: (json['volume'] as num?)?.toDouble() ?? 1.0,
      speed: (json['speed'] as num?)?.toDouble() ?? 1.0,
      spectrumBars: json['spectrumBars'] as int? ?? 64,
      spectrumStyle: SpectrumStyle.values.firstWhere(
        (s) => s.name == json['spectrumStyle'],
        orElse: () => SpectrumStyle.bars,
      ),
      spectrumSmoothing:
          (json['spectrumSmoothing'] as num?)?.toDouble() ?? 0.80,
      spectrumSensitivity:
          (json['spectrumSensitivity'] as num?)?.toDouble() ?? 1.0,
      primaryColor: Color(json['primaryColor'] as int? ?? 0xFF8A2BE2),
      secondaryColor: Color(json['secondaryColor'] as int? ?? 0xFF00E5FF),
      persistLibrary: json['persistLibrary'] as bool? ?? true,
      autoPlayNext: json['autoPlayNext'] as bool? ?? true,
      shuffleEnabled: json['shuffleEnabled'] as bool? ?? false,
      loopMode: LoopModeOption.values.firstWhere(
        (l) => l.name == json['loopMode'],
        orElse: () => LoopModeOption.off,
      ),
      librarySort: LibrarySort.values.firstWhere(
        (s) => s.name == json['librarySort'],
        orElse: () => LibrarySort.dateAdded,
      ),
      showVideo: json['showVideo'] as bool? ?? true,
      crossfade: json['crossfade'] as bool? ?? false,
      crossfadeDurationMs: json['crossfadeDurationMs'] as int? ?? 2000,
      gaplessPlayback: json['gaplessPlayback'] as bool? ?? true,
      themeIndex: json['themeIndex'] as int? ?? 0,
      equalizerEnabled: json['equalizerEnabled'] as bool? ?? false,
      equalizerPreset: EqualizerPreset.values.firstWhere(
        (e) => e.name == json['equalizerPreset'],
        orElse: () => EqualizerPreset.flat,
      ),
      equalizerGains: gains,
      bassBoost: (json['bassBoost'] as num?)?.toDouble() ?? 0.0,
      virtualizer: (json['virtualizer'] as num?)?.toDouble() ?? 0.0,
      reverbEnabled: json['reverbEnabled'] as bool? ?? false,
      reverbAmount: (json['reverbAmount'] as num?)?.toDouble() ?? 0.0,
      echoEnabled: json['echoEnabled'] as bool? ?? false,
      echoAmount: (json['echoAmount'] as num?)?.toDouble() ?? 0.0,
      normalization: json['normalization'] as bool? ?? false,
      loudnessEnhancer: (json['loudnessEnhancer'] as num?)?.toDouble() ?? 0.0,
      replayGainMode: ReplayGainMode.values.firstWhere(
        (m) => m.name == json['replayGainMode'],
        orElse: () => ReplayGainMode.off,
      ),
      replayGainPreamp: (json['replayGainPreamp'] as num?)?.toDouble() ?? 0.0,
      sleepTimerMinutes: json['sleepTimerMinutes'] as int? ?? 0,
      autoPlaySimilar: json['autoPlaySimilar'] as bool? ?? true,
      showLyrics: json['showLyrics'] as bool? ?? true,
      showNotificationMetadata:
          json['showNotificationMetadata'] as bool? ?? false,
      lastFmScrobbling: json['lastFmScrobbling'] as bool? ?? false,
      lastFmApiKey: json['lastFmApiKey'] as String? ?? '',
      lastFmSessionKey: json['lastFmSessionKey'] as String? ?? '',
    );
  }
}

class EqualizerPresets {
  const EqualizerPresets._();

  static const Map<EqualizerPreset, String> names = {
    EqualizerPreset.flat: 'Flat',
    EqualizerPreset.rock: 'Rock',
    EqualizerPreset.pop: 'Pop',
    EqualizerPreset.jazz: 'Jazz',
    EqualizerPreset.classical: 'Classical',
    EqualizerPreset.bassBoost: 'Bass Boost',
    EqualizerPreset.trebleBoost: 'Treble Boost',
    EqualizerPreset.vocal: 'Vocal',
    EqualizerPreset.electronic: 'Electronic',
    EqualizerPreset.acoustic: 'Acoustic',
    EqualizerPreset.hipHop: 'Hip Hop',
    EqualizerPreset.latin: 'Latin',
    EqualizerPreset.lounge: 'Lounge',
    EqualizerPreset.piano: 'Piano',
    EqualizerPreset.rb: 'R&B',
    EqualizerPreset.user: 'Custom',
  };

  static const List<int> centerFreqs = [
    31,
    62,
    125,
    250,
    500,
    1000,
    2000,
    4000,
    8000,
    16000,
  ];

  static const Map<EqualizerPreset, List<double>> gains = {
    EqualizerPreset.flat: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    EqualizerPreset.rock: [5, 4, 3, 1, -1, -1, 2, 3, 4, 5],
    EqualizerPreset.pop: [-1, 2, 4, 5, 3, 1, -1, -1, 1, 2],
    EqualizerPreset.jazz: [3, 2, 1, 2, -2, -2, 0, 1, 2, 3],
    EqualizerPreset.classical: [4, 3, 2, 0, 0, 0, -2, -2, -1, 3],
    EqualizerPreset.bassBoost: [8, 6, 4, 2, 0, 0, 0, 0, 0, 0],
    EqualizerPreset.trebleBoost: [0, 0, 0, 0, 0, 1, 3, 5, 6, 7],
    EqualizerPreset.vocal: [-2, -1, 0, 2, 4, 4, 3, 1, 0, -1],
    EqualizerPreset.electronic: [5, 4, 1, 0, -2, 1, 0, 0, 3, 5],
    EqualizerPreset.acoustic: [3, 3, 2, 1, 2, 2, 3, 4, 3, 2],
    EqualizerPreset.hipHop: [6, 5, 2, 3, -1, -1, 1, 0, 2, 3],
    EqualizerPreset.latin: [3, 2, 1, 2, -1, -1, 0, 1, 2, 3],
    EqualizerPreset.lounge: [-2, -1, 0, 1, 3, 3, 1, 0, -1, -2],
    EqualizerPreset.piano: [2, 1, 0, 2, 3, 2, 1, 3, 2, 1],
    EqualizerPreset.rb: [3, 7, 6, 1, -2, -1, 2, 2, 3, 4],
  };
}
