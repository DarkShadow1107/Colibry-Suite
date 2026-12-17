enum AudioFormat { aac256, mp3V0, mp3Cbr320, flac, wav, ogg, opus }

enum ConversionEngine { mediaCodec, ffmpeg }

enum FormatAvailability { checking, supported, unsupported }

/// Stable format definitions used for dispatch, filenames, and persistence.
///
/// Codec and muxer names are deliberately allowlisted here. They are never
/// accepted from user input or passed through a shell.
class AudioFormatProfile {
  final AudioFormat format;
  final String id;
  final String label;
  final String extension;
  final String mimeType;
  final int bitrate;
  final List<String> encoderCandidates;
  final List<String> muxerCandidates;

  const AudioFormatProfile({
    required this.format,
    required this.id,
    required this.label,
    required this.extension,
    required this.mimeType,
    required this.bitrate,
    required this.encoderCandidates,
    required this.muxerCandidates,
  });

  bool get isLossless =>
      format == AudioFormat.flac || format == AudioFormat.wav;

  String? selectEncoder(Iterable<String> availableEncoders) {
    final available = availableEncoders
        .map((value) => value.trim().toLowerCase())
        .toSet();
    for (final candidate in encoderCandidates) {
      if (available.contains(candidate)) return candidate;
    }
    return null;
  }

  String? selectMuxer(Iterable<String> availableMuxers) {
    final available = availableMuxers
        .map((value) => value.trim().toLowerCase())
        .toSet();
    for (final candidate in muxerCandidates) {
      if (available.contains(candidate)) return candidate;
    }
    return null;
  }

  /// Returns only arguments owned by this profile.
  List<String> ffmpegCodecArguments({
    required String encoder,
    required String muxer,
    int? bitrateOverride,
  }) {
    if (!encoderCandidates.contains(encoder)) {
      throw ArgumentError.value(
        encoder,
        'encoder',
        'Encoder is not allowlisted',
      );
    }
    if (!muxerCandidates.contains(muxer)) {
      throw ArgumentError.value(muxer, 'muxer', 'Muxer is not allowlisted');
    }

    final bitrateValue = (bitrateOverride ?? bitrate).clamp(32, 320);
    switch (format) {
      case AudioFormat.aac256:
        return <String>[
          '-c:a',
          encoder,
          '-b:a',
          '${bitrateValue}k',
          '-f',
          muxer,
        ];
      case AudioFormat.mp3V0:
        return <String>['-c:a', encoder, '-q:a', '0', '-f', muxer];
      case AudioFormat.mp3Cbr320:
        return <String>['-c:a', encoder, '-b:a', '320k', '-f', muxer];
      case AudioFormat.flac:
        return <String>[
          '-c:a',
          encoder,
          '-compression_level',
          '5',
          '-f',
          muxer,
        ];
      case AudioFormat.wav:
        return <String>['-c:a', encoder, '-sample_fmt', 's16', '-f', muxer];
      case AudioFormat.ogg:
        return <String>['-c:a', encoder, '-q:a', '5', '-f', muxer];
      case AudioFormat.opus:
        return <String>[
          '-c:a',
          encoder,
          '-b:a',
          '192k',
          '-vbr',
          'on',
          '-f',
          muxer,
        ];
    }
  }
}

const List<AudioFormatProfile> audioFormatProfiles = <AudioFormatProfile>[
  AudioFormatProfile(
    format: AudioFormat.aac256,
    id: 'aac256',
    label: 'AAC / M4A 256kbps',
    extension: 'm4a',
    mimeType: 'audio/mp4',
    bitrate: 256,
    encoderCandidates: <String>['aac'],
    muxerCandidates: <String>['ipod', 'mp4'],
  ),
  AudioFormatProfile(
    format: AudioFormat.mp3V0,
    id: 'mp3_v0',
    label: 'MP3 V0 (~245kbps)',
    extension: 'mp3',
    mimeType: 'audio/mpeg',
    bitrate: 245,
    encoderCandidates: <String>['libmp3lame'],
    muxerCandidates: <String>['mp3'],
  ),
  AudioFormatProfile(
    format: AudioFormat.mp3Cbr320,
    id: 'mp3_cbr320',
    label: 'MP3 320kbps CBR',
    extension: 'mp3',
    mimeType: 'audio/mpeg',
    bitrate: 320,
    encoderCandidates: <String>['libmp3lame', 'mp3'],
    muxerCandidates: <String>['mp3'],
  ),
  AudioFormatProfile(
    format: AudioFormat.flac,
    id: 'flac',
    label: 'FLAC (lossless)',
    extension: 'flac',
    mimeType: 'audio/flac',
    bitrate: 0,
    encoderCandidates: <String>['flac'],
    muxerCandidates: <String>['flac'],
  ),
  AudioFormatProfile(
    format: AudioFormat.wav,
    id: 'wav',
    label: 'WAV 16-bit PCM',
    extension: 'wav',
    mimeType: 'audio/wav',
    bitrate: 1411,
    encoderCandidates: <String>['pcm_s16le'],
    muxerCandidates: <String>['wav'],
  ),
  AudioFormatProfile(
    format: AudioFormat.ogg,
    id: 'ogg_vorbis',
    label: 'OGG Vorbis',
    extension: 'ogg',
    mimeType: 'audio/ogg',
    bitrate: 160,
    encoderCandidates: <String>['libvorbis', 'vorbis'],
    muxerCandidates: <String>['ogg'],
  ),
  AudioFormatProfile(
    format: AudioFormat.opus,
    id: 'opus',
    label: 'Opus 192kbps',
    extension: 'opus',
    mimeType: 'audio/opus',
    bitrate: 192,
    encoderCandidates: <String>['libopus'],
    muxerCandidates: <String>['opus'],
  ),
];

