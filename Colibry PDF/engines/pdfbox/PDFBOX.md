# PDFBox (the engine)

> The PDF rendering engine that powers Colibry PDF.

**Status:** Stage 0 (foundation). The Kotlin `PdfPlatformView` wraps
`PDDocument` + `PDFRenderer` from Apache PDFBox 3.x and renders pages
to a `SurfaceView` via a `MethodChannel`. The Dart-side `PdfView` +
`PdfController` are wired. A working reader with open / navigate /
zoom is shipped in this build.

---

## What is PDFBox

PDFBox is the **Apache** PDF library — a 20-year-old, top-level
Apache project. It is the most capable PDF engine available on
Android: text extraction, font parsing, page rasterization, form
filling, digital signatures, encryption, and more. It is **raster
only** — every page is rendered to a bitmap by `PDFRenderer` at a
configurable DPI. The Dart side embeds the result as a `SurfaceView`
through a `PlatformView`.

We use `com.tom-roush:pdfbox-android:3.0.4`. This is the same
upstream `org.apache.pdfbox:pdfbox:3.0.x` source with Android-
specific patches: Bouncy Castle replacement, smaller font
subsetting, no AWT.

| What | How |
| --- | --- |
| License | Apache-2.0 (same as upstream PDFBox) |
| APK cost | +8–12 MB to the release build |
| Engine update | bump `com.tom-roush:pdfbox-android` in `android/app/build.gradle.kts` |
| Repo | https://maven.google.com (Maven Central) |

## Why PDFBox

| Engine | Pros | Cons | Verdict |
| --- | --- | --- | --- |
| **Apache PDFBox (`com.tom-roush:pdfbox-android`)** | 20 years mature, Apache-2.0, full feature set, raster + text + forms + signatures, no native renderer, no extra `.so` | 8–12 MB, slower than the system PDFium for pure rendering | ✅ default |
| Android system `PdfRenderer` | Free, fast (uses system PDFium), no APK cost | Limited features (no text extraction, no form filling, no signatures), can only render pages, hard to embed | ⚠️ bolt-on for text only |
| Mozilla `pdf.js` | Pure JS, runs in WebView | Needs a WebView to run, slow on big PDFs, no offline | ❌ |

We pick PDFBox because we want text extraction (stage 1+), form
filling (stage 2+), and digital signatures (stage 3+) — none of
which the system `PdfRenderer` can do.

## Architecture

```mermaid
flowchart TB
    subgraph Dart["Dart (Flutter UI)"]
        PdfScreen["PdfScreen\nUI, page bar, jump dialog"]
        PdfView["PdfView\n(AndroidView placeholder)"]
        PdfController["PdfController\n(load, navigate, zoom)"]
        PdfScreen --> PdfView --> PdfController
    end

    subgraph Ch["MethodChannel\nzenith/pdf/view/&lt;viewId&gt;"]
        Ch1["onDocumentLoaded,\nonPageRendered,\nonError"]
    end

    PdfController <-->|async| Ch1

    subgraph Kt["Kotlin (PdfPlugin)"]
        PdfPlugin["PdfPlugin\nFlutterPlugin"]
        PdfFactory["PdfPlatformViewFactory"]
        PdfViewImpl["PdfPlatformView\n(SurfaceView)"]
        PdfPlugin --> PdfFactory --> PdfViewImpl
    end

    Ch1 <-->|async| PdfViewImpl

    subgraph Engine["Apache PDFBox (com.tom-roush:pdfbox-android)"]
        Document["PDDocument\n(loaded from path/bytes)"]
        Renderer["PDFRenderer\n(renders page to Bitmap)"]
        Page["PDPage\n(cropBox, resources)"]
        Document --> Renderer --> Page
    end

    PdfViewImpl --> Document
    PdfViewImpl --> Renderer
```

## Stage 0 — what's done ✅

- [x] **1.1** PDFBox AAR linked in `android/app/build.gradle.kts` (3.0.4) ✅
- [x] **1.2** Kotlin `PdfPlugin` registered in `MainActivity` ✅
- [x] **1.3** Kotlin `PdfPlatformView` with `SurfaceView` + `PDFRenderer` ✅
- [x] **1.4** Dart `PdfController` + `PdfView` widget over `MethodChannel` ✅
- [x] **1.5** `PdfScreen` with open, navigate, zoom, jump-to-page ✅
- [x] **1.6** Zenith theme (glass, neon) applied ✅
- [x] **1.7** Recents list (last 10 files) ✅
- [x] **1.8** High refresh rate hint (90/120/144 Hz) ✅
- [x] **1.9** AndroidManifest with PDF open intent filter ✅

## Stage 1 — text search and extraction (next)

- [ ] **2.1** Wire `PDFTextStripper` from PDFBox; expose a `search(query)`
  method on the controller that returns a list of `(page, rect)` hits.
- [ ] **2.2** Highlight bar in `PdfScreen` showing "n of m".
- [ ] **2.3** Tap-to-jump to a hit.
- [ ] **2.4** Settings: `findAll` (case-sensitive, whole-word).

## Stage 2 — outlines and bookmarks (2–3 months)

- [ ] **3.1** Read `PDDocumentOutlines` / `PDDocumentCatalog.documentOutline`.
- [ ] **3.2** Outline panel in `PdfScreen` (slide-in from the left).
- [ ] **3.3** User bookmarks (page + label, persisted in SharedPreferences).
- [ ] **3.4** Bookmarks panel.

## Stage 3 — form filling and signatures (3–6 months)

- [ ] **4.1** `PDAcroForm` rendering; tap a field to focus the
  Android keyboard.
- [ ] **4.2** `PDSignature` rendering; long-press to inspect.
- [ ] **4.3** `PDSignature` signing flow (use AndroidKeyStore for the
  private key).
- [ ] **4.4** Settings: "Sign document" action.

## Stage 4 — in-house engine (12+ months)

The longer-term plan is a from-scratch PDF engine in Rust + WGSL, on
top of the same architecture we are building for Granite in Zenith
Browser. Not in scope here. Documented separately.

## Done in this build

- `engines/pdfbox/PDFBOX.md` (this file)
- `engines/pdfbox/README.md` (status overview)
- `engines/pdfbox/docs/README.md` (design doc conventions)
- `engines/pdfbox/crates/.gitkeep` (Rust crates placeholder, stage 4+)
- `engines/pdfbox/docs/.gitkeep`

## Risks

| Risk | Probability | Impact | Mitigation |
| --- | --- | --- | --- |
| Big PDFs (>200 pages) slow to navigate | High | Medium | Pre-render adjacent pages on a worker; cache the last 5 |
| Complex PDFs with CMap / CIDFonts render wrong | Medium | Medium | PDFBox-Android's font handling is mature; file issues upstream |
| Out-of-memory on huge PDFs | Medium | High | Cap render bitmap at e.g. 4K; downscale |
| APK +12 MB from PDFBox | High | Low | Worth it for the feature set |

## License

- PDFBox: Apache-2.0
- Our wrapper: Apache-2.0 (matches)
