#include "zenith_audio_engine.h"
#include <cmath>
#include <thread>
#include <atomic>
#include <vector>
#include <complex>
#include <mutex>
#include <algorithm>
#include <cstring>

#if defined(_WIN32)
#include <windows.h>
#include <mmsystem.h>
#include <mmdeviceapi.h>
#include <audioclient.h>
#include <endpointvolume.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.Media.Control.h>
#pragma comment(lib, "winmm")
#pragma comment(lib, "windowsapp")
#elif defined(__ANDROID__)
#include <SLES/OpenSLES.h>
#include <SLES/OpenSLES_Android.h>
#include <android/log.h>
#define LOGI(...) __android_log_print(ANDROID_LOG_INFO, "ZenithAudio", __VA_ARGS__)
#define LOGE(...) __android_log_print(ANDROID_LOG_ERROR, "ZenithAudio", __VA_ARGS__)
#endif

// --- Constants ---
const float PI = 3.1415926535f;
const float SAMPLE_RATE = 44100.0f;
const int NUM_BANDS = 10;
const int FFT_SIZE = 1024;

// --- DSP: Biquad Filter ---
struct Biquad {
    float b0 = 1.0f, b1 = 0.0f, b2 = 0.0f;
    float a1 = 0.0f, a2 = 0.0f;
    
    // Left channel states
    float x1 = 0.0f, x2 = 0.0f;
    float y1 = 0.0f, y2 = 0.0f;
    
    // Right channel states
    float rx1 = 0.0f, rx2 = 0.0f;
    float ry1 = 0.0f, ry2 = 0.0f;

    void updatePeakingEQ(float centerFreq, float sampleRate, float Q, float gainDb) {
        float A = powf(10.0f, gainDb / 40.0f);
        float w0 = 2.0f * PI * centerFreq / sampleRate;
        float alpha = sinf(w0) / (2.0f * Q);
        float cosW0 = cosf(w0);

        float a0 = 1.0f + alpha / A;
        b0 = (1.0f + alpha * A) / a0;
        b1 = (-2.0f * cosW0) / a0;
        b2 = (1.0f - alpha * A) / a0;
        a1 = (-2.0f * cosW0) / a0;
        a2 = (1.0f - alpha / A) / a0;
    }

    void updateLowShelf(float cutoffFreq, float sampleRate, float gainDb) {
        float A = powf(10.0f, gainDb / 40.0f);
        float w0 = 2.0f * PI * cutoffFreq / sampleRate;
        float alpha = sinf(w0) / 2.0f * sqrtf(2.0f); // Q = 0.707 (slope S = 1)
        float cosW0 = cosf(w0);
        float beta = 2.0f * sqrtf(A) * alpha;

        float a0 = (A + 1.0f) + (A - 1.0f) * cosW0 + beta;
        b0 = (A * ((A + 1.0f) - (A - 1.0f) * cosW0 + beta)) / a0;
        b1 = (2.0f * A * ((A - 1.0f) - (A + 1.0f) * cosW0)) / a0;
        b2 = (A * ((A + 1.0f) - (A - 1.0f) * cosW0 - beta)) / a0;
        a1 = (-2.0f * ((A - 1.0f) + (A + 1.0f) * cosW0)) / a0;
        a2 = ((A + 1.0f) + (A - 1.0f) * cosW0 - beta) / a0;
    }

    float process(float input, int channel) {
        if (channel == 0) {
            float output = b0 * input + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2;
            x2 = x1;
            x1 = input;
            y2 = y1;
            y1 = output;
            return output;
        } else {
            float output = b0 * input + b1 * rx1 + b2 * rx2 - a1 * ry1 - a2 * ry2;
            rx2 = rx1;
            rx1 = input;
            ry2 = ry1;
            ry1 = output;
            return output;
        }
    }
};

// --- Local WAV Player ---
struct WavPlayer {
    std::vector<short> samples;
    std::atomic<size_t> readPos{0};
    std::atomic<bool> active{false};
    int channels = 2;
    int sampleRate = 44100;
    std::mutex mutex;

    bool load(const char* filepath) {
        std::lock_guard<std::mutex> lock(mutex);
        active = false;
        samples.clear();

        FILE* f = nullptr;
#if defined(_WIN32)
        fopen_s(&f, filepath, "rb");
#else
        f = fopen(filepath, "rb");
#endif
        if (!f) return false;

        char header[44];
        if (fread(header, 1, 44, f) != 44) {
            fclose(f);
            return false;
        }

        if (strncmp(header, "RIFF", 4) != 0 || strncmp(header + 8, "WAVE", 4) != 0) {
            fclose(f);
            return false;
        }

        channels = *reinterpret_cast<short*>(header + 22);
        sampleRate = *reinterpret_cast<int*>(header + 24);
        short bitsPerSample = *reinterpret_cast<short*>(header + 34);
        int dataSize = *reinterpret_cast<int*>(header + 40);

        std::vector<char> rawData(dataSize);
        size_t bytesRead = fread(rawData.data(), 1, dataSize, f);
        fclose(f);

        if (bytesRead == 0) return false;

        if (bitsPerSample == 16) {
            short* shortData = reinterpret_cast<short*>(rawData.data());
            size_t numSamples = bytesRead / 2;
            samples.assign(shortData, shortData + numSamples);
        } else if (bitsPerSample == 8) {
            unsigned char* charData = reinterpret_cast<unsigned char*>(rawData.data());
            samples.resize(bytesRead);
            for (int i = 0; i < bytesRead; i++) {
                samples[i] = static_cast<short>((charData[i] - 128) * 256);
            }
        } else {
            return false;
        }

        readPos = 0;
        active = true;
        return true;
    }

    float getNextSample(int channel) {
        if (!active || samples.empty()) return 0.0f;

        size_t pos = readPos.load();
        if (pos >= samples.size()) {
            readPos.store(0);
            pos = 0;
        }

        float val = 0.0f;
        if (channels == 2) {
            val = samples[pos + channel] / 32768.0f;
            if (channel == 1) {
                readPos.fetch_add(2);
            }
        } else {
            val = samples[pos] / 32768.0f;
            if (channel == 1) {
                readPos.fetch_add(1);
            }
        }
        return val;
    }

    void stop() {
        active = false;
        std::lock_guard<std::mutex> lock(mutex);
        samples.clear();
        readPos = 0;
    }
};

WavPlayer g_wavPlayer;

// --- Global Engine State ---
std::atomic<bool> g_initialized{false};
std::atomic<bool> g_playing{false};
std::thread g_audioThread;

float g_bandGains[NUM_BANDS] = {0.0f};
float g_bandFrequencies[NUM_BANDS] = {32.0f, 64.0f, 125.0f, 250.0f, 500.0f, 1000.0f, 2000.0f, 4000.0f, 8000.0f, 16000.0f};
Biquad g_filters[NUM_BANDS];
std::mutex g_dspMutex;

// DSP Parameters
std::atomic<bool> g_eqEnabled{true};
std::atomic<float> g_bassBoostFreq{80.0f};
std::atomic<float> g_bassBoostGain{15.0f};
std::atomic<float> g_bassBoostStrength{0.0f}; // 0.0 to 1.0
std::atomic<float> g_virtualizerStrength{0.0f}; // 0.0 to 1.0
std::atomic<float> g_loudnessStrength{0.0f}; // 0.0 to 1.0
std::atomic<float> g_loudnessMaxGain{20.0f};
std::atomic<float> g_ambianceStrength{0.0f}; // 0.0 to 1.0
std::atomic<float> g_clarityStrength{0.0f};  // 0.0 to 1.0
std::atomic<float> g_dynamicBassStrength{0.0f}; // 0.0 to 1.0

Biquad g_bassFilter; // Low peaking EQ for bass boost

// Ambient Synthesizer State
float g_phases[5] = {0.0f};
float g_synthFreqs[5] = {130.81f, 155.56f, 196.00f, 233.08f, 293.66f};
float g_lfoPhase = 0.0f;

// FFT & Spectrum State
typedef std::complex<float> Complex;
std::vector<float> g_fftCircularBuffer(FFT_SIZE, 0.0f);
int g_fftWritePos = 0;
std::vector<float> g_fftOutput(FFT_SIZE / 2, 0.0f);
std::mutex g_fftMutex;