AudioFormatProfile audioFormatProfileFor(AudioFormat format) {
  return audioFormatProfiles.firstWhere((profile) => profile.format == format);
}

AudioFormat? audioFormatFromId(String? value) {
  final normalized = value?.trim().toLowerCase();
  switch (normalized) {
    case 'aac256':
    case 'aac':
    case 'm4a':
      return AudioFormat.aac256;
    case 'mp3_v0':
    case 'mp3v0':
      return AudioFormat.mp3V0;
    case 'mp3_cbr320':
    case 'mp3cbr320':
      return AudioFormat.mp3Cbr320;
    case 'flac':
      return AudioFormat.flac;
    case 'wav':
      return AudioFormat.wav;
    case 'ogg':
    case 'ogg_vorbis':
      return AudioFormat.ogg;
    case 'opus':
      return AudioFormat.opus;
    default:
      return null;
  }
}

extension AudioFormatX on AudioFormat {
  AudioFormatProfile get profile => audioFormatProfileFor(this);
  String get id => profile.id;
  String get label => profile.label;
  String get ext => profile.extension;
  String get mimeType => profile.mimeType;
  bool get isLossless => profile.isLossless;
  int get bitrate => profile.bitrate;
}

class AudioFormatCapability {
  final AudioFormatProfile profile;
  final FormatAvailability availability;
  final ConversionEngine? engine;
  final String? encoder;
  final String? muxer;
  final String reason;

  const AudioFormatCapability({
    required this.profile,
    required this.availability,
    this.engine,
    this.encoder,
    this.muxer,
    this.reason = '',
  });

  bool get isAvailable => availability == FormatAvailability.supported;

  String get engineLabel {
    switch (engine) {
      case ConversionEngine.mediaCodec:
        return 'DEVICE';
      case ConversionEngine.ffmpeg:
        return 'FFMPEG';
      case null:
        return '';
    }
  }
}

/// Runtime support state built from the native MediaCodec and FFmpeg probes.
class AudioFormatCapabilities {
  final bool known;
  final bool mediaCodecAac;
  final bool ffmpegAvailable;
  final Set<String> encoders;
  final Set<String> muxers;
  final String? error;

  const AudioFormatCapabilities({
    required this.known,
    required this.mediaCodecAac,
    required this.ffmpegAvailable,
    this.encoders = const <String>{},
    this.muxers = const <String>{},
    this.error,
  });

  const AudioFormatCapabilities.unknown()
    : known = false,
      mediaCodecAac = false,
      ffmpegAvailable = false,
      encoders = const <String>{},
      muxers = const <String>{},
      error = null;

  AudioFormatCapability supportFor(AudioFormat format) {
    final profile = audioFormatProfileFor(format);
    if (!known) {
      return AudioFormatCapability(
        profile: profile,
        availability: FormatAvailability.checking,
        reason: 'Checking device codec support',
      );
    }

    if (format == AudioFormat.aac256 && mediaCodecAac) {
      return AudioFormatCapability(
        profile: profile,
        availability: FormatAvailability.supported,
        engine: ConversionEngine.mediaCodec,
        reason: 'Android MediaCodec AAC encoder',
      );
    }

    final encoder = profile.selectEncoder(encoders);
    final muxer = profile.selectMuxer(muxers);
    if (ffmpegAvailable && encoder != null && muxer != null) {
      return AudioFormatCapability(
        profile: profile,
        availability: FormatAvailability.supported,
        engine: ConversionEngine.ffmpeg,
        encoder: encoder,
        muxer: muxer,
        reason: 'Bundled FFmpeg',
      );
    }

    final missing = <String>[];
    if (!ffmpegAvailable) missing.add('bundled FFmpeg');
    if (encoder == null) {
      missing.add('encoder ${profile.encoderCandidates.join(" or ")}');
    }
    if (muxer == null) {
      missing.add('muxer ${profile.muxerCandidates.join(" or ")}');
    }
    return AudioFormatCapability(
      profile: profile,
      availability: FormatAvailability.unsupported,
      reason: 'Unavailable: ${missing.join(', ')}',
    );
  }

  List<AudioFormatCapability> get all => audioFormatProfiles
      .map((profile) => supportFor(profile.format))
      .toList(growable: false);

  int get supportedCount =>
      all.where((capability) => capability.isAvailable).length;
}
