#include <jni.h>
#include "llama.h"
#include "ggml-cpu.h"
#include "ggml-backend.h"
#include "ggml-opencl.h"
#include "chat.h"
#include "mtmd-helper.h"
#include <algorithm>
#include <atomic>
#include <chrono>
#include <cmath>
#include <memory>
#include <mutex>
#include <stdexcept>
#include <string>
#include <vector>
#include <arm_neon.h>

namespace {
// The Kotlin queue owns the lifetime of the single resident model. Only
// the atomic cancellation signal may be touched from another thread.
std::atomic<jlong> cancelled{0};
std::once_flag initialized;
struct Runtime {
    std::string path;
    bool gpu = false;
    int capacity = 0;
    std::unique_ptr<llama_model, decltype(&llama_model_free)> model{nullptr, llama_model_free};
    std::unique_ptr<mtmd_context, decltype(&mtmd_free)> projector{nullptr, mtmd_free};
    common_chat_templates_ptr templates;
    std::unique_ptr<ggml_threadpool, decltype(&ggml_threadpool_free)> pool{nullptr, ggml_threadpool_free};
    std::unique_ptr<llama_context, decltype(&llama_free)> speech{nullptr, llama_free};
};
std::unique_ptr<Runtime> resident;
struct Request {
    jlong id;
    std::chrono::steady_clock::time_point deadline;
    bool stopped() const {
        return cancelled.load() == id || std::chrono::steady_clock::now() >= deadline;
    }
};
bool abort_decode(void *ptr) { return static_cast<Request *>(ptr)->stopped(); }
bool keep_loading(float, void *ptr) { return !abort_decode(ptr); }
void quiet(ggml_log_level, const char *, void *) {}
struct LocalError : std::runtime_error { using std::runtime_error::runtime_error; };
void require(bool ok, const char *why) { if (!ok) throw LocalError(why); }
std::string bytes(JNIEnv *env, jbyteArray array) {
    if (!array) return {};
    std::string value(env->GetArrayLength(array), '\0');
    env->GetByteArrayRegion(array, 0, value.size(), reinterpret_cast<jbyte *>(value.data()));
    return value;
}
// Kotlin budgets characters. If the tokenizer needs more positions (e.g.
// dense numbers, CJK, media), preserve both ends of the latest exchange.
static void shorten(std::string &text) {
    if (text.size() <= 384) return;
    size_t left = text.size() / 4, right = text.size() - left;
    while (left && (text[left] & 0xc0) == 0x80) --left;
    while (right < text.size() && (text[right] & 0xc0) == 0x80) ++right;
    text.replace(left, right - left, "\n[...]\n");
}
void load(const std::string &path, const std::string &projector, bool vision, int capacity, Request &req, bool accelerate) {
    std::call_once(initialized, [] {
        llama_log_set(quiet, nullptr);
        mtmd_helper_log_set(quiet, nullptr);
        llama_backend_init();
    });
    static std::once_flag opencl;
    if (accelerate) std::call_once(opencl, [] {
        if (!ggml_backend_reg_by_name("OpenCL")) ggml_backend_register(ggml_backend_opencl_reg());
    });
    auto *device = accelerate ? ggml_backend_dev_by_name("GPUOpenCL") : nullptr;
    if (resident && resident->path == path && resident->gpu == (device != nullptr)) {
        require(llama_model_n_ctx_train(resident->model.get()) >= capacity, "Context exceeds the installed model limit.");
        resident->capacity = capacity;
        return;
    }
    resident.reset();
    auto runtime = std::make_unique<Runtime>();
    auto mp = llama_model_default_params();
    mp.load_mode = LLAMA_LOAD_MODE_MMAP;
    ggml_backend_dev_t devices[] = {device, nullptr};
    mp.devices = devices;
    mp.n_gpu_layers = device ? -1 : 0;
    runtime->gpu = device != nullptr;
    mp.progress_callback = keep_loading;
    mp.progress_callback_user_data = &req;
    runtime->model.reset(llama_model_load_from_file(path.c_str(), mp));
    require(runtime->model && llama_model_chat_template(runtime->model.get(), nullptr), "Invalid model or chat template.");
    char arch[64]{};
    require(llama_model_meta_val_str(runtime->model.get(), "general.architecture", arch, sizeof(arch)) > 0,
            "Unsupported model metadata.");
    require(llama_model_n_ctx_train(runtime->model.get()) >= capacity, "Context exceeds the installed model limit.");
    runtime->templates = common_chat_templates_init(runtime->model.get(), "");
    require(runtime->templates != nullptr, "Model chat template unavailable.");
    if (!projector.empty()) {
        auto p = mtmd_context_params_default();
        p.use_gpu = device && vision;
        p.device = p.use_gpu ? device : nullptr;
        p.n_threads = 4;
        p.warmup = false;
        p.image_max_tokens = capacity > 2048 ? 512 : 256;
        p.progress_callback = keep_loading;
        p.progress_callback_user_data = &req;
        runtime->projector.reset(mtmd_init_from_file(projector.c_str(), runtime->model.get(), p));
        auto *mm = runtime->projector.get();
        require(mm && mtmd_support_audio(mm) && mtmd_get_audio_sample_rate(mm) > 0 &&
                vision == mtmd_support_vision(mm), "Incompatible projector.");
    }
    runtime->path = path;
    runtime->capacity = capacity;
    resident = std::move(runtime);
}

bool deliver(JNIEnv *env, jobject sink, jmethodID emit, const std::string &text) {
    if (text.empty()) return true;
    auto piece = env->NewByteArray(text.size());
    if (!piece) return false;
    env->SetByteArrayRegion(piece, 0, text.size(), reinterpret_cast<const jbyte *>(text.data()));
    auto more = env->CallBooleanMethod(sink, emit, piece);
    env->DeleteLocalRef(piece);
    return more && !env->ExceptionCheck();
}

// LFM live ASR uses the GGUF's dedicated template, with no chat history.
// As in tools/server, the previous text token is fed into the next encoder step.
void transcribe(JNIEnv *env, Request &req, llama_context *ctx, jobject feed, jobject sink, jmethodID emit) {
    auto *model = resident->model.get();
    auto *mm = resident->projector.get();
    auto *vocab = llama_model_get_vocab(model);
    const auto *src = llama_model_chat_template(model, "asr");
    if (!mm || !src || !mtmd_support_audio_stream(mm)) return; // caller can use end-of-turn ASR
    const auto bos = llama_vocab_bos(vocab);
    common_chat_template tmpl(src, bos == LLAMA_TOKEN_NULL ? "" : common_token_to_piece(vocab, bos, true), "");
    jinja::context vars(tmpl.source());
    jinja::global_from_json(vars, common_json{
        {"bos_token", tmpl.bos_token()}, {"messages", common_json::array()}, {"add_generation_prompt", true}
    }, false);
    jinja::runtime renderer(vars);
    const auto header = jinja::runtime::gather_string_parts(renderer.execute(tmpl.prog))->as_string().str();
    auto tokens = common_tokenize(vocab, header, false, true);
    if (tokens.empty()) return;
    auto params = mtmd_audio_stream_params_default();
    params.prompt = tokens.data();
    params.n_prompt = tokens.size();
    mtmd::audio_stream_ptr audio(mtmd_audio_stream_init(mm, params));
    if (!audio) return;
    const int rate = mtmd_get_audio_sample_rate(mm);
    std::unique_ptr<mtmd_helper_resampler, decltype(&mtmd_helper_resampler_free)> converter(
        rate == 16000 ? nullptr : mtmd_helper_resampler_init(16000, rate), mtmd_helper_resampler_free);
    require(rate == 16000 || converter, "Microphone resampling unavailable.");
    auto read = env->GetMethodID(env->GetObjectClass(feed), "read", "()[F");
    if (!read) return;
    std::unique_ptr<llama_sampler, decltype(&llama_sampler_free)> sampler(
        llama_sampler_chain_init(llama_sampler_chain_default_params()), llama_sampler_free);
    llama_logit_bias bias[16];
    const auto nBias = mtmd_helper_audio_stream_get_logit_bias(mm, model, bias, 16);
    if (nBias > 0 && nBias <= 16) llama_sampler_chain_add(sampler.get(),
        llama_sampler_init_logit_bias(llama_vocab_n_tokens(vocab), nBias, bias));
    llama_sampler_chain_add(sampler.get(), llama_sampler_init_greedy());
    std::unique_ptr<llama_batch_ext, decltype(&llama_batch_ext_free)> batch(llama_batch_ext_init(ctx), llama_batch_ext_free);
    const size_t width = llama_model_n_embd_inp(model);
    llama_token last = LLAMA_TOKEN_NULL;
    llama_pos pos = 0;
    bool ended = false;
    while (!req.stopped()) {
        int n = mtmd_audio_stream_step(audio.get(), last);
        if (n == -1) return;
        require(n >= 0, "Voice encoder interrupted.");
        if (n == 0) {
            if (ended) return;
            auto chunk = static_cast<jfloatArray>(env->CallObjectMethod(feed, read));
            if (env->ExceptionCheck()) return;
            if (!chunk) {
                ended = true;
                mtmd_audio_stream_flush(audio.get(), true);
                continue;
            }
            std::vector<float> samples(env->GetArrayLength(chunk));
            if (!samples.empty()) env->GetFloatArrayRegion(chunk, 0, samples.size(), samples.data());
            env->DeleteLocalRef(chunk);
            if (samples.empty()) continue;
            const float *data = samples.data();
            int64_t count = samples.size();
            if (converter) count = mtmd_helper_resampler_process(converter.get(), samples.data(), samples.size(), &data);
            require(count >= 0 && (!count || mtmd_audio_stream_push(audio.get(), data, count) == 0), "Cannot process voice.");
            continue;
        }
        if (mtmd_audio_stream_is_seq_start(audio.get())) {
            if (pos && !deliver(env, sink, emit, "\n")) return;
            llama_memory_clear(llama_get_memory(ctx), true);
            pos = 0;
        }
        require(pos + n <= resident->capacity, "Voice context full. Use a shorter turn.");
        const auto *rows = mtmd_audio_stream_get_output_embd(audio.get());
        llama_batch_ext_clear(batch.get());
        for (int i = 0; i < n; ++i, ++pos) {
            const llama_pos positions[] = {pos, pos, pos, 0};
            const auto idx = llama_batch_ext_add_embd(batch.get(), 0, {rows + i * width, 1, width});
            require(idx >= 0 && llama_batch_ext_set_pos(batch.get(), idx, positions) &&
                    llama_batch_ext_set_output_logits(batch.get(), idx, i == n - 1), "Voice input too long.");
        }
        require(llama_process(ctx, LLAMA_PROCESS_TYPE_DECODE, batch.get()) == 0, "Voice processing interrupted.");
        last = llama_sampler_sample(sampler.get(), ctx, -1);
        if (!llama_vocab_is_control(vocab, last) &&
            !deliver(env, sink, emit, common_token_to_piece(vocab, last, false))) return;
    }
    throw LocalError("Voice transcription stopped.");
}

// Collect a short phrase before playing it. A slow decoder cannot starve
// the AudioTrack between individual frames. mtmd already retains this PCM.
void synthesize(JNIEnv *env, Request &req, llama_context *ctx, jobject speaker, const std::string &text, bool omni, bool river) {
    auto *mm = resident->projector.get();
    if (!mm) return;
    const auto info = mtmd_gen_audio_get_info(mm);
    if (info.type != MTMD_GEN_AUDIO_TYPE_LFM3A || info.n_channels != 1) return;
    const auto defaults = mtmd_gen_inp_default(mm);
    if (std::abs(defaults.penalty_repeat - (omni ? 1.2f : 1.1f)) > .01f || (!omni && defaults.top_k != 128)) return;
    auto *model = resident->model.get();
    const auto prompt = common_chat_get_tts_prompt(resident->templates.get(), text, "en", river ? "male" : "female");
    if (prompt.empty()) return;
    llama_set_embeddings(ctx, true);
    std::unique_ptr<mtmd_helper_gen_audio, decltype(&mtmd_helper_gen_audio_free)> gen(
        mtmd_helper_gen_audio_init(ctx, mm), mtmd_helper_gen_audio_free);
    if (!gen) return;
    auto in = mtmd_helper_gen_audio_inp_default();
    in.prompt = prompt.c_str();
    in.prompt_len = prompt.size();
    in.stream = false;
    in.out_type = MTMD_HELPER_GEN_AUDIO_OUTTYPE_PCM;
    in.temp = omni ? .4f : 1.f;
    if (mtmd_helper_gen_audio_set_input(gen.get(), &in)) return;
    int remaining;
    do {
        if (req.stopped()) return;
        remaining = mtmd_helper_gen_audio_step_prompt(gen.get(), llama_n_batch(ctx));
    } while (remaining > 0);
    if (remaining < 0) return;
    const auto write = env->GetMethodID(env->GetObjectClass(speaker), "write", "(I[F)Z");
    const auto *hidden = llama_get_embeddings_ith(ctx, -1);
    if (!write || !hidden) return;
    std::vector<float> state(hidden, hidden + llama_model_n_embd(model));
    for (int frame = 0; frame < 768 && !req.stopped(); ++frame) {
        const float *next = nullptr;
        bool stop = false;
        if (mtmd_helper_gen_audio_next_is_text(gen.get()) ||
            mtmd_helper_gen_audio_step_gen(gen.get(), LLAMA_TOKEN_NULL, state.data(), &next, &stop)) return;
        if (next) state.assign(next, next + llama_model_n_embd(model));
        if (frame == 767 || !next || llama_memory_seq_pos_max(llama_get_memory(ctx), 0) + 2 >= resident->capacity) stop = true;
        if (!stop) continue;
        if (mtmd_helper_gen_audio_flush(gen.get()) || req.stopped()) return;
        int32_t rate = 0;
        const char *data = nullptr;
        size_t length = 0;
        if (mtmd_helper_gen_audio_get_output(gen.get(), &rate, &data, &length, nullptr)) return;
        if (length && !req.stopped()) {
            const auto n = static_cast<jsize>(length / sizeof(float));
            auto pcm = env->NewFloatArray(n);
            if (!pcm) return;
            env->SetFloatArrayRegion(pcm, 0, n, reinterpret_cast<const float *>(data));
            const auto ok = env->CallBooleanMethod(speaker, write, rate, pcm);
            env->DeleteLocalRef(pcm);
            if (env->ExceptionCheck() || !ok) return;
        }
        break;
    }
}
}