// --- Cooley-Tukey Radix-2 FFT ---
void fft(std::vector<Complex>& a) {
    int n = static_cast<int>(a.size());
    if (n <= 1) return;

    std::vector<Complex> a0(n / 2), a1(n / 2);
    for (int i = 0; 2 * i < n; i++) {
        a0[i] = a[2 * i];
        a1[i] = a[2 * i + 1];
    }
    fft(a0);
    fft(a1);

    float angle = 2.0f * PI / n;
    Complex w(1.0f), wn(cosf(angle), -sinf(angle));
    for (int i = 0; 2 * i < n; i++) {
        a[i] = a0[i] + w * a1[i];
        a[i + n / 2] = a0[i] - w * a1[i];
        w *= wn;
    }
}

void pushFftSample(float sample) {
    g_fftCircularBuffer[g_fftWritePos] = sample;
    g_fftWritePos = (g_fftWritePos + 1) % FFT_SIZE;
}

void updateFftData() {
    std::vector<Complex> buffer(FFT_SIZE);
    
    int readPos = g_fftWritePos;
    for (int i = 0; i < FFT_SIZE; i++) {
        float sample = g_fftCircularBuffer[readPos];
        readPos = (readPos + 1) % FFT_SIZE;
        
        float window = 0.5f * (1.0f - cosf(2.0f * PI * i / (FFT_SIZE - 1)));
        buffer[i] = Complex(sample * window, 0.0f);
    }

    fft(buffer);

    std::lock_guard<std::mutex> lock(g_fftMutex);
    for (int i = 0; i < FFT_SIZE / 2; i++) {
        float mag = std::abs(buffer[i]) * (4.0f / FFT_SIZE);
        // Attack/Decay dynamic smoothing for visual excellence (prevents flickering)
        if (mag > g_fftOutput[i]) {
            g_fftOutput[i] = g_fftOutput[i] * 0.15f + mag * 0.85f; // fast attack
        } else {
            g_fftOutput[i] = g_fftOutput[i] * 0.75f + mag * 0.25f; // slow decay
        }
    }
}

// --- Windows Loopback & SMTC & Volume ---
#if defined(_WIN32)
using namespace winrt::Windows::Media::Control;

GlobalSystemMediaTransportControlsSessionManager g_sessionManager = nullptr;
bool g_winrtInitialized = false;

void initWinRT() {
    if (g_winrtInitialized) return;
    try {
        winrt::init_apartment();
        g_sessionManager = GlobalSystemMediaTransportControlsSessionManager::RequestAsync().get();
        g_winrtInitialized = true;
    } catch (...) {
        g_winrtInitialized = false;
    }
}

// Forward declarations
void processStereoEffects(float& left, float& right);

// GUID Helper Functions to identify format subtypes without external ksmedia.h dependency
bool isPcmGuid(const GUID& guid) {
    // 00000001-0000-0010-8000-00aa00389b71
    return guid.Data1 == 0x00000001 &&
           guid.Data2 == 0x0000 &&
           guid.Data3 == 0x0010 &&
           guid.Data4[0] == 0x80 &&
           guid.Data4[1] == 0x00 &&
           guid.Data4[2] == 0x00 &&
           guid.Data4[3] == 0xaa &&
           guid.Data4[4] == 0x00 &&
           guid.Data4[5] == 0x38 &&
           guid.Data4[6] == 0x9b &&
           guid.Data4[7] == 0x71;
}

bool isFloatGuid(const GUID& guid) {
    // 00000003-0000-0010-8000-00aa00389b71
    return guid.Data1 == 0x00000003 &&
           guid.Data2 == 0x0000 &&
           guid.Data3 == 0x0010 &&
           guid.Data4[0] == 0x80 &&
           guid.Data4[1] == 0x00 &&
           guid.Data4[2] == 0x00 &&
           guid.Data4[3] == 0xaa &&
           guid.Data4[4] == 0x00 &&
           guid.Data4[5] == 0x38 &&
           guid.Data4[6] == 0x9b &&
           guid.Data4[7] == 0x71;
}

class WasapiLoopback {
public:
    std::thread m_thread;
    std::atomic<bool> m_running{false};

    void start() {
        if (m_running) return;
        m_running = true;
        m_thread = std::thread(&WasapiLoopback::run, this);
    }

    void stop() {
        m_running = false;
        if (m_thread.joinable()) {
            m_thread.join();
        }
    }

private:
    void run() {
        HRESULT hr = CoInitializeEx(NULL, COINIT_MULTITHREADED);
        if (FAILED(hr)) return;

        IMMDeviceEnumerator* enumerator = nullptr;
        hr = CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_ALL, __uuidof(IMMDeviceEnumerator), (void**)&enumerator);
        if (FAILED(hr) || !enumerator) {
            CoUninitialize();
            return;
        }

        IMMDevice* device = nullptr;
        hr = enumerator->GetDefaultAudioEndpoint(eRender, eConsole, &device);
        enumerator->Release();
        if (FAILED(hr) || !device) {
            CoUninitialize();
            return;
        }

        IAudioClient* audioClient = nullptr;
        hr = device->Activate(__uuidof(IAudioClient), CLSCTX_ALL, nullptr, (void**)&audioClient);
        device->Release();
        if (FAILED(hr) || !audioClient) {
            CoUninitialize();
            return;
        }

        WAVEFORMATEX* pwfx = nullptr;
        hr = audioClient->GetMixFormat(&pwfx);
        if (FAILED(hr) || !pwfx) {
            audioClient->Release();
            CoUninitialize();
            return;
        }

        hr = audioClient->Initialize(
            AUDCLNT_SHAREMODE_SHARED,
            AUDCLNT_STREAMFLAGS_LOOPBACK,
            10000000,
            0,
            pwfx,
            nullptr
        );

        if (FAILED(hr)) {
            CoTaskMemFree(pwfx);
            audioClient->Release();
            CoUninitialize();
            return;
        }

        IAudioCaptureClient* captureClient = nullptr;
        hr = audioClient->GetService(__uuidof(IAudioCaptureClient), (void**)&captureClient);
        if (FAILED(hr) || !captureClient) {
            CoTaskMemFree(pwfx);
            audioClient->Release();
            CoUninitialize();
            return;
        }

        hr = audioClient->Start();
        if (FAILED(hr)) {
            captureClient->Release();
            CoTaskMemFree(pwfx);
            audioClient->Release();
            CoUninitialize();
            return;
        }

        bool isFloat = true;
        if (pwfx->wFormatTag == WAVE_FORMAT_EXTENSIBLE) {
            WAVEFORMATEXTENSIBLE* pEx = reinterpret_cast<WAVEFORMATEXTENSIBLE*>(pwfx);
            if (isPcmGuid(pEx->SubFormat)) {
                isFloat = false;
            }
        } else if (pwfx->wFormatTag == WAVE_FORMAT_PCM) {
            isFloat = false;
        }
        int bitsPerSample = pwfx->wBitsPerSample;
        int blockAlign = pwfx->nBlockAlign;
        int numChannels = pwfx->nChannels;

        while (m_running) {
            UINT32 packetLength = 0;
            hr = captureClient->GetNextPacketSize(&packetLength);
            if (FAILED(hr)) break;

            while (packetLength > 0 && m_running) {
                BYTE* pData = nullptr;
                UINT32 numFramesRead = 0;
                DWORD flags = 0;

                hr = captureClient->GetBuffer(&pData, &numFramesRead, &flags, nullptr, nullptr);
                if (SUCCEEDED(hr)) {
                    if (!(flags & AUDCLNT_BUFFERFLAGS_SILENT) && pData != nullptr) {
                        if (isFloat) {
                            float* floatData = reinterpret_cast<float*>(pData);
                            for (UINT32 i = 0; i < numFramesRead; i++) {
                                float sample = floatData[i * numChannels];
                                pushFftSample(sample);
                            }
                        } else {
                            if (bitsPerSample == 16) {
                                short* intData = reinterpret_cast<short*>(pData);
                                for (UINT32 i = 0; i < numFramesRead; i++) {
                                    float sample = intData[i * numChannels] / 32768.0f;
                                    pushFftSample(sample);
                                }
                            } else if (bitsPerSample == 24) {
                                if (blockAlign == 4 * numChannels) { // 32-bit aligned 24-bit
                                    int32_t* intData = reinterpret_cast<int32_t*>(pData);
                                    for (UINT32 i = 0; i < numFramesRead; i++) {
                                        float sample = (intData[i * numChannels] >> 8) / 8388608.0f;
                                        pushFftSample(sample);
                                    }
                                } else { // Packed 24-bit (3 bytes per sample)
                                    BYTE* byteData = reinterpret_cast<BYTE*>(pData);
                                    for (UINT32 i = 0; i < numFramesRead; i++) {
                                        int idx = i * blockAlign;
                                        int32_t val = (byteData[idx] << 8) | (byteData[idx + 1] << 16) | (byteData[idx + 2] << 24);
                                        float sample = (val >> 8) / 8388608.0f;
                                        pushFftSample(sample);
                                    }
                                }
                            } else if (bitsPerSample == 32) {
                                int32_t* intData = reinterpret_cast<int32_t*>(pData);
                                for (UINT32 i = 0; i < numFramesRead; i++) {
                                    float sample = intData[i * numChannels] / 2147483648.0f;
                                    pushFftSample(sample);
                                }
                            } else {
                                for (UINT32 i = 0; i < numFramesRead; i++) {
                                    pushFftSample(0.0f);
                                }
                            }
                        }
                    } else {
                        for (UINT32 i = 0; i < numFramesRead; i++) {
                            pushFftSample(0.0f);
                        }
                    }
                    captureClient->ReleaseBuffer(numFramesRead);
                }
                hr = captureClient->GetNextPacketSize(&packetLength);
                if (FAILED(hr)) break;
            }
            Sleep(10);
        }

