import 'dart:ffi' as ffi;
import 'dart:io';

typedef InitAudioEngineC = ffi.Void Function();
typedef DisposeAudioEngineC = ffi.Void Function();
typedef SetPlayingC = ffi.Void Function(ffi.Int32 playing);
typedef SetEqBandGainC = ffi.Void Function(ffi.Int32 band, ffi.Float gain);
typedef GetFftDataC = ffi.Void Function(ffi.Pointer<ffi.Float> outData, ffi.Int32 size);
typedef SetEqEnabledC = ffi.Void Function(ffi.Int32 enabled);
typedef SetBassBoostFreqC = ffi.Void Function(ffi.Float freq);
typedef SetBassBoostGainC = ffi.Void Function(ffi.Float gainDb);
typedef SetBassBoostStrengthC = ffi.Void Function(ffi.Float strength);
typedef SetVirtualizerStrengthC = ffi.Void Function(ffi.Float strength);
typedef SetLoudnessStrengthC = ffi.Void Function(ffi.Float strength);
typedef SetLoudnessMaxGainC = ffi.Void Function(ffi.Float maxGainDb);
typedef SetClarityC = ffi.Void Function(ffi.Float strength);
typedef SetDynamicBassC = ffi.Void Function(ffi.Float strength);
typedef SetAmbianceC = ffi.Void Function(ffi.Float strength);

typedef InitAudioEngine = void Function();
typedef DisposeAudioEngine = void Function();
typedef SetPlaying = void Function(int playing);
typedef SetEqBandGain = void Function(int band, double gain);
typedef GetFftData = void Function(ffi.Pointer<ffi.Float> outData, int size);
typedef SetEqEnabled = void Function(int enabled);
typedef SetBassBoostFreq = void Function(double freq);
typedef SetBassBoostGain = void Function(double gainDb);
typedef SetBassBoostStrength = void Function(double strength);
typedef SetVirtualizerStrength = void Function(double strength);
typedef SetLoudnessStrength = void Function(double strength);
typedef SetLoudnessMaxGain = void Function(double maxGainDb);
typedef SetClarity = void Function(double strength);
typedef SetDynamicBass = void Function(double strength);
typedef SetAmbiance = void Function(double strength);

class AudioEngineBindings {
  late final ffi.DynamicLibrary _lib;

  late final InitAudioEngine initAudioEngine;
  late final DisposeAudioEngine disposeAudioEngine;
  late final SetPlaying setPlaying;
  late final SetEqBandGain setEqBandGain;
  late final GetFftData getFftData;
  late final SetEqEnabled setEqEnabled;
  late final SetBassBoostFreq setBassBoostFreq;
  late final SetBassBoostGain setBassBoostGain;
  late final SetBassBoostStrength setBassBoostStrength;
  late final SetVirtualizerStrength setVirtualizerStrength;
  late final SetLoudnessStrength setLoudnessStrength;
  late final SetLoudnessMaxGain setLoudnessMaxGain;
  late final SetClarity setClarity;
  late final SetDynamicBass setDynamicBass;
  late final SetAmbiance setAmbiance;

  AudioEngineBindings() {
    _lib = _loadLibrary();

    initAudioEngine = _lib
        .lookup<ffi.NativeFunction<InitAudioEngineC>>('init_audio_engine')
        .asFunction<InitAudioEngine>();

    disposeAudioEngine = _lib
        .lookup<ffi.NativeFunction<DisposeAudioEngineC>>('dispose_audio_engine')
        .asFunction<DisposeAudioEngine>();

    setPlaying = _lib
        .lookup<ffi.NativeFunction<SetPlayingC>>('set_playing')
        .asFunction<SetPlaying>();

    setEqBandGain = _lib
        .lookup<ffi.NativeFunction<SetEqBandGainC>>('set_eq_band_gain')
        .asFunction<SetEqBandGain>();

    getFftData = _lib
        .lookup<ffi.NativeFunction<GetFftDataC>>('get_fft_data')
        .asFunction<GetFftData>();

    setEqEnabled = _lib
        .lookup<ffi.NativeFunction<SetEqEnabledC>>('set_eq_enabled')
        .asFunction<SetEqEnabled>();

    setBassBoostFreq = _lib
        .lookup<ffi.NativeFunction<SetBassBoostFreqC>>('set_bass_boost_freq')
        .asFunction<SetBassBoostFreq>();

    setBassBoostGain = _lib
        .lookup<ffi.NativeFunction<SetBassBoostGainC>>('set_bass_boost_gain')
        .asFunction<SetBassBoostGain>();

    setBassBoostStrength = _lib
        .lookup<ffi.NativeFunction<SetBassBoostStrengthC>>('set_bass_boost_strength')
        .asFunction<SetBassBoostStrength>();

    setVirtualizerStrength = _lib
        .lookup<ffi.NativeFunction<SetVirtualizerStrengthC>>('set_virtualizer_strength')
        .asFunction<SetVirtualizerStrength>();

    setLoudnessStrength = _lib
        .lookup<ffi.NativeFunction<SetLoudnessStrengthC>>('set_loudness_strength')
        .asFunction<SetLoudnessStrength>();

    setLoudnessMaxGain = _lib
        .lookup<ffi.NativeFunction<SetLoudnessMaxGainC>>('set_loudness_max_gain')
        .asFunction<SetLoudnessMaxGain>();

    setClarity = _lib
        .lookup<ffi.NativeFunction<SetClarityC>>('set_clarity')
        .asFunction<SetClarity>();

    setDynamicBass = _lib
        .lookup<ffi.NativeFunction<SetDynamicBassC>>('set_dynamic_bass')
        .asFunction<SetDynamicBass>();

    setAmbiance = _lib
        .lookup<ffi.NativeFunction<SetAmbianceC>>('set_ambiance')
        .asFunction<SetAmbiance>();
  }

  ffi.DynamicLibrary _loadLibrary() {
    if (Platform.isAndroid) {
      return ffi.DynamicLibrary.open('libzenith_audio_engine.so');
    }
    throw UnsupportedError('Unsupported platform: ${Platform.operatingSystem}');
  }
}