extern "C" JNIEXPORT void JNICALL Java_com_colibry_agent_Native_cancel(JNIEnv *, jobject, jlong id) {
    cancelled.store(id);
}
extern "C" JNIEXPORT void JNICALL Java_com_colibry_agent_Native_unload(JNIEnv *, jobject) {
    resident.reset();
}

extern "C" JNIEXPORT void JNICALL Java_com_colibry_agent_Native_run(
        JNIEnv *env, jobject, jlong id, jbyteArray modelPath, jbyteArray projectorPath,
        jboolean vision, jint capacity, jobjectArray messages, jobjectArray media,
        jint limit, jint seconds, jobject sink, jobject feed, jobject speaker, jboolean fill, jboolean river,
        jboolean accelerate, jbyteArray grammarBytes) {
    Request req{id, std::chrono::steady_clock::now() + std::chrono::seconds(seconds)};
    try {
        load(bytes(env, modelPath), bytes(env, projectorPath), vision, capacity, req, accelerate);
        auto *model = resident->model.get();
        auto *mm = resident->projector.get();
        auto *vocab = llama_model_get_vocab(model);
        auto cp = llama_context_default_params();
        cp.n_ctx = capacity;
        cp.n_batch = cp.n_ubatch = capacity > 65536 ? 64 : capacity > 16384 ? 128 : 512;
        cp.swa_full = false;
        cp.n_threads = cp.n_threads_batch = 4;
        cp.embeddings = speaker != nullptr;
        cp.pooling_type = LLAMA_POOLING_TYPE_NONE;
        cp.abort_callback = abort_decode;
        cp.abort_callback_data = &req;
        std::unique_ptr<llama_context, decltype(&llama_free)> ctx(nullptr, llama_free);
        if (speaker && resident->speech) {
            ctx = std::move(resident->speech);
            llama_set_abort_callback(ctx.get(), abort_decode, &req);
            llama_memory_clear(llama_get_memory(ctx.get()), true);
        } else {
            resident->speech.reset();
            ctx.reset(llama_init_from_model(model, cp));
            if (speaker && ctx) {
                if (!resident->pool) {
                    auto params = ggml_threadpool_params_default(cp.n_threads);
                    params.poll = 0;
                    resident->pool.reset(ggml_threadpool_new(&params));
                }
                if (resident->pool) llama_attach_threadpool(ctx.get(), resident->pool.get(), nullptr);
            }
        }
        require(ctx != nullptr, "Unable to allocate context. Close other apps and retry.");
        require(llama_n_ctx(ctx.get()) >= static_cast<uint32_t>(capacity), "Allocated window is smaller than requested.");
        const auto loaded = env->GetMethodID(env->GetObjectClass(sink), "loaded", "(Z)V");
        if (!loaded) return;
        env->CallVoidMethod(sink, loaded, static_cast<jboolean>(resident->gpu));
        if (env->ExceptionCheck()) return;
        const auto emit = env->GetMethodID(env->GetObjectClass(sink), "emit", "([B)Z");
        if (!emit) return;
        if (feed) return transcribe(env, req, ctx.get(), feed, sink, emit);
        if (speaker) {
            require(env->GetArrayLength(messages) == 1, "Missing speech request.");
            auto array = static_cast<jbyteArray>(env->GetObjectArrayElement(messages, 0));
            synthesize(env, req, ctx.get(), speaker, bytes(env, array), vision, river);
            if (!req.stopped() && !env->ExceptionCheck()) {
                llama_set_abort_callback(ctx.get(), nullptr, nullptr);
                resident->speech = std::move(ctx);
            }
            return;
        }
        common_chat_templates_inputs input;
        input.enable_thinking = false;
        const int count = env->GetArrayLength(messages);
        const int nMedia = env->GetArrayLength(media);
        const auto stats = env->GetMethodID(env->GetObjectClass(sink), "stats", "(IIII)V");
        if (!stats) return;
        int omitted = 0;
        auto report = [&](int prompt, int generated) {
            env->CallVoidMethod(sink, stats, capacity, prompt, generated, omitted);
            return !env->ExceptionCheck();
        };
        bool shortened = false;
        std::unique_ptr<llama_batch_ext, decltype(&llama_batch_ext_free)> batch(
            llama_batch_ext_init(ctx.get()), llama_batch_ext_free);
        require(batch != nullptr, "Could not allocate token batch.");
        auto decode = [&](const llama_token *tokens, int n, int pos) {
            llama_batch_ext_clear(batch.get());
            for (int j = 0; j < n; ++j) {
                const llama_pos index = pos + j;
                const auto row = llama_batch_ext_add_token(batch.get(), 0, tokens[j]);
                require(row >= 0 && llama_batch_ext_set_pos(batch.get(), row, &index) &&
                        llama_batch_ext_set_output_logits(batch.get(), row, j == n - 1), "Invalid token batch.");
            }
            require(llama_process(ctx.get(), LLAMA_PROCESS_TYPE_DECODE, batch.get()) == 0, "Decoding interrupted.");
        };
        require(count >= 2 && count % 2 == 0 && (!nMedia || mm), "Unsupported input.");
        for (int i = 0; i < count; ++i) {
            common_chat_msg msg;
            msg.role = i == 0 ? "system" : i % 2 ? "user" : "assistant";
            auto array = static_cast<jbyteArray>(env->GetObjectArrayElement(messages, i));
            msg.content = bytes(env, array);
            env->DeleteLocalRef(array);
            if (i == count-1) for (int j = 0; j < nMedia; ++j) msg.content.insert(0, mtmd_default_marker());
            input.messages.push_back(std::move(msg));
        }
        std::vector<std::unique_ptr<mtmd_bitmap, decltype(&mtmd_bitmap_free)>> owned;
        std::vector<const mtmd_bitmap *> images;
        for (int i = 0; i < nMedia; ++i) {
            auto array = static_cast<jbyteArray>(env->GetObjectArrayElement(media, i));
            auto data = bytes(env, array);
            env->DeleteLocalRef(array);
            auto parsed = mtmd_helper_bitmap_init_from_buf(mm,
                reinterpret_cast<const unsigned char *>(data.data()), data.size(), false, mtmd_helper_init_opt_default());
            require(parsed.bitmap != nullptr, "Cannot decode media. Use a short WAV, MP3, FLAC or image.");
            owned.emplace_back(parsed.bitmap, mtmd_bitmap_free);
            images.push_back(parsed.bitmap);
        }
        int used = 0;
        for (;;) {
            require(!req.stopped(), "Stopped.");
            const auto prompt = common_chat_templates_apply(resident->templates.get(), input).prompt.str();
            if (nMedia) {
                std::unique_ptr<mtmd_input_chunks, decltype(&mtmd_input_chunks_free)> chunks(
                    mtmd_input_chunks_init(), mtmd_input_chunks_free);
                mtmd_input_text text{prompt.data(), prompt.size(), true, true};
                require(mtmd_tokenize(mm, chunks.get(), &text, images.data(), images.size()) == 0, "Media encoding failed.");
                if (mtmd_helper_get_n_pos(chunks.get()) + std::min(256, limit) < capacity) {
                    // Same position and final-logit rules as mtmd_helper_eval_chunks,
                    // with a cancellation check and progress for each vision chunk.
                    const auto photo = env->GetMethodID(env->GetObjectClass(sink), "photo", "(I)V");
                    if (!photo) return;
                    const auto total = mtmd_input_chunks_size(chunks.get());
                    int index = 0;
                    for (size_t j = 0; j < total; ++j) {
                        require(!req.stopped(), "Stopped.");
                        const auto *chunk = mtmd_input_chunks_get(chunks.get(), j);
                        if (mtmd_input_chunk_get_type(chunk) == MTMD_INPUT_CHUNK_TYPE_IMAGE) {
                            env->CallVoidMethod(sink, photo, ++index);
                            if (env->ExceptionCheck()) return;
                        }
                        require(mtmd_helper_eval_chunk_single(mm, ctx.get(), chunk, used, 0, cp.n_batch,
                                j + 1 == total, &used) == 0, "Media processing failed. Try a shorter input.");
                    }
                    if (index > 0) {
                        env->CallVoidMethod(sink, photo, 0);
                        if (env->ExceptionCheck()) return;
                    }
                    break;
                }
            } else {
                std::vector<llama_token> tokens(capacity);
                int n = llama_tokenize(vocab, prompt.c_str(), prompt.size(), tokens.data(), capacity, true, true);
                if (n > 0 && n + std::min(256, limit) < capacity) {
                    if (fill) {
                        // Exercise the real attention/cache path, reserving room for the reply.
                        const auto pad = common_tokenize(vocab, " Sample entry: local device context measurement.\n", false, false);
                        require(!pad.empty(), "Cannot prepare context test.");
                        const int extra = capacity - limit - n;
                        std::move_backward(tokens.begin()+1, tokens.begin()+n, tokens.begin()+n+extra);
                        for (int i = 0; i < extra; ++i) tokens[1+i] = pad[i % pad.size()];
                        n += extra;
                    }
                    while (used < n) {
                        require(!req.stopped(), "Stopped.");
                        const int size = std::min(n-used, int(cp.n_batch));
                        decode(tokens.data()+used, size, used);
                        used += size;
                        if (used % 512 == 0 && !report(used, 0)) return;
                    }
                    break;
                }
            }
            require(input.messages.size() > 2, "Context full. Shorten the request, recording or documents.");
            const int pairs = (static_cast<int>(input.messages.size()) - 2) / 2;
            if (pairs == 1) {
                auto &question = input.messages[1].content;
                auto &answer = input.messages[2].content;
                if (question.size() > 384 || answer.size() > 384) {
                    if (!shortened) ++omitted;
                    shortened = true;
                    shorten(question);
                    shorten(answer);
                    continue;
                }
            }
            const int drop = std::max(1, pairs / 10);
            input.messages.erase(input.messages.begin()+1, input.messages.begin()+1+2*drop);
            if (!shortened) omitted += drop;
        }
        const int promptLength = used;
        if (!report(promptLength, 0)) return;
        std::unique_ptr<llama_sampler, decltype(&llama_sampler_free)> sampler(
            llama_sampler_chain_init(llama_sampler_chain_default_params()), llama_sampler_free);
        if (mm) {
            std::vector<llama_logit_bias> bias;
            for (const auto *marker : {"<|audio_start|>", "<|mixed_start|>"}) {
                auto ids = common_tokenize(vocab, marker, false, true);
                if (ids.size() == 1) bias.push_back({ids.front(), -INFINITY});
            }
            if (!bias.empty()) llama_sampler_chain_add(sampler.get(),
                llama_sampler_init_logit_bias(llama_vocab_n_tokens(vocab), bias.size(), bias.data()));
        }
        const auto grammar = bytes(env, grammarBytes);
        if (!grammar.empty()) {
            auto *rules = llama_sampler_init_grammar(vocab, grammar.c_str(), "root");
            require(rules != nullptr, "Unable to initialize the structured reply format.");
            llama_sampler_chain_add(sampler.get(), rules);
            llama_sampler_chain_add(sampler.get(), llama_sampler_init_greedy());
        } else {
            // Only generated tokens enter these samplers. Don't discourage
            // quoting the request or copying exact values from evidence.
            llama_sampler_chain_add(sampler.get(), llama_sampler_init_penalties(
                llama_vocab_n_tokens(vocab), 96, mm ? 1.07f : 1.1f, 0.02f, 0));
            llama_sampler_chain_add(sampler.get(), llama_sampler_init_dry(vocab, .8f, 1.75f, 5, 256, nullptr, 0));
            llama_sampler_chain_add(sampler.get(), llama_sampler_init_top_k(50));
            llama_sampler_chain_add(sampler.get(), llama_sampler_init_temp(mm ? .18f : .1f));
            llama_sampler_chain_add(sampler.get(), llama_sampler_init_dist(LLAMA_DEFAULT_SEED));
        }
        for (int i = 0; i < limit && used < capacity; ++i, ++used) {
            require(!req.stopped(), "Stopped.");
            auto token = llama_sampler_sample(sampler.get(), ctx.get(), -1);
            if (llama_vocab_is_eog(vocab, token)) break;
            if (!report(promptLength, i + 1)) return;
            if (!deliver(env, sink, emit, common_token_to_piece(vocab, token, false))) return;
            if (i+1 < limit && used+1 < capacity) decode(&token, 1, used);
        }
    } catch (const LocalError &error) {
        resident.reset();
        const char *message = cancelled.load() == id ? "Stopped: request cancelled." :
            req.stopped() ? "Stopped: inference time limit reached." : error.what();
        if (env->ExceptionCheck()) return;
        env->ThrowNew(env->FindClass("java/lang/IllegalStateException"), message);
    } catch (...) {
        resident.reset();
        if (env->ExceptionCheck()) return;
        env->ThrowNew(env->FindClass("java/lang/IllegalStateException"), "Unable to process this request locally.");
    }
}

extern "C" JNIEXPORT jlong JNICALL Java_com_colibry_agent_Native_probe(JNIEnv *, jobject) {
    std::vector<float> work(2 * 1024 * 1024, .5f);
    const auto start = std::chrono::steady_clock::now();
    for (int round = 0; round < 32; ++round) {
        for (size_t i = 0; i < work.size(); i += 4) {
            auto x = vld1q_f32(work.data()+i);
            vst1q_f32(work.data()+i, vfmaq_n_f32(vdupq_n_f32(.1f), x, .95f));
        }
    }
    volatile float result = work.back();
    return result > 0 ? std::chrono::duration_cast<std::chrono::milliseconds>(
        std::chrono::steady_clock::now()-start).count() : -1;
}