        audioClient->Stop();
        captureClient->Release();
        CoTaskMemFree(pwfx);
        audioClient->Release();
        CoUninitialize();
    }
};

WasapiLoopback g_loopback;

// --- Audio Router and Device Enumeration for Windows System-Wide EQ ---

std::string utf8_encode(const std::wstring &wstr) {
    if (wstr.empty()) return std::string();
    int size_needed = WideCharToMultiByte(CP_UTF8, 0, &wstr[0], (int)wstr.size(), NULL, 0, NULL, NULL);
    std::string strTo(size_needed, 0);
    WideCharToMultiByte(CP_UTF8, 0, &wstr[0], (int)wstr.size(), &strTo[0], size_needed, NULL, NULL);
    return strTo;
}

std::wstring utf8_decode(const std::string &str) {
    if (str.empty()) return std::wstring();
    int size_needed = MultiByteToWideChar(CP_UTF8, 0, &str[0], (int)str.size(), NULL, 0);
    std::wstring wstrTo(size_needed, 0);
    MultiByteToWideChar(CP_UTF8, 0, &str[0], (int)str.size(), &wstrTo[0], size_needed);
    return wstrTo;
}

void replaceString(std::string& str, const std::string& from, const std::string& to) {
    size_t start_pos = 0;
    while((start_pos = str.find(from, start_pos)) != std::string::npos) {
        str.replace(start_pos, from.length(), to);
        start_pos += to.length();
    }
}

// {A45C254E-DF1C-4EFD-8020-67D146A850E0}, 14
static const PROPERTYKEY Local_PKEY_Device_FriendlyName = { { 0xa45c254e, 0xdf1c, 0x4efd, { 0x80, 0x20, 0x67, 0xd1, 0x46, 0xa8, 0x50, 0xe0 } }, 14 };

struct AudioDevice {
    std::wstring id;
    std::wstring name;
};

std::vector<AudioDevice> enumerateDevices(EDataFlow dataFlow) {
    std::vector<AudioDevice> devices;
    
    IMMDeviceEnumerator* enumerator = nullptr;
    HRESULT hr = CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_ALL, __uuidof(IMMDeviceEnumerator), (void**)&enumerator);
    if (FAILED(hr) || !enumerator) return devices;
    
    IMMDeviceCollection* collection = nullptr;
    hr = enumerator->EnumAudioEndpoints(dataFlow, DEVICE_STATE_ACTIVE, &collection);
    if (SUCCEEDED(hr) && collection) {
        UINT count = 0;
        collection->GetCount(&count);
        for (UINT i = 0; i < count; ++i) {
            IMMDevice* device = nullptr;
            hr = collection->Item(i, &device);
            if (SUCCEEDED(hr) && device) {
                LPWSTR deviceId = nullptr;
                device->GetId(&deviceId);
                
                IPropertyStore* properties = nullptr;
                hr = device->OpenPropertyStore(STGM_READ, &properties);
                if (SUCCEEDED(hr) && properties) {
                    PROPVARIANT varName;
                    PropVariantInit(&varName);
                    hr = properties->GetValue(Local_PKEY_Device_FriendlyName, &varName);
                    if (SUCCEEDED(hr)) {
                        AudioDevice dev;
                        dev.id = deviceId;
                        dev.name = varName.pwszVal ? varName.pwszVal : L"Unknown Device";
                        devices.push_back(dev);
                        PropVariantClear(&varName);
                    }
                    properties->Release();
                }
                if (deviceId) CoTaskMemFree(deviceId);
                device->Release();
            }
        }
        collection->Release();
    }
    enumerator->Release();
    return devices;
}

// Linear resampling helper
void resample(const float* input, float ratio, float* output, int outputLength, int channels) {
    for (int i = 0; i < outputLength / channels; ++i) {
        float srcIdx = i * ratio;
        int idx0 = (int)srcIdx;
        int idx1 = idx0 + 1;
        float frac = srcIdx - idx0;
        
        for (int ch = 0; ch < channels; ++ch) {
            float val0 = input[idx0 * channels + ch];
            float val1 = input[idx1 * channels + ch];
            output[i * channels + ch] = val0 + frac * (val1 - val0);
        }
    }
}

class WasapiRouter {
public:
    std::thread m_thread;
    std::atomic<bool> m_running{false};
    std::atomic<bool> m_success{false};
    std::wstring m_inputId = L"";
    std::wstring m_outputId = L"";
    std::string m_lastError = "";

    void start(const wchar_t* inputId, const wchar_t* outputId) {
        stop();
        m_inputId = inputId ? inputId : L"";
        m_outputId = outputId ? outputId : L"";
        m_success = false;
        m_lastError = "";
        m_running = true;
        m_thread = std::thread(&WasapiRouter::run, this);
    }

    void stop() {
        m_running = false;
        if (m_thread.joinable()) {
            m_thread.join();
        }
    }

    bool isSuccess() const { return m_success.load(); }
    std::string getLastError() const { return m_lastError; }

private:
    void run() {
        HRESULT hr = CoInitializeEx(NULL, COINIT_MULTITHREADED);
        if (FAILED(hr)) {
            m_lastError = "COM initialization failed";
            return;
        }

        IMMDeviceEnumerator* enumerator = nullptr;
        hr = CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_ALL, __uuidof(IMMDeviceEnumerator), (void**)&enumerator);
        if (FAILED(hr) || !enumerator) {
            m_lastError = "Failed to create device enumerator";
            CoUninitialize();
            return;
        }

        IMMDevice* captureDevice = nullptr;
        bool useLoopback = false;
        if (m_inputId.empty()) {
            hr = enumerator->GetDefaultAudioEndpoint(eRender, eConsole, &captureDevice);
            useLoopback = true;
            if (FAILED(hr) || !captureDevice) {
                m_lastError = "Failed to get default render device";
            }
        } else {
            hr = enumerator->GetDevice(m_inputId.c_str(), &captureDevice);
            if (FAILED(hr) || !captureDevice) {
                m_lastError = "Failed to get input device";
            } else {
                IMMEndpoint* endpoint = nullptr;
                hr = captureDevice->QueryInterface(__uuidof(IMMEndpoint), (void**)&endpoint);
                if (SUCCEEDED(hr) && endpoint) {
                    EDataFlow flow;
                    hr = endpoint->GetDataFlow(&flow);
                    if (SUCCEEDED(hr)) {
                        useLoopback = (flow == eRender);
                    }
                    endpoint->Release();
                }
            }
        }

        IMMDevice* renderDevice = nullptr;
        if (m_outputId.empty()) {
            hr = enumerator->GetDefaultAudioEndpoint(eRender, eConsole, &renderDevice);
            if (FAILED(hr) || !renderDevice) {
                m_lastError = "Failed to get default render device";
            }
        } else {
            hr = enumerator->GetDevice(m_outputId.c_str(), &renderDevice);
            if (FAILED(hr) || !renderDevice) {
                m_lastError = "Failed to get output device";
            }
        }

        if (!captureDevice || !renderDevice) {
            if (captureDevice) captureDevice->Release();
            if (renderDevice) renderDevice->Release();
            enumerator->Release();
            CoUninitialize();
            return;
        }

        IAudioClient* captureClient = nullptr;
        hr = captureDevice->Activate(__uuidof(IAudioClient), CLSCTX_ALL, nullptr, (void**)&captureClient);
        captureDevice->Release();

        IAudioClient* renderClient = nullptr;
        hr = renderDevice->Activate(__uuidof(IAudioClient), CLSCTX_ALL, nullptr, (void**)&renderClient);
        renderDevice->Release();
        enumerator->Release();

