# Colibry Coder

<img src="icon.png" alt="Colibry Coder: code brackets around a Run button" width="112">

**Status: initial implementation, 0.1.0+1.** See the [guide and compatibility table](README.md) for what works in the browser fixtures, what is experimental and what remains. This roadmap describes the intended full IDE. Its acceptance criteria still require Android testing.

Colibry Coder is an Android IDE for people who used Dcoder to write and run code on their phones. A student should be able to open a project on a train, fix a Python script, query a local database and test a web page in airplane mode. The same project should still work if a hosted service disappears.

[Workflow](#the-first-ten-minutes) · [Projects](#one-project-many-technologies) · [Language support](#language-and-framework-plan) · [Preview](#local-web-preview) · [Runtime design](#running-code-on-android) · [Delivery](#delivery-and-acceptance)

## What fully local means

| Promise | Design rule |
|---|---|
| Work without an account | Start directly in Projects. No sign-in, cloud workspace, remote compilation, analytics or online activation. |
| Install without a connection | Distribute a base app with the web starter and SQLite. Offer a complete offline bundle and separate versioned toolchains on local storage. Include templates, examples, documentation, standard libraries and all dependencies needed by each example. |
| Keep builds reproducible | Record exact toolchain versions and dependency hashes. Restore from local files and a project lockfile. A missing dependency names the package and required version, with an **Import from device** action. Never silently contact a package registry. |
| Keep work portable | Use ordinary source files and standard manifests. Export a folder or ZIP that another editor can open. Make Coder-specific settings optional and readable. |
| Respect device limits | Show installed size, space needed for unpacking, CPU compatibility and peak memory estimates before installing a pack. Removing one preserves projects and explains which targets will stop working. |

The first version targets Android 12+ on ARM64 phones and tablets. It uses Kotlin activities, CodeMirror and bundled browser tools. Validate minimum hardware on real devices before committing to a support matrix. Coder must work independently of Colibry Desktop, Agent, a PC and Google Play services.

## The first ten minutes

1. **Projects → New** offers a one-file scratchpad, an empty folder or a template. Choose **Interactive website**. The project opens with `index.html`, `styles.css`, `app.js`, a local image and sample JSON.
2. Edit the heading and link a second JavaScript module. Tap **Run → Website**. The preview loads the complete page. Tap a button and watch the JavaScript update the DOM. Rotate to landscape to see the editor beside the preview.
3. Break an import. Open **Console**, tap the filename and line, fix the path and save. Reload the page without restarting the project.
4. Choose **Add target → Python**. Run a script that transforms local data into `public/data.json`. Configure **Website** to run that step before previewing. Both targets live in one project.
5. Stop the preview. Close Coder, reopen it offline and recover the same tabs, cursor positions and selected target. Nothing runs until the user asks.

### Editing on a phone

| Surface | Phone | Tablet, landscape or hardware keyboard |
|---|---|---|
| Projects | Recent projects, pinned folders, scratch files, ZIP import and storage usage | Persistent searchable file tree with create, rename, duplicate, move and delete |
| Editor | Swipe between tabs; extra row for Tab, indentation, brackets, quotes, arrows and undo | Split editors, keyboard shortcuts, command palette, visible line numbers and breadcrumbs |
| Code tools | Highlighting, matching pairs, fold, format selection, jump to line, project search and replace with diff | Local language services for completion, definitions, references and rename where a pack provides them |
| Run | Visible target selector, Run and Stop; a resizable bottom panel for standard input, output, problems and preview | Dock the panel beside the file; jump from diagnostics to source without losing output |
| Recovery | Autosave dirty buffers to a private journal, show conflicts and offer a diff before restoring | Recover all open files after process death. Preserve encoding, line endings and unsaved edits across rotation. |

Use the five Colibry palettes for the interface, a legible monospace editor font and independent text sizing. Support TalkBack navigation by file, symbol, line and diagnostic. Mark errors with text as well as color. Keep Run and Stop reachable above the software keyboard.

## One project, many technologies

The **workspace** owns files. A **target** describes one runnable entry point. A **task** produces an output that another target may need. Adding a language creates a target inside the current workspace and leaves the existing files and settings intact.

```text
FieldGuide/
  tools/
    prepare.py
    clean_names.py
  database/
    schema.sql
    seed.sql
  public/
    index.html
    styles.css
    app.js
    ui/card.js
    images/leaf.svg
    data.json                  ← generated by Prepare
  tests/
    test_prepare.py
  .colibry/
    project.json               ← optional targets and task relationships
    tools.lock                 ← exact pack versions and dependency hashes
```

| Target | Inputs and working directory | Result |
|---|---|---|
| Seed | Apply both SQL files to a fresh scratch SQLite database | A local database for the example; never reset a user's existing database implicitly |
| Prepare | Run `tools/prepare.py` with the project root as working directory after Seed | Read rows, normalize names through `clean_names.py`, publish `public/data.json` atomically |
| Website | Serve `public/` after Prepare succeeds | Render the page; `app.js` imports `ui/card.js` and fetches the JSON from the same origin |
| Tests | Run `tests/test_prepare.py` against fixture data | Show pass/fail, output and links to the failing lines without starting the site |

**Project rules**

- Support app-private projects, user-selected folders via Android's Storage Access Framework and ZIP import/export. Stage a local snapshot when an external provider cannot supply normal file paths. Surface permission loss and concurrent edits; ask before writing back over newer files.
- Discover standard manifests such as `Cargo.toml`, `go.mod`, `package.json`, `pubspec.yaml`, `.csproj` and `mix.exs`. Offer choices when several main files or manifests exist. Opening a project only reads metadata.
- Store relative entry paths, working directory, arguments, input fixtures, output folders, environment variable names, dependencies and preview root per target. Keep secrets, device paths, caches and session state outside exported settings.
- Validate the task graph before running. Show cycles, execute shared prerequisites once, skip unchanged inputs and stop dependent tasks on failure. Key caches by inputs, compiler flags, pack version and target architecture. Provide **Clean generated files** with a review list.
- Keep each run's output separate. A failed generation must leave the last successful preview intact and visibly marked as stale. Allow a user to run just one file, one target or the full workflow.

## Language and framework plan

All rows are **planned capabilities**. Highlighting, diagnostics, compiling, running and debugging are separate milestones. Show the real capability of each installed pack in the target picker. A runnable badge requires the offline acceptance example to pass on a supported device.

| Technology | Proposed local execution path | Acceptance example and limits |
|---|---|---|
| HTML / CSS | Serve the project root selected for preview; use Android System WebView for layout, fonts, media and DOM | Navigate between two pages, load local fonts and images, resize the viewport and inspect CSS changes. Browser features depend on the installed WebView. |
| JavaScript | WebView for browser scripts and ES modules; a separate embedded JS engine for console programs | Handle input, update the DOM, import a sibling module and fetch local JSON. Label Node-specific APIs separately. |
| TypeScript | Bundle the TypeScript compiler, declarations and a local bundler. Type-check separately from transpilation. | Compile a multi-file project, link diagnostics and source maps to `.ts` files and run the emitted JavaScript. |
| React | Ship pinned React and React DOM dependencies with local JSX/TSX transformation and bundling | Render components, change state on click, import CSS and rebuild on save. No CDN or online package install. |
| Next.js | Start with a pinned static export toolchain in a compatible local Node environment. Prototype Node, native compiler bindings and server rendering separately. | Navigate between exported routes with client hydration. Only offer server components requiring a live server, API routes or SSR after a matching runtime passes offline tests. |
| NestJS | Run a compiled TypeScript service under a validated local Node runtime with bundled framework dependencies | Serve a controller returning JSON to a React page through a same-origin route. Stop the service and preview together. Requires the backend runtime. |
| SQL | Embed SQLite with a schema browser, query tabs, selected-statement execution, result grids, transactions and CSV export | Join two tables, inspect the query plan, roll back an edit and reopen a saved database. Identify the SQLite dialect explicitly. |
| Python | Embed CPython with its standard library, local module paths and a wheel importer | Import a sibling module, accept stdin, run unit tests and produce a file for another target. Native wheels need matching Android builds. |
| C / C++ | Evaluate packaged Clang/LLVM, LLD and a WASI sysroot, running output in a sandboxed WebAssembly runtime | Compile two translation units with headers, link and execute with stdin. Explain unsupported native APIs, threads and OS-specific code. |
| Java | Package a Java compiler and a compatible isolated JVM or tested bytecode interpreter with a pinned class library | Compile multiple packages with a local JAR and run a selected `main` class. Android app packaging is separate. |
| Kotlin | Reuse the JVM runner with a bundled Kotlin compiler and standard library | Run a `.kt` entry point using another Kotlin file and a Java helper. Report unsupported Gradle plugins explicitly. |
| C# / .NET | Evaluate Roslyn, reference assemblies and an interpreter-capable .NET runtime together in one pack | Run a multi-file console project using a locally restored NuGet library. Declare supported target frameworks; test dynamic code restrictions on Android. |
| Elixir | Evaluate an Android-compatible Erlang/OTP runtime, BEAM libraries, Elixir and a constrained offline Mix workflow | Compile two modules, exchange messages between processes and run ExUnit. Native extensions require separate compatibility checks. |
| Dart | Evaluate a packaged Dart compiler and runtime; use local package configuration and cache | Run a CLI project with imports, tests and a locally supplied package. Distinguish CLI support from Flutter support. |
| Flutter | Investigate a pinned Flutter web SDK, Dart web compilation and locally bundled renderer assets | Preview a widget tree with navigation and state in WebView while offline. Native plugins, hot reload and APK creation each need separate feasibility work. |
| Go | Package the Go toolchain and standard library; test `wasip1/wasm` output in the sandbox with vendored modules | Run a multi-package command and tests. Mark cgo and unsupported system calls unavailable. |
| Rust | Evaluate an Android port of `rustc` and Cargo with a local crate mirror and `wasm32-wasip1` output | Build a workspace containing a library and binary, run tests and show compiler spans. Gate build scripts, procedural macros and native crates independently. |

**Feasibility rule:** compiling *for* Android on a desktop does not establish that the compiler can run *on* Android. For every pack, verify host architecture, runtime licensing, toolchain size, memory, process requirements and offline operation. If a port fails, keep editing available and show the limitation. Never route work to a remote compiler.

## Local web preview

Colibry Browser is the preferred web preview. It owns a private GeckoView session and a per-preview loopback server. Coder itself has no internet permission and supports a standalone System WebView preview through an in-process request handler. The browser runs DOM events, modules, timers and same-origin requests. A server-side framework needs its own runtime.

| Step | Behavior |
|---|---|
| Start | On **Run**, snapshot the chosen public directory. Bind a trusted server to `127.0.0.1` on an OS-assigned port for that run only. Show the active target, refresh and Stop. Never listen on Wi-Fi or expose an entire workspace. |
| Serve | Support `GET` and `HEAD`, `index.html`, nested routes, query strings, correct MIME types and UTF-8. Include CSS, JS modules, JSON, fonts, SVG, images and WASM. Return real `404` and `405` responses. Offer explicit SPA fallback for HTML navigation only. |
| Isolate | Browser verifies the signing certificate and calling package. Each preview has a fresh random `.localhost` host and port, with host and origin checks. The System WebView fallback uses a fresh virtual HTTPS origin without a socket. |
| Render | Show the full page with navigation, back, reload, portrait/landscape sizes and a full-screen option. Keep the same origin across reloads in one run so relative paths, absolute asset paths and `fetch()` agree. |
| Inspect | Collect console messages, script errors, missing files and request status with filename and line links. Map bundled traces to the original source when source maps exist. Limit log size. |
| Update | Debounce saves, rebuild affected assets, then refresh after a successful write. Preserve the last working page on a build error. Offer manual reload for forms and stateful examples. |
| Stop | Close the listener, invalidate credentials, stop dependent services, dispose of WebView and discard preview site data. Clean up after crashes, project switches and idle background sessions. |

### Boundaries to verify

- Serve only regular files in the chosen public snapshot. Reject traversal, encoded separators, escaping links, hidden configuration, oversized requests and directory listings. No shell, upload endpoint, CGI, proxy to external sites or arbitrary filesystem access.
- Use a separate preview profile with no native JavaScript bridge, file/content URL access, external navigation, background workers or device permission grants. Deny outbound network access by default, including redirects, sockets and subresources. Use a restrictive content security policy in addition to platform controls.
- Android's `INTERNET` permission can be required for loopback sockets and also grants broader network access. Keep the socket in trusted code. Prove with network monitoring that project code cannot reach the LAN or internet, even with connectivity enabled. If isolation is insufficient, serve from an in-process request handler without sockets until it is resolved.
- Validate the WebView request handler for same-origin modules, relative URLs, MIME types, redirects and offline `fetch`. A static preview handles reads only. A later backend target needs a separate reviewed transport for request bodies, streaming and WebSockets; WebView interception alone cannot relay arbitrary POST bodies.
- For Next.js server rendering and NestJS, start a supervised backend only after explicit Run. Route only the selected app's endpoints to that backend. Display startup failures and timeouts. Bundle fonts, dependencies and other assets locally; report missing remote assets clearly.

## Running code on Android

| Component | Responsibility |
|---|---|
| Workspace and editor | Own user-granted document access, edits, syntax trees, local search and recovery. No code runs during import, indexing or preview of a file in the editor. |
| Toolchain manager | Verify signed pack manifests, hashes, ABI, versions and licenses before installation. Stage updates atomically with rollback. Use Android-supported packaging for executable components. |
| Run coordinator | Resolve a selected target into build, test and run steps. Provide stdin, stdout, stderr, structured diagnostics, elapsed time, exit status, cancellation and a clean rerun. |
| Isolated worker | Execute untrusted code with no app permissions, external network or access to other projects. Pass bounded inputs and outputs via a narrow interface. Use isolated Android services and interpreter/WASM restrictions where appropriate. |
| Preview controller | Own the public snapshot and trusted HTTP server. Keep user code separate from IDE storage and from other preview sessions. |

Do not assume a downloaded executable in writable app storage can be launched on modern Android. Evaluate packaged native libraries, interpreter-based runtimes and separately installed signed toolchain packages. Test Android execution restrictions, distribution rules, ABI compatibility and 16 KB page support before selecting a runner. A normal secondary process sharing the app UID is insufficient isolation.

Treat imported projects, dependency scripts and compiler plugins as untrusted. Present the requested targets and file writes before first run. Bound CPU time, memory, child processes, generated files and output. Stop must cancel the whole task tree, including a stuck compiler, while preserving unsaved work. Never pass user source to a shell to construct a command. Keep diagnostics local and let the user review any export.

## Delivery and acceptance

| Phase | Deliverable | Exit test |
|---|---|---|
| 0 · Feasibility | Prototype storage, isolation, loopback preview and representative compiler hosts on real ARM64 hardware | Demonstrate a safe stop, no outbound traffic, no access to another workspace and a documented support decision for each runtime family. |
| 1 · First usable IDE | Projects, editor, recovery, ZIP exchange, console, HTML/CSS/JavaScript preview and SQLite | Create a site in airplane mode, import a module, fetch JSON, edit CSS, navigate, find an error, stop, reopen and export. |
| 2 · Mixed projects | Python, local dependency import, task graph, tests and generated assets | Complete the FieldGuide project above from an empty device using only the offline bundle. Recover from a failed prerequisite and a revoked folder grant. |
| 3 · Typed web | TypeScript, React, source maps and local packages | Compile a TSX component offline, inspect a mapped failure and refresh only after a successful build. |
| 4 · Compiled languages | C, C++, Go, Rust, Java and Kotlin in independently validated packs | Run each multi-file example with stdin and tests. Record cold and warm build times, disk use, memory peaks and cancellation behavior per pack. |
| 5 · Additional runtimes | C#/.NET, Elixir, Dart and Flutter web | Pass each pack's example without external downloads. Show precise capability limits on unsupported devices. |
| 6 · Local backend | Node compatibility, Next.js export and server modes, NestJS and a React client | Load a page backed by a local API, verify routing and shutdown, and prove no listener or worker survives Stop. |

Before any beta, test a fresh offline install, low storage, large workspaces, hostile archives, missing packages, infinite loops, excessive output, rotation, process death, USB keyboards, screen readers and heat. Publish measured device requirements and a per-pack compatibility table. Coder is registered as app 24. Publication is a separate step.

[Back to Colibry Suite](../README.md)
