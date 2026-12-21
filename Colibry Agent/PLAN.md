# Colibry Agent

<img src="icon.png" alt="Colibry Agent launcher icon" width="104">

**Implementation plan · 0.73.0 · Android 12+ · `arm64-v8a` · `com.colibry.agent`**

Agent runs on the phone. Install the app, choose a model, then use **Chat** for conversation or **Work** for a task with steps and results. A **Live** button opens a spoken session from either tab. After setup, all three modes must work in airplane mode with local inputs. Internet access is optional for explicitly requested online tools.

## 1. First launch and device support

| Requirement | Minimum | Recommended |
|---|---|---|
| Android | Android 12 (API 31), 64-bit ARM userspace | Latest supported security update |
| Processor | Snapdragon 8+ Gen 1 or equivalent | A newer flagship with sustained CPU performance |
| Physical RAM | 8 GB | **12 GB or more**, especially for Live and Omni |
| Storage | **10 GB free internal storage** before initial setup | More space for offline documents and model updates |

1. Run a local compatibility check before downloading anything. Show Android version, ABI, SoC, physical memory tier and available storage with a reason for each failure. Exclude swap and virtual RAM. Account for memory reserved by the OS when recognizing 8 GB devices. Check actual memory pressure separately before loading.
2. Maintain a device qualification list using `Build.SOC_MODEL` and manufacturer. Compare unfamiliar chips with a Snapdragon 8+ Gen 1 reference phone using a bundled, small ARM compute and memory test. Confirm sustained inference, latency and thermal behavior on real devices before listing an equivalent as supported. Flag an unknown result for review.
3. Offer the three packs below, with size, capabilities, license, download progress and free space after installation. Recommend **1.7B** for typing, **Audio** for voice and **Omni** for the camera and Browser. Allow any one pack independently. Keep GGUF weights and projectors outside the APK.
4. Auto targets 16K on the 8 GB tier and 64K on 12 GB+ with sufficient free RAM. Test 4K, 8K, 16K, 32K, 64K, 128K, 192K and 256K locally, subject to the installed model limit. Keep voice input and synthesis at 4K. Record sampled memory, first-token latency, speed and thermal status. Measure recall separately. Stop under pressure and offer a smaller window.

## 2. Model catalog

Use **Q4_K_M** as the default. Liquid AI publishes this quantization for all three models and both projectors. It costs about 164 MB extra across all three packs compared with the listed Q4_0 variants, including the text model's QAD variant. Prioritize output quality for structured tool calls and media understanding. Benchmark Q4_0 separately on the minimum device before offering a speed option.