        if (FAILED(hr) || !captureClient || !renderClient) {
            m_lastError = "Failed to activate audio clients";
            if (captureClient) captureClient->Release();
            if (renderClient) renderClient->Release();
            CoUninitialize();
            return;
        }

        WAVEFORMATEX* pwfxIn = nullptr;
        hr = captureClient->GetMixFormat(&pwfxIn);

        WAVEFORMATEX* pwfxOut = nullptr;
        hr = renderClient->GetMixFormat(&pwfxOut);

        if (FAILED(hr) || !pwfxIn || !pwfxOut) {
            m_lastError = "Failed to get mix format";
            if (pwfxIn) CoTaskMemFree(pwfxIn);
            if (pwfxOut) CoTaskMemFree(pwfxOut);
            captureClient->Release();
            renderClient->Release();
            CoUninitialize();
            return;
        }

        DWORD captureFlags = useLoopback ? AUDCLNT_STREAMFLAGS_LOOPBACK : 0;
        hr = captureClient->Initialize(AUDCLNT_SHAREMODE_SHARED, captureFlags, 10000000, 0, pwfxIn, nullptr);
        
        if (FAILED(hr)) {
            char errorBuf[512];
            if (useLoopback) {
                snprintf(errorBuf, sizeof(errorBuf), 
                    "Loopback capture failed (0x%08X). Make sure the virtual cable is set as DEFAULT playback device in Windows Sound Settings.", 
                    hr);
            } else {
                snprintf(errorBuf, sizeof(errorBuf), 
                    "Capture init failed (0x%08X). The device may be in exclusive mode or unavailable.", 
                    hr);
            }
            m_lastError = errorBuf;
            CoTaskMemFree(pwfxIn);
            CoTaskMemFree(pwfxOut);
            captureClient->Release();
            renderClient->Release();
            CoUninitialize();
            return;
        }

        hr = renderClient->Initialize(AUDCLNT_SHAREMODE_SHARED, 0, 10000000, 0, pwfxOut, nullptr);
        if (FAILED(hr)) {
            m_lastError = "Failed to initialize render client";
            CoTaskMemFree(pwfxIn);
            CoTaskMemFree(pwfxOut);
            captureClient->Release();
            renderClient->Release();
            CoUninitialize();
            return;
        }

        IAudioCaptureClient* captureClientService = nullptr;
        hr = captureClient->GetService(__uuidof(IAudioCaptureClient), (void**)&captureClientService);

        IAudioRenderClient* renderClientService = nullptr;
        hr = renderClient->GetService(__uuidof(IAudioRenderClient), (void**)&renderClientService);

        if (FAILED(hr) || !captureClientService || !renderClientService) {
            m_lastError = "Failed to get audio services";
            if (captureClientService) captureClientService->Release();
            if (renderClientService) renderClientService->Release();
            CoTaskMemFree(pwfxIn);
            CoTaskMemFree(pwfxOut);
            captureClient->Release();
            renderClient->Release();
            CoUninitialize();
            return;
        }

        UINT32 renderBufferFrameCount = 0;
        renderClient->GetBufferSize(&renderBufferFrameCount);

        hr = captureClient->Start();
        hr = renderClient->Start();

        m_success = true;

        std::vector<float> floatInputBuffer;

        while (m_running) {
            UINT32 packetLength = 0;
            hr = captureClientService->GetNextPacketSize(&packetLength);
            if (SUCCEEDED(hr) && packetLength > 0) {
                BYTE* pData = nullptr;
                UINT32 numFramesRead = 0;
                DWORD flags = 0;
                hr = captureClientService->GetBuffer(&pData, &numFramesRead, &flags, nullptr, nullptr);
                if (SUCCEEDED(hr) && numFramesRead > 0) {
                    int captureChannels = pwfxIn->nChannels;
                    int captureBits = pwfxIn->wBitsPerSample;
                    bool captureIsFloat = (pwfxIn->wFormatTag == WAVE_FORMAT_IEEE_FLOAT);
                    if (pwfxIn->wFormatTag == WAVE_FORMAT_EXTENSIBLE) {
                        WAVEFORMATEXTENSIBLE* pEx = reinterpret_cast<WAVEFORMATEXTENSIBLE*>(pwfxIn);
                        if (isFloatGuid(pEx->SubFormat)) {
                            captureIsFloat = true;
                        }
                    }

                    size_t startIdx = floatInputBuffer.size();
                    floatInputBuffer.resize(startIdx + numFramesRead * 2);

                    if (!(flags & AUDCLNT_BUFFERFLAGS_SILENT) && pData != nullptr) {
                        for (UINT32 f = 0; f < numFramesRead; ++f) {
                            float left = 0.0f;
                            float right = 0.0f;
                            if (captureIsFloat) {
                                float* fData = reinterpret_cast<float*>(pData) + (f * captureChannels);
                                left = fData[0];
                                right = (captureChannels > 1) ? fData[1] : left;
                            } else {
                                if (captureBits == 16) {
                                    short* sData = reinterpret_cast<short*>(pData) + (f * captureChannels);
                                    left = sData[0] / 32768.0f;
                                    right = (captureChannels > 1) ? sData[1] / 32768.0f : left;
                                } else if (captureBits == 24) {
                                    if (pwfxIn->nBlockAlign == 4 * captureChannels) {
                                        int32_t* iData = reinterpret_cast<int32_t*>(pData) + (f * captureChannels);
                                        left = (iData[0] >> 8) / 8388608.0f;
                                        right = (captureChannels > 1) ? (iData[1] >> 8) / 8388608.0f : left;
                                    } else {
                                        BYTE* bData = pData + (f * pwfxIn->nBlockAlign);
                                        int32_t valL = (bData[0] << 8) | (bData[1] << 16) | (bData[2] << 24);
                                        left = (valL >> 8) / 8388608.0f;
                                        if (captureChannels > 1) {
                                            int32_t valR = (bData[3] << 8) | (bData[4] << 16) | (bData[5] << 24);
                                            right = (valR >> 8) / 8388608.0f;
                                        } else {
                                            right = left;
                                        }
                                    }
                                } else if (captureBits == 32) {
                                    int32_t* iData = reinterpret_cast<int32_t*>(pData) + (f * captureChannels);
                                    left = iData[0] / 2147483648.0f;
                                    right = (captureChannels > 1) ? iData[1] / 2147483648.0f : left;
                                }
                            }

                            floatInputBuffer[startIdx + f * 2] = left;
                            floatInputBuffer[startIdx + f * 2 + 1] = right;
                            pushFftSample(left);
                        }
                    } else {
                        for (UINT32 f = 0; f < numFramesRead; ++f) {
                            floatInputBuffer[startIdx + f * 2] = 0.0f;
                            floatInputBuffer[startIdx + f * 2 + 1] = 0.0f;
                            pushFftSample(0.0f);
                        }
                    }
                    captureClientService->ReleaseBuffer(numFramesRead);
                }
            }

            UINT32 numFramesPadding = 0;
            hr = renderClient->GetCurrentPadding(&numFramesPadding);
            if (SUCCEEDED(hr)) {
                UINT32 numFramesAvailable = renderBufferFrameCount - numFramesPadding;
                if (numFramesAvailable > 128) {
                    UINT32 numFramesToWrite = (numFramesAvailable < 512) ? numFramesAvailable : 512;
                    double resampleRatio = (double)pwfxIn->nSamplesPerSec / pwfxOut->nSamplesPerSec;
                    UINT32 inputFramesConsumed = static_cast<UINT32>(numFramesToWrite * resampleRatio);
                    UINT32 inputFramesNeeded = inputFramesConsumed + 2;

                    if (floatInputBuffer.size() / 2 >= inputFramesNeeded) {
                        BYTE* pRenderData = nullptr;
                        hr = renderClientService->GetBuffer(numFramesToWrite, &pRenderData);
                        if (SUCCEEDED(hr) && pRenderData != nullptr) {
                            std::vector<float> resampledBuffer(numFramesToWrite * 2);
                            resample(floatInputBuffer.data(), (float)resampleRatio, resampledBuffer.data(), numFramesToWrite * 2, 2);

                            // Erase only consumed samples, leaving lookahead samples for the next block
                            floatInputBuffer.erase(floatInputBuffer.begin(), floatInputBuffer.begin() + (inputFramesConsumed * 2));

                            int renderChannels = pwfxOut->nChannels;
                            int renderBits = pwfxOut->wBitsPerSample;
                            bool renderIsFloat = (pwfxOut->wFormatTag == WAVE_FORMAT_IEEE_FLOAT);
                            if (pwfxOut->wFormatTag == WAVE_FORMAT_EXTENSIBLE) {
                                WAVEFORMATEXTENSIBLE* pEx = reinterpret_cast<WAVEFORMATEXTENSIBLE*>(pwfxOut);
                                if (isFloatGuid(pEx->SubFormat)) {
                                    renderIsFloat = true;
                                }
                            }

                            {
                                std::lock_guard<std::mutex> dspLock(g_dspMutex);
                                for (UINT32 f = 0; f < numFramesToWrite; ++f) {
                                    float left = resampledBuffer[f * 2];
                                    float right = resampledBuffer[f * 2 + 1];

                                    if (g_eqEnabled.load()) {
                                        for (int i = 0; i < NUM_BANDS; i++) {
                                            left = g_filters[i].process(left, 0);
                                            right = g_filters[i].process(right, 1);
                                        }
                                        left = g_bassFilter.process(left, 0);
                                        right = g_bassFilter.process(right, 1);
                                    }
                                    processStereoEffects(left, right);

                                    if (renderIsFloat) {
                                        float* fData = reinterpret_cast<float*>(pRenderData) + (f * renderChannels);
                                        fData[0] = left;
                                        if (renderChannels > 1) fData[1] = right;
                                        for (int ch = 2; ch < renderChannels; ++ch) fData[ch] = 0.0f;
                                    } else {
                                        if (renderBits == 16) {
                                            short* sData = reinterpret_cast<short*>(pRenderData) + (f * renderChannels);
                                            sData[0] = static_cast<short>(left * 32767.0f);
                                            if (renderChannels > 1) sData[1] = static_cast<short>(right * 32767.0f);
                                            for (int ch = 2; ch < renderChannels; ++ch) sData[ch] = 0;
                                        } else if (renderBits == 24) {
                                            int32_t valL = static_cast<int32_t>(left * 8388607.0f);
                                            int32_t valR = static_cast<int32_t>(right * 8388607.0f);
                                            if (pwfxOut->nBlockAlign == 4 * renderChannels) {
                                                int32_t* iData = reinterpret_cast<int32_t*>(pRenderData) + (f * renderChannels);
                                                iData[0] = valL << 8;
                                                if (renderChannels > 1) iData[1] = valR << 8;
                                                for (int ch = 2; ch < renderChannels; ++ch) iData[ch] = 0;
                                            } else {
                                                BYTE* bData = pRenderData + (f * pwfxOut->nBlockAlign);
                                                bData[0] = valL & 0xFF;
                                                bData[1] = (valL >> 8) & 0xFF;
                                                bData[2] = (valL >> 16) & 0xFF;
                                                if (renderChannels > 1) {
                                                    bData[3] = valR & 0xFF;
                                                    bData[4] = (valR >> 8) & 0xFF;
                                                    bData[5] = (valR >> 16) & 0xFF;
                                                }
                                            }
                                        } else if (renderBits == 32) {
                                            int32_t* iData = reinterpret_cast<int32_t*>(pRenderData) + (f * renderChannels);
                                            iData[0] = static_cast<int32_t>(left * 2147483647.0f);
                                            if (renderChannels > 1) iData[1] = static_cast<int32_t>(right * 2147483647.0f);
                                            for (int ch = 2; ch < renderChannels; ++ch) iData[ch] = 0;
                                        }
                                    }
                                }
                            }

                            renderClientService->ReleaseBuffer(numFramesToWrite, 0);
                        }
                    }
                }
            }

            Sleep(1);
        }

