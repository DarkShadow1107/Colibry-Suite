# Granite — Engine

> A from-scratch browser engine for Colibry Browser.

**Status:** Stage 0 (pre-design). Stage 1 (GeckoView wiring) is **partially
complete**: the AAR is linked, the Kotlin platform view and plugin exist, the
Dart side `GraniteView` and `GraniteController` exist, and the engine mode
flag is plumbed through Settings. The actual `BrowserScreen` still uses the
system WebView through `flutter_inappwebview`; the swap to `GraniteView` is
the next piece of work (step 2.3 below).

This document is the plan, the contract, and the checklist. Every step is
small, has a checkbox, and has a time estimate.

---

## 1. What is Granite

Granite is the browser engine that Colibry Browser will use instead of the
system WebView and, eventually, instead of Gecko. The goal is not Blink /
Gecko parity. The goal is:

- **Render real web pages**, not just the 1% that pure-Dart experiments do.
- **Be measurably faster** on the things Zenith cares about (start time,
  scroll latency, paint throughput) by leaning on modern GPU APIs and
  Rust's lack of GC pauses.
- **Be embeddable in Flutter** as a platform view, with a Dart-side
  `WebView`-shaped API so swapping `flutter_inappwebview` for Granite is a
  one-line change in `BrowserScreen`.
- **Be open source**, MPL-2.0 (same as Gecko) so it can pull code in and
  contribute back out.

Granite is **not**:

- A re-implementation of Blink, Gecko, or WebKit.
- A fork of any of them either. The architecture is fresh and biased toward
  modern hardware (GPU-first, SIMD-JS, parallel layout, all of it).
- A web compatibility target. We will track the web platform only where
  Zenith users need it.

---

## 2. Why Rust + WGSL

We picked languages on one criterion: **fastest possible engine**. We
considered: C++, Rust, C, Go, Zig, Swift, Java/Kotlin, JS, Dart, Nim, Odin.

| Lang     | Pros for an engine                                          | Cons                                           | Verdict |
| -------- | ----------------------------------------------------------- | ---------------------------------------------- | ------- |
| C++      | Blink, Gecko, WebKit all use it. Battle-tested.             | Memory unsafety. Long build times.             | ❌      |
| **Rust** | No GC pauses, memory safety, excellent SIMD, good GPU story | Younger ecosystem, no good JS engine          | ✅ **core engine** |
| C        | Maximum control.                                            | No memory safety. You will have CVEs.          | ❌      |
| Go       | Easy concurrency.                                           | GC pauses are a deal-breaker for 120Hz.        | ❌      |
| Zig      | Beautiful.                                                  | Immature, too small a community.               | ❌      |
| **WGSL** | Shader language for WebGPU/Vulkan/Metal/DX12.            | Only shaders, no host code.                     | ✅ **GPU shaders** |
| Swift    | Native on Apple.                                            | Apple-only.                                    | ❌      |
| Kotlin   | Android only.                                               | Slow. GC pauses.                                | ❌      |
| JS / TS  | None.                                                       | Slower than paint, 10–100×.                    | ❌      |
| Dart     | Used by Flutter, but we already have Dart on the UI side.   | Slower than Rust for the engine.               | ❌ for engine, ✅ for embedder glue |
| Nim      | Beautiful, fast.                                            | Community too small to bet a project on.       | ❌      |
| Odin     | Same.                                                       | Same.                                          | ❌      |

**Why Rust wins**: Gecko is being rewritten in Rust (Firefox Quantum, 2017).
Servo is in Rust. Ladybird is dropping C++ for a Rust rewrite. The empirical
evidence says Rust produces safe, fast systems code. The single hardest part
of an engine is the JS engine, and **Boa** (Rust) and **Deno-V8** (C++) are
the only realistic embeddable choices. We will use **Boa** for stage 3
simplicity, then evaluate **Deno-V8** for stage 4.

**Why WGSL wins**: One shader language compiles to Vulkan, Metal, DX12, and
WebGPU. We get a single source of truth for the GPU side. WGSL is also
strictly typed, has no UB, and has good tooling.

**Why Dart is fine for the embedder**: The bridge between Flutter and
Granite is a thin `MethodChannel`. That code is glue, not perf-critical.
Dart gives us ergonomic Flutter integration for free.

---

## 3. Gecko as the primary engine (stage 1)

