import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zenith_player/models/app_settings.dart';
import 'package:zenith_player/models/metadata_helper.dart';
import 'package:zenith_player/models/zenith_track.dart';
import 'package:zenith_player/services/player_service.dart';
import 'package:zenith_player/services/cover_art_cache.dart';
import 'package:zenith_player/services/spectrum_engine.dart';

void main() {
  test('AppSettings roundtrips JSON', () {
    final original = AppSettings(
      volume: 0.4,
      speed: 1.5,
      spectrumBars: 16,
      spectrumStyle: SpectrumStyle.particles,
      spectrumSmoothing: 0.6,
      spectrumSensitivity: 1.2,
      shuffleEnabled: true,
      loopMode: LoopModeOption.one,
      librarySort: LibrarySort.title,
      themeIndex: 2,
      equalizerEnabled: true,
      equalizerPreset: EqualizerPreset.rock,
      equalizerGains: EqualizerPresets.gains[EqualizerPreset.rock]!,
      bassBoost: 6.0,
      reverbEnabled: true,
      reverbAmount: 0.4,
      replayGainMode: ReplayGainMode.album,
      replayGainPreamp: -3.0,
      sleepTimerMinutes: 30,
      autoPlaySimilar: false,
      showLyrics: false,
      showNotificationMetadata: true,
    );
    final restored = AppSettings.fromJson(original.toJson());
    expect(restored.volume, original.volume);
    expect(restored.speed, original.speed);
    expect(restored.spectrumBars, original.spectrumBars);
    expect(restored.spectrumStyle, original.spectrumStyle);
    expect(restored.spectrumSmoothing, original.spectrumSmoothing);
    expect(restored.spectrumSensitivity, original.spectrumSensitivity);
    expect(restored.shuffleEnabled, original.shuffleEnabled);
    expect(restored.loopMode, original.loopMode);
    expect(restored.librarySort, original.librarySort);
    expect(restored.themeIndex, original.themeIndex);
    expect(restored.equalizerEnabled, original.equalizerEnabled);
    expect(restored.equalizerPreset, original.equalizerPreset);
    expect(restored.equalizerGains, original.equalizerGains);
    expect(restored.bassBoost, original.bassBoost);
    expect(restored.reverbEnabled, original.reverbEnabled);
    expect(restored.reverbAmount, original.reverbAmount);
    expect(restored.replayGainMode, original.replayGainMode);
    expect(restored.replayGainPreamp, original.replayGainPreamp);
    expect(restored.sleepTimerMinutes, original.sleepTimerMinutes);
    expect(restored.autoPlaySimilar, original.autoPlaySimilar);
    expect(restored.showLyrics, original.showLyrics);
    expect(restored.showNotificationMetadata, isTrue);
  });

  test('ZenithTrack serializes and detects kind', () {
    final track = ZenithTrack(
      filePath: r'C:\audio\song.flac',
      title: 'song',
      kind: MediaKind.audio,
      artist: 'Test Artist',
      album: 'Test Album',
      isFavorite: true,
      duration: const Duration(minutes: 4, seconds: 12),
    );
    final restored = ZenithTrack.fromJson(track.toJson());
    expect(restored.filePath, track.filePath);
    expect(restored.title, track.title);
    expect(restored.kind, MediaKind.audio);
    expect(restored.artist, 'Test Artist');
    expect(restored.album, 'Test Album');
    expect(restored.isFavorite, true);
    expect(restored.duration, track.duration);

    expect(ZenithTrack.detectKindFromExtension('mp4'), MediaKind.video);
    expect(ZenithTrack.detectKindFromExtension('ogg'), MediaKind.audio);
    expect(ZenithTrack.detectKindFromExtension('xyz'), MediaKind.unknown);
  });

  test('MetadataHelper enriches track', () {
    final sep = Platform.pathSeparator;
    final t = ZenithTrack(
      filePath: 'C:${sep}music${sep}Artist${sep}Album${sep}song.mp3',
    );
    MetadataHelper.enrich(t);
    expect(t.artist, 'Artist');
    expect(t.album, 'Album');
  });

  test('EqualizerPresets expose 10 bands for each preset', () {
    for (final entry in EqualizerPresets.gains.entries) {
      expect(
        entry.value.length,
        10,
        reason: 'Preset ${entry.key.name} should have 10 bands',
      );
    }
    expect(EqualizerPresets.centerFreqs.length, 10);
  });

  test('SpectrumEngine ticks within bounds and accepts FFT', () {
    final engine = SpectrumEngine(barCount: 32);
    engine.setActive(true, seedKey: 'test');
    for (int i = 0; i < 10; i++) {
      engine.tick(0.05);
    }
    for (final a in engine.amplitudes) {
      expect(a, greaterThanOrEqualTo(0.0));
      expect(a, lessThanOrEqualTo(1.0));
    }
    // Now feed real FFT data and verify it overrides the procedural output.
    engine.pushFftSample(List<double>.filled(64, 0.5));
    expect(engine.hasRealFft, isTrue);
    engine.tick(0.05);
    for (final a in engine.amplitudes) {
      expect(a, greaterThanOrEqualTo(0.0));
      expect(a, lessThanOrEqualTo(1.0));
    }
    engine.clearFft();
    expect(engine.hasRealFft, isFalse);
  });

  test('PlaybackProgress exposes a clamped, precise fraction', () {
    const progress = PlaybackProgress(
      position: Duration(seconds: 75),
      duration: Duration(minutes: 1),
      isPlaying: true,
      isBuffering: false,
    );
    expect(progress.fraction, 1.0);
    expect(progress.isPlaying, isTrue);
    expect(progress.isBuffering, isFalse);
  });

  test('CoverArtCache enforces entry and byte limits', () {
    final cache = CoverArtCache(maxEntries: 1, maxBytes: 4);
    cache.put('first', Uint8List.fromList([1, 2, 3, 4]));
    cache.put('too-large', Uint8List.fromList([1, 2, 3, 4, 5]));
    expect(cache.get('too-large'), isNull);
    cache.put('second', Uint8List.fromList([5, 6]));
    expect(cache.get('first'), isNull);
    expect(cache.get('second'), isNotNull);
    expect(cache.sizeBytes, 2);
  });
}