        captureClient->Stop();
        renderClient->Stop();
        captureClientService->Release();
        renderClientService->Release();
        CoTaskMemFree(pwfxIn);
        CoTaskMemFree(pwfxOut);
        captureClient->Release();
        renderClient->Release();
        CoUninitialize();
    }
};

WasapiRouter g_router;
std::atomic<bool> g_routingActive{false};

std::atomic<bool> g_audioOutputActive{false};
std::atomic<bool> g_metadataActive{false};

float winGetSystemVolume() {
    float volume = 0.0f;
    CoInitialize(NULL);
    IMMDeviceEnumerator* deviceEnumerator = NULL;
    CoCreateInstance(__uuidof(MMDeviceEnumerator), NULL, CLSCTX_INPROC_SERVER, __uuidof(IMMDeviceEnumerator), (LPVOID*)&deviceEnumerator);
    if (deviceEnumerator) {
        IMMDevice* defaultDevice = NULL;
        deviceEnumerator->GetDefaultAudioEndpoint(eRender, eConsole, &defaultDevice);
        if (defaultDevice) {
            IAudioEndpointVolume* endpointVolume = NULL;
            defaultDevice->Activate(__uuidof(IAudioEndpointVolume), CLSCTX_INPROC_SERVER, NULL, (LPVOID*)&endpointVolume);
            if (endpointVolume) {
                endpointVolume->GetMasterVolumeLevelScalar(&volume);
                endpointVolume->Release();
            }
            defaultDevice->Release();
        }
        deviceEnumerator->Release();
    }
    return volume;
}

void winSetSystemVolume(float volume) {
    CoInitialize(NULL);
    IMMDeviceEnumerator* deviceEnumerator = NULL;
    CoCreateInstance(__uuidof(MMDeviceEnumerator), NULL, CLSCTX_INPROC_SERVER, __uuidof(IMMDeviceEnumerator), (LPVOID*)&deviceEnumerator);
    if (deviceEnumerator) {
        IMMDevice* defaultDevice = NULL;
        deviceEnumerator->GetDefaultAudioEndpoint(eRender, eConsole, &defaultDevice);
        if (defaultDevice) {
            IAudioEndpointVolume* endpointVolume = NULL;
            defaultDevice->Activate(__uuidof(IAudioEndpointVolume), CLSCTX_INPROC_SERVER, NULL, (LPVOID*)&endpointVolume);
            if (endpointVolume) {
                endpointVolume->SetMasterVolumeLevelScalar(volume, NULL);
                endpointVolume->Release();
            }
            defaultDevice->Release();
        }
        deviceEnumerator->Release();
    }
}

// SMTC Background Worker Cache
std::thread g_metadataThread;
std::string g_cachedTitle = "";
std::string g_cachedArtist = "";
bool g_cachedIsPlaying = false;
std::mutex g_metadataMutex;

void winMetadataThread() {
    HRESULT hr = CoInitializeEx(NULL, COINIT_MULTITHREADED);
    if (FAILED(hr)) return;

    while (g_metadataActive.load()) {
        char tempTitle[256] = { 0 };
        char tempArtist[256] = { 0 };
        int tempIsPlaying = 0;

        try {
            auto manager = GlobalSystemMediaTransportControlsSessionManager::RequestAsync().get();
            if (manager) {
                auto session = manager.GetCurrentSession();
                bool currentIsPlaying = false;
                if (session) {
                    auto playbackInfo = session.GetPlaybackInfo();
                    if (playbackInfo && playbackInfo.PlaybackStatus() == GlobalSystemMediaTransportControlsSessionPlaybackStatus::Playing) {
                        currentIsPlaying = true;
                    }
                }

                if (!currentIsPlaying) {
                    auto sessions = manager.GetSessions();
                    if (sessions) {
                        for (uint32_t i = 0; i < sessions.Size(); ++i) {
                            auto s = sessions.GetAt(i);
                            if (s) {
                                auto playbackInfo = s.GetPlaybackInfo();
                                if (playbackInfo && playbackInfo.PlaybackStatus() == GlobalSystemMediaTransportControlsSessionPlaybackStatus::Playing) {
                                    session = s;
                                    currentIsPlaying = true;
                                    break;
                                }
                            }
                        }
                    }
                }

                if (!session) {
                    auto sessions = manager.GetSessions();
                    if (sessions && sessions.Size() > 0) {
                        session = sessions.GetAt(0);
                    }
                }

                if (session) {
                    auto mediaProperties = session.TryGetMediaPropertiesAsync().get();
                    std::wstring wTitle = mediaProperties.Title().c_str();
                    std::wstring wArtist = mediaProperties.Artist().c_str();

                    auto playbackInfo = session.GetPlaybackInfo();
                    bool isPlaying = (playbackInfo && playbackInfo.PlaybackStatus() == GlobalSystemMediaTransportControlsSessionPlaybackStatus::Playing);

                    WideCharToMultiByte(CP_UTF8, 0, wTitle.c_str(), -1, tempTitle, sizeof(tempTitle) - 1, NULL, NULL);
                    WideCharToMultiByte(CP_UTF8, 0, wArtist.c_str(), -1, tempArtist, sizeof(tempArtist) - 1, NULL, NULL);
                    tempIsPlaying = isPlaying ? 1 : 0;
                }
            }
        } catch (...) {
            // fail silent
        }

        {
            std::lock_guard<std::mutex> lock(g_metadataMutex);
            g_cachedTitle = tempTitle;
            g_cachedArtist = tempArtist;
            g_cachedIsPlaying = (tempIsPlaying != 0);
        }

        for (int i = 0; i < 50 && g_initialized; i++) {
            Sleep(10);
        }
    }

    CoUninitialize();
}

