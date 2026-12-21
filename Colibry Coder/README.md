# Colibry Coder · 0.1.0+1

<img src="icon.png" alt="Colibry Coder" width="92">

An offline Android IDE for small projects. App 24 targets ARM64 phones and
tablets on Android 12 or later. It needs a recent Android System WebView for
the editor and local tools. Install a matching [Colibry Browser](../Colibry%20Browser/)
0.98.0+105 or later for private GeckoView previews. No account or remote
compiler is required. The initial implementation is awaiting Android validation.

## Try a project

1. Choose **New project → Interactive website**. Open **Files** and edit
   `public/style.css` or `public/ui/card.js`. Select `public/index.html` and
   tap **Run**. Tap **Next plant** to exercise modules, JSON and DOM events.
2. Try **Field guide → Task · Website**. Review the tasks and run them.
   SQLite seeds the database and selects rows, Python imports `labels.py`
   and generates JSON, and the website reads it. Tap **Stop** and review the
   proposed files. Choose **Apply** to keep them or **Discard** to leave the
   saved project unchanged.
3. Try **Garden API → Task · Garden**. A React component calls a local
   `@Get` method on a NestJS controller. Each tap changes the result.
4. **Input** supplies text before a run. **Console** shows browser messages.
   **Reload** in Browser refreshes the same site; **Reload** in the runner
   repeats a task from its snapshot. Return to the editor and run again to
   include changes. The runner has a two-minute startup/execution timeout.

Use **Import** for a copy of a folder or ZIP. Pick a source file in the
target selector or define tasks under **••• → Edit tasks**. Opening a project
doesn't run its code. Edits autosave privately after a short pause. Export
from **••• → Export ZIP** before uninstalling. A ZIP contains the project's
files and any `.colibry/project.json`; editor state and the Input box remain
private. External folders are never updated automatically.

Projects hold up to 400 files and 8 MiB of decoded data, with a 16 MiB
serialized snapshot limit. Use UTF-8 for source. Binary assets are read-only
and survive export. The editor supports nested paths, tabs, folding, matching
brackets, word completion, case-sensitive project search and replace, font
size, wrapping and five themes. Shortcuts include Ctrl+S, Ctrl+Enter, Ctrl+G,
Ctrl+Space and Ctrl+F. Relaunch restores the last saved project and tabs.

## Task format

Paths are relative to the project root. Each named prerequisite runs once.
Cycles, missing inputs and failed prerequisites interrupt the run. HTML goes
last. The preview root defaults to the directory containing the HTML file.

```json
{
  "targets": {
    "Query": {
      "entry": "database/query.sql",
      "database": "garden.sqlite",
      "json": "plants.json",
      "csv": "plants.csv"
    },
    "Prepare": {
      "entry": "tools/prepare.py",
      "depends": ["Query"],
      "outputs": ["public/data.json"]
    },
    "Website": {
      "entry": "public/index.html",
      "root": "public",
      "depends": ["Prepare"]
    }
  }
}
```

`stdin` overrides the Input box for a task. SQL exports the last result set.
Python runs from the project root and only proposes files named in `outputs`.
Use `controllers` for a list of exported `.controller.ts` files in a TSX task.

## Compatibility

Desktop browser checks exercise the editor, data pipeline and web examples.
Android compilation, mobile memory limits and execution on a phone are unverified.