| Model picker label and official Hugging Face repository | Main GGUF | Required projector from the same revision | Total download |
|---|---|---|---:|
| [LFM 3 1.7B](https://huggingface.co/LiquidAI/LFM3-1.7B-GGUF) | `LFM3-1.7B-Q4_K_M.gguf` | None; text only | 1.100 GB |
| [LFM 3 Audio (2B)](https://huggingface.co/LiquidAI/LFM3-Audio-2B-GGUF) | `LFM3-Audio-2B-Q4_K_M.gguf` | `mmproj-LFM3-Audio-2B-Q4_K_M.gguf` | 1.272 GB |
| [LFM 3 Omni 2B](https://huggingface.co/LiquidAI/LFM3-Omni-2B-GGUF) | `LFM3-Omni-2B-Q4_K_M.gguf` | `mmproj-LFM3-Omni-2B-Q4_K_M.gguf` for both vision and audio | 1.391 GB |

All three occupy **3,762,888,672 bytes** before caches, temporary downloads or documents. The 10 GB requirement leaves space for these and safe replacement of packs. Only one pack is resident at a time. If a conversation needs another modality, show the model switch and its cost first.

### Verified catalog metadata · 2026-12-19

Hugging Face metadata snapshot for implementation. Resolve `https://huggingface.co/LiquidAI/<repository>/resolve/<revision>/<filename>`. Recheck the upstream metadata and independently verify the downloaded files before shipping.

| Pack | Revision | File | Bytes | SHA-256 |
|---|---|---|---:|---|
| 1.7B | `cd0c74c575b5c416f3011b5b4c298077f26ca8c2` | model | 1099627808 | `3793e1e6e2266919d6e015287221b41100175a98eddaba92e111aed3b05c93c4` |
| Audio | `16545e15b5d3a32fb419bc7a35a5874eff7ff830` | model | 1099626016 | `9a773289bd321ed879cd3a76545f6aca506e403851a45fb315420aee45625be2` |
| Audio | same as Audio model | mmproj | 172418048 | `1a3a895160aad17c1f52117a6ee4cea8e68988651ea5a33c5b990539e8eae81d` |
| Omni | `d508b88f08a5b4286f2d2805a6a8d69a0ff44c72` | model | 1099630080 | `9f8d30e9d4fd7a9349d586e077988229b3ca0a0e4ad730897563d1eccc9893e2` |
| Omni | same as Omni model | mmproj | 291586720 | `0a746c0794782a16d4456b230c2a0b5888a2d94a6677211edbed7d7a4177a39a` |

### Download and update rules

- Ship a trusted catalog with the app. Require signed catalog updates with compatible engine versions, file sizes, hashes, revisions and complete pack membership. Review the [LFM Open License v1.0](https://huggingface.co/LiquidAI/LFM3-1.7B-GGUF/blob/main/LICENSE), including commercial eligibility and notice requirements, for each release. Provide model license links before download and retain offline notices.
- Start downloads from a visible user action. Prefer Wi-Fi, confirm mobile data, and support pause, resume, cancellation and retry. Use Android user-initiated data transfer jobs where available and a user-started foreground download with progress on older versions.
- Save partial files under app-private, backup-excluded storage. Resume only if the revision and server validator still match. Check available bytes before every transfer. Verify size and SHA-256 for **every** file, check model/projector metadata and run a small inference test. Atomically activate the complete directory. Retain the previous pack until success.
- **Settings → Models** lists active, installed and available packs. Allow switch, repair, update and deletion. Display reclaimed space. Deleting a pack preserves chat history unless the user also selects history deletion.

## 3. Chat, Work and Live

### Chat

Stream Markdown, code blocks and tables with stop, retry, edit, branch, copy and export. Group chats in projects with optional instructions and searchable local history. Support temporary sessions and user-controlled memory with review and deletion. Let users attach files with Android's picker or share sheet. Extract document text locally, retrieve relevant passages and show selectable page references. Images need Omni; audio needs Audio or Omni. Explain missing capabilities at the attachment control.

### Work

Combine Claude-style projects and editable artifacts, ChatGPT-style file analysis and research with citations, and Gemini-style Android actions. These are interaction goals for the local models. No provider account, cloud subscription or hidden upload is required.

Example: **“Compare these two invoices, draft a summary, and remind me before the earlier due date.”** Agent lists the selected files, shows invoice rows with source pages, calculates totals with a deterministic calculator, prepares an editable summary and previews a calendar event. The user approves the calendar action and chooses where to save the summary.

- Show **Plan → Steps → Review → Results**. Let the user revise the plan, pause, skip, cancel or resume. Save completed steps, evidence and output files locally. Offer side-by-side previews and diffs before replacing content.
- Expose a small typed tool registry: read selected documents, search a project, compare CSV rows, calculate, create Markdown/CSV drafts, open an Android calendar or message draft, share an export. Add optional web research with visible query, destination and source links. Treat web pages and attachment contents as untrusted data.
- Offer approved excerpts or a matching open tab for blocked Work links. Keep reviews inside Agent and page chat inside Browser. Check signatures and caller identities, restrict Browser to its own encrypted chats and support temporary conversations.
- Validate schema, arguments, file access and allowed destinations outside the model. Start with a maximum of eight tool steps and a time limit per run. Reject invalid calls, permit one repair, then ask for clarification. Confirm every external send, destructive edit, purchase or permission change. Never automate a confirmation or repeat an uncertain write after a crash.
- Keep a visible action history with tool outcomes and an undo path for reversible edits. Report success only after the tool confirms it. Use Android intents, scoped grants and supported Colibry integrations. Avoid broad accessibility access.

### Live

- The composer microphone records a reviewable audio attachment. Live starts hands-free listening after permission. Show listening, processing, speaking, muted and paused states, live captions, a microphone toggle and a prominent End button. Pause to switch to manual turns or preview voices.
- Detect speech locally using the WebRTC C detector from webrtcvad 2.0.10 on 20 ms frames. Keep 500 ms of pre-roll, pause after 15 seconds without speech, and finish a spoken turn after 2, 2.5 (default) or 3 seconds of quiet. Measure generation latency separately from the end-of-turn delay.
- Use the native Mira and Rowan speakers in Audio and Omni with personality-specific delivery.
- Use the native LFM playback path for both previews and replies.
- Stream microphone input through local speech detection and the Audio or Omni projector. Interrupting stops playback and cancels generation. Keep text visible if speech fails.
- With Omni, explicitly share a camera snapshot, a low-rate sequence of relevant frames or a selected screen using `MediaProjection` consent for each session. Show capture status, respect protected windows and discard frames after use. Limit simultaneous audio and vision work using measured latency and temperature.
- Offer **Send to Work** to review suggested tasks. For optional system assistant integration, request the Android assistant role only when enabled. Require unlock for personal data and consequential actions. Stop capture on permission loss, phone calls or session end. Start any microphone/camera foreground service from visible UI with the required service types, notification and Stop action.

## 4. Android and inference architecture

- Kotlin, Jetpack Compose, Material 3, coroutines and Room. Two main tabs, a persistent model selector, a shared Live control and a Models screen. Follow suite themes, accessible touch targets, font scaling, high contrast and reduced motion.
- Use the **latest stable [llama.cpp release](https://github.com/ggml-org/llama.cpp/releases/latest)** at implementation time. The release checked on 2026-12-19 was [v1.2.0](https://github.com/ggml-org/llama.cpp/releases/tag/v1.2.0), commit `7b923e60af99239b876f33c192b736623ab573cf`. Pin the reviewed commit in source and rerun compatibility tests on each upgrade. Bundle the native engine with the app; downloads contain data only.
- Wrap `libllama` and [libmtmd](https://github.com/ggml-org/llama.cpp/tree/v1.2.0/tools/mtmd) from the same revision through JNI/NDK. Follow the [Android integration guide](https://github.com/ggml-org/llama.cpp/blob/v1.2.0/docs/android.md). Use one inference queue, cancellable streaming, memory-mapped weights and explicit unload on model switch. Request Adreno OpenCL on compatible Snapdragon devices and retain ARM CPU fallback.
- Use each pack's embedded template. Start text chat at temperature 0.1, top-k 50, repeat penalty 1.1. Test Audio and Omni text at 0.18 with a 1.07 repeat penalty and sequence penalties. Keep grammar-constrained plans greedy and speech sampling independent. Compare CPU and Adreno on the same pack and report warmed text throughput separately from first-token latency.
- Encrypt sensitive history with a Keystore-protected key. Keep raw microphone and screen capture ephemeral by default. Allow export and complete local deletion. Never include prompts, document contents or transcripts in diagnostics. All online actions require an explicit user choice.

## 5. Delivery and acceptance

| Stage | Acceptance check |
|---|---|
| Device and runtime prototype | Test each exact pack on a physical 8 GB Snapdragon 8+ Gen 1 phone and a 12 GB reference device. Record cold load, first token, tokens/second, peak memory, battery and thermal changes over 15 minutes. Test Android 12 and the latest Android release. |
| Model manager and Chat | Resume interrupted downloads. Reject a corrupt model and a mismatched projector. Switch and delete packs. Finish an offline chat, document question and export after restart. |
| Work | Complete the invoice example with correct citations and arithmetic. Denied actions produce no writes. Malicious document instructions cannot expand tool permissions. Restart during a write without duplication. |
| Live Audio | Measure end-of-turn to first audible reply. Target under two seconds on the recommended device and interruption within 250 ms. Verify offline operation, headset changes, calls, mute, cancellation and resource release. |
| Voices and tools | Preview both native voices after setup. Verify playback, selection after restart, clip discard, interruption, silence timeout and automatic listening after a reply. Disable a provider, restore a saved plan and verify the corresponding step stays blocked. |
| Adreno | Compare the same photo and follow-up with GPU enabled and disabled. Record backend, elapsed time, memory and temperature. Verify CPU operation without a visible OpenCL driver. |
| Omni and release review | Verify image and spoken questions together, screen consent, capture termination, heat limits and accessible controls. Publish measured device support and remaining limitations. Register with Center and assign release metadata only once an installable app exists. |

**Artwork:** [editable SVG](icon.svg) · [transparent 512 px PNG](icon.png). The amber folded tile follows the suite launcher artwork; the raised speech bubble and spark identify the assistant.