void winGetSystemMediaMetadata(char* out_title, int title_len, char* out_artist, int artist_len, int* out_is_playing) {
    std::lock_guard<std::mutex> lock(g_metadataMutex);
    strncpy_s(out_title, title_len, g_cachedTitle.c_str(), _TRUNCATE);
    strncpy_s(out_artist, artist_len, g_cachedArtist.c_str(), _TRUNCATE);
    *out_is_playing = g_cachedIsPlaying ? 1 : 0;
}
#endif

// --- Stereo Effects Processing ---
void processStereoEffects(float& left, float& right) {
    if (!g_eqEnabled.load()) return;
    
    // 1. Virtualizer (Haas Circular Cross-Delay + Mid-Side Expansion)
    float virtStrength = g_virtualizerStrength.load();
    if (virtStrength > 0.0f) {
        // 10ms delay line buffer for cross-delay at 44.1kHz (441 samples)
        static float delayBuffer[441] = { 0.0f };
        static int delayWritePos = 0;
        
        float delayedRight = delayBuffer[delayWritePos];
        delayBuffer[delayWritePos] = right;
        delayWritePos = (delayWritePos + 1) % 441;
        
        // Blend in a delayed right channel signal to create phase difference (spaciousness)
        right = right * (1.0f - virtStrength * 0.5f) + delayedRight * (virtStrength * 0.5f);
        
        float mid = (left + right) * 0.5f;
        float side = (left - right) * 0.5f;
        float sideMult = 1.0f + (virtStrength * 2.0f); // Scale side up to 3.0x
        left = mid + side * sideMult;
        right = mid - side * sideMult;
    }

    // 1b. Ambiance (Reverb / Spatial Echo)
    float ambStrength = g_ambianceStrength.load();
    if (ambStrength > 0.0f) {
        // Simple stereo feedback delay (echo/reverb)
        static float ambDelayL[882] = { 0.0f }; // 20ms at 44.1kHz
        static float ambDelayR[882] = { 0.0f };
        static int ambDelayPos = 0;
        
        float wetL = ambDelayL[ambDelayPos];
        float wetR = ambDelayR[ambDelayPos];
        
        float feedback = ambStrength * 0.4f;
        ambDelayL[ambDelayPos] = left + wetL * feedback;
        ambDelayR[ambDelayPos] = right + wetR * feedback;
        ambDelayPos = (ambDelayPos + 1) % 882;
        
        float mix = ambStrength * 0.3f;
        left = left * (1.0f - mix) + wetL * mix;
        right = right * (1.0f - mix) + wetR * mix;
    }
    
    // 2. Loudness Boost
    float loudStrength = g_loudnessStrength.load();
    float loudMax = g_loudnessMaxGain.load();
    float loudnessGainDb = loudStrength * loudMax;
    float loudnessGain = powf(10.0f, loudnessGainDb / 20.0f);
    left *= loudnessGain;
    right *= loudnessGain;
    
    // 3. Soft Limiter / Clipper
    auto softClip = [](float x) {
        if (x > 0.9f) {
            return 0.9f + 0.1f * tanhf((x - 0.9f) / 0.1f);
        } else if (x < -0.9f) {
            return -0.9f + 0.1f * tanhf((x + 0.9f) / 0.1f);
        }
        return x;
    };
    left = softClip(left);
    right = softClip(right);
    
    // Final clamp to safe limits
    if (left > 1.0f) left = 1.0f;
    if (left < -1.0f) left = -1.0f;
    if (right > 1.0f) right = 1.0f;
    if (right < -1.0f) right = -1.0f;
}

// --- Synthesizer & DSP Processing ---
float processSynthAndFiltersLockless(int channel) {
    if (!g_playing) {
        return 0.0f;
    }

    float rawSample = 0.0f;
    if (g_wavPlayer.active.load()) {
        rawSample = g_wavPlayer.getNextSample(channel);
    } else {
        float synthVal = 0.0f;
        float lfo = sinf(g_lfoPhase) * 0.3f + 0.7f;

        for (int i = 0; i < 5; i++) {
            float phase = g_phases[i];
            float wave = sinf(phase);
            wave += 0.3f * (asinf(sinf(phase)) * 2.0f / PI);
            wave += 0.1f * (2.0f * (phase / (2.0f * PI) - floorf(0.5f + phase / (2.0f * PI))));
            synthVal += wave * lfo * 0.12f;
        }
        rawSample = synthVal;
    }

    float filteredVal = rawSample;
    
    if (g_eqEnabled.load()) {
        // 1. 10-Band Equalizer
        for (int i = 0; i < NUM_BANDS; i++) {
            filteredVal = g_filters[i].process(filteredVal, channel);
        }
        
        // 2. Bass Boost Filter
        filteredVal = g_bassFilter.process(filteredVal, channel);
    }

    return filteredVal;
}

float processSynthAndFilters(int channel) {
    std::lock_guard<std::mutex> lock(g_dspMutex);
    return processSynthAndFiltersLockless(channel);
}

void advancePhases() {
    if (!g_playing) return;
    
    for (int i = 0; i < 5; i++) {
        g_phases[i] += 2.0f * PI * g_synthFreqs[i] / SAMPLE_RATE;
        if (g_phases[i] > 2.0f * PI) {
            g_phases[i] -= 2.0f * PI;
        }
    }
    
    g_lfoPhase += 2.0f * PI * 0.05f / SAMPLE_RATE;
    if (g_lfoPhase > 2.0f * PI) {
        g_lfoPhase -= 2.0f * PI;
    }
}

// --- Platform Backends ---

#if defined(_WIN32)
HWAVEOUT g_hWaveOut = nullptr;
const int WIN_BUFFER_SIZE = 512;
WAVEHDR g_waveHeaders[2];
short g_pcmBuffer[2][WIN_BUFFER_SIZE * 2];

void winAudioThread() {
    int currentBuffer = 0;

    while (g_audioOutputActive.load()) {
        WAVEHDR* header = &g_waveHeaders[currentBuffer];

        if (header->dwFlags & WHDR_DONE) {
            waveOutUnprepareHeader(g_hWaveOut, header, sizeof(WAVEHDR));

            short* data = g_pcmBuffer[currentBuffer];
            {
                std::lock_guard<std::mutex> dspLock(g_dspMutex);
                for (int i = 0; i < WIN_BUFFER_SIZE; i++) {
                    float left = processSynthAndFiltersLockless(0);
                    float right = processSynthAndFiltersLockless(1);
                    advancePhases();

                    processStereoEffects(left, right);

                    data[i * 2] = static_cast<short>(left * 32767.0f);
                    data[i * 2 + 1] = static_cast<short>(right * 32767.0f);
                }
            }

            header->lpData = reinterpret_cast<LPSTR>(data);
            header->dwBufferLength = WIN_BUFFER_SIZE * 2 * sizeof(short);
            header->dwFlags = 0;

            waveOutPrepareHeader(g_hWaveOut, header, sizeof(WAVEHDR));
            waveOutWrite(g_hWaveOut, header, sizeof(WAVEHDR));

            currentBuffer = 1 - currentBuffer;
        }

        Sleep(2);
    }
}
#elif defined(__ANDROID__)
SLObjectItf g_engineObject = nullptr;
SLEngineItf g_engineEngine = nullptr;
SLObjectItf g_outputMixObject = nullptr;
SLObjectItf g_bqPlayerObject = nullptr;
SLPlayItf g_bqPlayerPlay = nullptr;
SLAndroidSimpleBufferQueueItf g_bqPlayerBufferQueue = nullptr;

const int ANDROID_BUFFER_SIZE = 512;
short g_androidPcmBuffer[2][ANDROID_BUFFER_SIZE * 2];
int g_currentAndroidBuffer = 0;