The user asked to make Gecko (Mozilla's engine) the **default** rendering
engine. Gecko is licensed under the **Mozilla Public License 2.0** which is
a file-level copyleft — it is **permissive enough to ship inside a
non-Mozilla app store binary** as long as the Gecko source we ship or
modify is published and MPL-licensed.

We use **GeckoView** (Mozilla's Android embedder) as the primary engine:

- **Stage 1 (in progress)**: GeckoView is downloaded as a Maven AAR by
  Gradle at build time, linked into the APK as
  `lib/arm64-v8a/libgeckoview.so`, and wrapped in a Kotlin
  `GranitePlatformView`. Default `engineMode` is `gecko`. The Dart-side
  `GraniteView` / `GraniteController` and the
  `com.colibry.browser.granite.GranitePlugin` are in place;
  swapping the `InAppWebView` widget in `BrowserScreen` for `GraniteView`
  is the remaining step.
- **Stage 2 (3–6 months)**: Granite starts rendering `zenith://` pages,
  the start screen, settings UI, the in-app error page, and any non-web
  surface. Gecko remains the default.
- **Stage 3 (6–12 months)**: Granite starts rendering a subset of real web
  pages (HTML5 conformance subset, no JS, basic CSS).
- **Stage 4 (12–24 months)**: Granite has Boa-based JS, layout, paint,
  and can render a meaningful slice of real sites. Gecko remains default
  but users can opt into Granite.

The engine picker is **stage 0**. It is shipped in the current build. The
two options are:

- **Gecko (Mozilla)** — default, recommended
- **Granite (in development)** — stage 0, gated by a confirmation dialog
  that lists risks explicitly. Not for normal users.

The system WebView is **not** an option. Gecko is the floor.

The settings page has a **settings key icon** (`LucideIcons.keyRound`) to
indicate it is a developer surface.

---

## 4. Engine architecture (the design)

### 4.1 Stage-1 architecture (Gecko-backed, current)

```mermaid
flowchart LR
    subgraph Dart["Dart (Flutter UI)"]
        Browser["BrowserScreen\n(uses InAppWebView today)"]
        GraniteView["GraniteView\n(AndroidView, target)"]
        Ctrl["GraniteController\n(loadUrl, goBack, evaluateJS, …)"]
        GraniteView --> Ctrl
        Browser -. "swap step 2.3" .-> GraniteView
    end

    subgraph Ch["MethodChannel\nzenith/granite/gecko/&lt;viewId&gt;"]
        Ch1["onLoadStart, onLoadStop,\nonTitleChanged, onProgressChanged,\nonCanGoBack, onLoadRequest, …"]
    end

    subgraph Kt["Kotlin (Granite plugin)"]
        Plugin["GranitePlugin\nFlutterPlugin + ActivityAware"]
        Factory["GranitePlatformViewFactory"]
        PView["GranitePlatformView\n(wraps GeckoView)"]
        Session["GeckoSession\n(per tab)"]
        Plugin --> Factory --> PView --> Session
    end

    Ctrl <-->|async| Ch1
    Ch1 <-->|async| PView

    subgraph Native["Mozilla Gecko (libgeckoview.so)"]
        Runtime["GeckoRuntime\n(singleton per process)"]
        Engine["Gecko engine\nHTML · CSS · JS · Layout · Paint · Network"]
        Session --> Runtime --> Engine
    end
```

### 4.2 Target architecture (stage 4, Granite is the engine)

```mermaid
flowchart TB
    subgraph Rust["Granite core (Rust crates)"]
        direction TB
        Fetch["granite-fetch\nHTTP/3, QUIC, TLS, cookies, cache"]
        Html["granite-html\nhtml5ever integration"]
        Css["granite-css\ncssparser + selectors"]
        Layout["granite-layout\nTaffy (Flexbox, Grid)"]
        Paint["granite-paint\nWGSL shaders, display list"]
        Compositor["granite-compositor\n(stage 4+) GPU layers"]
        Js["granite-js\nBoa (stage 3) → Deno-V8 (stage 4)"]
        Fetch --> Html --> Css --> Layout --> Paint --> Compositor
        Layout -.-> Js
    end

    subgraph Shaders["WGSL shaders (single source)"]
        Vulkan["Vulkan SPIR-V"]
        Metal["MSL (Apple)"]
        DX12["HLSL (Windows)"]
        WebGPU["WGSL (browser fallback)"]
    end

    Paint --> Shaders

    subgraph Bridge["Embedder bridge"]
        Ffi["granite-ffi\n(C ABI)"]
        Plugin["granite-flutter\n(Dart plugin, MethodChannel + PlatformView)"]
        Ffi --> Plugin
    end

    Rust --> Ffi
    Plugin --> Browser["BrowserScreen\n(uses GraniteView)"]
```

### 4.3 Engine pipeline (stage 4 detail)

The `Fetch → HTML → CSS → Layout → Paint` pipeline runs in this order for
every page. Each stage is its own crate and runs in parallel with the
others (where the page allows).

```mermaid
flowchart LR
    URL[("URL")]
    Resp[("HTTP response")]
    DOM[("DOM tree")]
    Style[("Style tree")]
    Box[("Box tree")]
    Display[("Display list")]
    Frames[("Frames to GPU")]

    URL -->|"GET /"| Resp
    Resp -->|"html5ever tokenize + parse"| DOM
    DOM -->|"selectors match + cascade"| Style
    Style -->|"Taffy block/inline"| Box
    Box -->|"display list build"| Display
    Display -->|"WGSL paint + present"| Frames
```

Key design choices:

- **Taffy** (Rust, by the Druid team) is the layout library. Taffy already
  implements Flexbox and CSS Grid correctly. We will not write our own
  layout; we will upstream fixes.
- **WGSL shaders** for the paint pass. We do not have a CPU fallback. If
  the GPU path fails, we render an error page.
- **No HTML parser yet**. We will use **html5ever** (Rust) which is
  Servo's parser and is correct. No reason to write our own.
- **No CSS parser yet**. We will use **cssparser** (Rust) and **selectors**
  (Rust). Both are Servo's.
- **No JS engine of our own** until stage 3. Until then, `zenith://` pages
  have no JS. We do not polyfill.

---

## 5. Stages and steps

> Total elapsed: ~24 months for stage 4 with one full-time developer. We
> will not finish stage 4 in a single session. **Stage 0/1 is in progress.**

### Stage 0 — Plan & scaffold ✅ done

- [x] **1.1** Create `engines/granite/` directory tree ✅
  - **Time estimate:** 5 min
- [x] **1.2** Add a "Granite" section in Settings (Developer zone) ✅
  - **Time estimate:** 30 min
  - **Deliverable:** `lib/ui/screens/granite_screen.dart` reachable from
    Settings → Developer (with the key icon). Shows the current stage,
    what works, what doesn't, and a toggle.
- [x] **1.3** Add a top-of-page banner that appears when Granite is
  toggled on, explaining the stage. ✅
  - **Time estimate:** 20 min
  - **Deliverable:** `GraniteBanner` widget shown in `BrowserScreen`.

### Stage 1 — GeckoView primary, Granite label only (1–3 months) — *in progress*

- [x] **2.1** Add `geckoview` AAR via Gradle. ✅
  - **Time estimate:** 4 hours
  - **Deliverable:** builds with GeckoView linked, `libgeckoview.so` in
    the APK. Pinned at `152.0.20260612001812` in
    `android/app/build.gradle.kts`.
- [x] **2.2** Write a `GranitePlatformView` that wraps GeckoView's
  `GeckoSession`. ✅
  - **Time estimate:** 2 days
  - **Deliverable:** Kotlin platform view + Dart side that talks to it
    over a `MethodChannel`. Renders in Flutter. Files:
    `android/.../granite/GranitePlugin.kt`,
    `android/.../granite/GranitePlatformView.kt`,
    `lib/ui/widgets/granite/granite_view.dart`.
- [ ] **2.3** Port `BrowserScreen` to use the new view. *next*
  - **Time estimate:** 1 week
  - **Deliverable:** Colibry Browser rendering with Gecko. Swap
    `InAppWebView` for `GraniteView` in `_WebViewLayer`. Rewire the
    `onLoadStart`, `onLoadStop`, `onTitleChanged`, `onDownloadStartRequest`,
    `onPermissionRequest`, `shouldOverrideUrlLoading` callbacks through
    the new controller.
- [x] **2.4** Expose both engines in Settings. ✅
  - **Time estimate:** 2 days
  - **Deliverable:** Settings → Developer → Granite engine, with the
    system WebView removed. Gecko is default.
- [ ] **2.5** Add a public license file noting MPL-2.0 sources.
  - **Time estimate:** 1 hour

### Stage 2 — Granite starts rendering non-web surfaces (3–6 months)

- [ ] **3.1** New Rust crate `granite-render` with the WGSL pipeline.
  - **Time estimate:** 3 weeks
- [ ] **3.2** Implement the `zenith://` URL scheme handler in Rust.
  - **Time estimate:** 1 week
- [ ] **3.3** Migrate the start screen, settings, and error page to be
  rendered by Granite.
  - **Time estimate:** 1 month
- [ ] **3.4** Embed Granite in Colibry Browser on Android.
  - **Time estimate:** 2 weeks
- [ ] **3.5** Remove the system WebView fallback for the migrated pages.
  - **Time estimate:** 1 day

### Stage 3 — Granite renders a real HTML subset (6–12 months)

- [ ] **4.1** html5ever integration.
  - **Time estimate:** 2 weeks
- [ ] **4.2** cssparser + selectors integration.
  - **Time estimate:** 3 weeks
- [ ] **4.3** Taffy layout pass.
  - **Time estimate:** 1 month
- [ ] **4.4** Box-tree → display-list pipeline in WGSL.
  - **Time estimate:** 2 months
- [ ] **4.5** Font rendering (glyph cache, FreeType / DirectWrite).
  - **Time estimate:** 1 month
- [ ] **4.6** Boa JS engine integration (stage 3 JS only, no JIT).
  - **Time estimate:** 1 month
- [ ] **4.7** Render the WPT "smoke" subset (~200 tests).
  - **Time estimate:** ongoing

### Stage 4 — Granite renders a meaningful slice of the web (12–24 months)

- [ ] **5.1** Replace Boa with Deno-V8 for full ES2024.
  - **Time estimate:** 3 months
- [ ] **5.2** GPU compositor (current pass paints directly, no layers).
  - **Time estimate:** 3 months
- [ ] **5.3** HTTP/3 + QUIC.
  - **Time estimate:** 2 months
- [ ] **5.4** Web Platform Tests: target 50% pass rate.
  - **Time estimate:** ongoing
- [ ] **5.5** Ship Granite as the default engine.
  - **Time estimate:** 1 month

### Stage 5+ — Future

Service workers, IndexedDB, WebGL/WebGPU, WebRTC, WebAuthn, accessibility
tree, devtools protocol. None of these are in scope for the first 24 months.

---

## 6. Stage progression

```mermaid
flowchart LR
    S0["Stage 0\nPre-design\n✅ done"]
    S1["Stage 1\nGeckoView primary\nin progress"]
    S2["Stage 2\nGranite renders non-web surfaces"]
    S3["Stage 3\nReal HTML subset"]
    S4["Stage 4\nMeaningful slice"]
    S5["Stage 5\nGranite is the default engine"]

    S0 --> S1 --> S2 --> S3 --> S4 --> S5

    style S0 fill:#22c55e,color:#000
    style S1 fill:#f59e0b,color:#000
    style S2 fill:#6b7280,color:#fff
    style S3 fill:#6b7280,color:#fff
    style S4 fill:#6b7280,color:#fff
    style S5 fill:#6b7280,color:#fff
```

Each stage gates the next. You cannot skip a stage — every box on a lower
stage must ship before a higher stage begins.

---

## 7. The first steps done in this session

Step **1.1** — directory tree (renamed from `solstice/` to `granite/`):

```
Colibry Browser/
├── engines/
│   └── granite/
│       ├── README.md        ← (this file)
│       ├── ENGINE.md        ← the full plan
│       ├── crates/          ← Rust crates will live here
│       │   └── .gitkeep
│       └── docs/            ← design docs
│           └── .gitkeep
```

Steps **1.2**, **1.3**, **2.1**, **2.2**, **2.4** shipped the in-app
settings page, the banner, the GeckoView AAR, the Kotlin platform view
and plugin, and the engine picker.

---

## 8. Risks

| Risk                                             | Probability | Impact | Mitigation |
| ------------------------------------------------ | ----------- | ------ | ---------- |
| GeckoView breaks on a future Android release     | Medium      | High   | Pin to a known good version; bump deliberately. |
| Rust compile times slow iteration                | High        | Medium | `mold` linker, `sccache`, `cargo-chef`. |
| WPT conformance too low to render real sites     | High        | High   | Honest milestone. Ship stage 0–3 with Gecko as default. |
| Boa can't keep up with modern JS                 | Medium      | High   | Replace with Deno-V8 in stage 4. |
| Taffy diverges from CSS spec                     | Low         | Medium | Upstream fixes. |
| Project loses momentum                           | High        | High   | This document. Stage 0 ships even if stage 5 never does. |
| GeckoView wiring regresses on a Flutter upgrade  | Low         | Medium | Stage 2.3 swap isolates Gecko behind `GraniteController`; restore on rebind. |

---

## 9. License

- Granite source: **MPL-2.0** (matches Gecko and Servo, so we can pull
  in their code with minimal friction).
- Taffy: **MIT**.
- html5ever, cssparser, selectors: **MPL-2.0** (Servo).
- Boa: **MIT**.
- Deno-V8: **MIT**.
- WGSL shaders: **MPL-2.0**.

---

## 10. How to help

- **Run the Settings → Developer → Granite engine page** in your build
  and report what you see.
- **File issues** with [engine] tag for anything web-platform-y.
- **Star the repo**, share the ENGINE.md, get more eyes.

> The fastest path to a real engine is not to write one alone. It's to
> stand on Servo's shoulders, swap in Taffy, ship the GeckoView path
> first, and let Granite grow under it.
