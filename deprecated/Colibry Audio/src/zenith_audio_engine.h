#ifndef ZENITH_AUDIO_ENGINE_H
#define ZENITH_AUDIO_ENGINE_H

#if defined(_WIN32)
#define FFI_EXPORT __declspec(dllexport)
#else
#define FFI_EXPORT __attribute__((visibility("default")))
#endif

#ifdef __cplusplus
extern "C" {
#endif

FFI_EXPORT void init_audio_engine();
FFI_EXPORT void dispose_audio_engine();
FFI_EXPORT void start_audio_output();
FFI_EXPORT void stop_audio_output();
FFI_EXPORT void set_playing(int playing);
FFI_EXPORT void set_eq_band_gain(int band, float gain);
FFI_EXPORT void get_fft_data(float* out_data, int size);

// Core Control & Bypass
FFI_EXPORT void set_eq_enabled(int enabled);

// Bass Boost, Virtualizer, Loudness
FFI_EXPORT void set_bass_boost_freq(float freq);
FFI_EXPORT void set_bass_boost_gain(float gain_db);
FFI_EXPORT void set_bass_boost_strength(float strength); // 0.0 to 1.0
FFI_EXPORT void set_virtualizer_strength(float strength); // 0.0 to 1.0
FFI_EXPORT void set_loudness_strength(float strength); // 0.0 to 1.0
FFI_EXPORT void set_loudness_max_gain(float max_gain_db);

// Clarity, Dynamic Bass, Ambiance
FFI_EXPORT void set_clarity(float strength); // 0.0 to 1.0
FFI_EXPORT void set_dynamic_bass(float strength); // 0.0 to 1.0
FFI_EXPORT void set_ambiance(float strength); // 0.0 to 1.0

// System Master Volume
FFI_EXPORT float get_system_volume();
FFI_EXPORT void set_system_volume(float volume);

// System Song Metadata Detection (SMTC on Windows)
FFI_EXPORT void get_system_media_metadata(char* out_title, int title_len, char* out_artist, int artist_len, int* out_is_playing);

// Local WAV File Playback
FFI_EXPORT int load_wav_file(const char* filepath);
FFI_EXPORT void stop_wav_playback();

// Windows-Specific System EQ routing (VB-Cable / VAC mode)
FFI_EXPORT void start_system_eq_routing(const char* input_id, const char* output_id);
FFI_EXPORT void stop_system_eq_routing();
FFI_EXPORT int is_system_eq_routing_active();
FFI_EXPORT const char* get_system_eq_routing_error();
FFI_EXPORT const char* get_input_devices_json();
FFI_EXPORT const char* get_output_devices_json();


#ifdef __cplusplus
}
#endif

#endif // ZENITH_AUDIO_ENGINE_H