void bqPlayerCallback(SLAndroidSimpleBufferQueueItf bq, void* context) {
    if (!g_initialized) return;

    short* pcm = g_androidPcmBuffer[g_currentAndroidBuffer];
    {
        std::lock_guard<std::mutex> dspLock(g_dspMutex);
        for (int i = 0; i < ANDROID_BUFFER_SIZE; i++) {
            float left = processSynthAndFiltersLockless(0);
            float right = processSynthAndFiltersLockless(1);
            advancePhases();

            processStereoEffects(left, right);

            pcm[i * 2] = static_cast<short>(left * 32767.0f);
            pcm[i * 2 + 1] = static_cast<short>(right * 32767.0f);
        }
    }

    (*bq)->Enqueue(bq, pcm, ANDROID_BUFFER_SIZE * 2 * sizeof(short));
    g_currentAndroidBuffer = 1 - g_currentAndroidBuffer;
}
#endif

// --- Exported C API ---

void init_audio_engine() {
    if (g_initialized) return;
    
    for (int i = 0; i < NUM_BANDS; i++) {
        g_filters[i].updatePeakingEQ(g_bandFrequencies[i], SAMPLE_RATE, 1.414f, 0.0f);
    }
    
    // Initialize bass boost biquad filter
    g_bassFilter.updateLowShelf(g_bassBoostFreq.load(), SAMPLE_RATE, g_bassBoostStrength.load() * g_bassBoostGain.load());

    g_initialized = true;
    g_playing = false;

#if defined(_WIN32)
    g_loopback.start();
    g_metadataActive = true;
    g_metadataThread = std::thread(winMetadataThread);
#elif defined(__ANDROID__)
    SLresult result;
    result = slCreateEngine(&g_engineObject, 0, nullptr, 0, nullptr, nullptr);
    if (result == SL_RESULT_SUCCESS) {
        (*g_engineObject)->Realize(g_engineObject, SL_BOOLEAN_FALSE);
        (*g_engineObject)->GetInterface(g_engineObject, SL_IID_ENGINE, &g_engineEngine);
        (*g_engineEngine)->CreateOutputMix(g_engineEngine, &g_outputMixObject, 0, nullptr, nullptr);
        (*g_outputMixObject)->Realize(g_outputMixObject, SL_BOOLEAN_FALSE);

        SLDataLocator_AndroidSimpleBufferQueue loc_bufq = {SL_DATALOCATOR_ANDROIDSIMPLEBUFFERQUEUE, 2};
        SLDataFormat_PCM format_pcm = {
            SL_DATAFORMAT_PCM,
            2,
            SL_SAMPLINGRATE_44_1,
            16,
            16,
            SL_SPEAKER_FRONT_LEFT | SL_SPEAKER_FRONT_RIGHT,
            SL_BYTEORDER_LITTLEENDIAN
        };
        SLDataSource audioSrc = {&loc_bufq, &format_pcm};
        SLDataLocator_OutputMix loc_outmix = {SL_DATALOCATOR_OUTPUTMIX, g_outputMixObject};
        SLDataSink audioSnk = {&loc_outmix, nullptr};

        const SLInterfaceID ids[2] = {SL_IID_BUFFERQUEUE, SL_IID_VOLUME};
        const SLboolean req[2] = {SL_BOOLEAN_TRUE, SL_BOOLEAN_TRUE};
        
        result = (*g_engineEngine)->CreateAudioPlayer(g_engineEngine, &g_bqPlayerObject, &audioSrc, &audioSnk, 2, ids, req);
        if (result == SL_RESULT_SUCCESS) {
            (*g_bqPlayerObject)->Realize(g_bqPlayerObject, SL_BOOLEAN_FALSE);
            (*g_bqPlayerObject)->GetInterface(g_bqPlayerObject, SL_IID_PLAY, &g_bqPlayerPlay);
            (*g_bqPlayerObject)->GetInterface(g_bqPlayerObject, SL_IID_BUFFERQUEUE, &g_bqPlayerBufferQueue);
            (*g_bqPlayerBufferQueue)->RegisterCallback(g_bqPlayerBufferQueue, bqPlayerCallback, nullptr);
            (*g_bqPlayerPlay)->SetPlayState(g_bqPlayerPlay, SL_PLAYSTATE_PLAYING);

            short initialBuffer1[ANDROID_BUFFER_SIZE * 2] = {0};
            short initialBuffer2[ANDROID_BUFFER_SIZE * 2] = {0};
            memcpy(g_androidPcmBuffer[0], initialBuffer1, sizeof(initialBuffer1));
            memcpy(g_androidPcmBuffer[1], initialBuffer2, sizeof(initialBuffer2));
            (*g_bqPlayerBufferQueue)->Enqueue(g_bqPlayerBufferQueue, g_androidPcmBuffer[0], sizeof(initialBuffer1));
            (*g_bqPlayerBufferQueue)->Enqueue(g_bqPlayerBufferQueue, g_androidPcmBuffer[1], sizeof(initialBuffer2));
        } else {
            g_initialized = false;
        }
    } else {
        g_initialized = false;
    }
#endif
}

void dispose_audio_engine() {
    if (!g_initialized) return;

    g_initialized = false;
    g_playing = false;
    g_wavPlayer.stop();

#if defined(_WIN32)
    g_router.stop();
    g_loopback.stop();

    g_audioOutputActive.store(false);
    if (g_audioThread.joinable()) {
        g_audioThread.join();
    }

    g_metadataActive.store(false);
    if (g_metadataThread.joinable()) {
        g_metadataThread.join();
    }

    if (g_hWaveOut) {
        waveOutReset(g_hWaveOut);
        waveOutClose(g_hWaveOut);
        g_hWaveOut = nullptr;
    }
#elif defined(__ANDROID__)
    if (g_bqPlayerPlay) {
        (*g_bqPlayerPlay)->SetPlayState(g_bqPlayerPlay, SL_PLAYSTATE_STOPPED);
        g_bqPlayerPlay = nullptr;
    }
    if (g_bqPlayerObject) {
        (*g_bqPlayerObject)->Destroy(g_bqPlayerObject);
        g_bqPlayerObject = nullptr;
        g_bqPlayerBufferQueue = nullptr;
    }
    if (g_outputMixObject) {
        (*g_outputMixObject)->Destroy(g_outputMixObject);
        g_outputMixObject = nullptr;
    }
    if (g_engineObject) {
        (*g_engineObject)->Destroy(g_engineObject);
        g_engineObject = nullptr;
        g_engineEngine = nullptr;
    }
#endif
}

#if defined(_WIN32)
void start_audio_output() {
    if (g_audioOutputActive.load()) return;
    if (g_hWaveOut != nullptr) return;

    WAVEFORMATEX wfx;
    wfx.wFormatTag = WAVE_FORMAT_PCM;
    wfx.nChannels = 2;
    wfx.nSamplesPerSec = static_cast<DWORD>(SAMPLE_RATE);
    wfx.wBitsPerSample = 16;
    wfx.nBlockAlign = 4;
    wfx.nAvgBytesPerSec = wfx.nSamplesPerSec * wfx.nBlockAlign;
    wfx.cbSize = 0;

    MMRESULT res = waveOutOpen(&g_hWaveOut, WAVE_MAPPER, &wfx, 0, 0, CALLBACK_NULL);
    if (res == MMSYSERR_NOERROR) {
        g_waveHeaders[0].dwFlags = WHDR_DONE;
        g_waveHeaders[1].dwFlags = WHDR_DONE;
        g_audioOutputActive.store(true);
        g_audioThread = std::thread(winAudioThread);
    }
}

void stop_audio_output() {
    g_audioOutputActive.store(false);
    if (g_audioThread.joinable()) {
        g_audioThread.join();
    }
    if (g_hWaveOut) {
        waveOutReset(g_hWaveOut);
        waveOutClose(g_hWaveOut);
        g_hWaveOut = nullptr;
    }
}
#endif

void set_playing(int playing) {
    g_playing = (playing != 0);
#if defined(_WIN32)
    if (g_playing.load() && !g_audioOutputActive.load()) {
        start_audio_output();
    }
#endif
}

void set_eq_band_gain(int band, float gain) {
    if (band < 0 || band >= NUM_BANDS) return;
    
    std::lock_guard<std::mutex> lock(g_dspMutex);
    g_bandGains[band] = gain;
    
    float extra = 0.0f;
    if (band == 7) extra += g_clarityStrength.load() * 8.0f;
    if (band == 8) extra += g_clarityStrength.load() * 4.8f;
    if (band <= 2) extra += g_bassBoostStrength.load() * 6.0f;
    
    g_filters[band].updatePeakingEQ(g_bandFrequencies[band], SAMPLE_RATE, 1.414f, gain + extra);
}