| Target | Current scope |
|---|---|
| HTML, CSS, JavaScript | Local GET/HEAD, links, DOM, styles, images, fonts, ES modules and `fetch`. Keep public files in a dedicated directory. |
| JavaScript, TypeScript | Console modules, JSON and relative imports; prefilled `globalThis.stdin`. Local modules can live under `vendor/`. Use **Check TypeScript types** on a `.ts` or `.tsx` file for separate strict diagnostics. Include project declarations when using third-party types. |
| React | Bundled React 18, React DOM, JSX/TSX, CSS imports and component state. |
| Next.js | Client page preview for simple `pages/` or `app/` components. Local substitutes for `next/link` and router `push`. No Next build, server components, API routes or SSR. |
| NestJS | Real `@Controller` and `@Get` decorators, parameterless handlers and local fetch dispatch. No Node process, DI container, Express or network API. |
| SQLite | sql.js, result grid (first 200 rows), up to 10,000 rows per result, optional JSON/CSV and reviewable database changes. |
| Python | Pyodide CPython, bundled standard library, local imports, prefilled stdin and named outputs. No online wheel installation. |
| C, C++ · experimental | Clang/WASI, quoted local headers and optional `sources` combined into one translation unit. |
| Java, Kotlin · experimental | One source file per run. Java uses javac/TeaVM with optional `mainClass`. Kotlin uses K2/Wasm. Requires WebAssembly GC. |
| C#/.NET, Elixir · experimental | Roslyn/Blazor console source and AtomVM/Popcorn script evaluation. No NuGet or Mix restore. |
| Dart, Flutter · experimental | Local Dart web compiler with project Dart files; Flutter web widget preview in the tool's WebView sandbox. No native plugins or APK packaging. |
| Go, Rust · experimental | GopherJS main file and bundled packages; Miri with Rust 2021 source modules and an in-memory WASI filesystem. No cgo, Cargo or native crate builds. |

## Local preview and trust

Coder ships no Chromium binary. Its editor and runner use separate Android
System WebViews with different data directories. Only the trusted editor has
the project bridge. The runner receives a snapshot of the selected project
and can propose changes for review. No Android internet permission is requested.

**Settings → Preview** defaults to Colibry Browser for HTML and component
previews. Both applications check the signing certificate. A read-only URI
grant shares one temporary archive. An HTML preview includes the selected
site directory, excluding hidden paths and common key/database extensions.
Component previews include project JS, TS, CSS, JSON, compatible assets,
input and runtime scripts. Keep secrets outside projects and inspect imported
tasks before running them.

Browser serves the snapshot from memory on a random `*.localhost` origin
bound to `127.0.0.1`. It restricts navigation, resource loading, permissions
and workers. Stop or leave the window to end the private session. Browser has
network permission for regular browsing; the preview policy still needs
device-level isolation tests. Use **System WebView** for unfamiliar projects.
This option also works without Browser, with a different signature, or when
Browser cannot open the preview. It uses a virtual HTTPS server inside Coder.

## Packaging and validation

Use the [suite release workflow](../RELEASE.md), selection `16,20,24` for
Browser, Android Center and Coder. Coder uses SDK 36, Java 17 and Python 3.9+
(`CODER_PYTHON` can point at the executable). The Gradle preparation task
reads [packs.lock](tools/packs.lock) and [prepare.py](tools/prepare.py).
It fetches pinned archives and supporting files on the build host, verifies
SHA-256, copies selected files without invoking npm scripts and redirects
Flutter CanvasKit to local assets. The selected assets total approximately
303 MB before APK compression. They are generated outside source control.
Gradle offline mode requires a populated `CODER_CACHE` directory, default
`~/.gradle/colibry-coder`, with files named by digest.

The packager retains upstream notices, licenses and package metadata.
Review redistribution obligations, source availability and transitive
runtime notices against the exact pinned versions before publishing.
Bundled tools update with the APK. Separate pack installation, live external
folder synchronization, a debugger and full framework toolchains remain on
the [roadmap](PLAN.md).

Source checks from the suite root:

```powershell
./validate_apps.ps1 -ExpectedAppCount 24
./build_all.ps1 -Selection '16,20,24' -LocalOnly -ValidateOnly
python -B -m unittest discover -s test-tools -p 'test_*.py'
python -B test-tools/check_coder_browser.py --firefox
```

The last check needs the verified cache and Playwright's Chromium and Firefox.
It uses a mock editor host and a Firefox loopback fixture. Before a release,
test the real Android handoff, archive boundaries, offline requests, app
switching, recovery, resource exhaustion, Stop and every experimental starter
on supported ARM64 hardware. Check both paired and standalone installations.