void get_fft_data(float* out_data, int size) {
#if defined(_WIN32)
    updateFftData();
#endif

    std::vector<float> mappedBins(size, 0.0f);
    
    {
        std::lock_guard<std::mutex> lock(g_fftMutex);
        
        float startFreq = 25.0f;
        float endFreq = 16000.0f;
        
        for (int i = 0; i < size; ++i) {
            float norm = (float)i / size;
            float freq = startFreq * powf(endFreq / startFreq, norm);
            float binIdx = freq * FFT_SIZE / SAMPLE_RATE;
            int idx = static_cast<int>(binIdx);
            if (idx < 0) idx = 0;
            if (idx >= FFT_SIZE / 2) idx = FFT_SIZE / 2 - 1;
            
            float nextFreq = startFreq * powf(endFreq / startFreq, (float)(i + 1) / size);
            int nextIdx = static_cast<int>(nextFreq * FFT_SIZE / SAMPLE_RATE);
            if (nextIdx <= idx) nextIdx = idx + 1;
            if (nextIdx >= FFT_SIZE / 2) nextIdx = FFT_SIZE / 2;
            
            float sum = 0.0f;
            for (int k = idx; k < nextIdx; ++k) {
                sum += g_fftOutput[k];
            }
            float val = sum / (nextIdx - idx);
            
            float weight = 1.0f + norm * 2.5f; 
            mappedBins[i] = val * weight;
        }
    }
    
    // Find the max value in the current frame to run AGC
    float maxVal = 0.0f;
    for (int i = 0; i < size; i++) {
        if (mappedBins[i] > maxVal) {
            maxVal = mappedBins[i];
        }
    }
    
    // Rolling maximum tracking for smooth gain transitions
    static float rollingMax = 0.05f;
    if (maxVal > rollingMax) {
        rollingMax = rollingMax * 0.2f + maxVal * 0.8f; // fast attack
    } else {
        rollingMax = rollingMax * 0.95f + maxVal * 0.05f; // slow decay
    }
    
    if (rollingMax < 0.005f) rollingMax = 0.005f;
    
    // Target maximum normalized visualizer value around 0.7
    float scale = 0.7f / rollingMax;
    if (scale > 180.0f) scale = 180.0f; // Prevent extreme noise amplification
    if (scale < 1.0f) scale = 1.0f; // Don't shrink already loud values
    
    for (int i = 0; i < size; i++) {
        float val = mappedBins[i] * scale;
        if (val > 1.2f) val = 1.2f; // Cap visualizer values
        out_data[i] = val;
    }
}

void set_eq_enabled(int enabled) {
    g_eqEnabled.store(enabled != 0);
}

void set_bass_boost_freq(float freq) {
    g_bassBoostFreq.store(freq);
    std::lock_guard<std::mutex> lock(g_dspMutex);
    g_bassFilter.updateLowShelf(freq, SAMPLE_RATE, g_bassBoostStrength.load() * g_bassBoostGain.load());
}

void set_bass_boost_gain(float gain_db) {
    g_bassBoostGain.store(gain_db);
    std::lock_guard<std::mutex> lock(g_dspMutex);
    g_bassFilter.updateLowShelf(g_bassBoostFreq.load(), SAMPLE_RATE, g_bassBoostStrength.load() * gain_db);
}

void set_bass_boost_strength(float strength) {
    g_bassBoostStrength.store(strength);
    std::lock_guard<std::mutex> lock(g_dspMutex);
    g_bassFilter.updateLowShelf(g_bassBoostFreq.load(), SAMPLE_RATE, strength * g_bassBoostGain.load());
}

void set_virtualizer_strength(float strength) {
    g_virtualizerStrength.store(strength);
}

void set_loudness_strength(float strength) {
    g_loudnessStrength.store(strength);
}

void set_loudness_max_gain(float max_gain_db) {
    g_loudnessMaxGain.store(max_gain_db);
}

float get_system_volume() {
#if defined(_WIN32)
    return winGetSystemVolume();
#else
    return 0.5f;
#endif
}

void set_system_volume(float volume) {
#if defined(_WIN32)
    winSetSystemVolume(volume);
#endif
}

void get_system_media_metadata(char* out_title, int title_len, char* out_artist, int artist_len, int* out_is_playing) {
#if defined(_WIN32)
    winGetSystemMediaMetadata(out_title, title_len, out_artist, artist_len, out_is_playing);
#else
    out_title[0] = '\0';
    out_artist[0] = '\0';
    *out_is_playing = 0;
#endif
}

int load_wav_file(const char* filepath) {
#if defined(_WIN32)
    if (!g_audioOutputActive.load()) {
        start_audio_output();
    }
#endif
    return g_wavPlayer.load(filepath) ? 1 : 0;
}

void stop_wav_playback() {
    g_wavPlayer.stop();
}

std::string g_inputDevicesJson = "";
std::string g_outputDevicesJson = "";

void start_system_eq_routing(const char* input_id, const char* output_id) {
#if defined(_WIN32)
    g_loopback.stop();
    std::wstring wInput = input_id ? utf8_decode(input_id) : L"";
    std::wstring wOutput = output_id ? utf8_decode(output_id) : L"";
    g_router.start(wInput.c_str(), wOutput.c_str());
    g_routingActive.store(true);
#endif
}

void stop_system_eq_routing() {
#if defined(_WIN32)
    g_router.stop();
    g_routingActive.store(false);
    if (g_initialized.load()) {
        g_loopback.start();
    }
#endif
}

int is_system_eq_routing_active() {
#if defined(_WIN32)
    return g_router.isSuccess() ? 1 : 0;
#else
    return 0;
#endif
}

const char* get_system_eq_routing_error() {
#if defined(_WIN32)
    static std::string errorBuffer;
    errorBuffer = g_router.getLastError();
    return errorBuffer.c_str();
#else
    return "";
#endif
}

const char* get_input_devices_json() {
#if defined(_WIN32)
    CoInitializeEx(NULL, COINIT_MULTITHREADED);
    auto devices = enumerateDevices(eCapture);
    
    std::string json = "[";
    for (size_t i = 0; i < devices.size(); ++i) {
        std::string idUtf8 = utf8_encode(devices[i].id);
        std::string nameUtf8 = utf8_encode(devices[i].name);
        
        replaceString(idUtf8, "\\", "\\\\");
        replaceString(idUtf8, "\"", "\\\"");
        replaceString(nameUtf8, "\\", "\\\\");
        replaceString(nameUtf8, "\"", "\\\"");
        
        json += "{\"id\":\"" + idUtf8 + "\",\"name\":\"" + nameUtf8 + "\"}";
        if (i < devices.size() - 1) {
            json += ",";
        }
    }
    json += "]";
    
    g_inputDevicesJson = json;
    return g_inputDevicesJson.c_str();
#else
    return "[]";
#endif
}

const char* get_output_devices_json() {
#if defined(_WIN32)
    CoInitializeEx(NULL, COINIT_MULTITHREADED);
    auto devices = enumerateDevices(eRender);
    
    std::string json = "[";
    for (size_t i = 0; i < devices.size(); ++i) {
        std::string idUtf8 = utf8_encode(devices[i].id);
        std::string nameUtf8 = utf8_encode(devices[i].name);
        
        replaceString(idUtf8, "\\", "\\\\");
        replaceString(idUtf8, "\"", "\\\"");
        replaceString(nameUtf8, "\\", "\\\\");
        replaceString(nameUtf8, "\"", "\\\"");
        
        json += "{\"id\":\"" + idUtf8 + "\",\"name\":\"" + nameUtf8 + "\"}";
        if (i < devices.size() - 1) {
            json += ",";
        }
    }
    json += "]";
    
    g_outputDevicesJson = json;
    return g_outputDevicesJson.c_str();
#else
    return "[]";
#endif
}

void set_clarity(float strength) {
    g_clarityStrength.store(strength < 0.0f ? 0.0f : (strength > 1.0f ? 1.0f : strength));
    // Clarity boosts 4kHz-8kHz for crisp presence
    std::lock_guard<std::mutex> lock(g_dspMutex);
    float clarityGain = strength * 8.0f;
    float g7 = g_bandGains[7] + clarityGain;
    float g8 = g_bandGains[8] + clarityGain * 0.6f;
    g_filters[7].updatePeakingEQ(g_bandFrequencies[7], SAMPLE_RATE, 1.414f, g7);
    g_filters[8].updatePeakingEQ(g_bandFrequencies[8], SAMPLE_RATE, 1.414f, g8);
}

void set_dynamic_bass(float strength) {
    g_dynamicBassStrength.store(strength < 0.0f ? 0.0f : (strength > 1.0f ? 1.0f : strength));
}

void set_ambiance(float strength) {
    g_ambianceStrength.store(strength < 0.0f ? 0.0f : (strength > 1.0f ? 1.0f : strength));
}
