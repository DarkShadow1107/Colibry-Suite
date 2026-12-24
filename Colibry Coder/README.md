# Colibry Coder · 0.6.0+6

<img src="icon.png" alt="Colibry Coder" width="92">

An offline Android IDE for small projects. App 24 targets ARM64 phones and
tablets on Android 12 or later. It needs a recent Android System WebView for
the editor and local tools. Install a matching [Colibry Browser](../Colibry%20Browser/)
0.98.0+105 or later for web previews. No account or remote
compiler is required. Android device validation is pending.

## Screenshots & guided tour

The full-size images below were captured on the Pixel 7 Pro Android 15
(API 35) emulator using the installed prebuilt Coder `0.5.0+5` APK. No app
build was run. The project and website examples are local emulator samples.
The final image records the expected Browser handoff because Colibry Browser
was not installed on this emulator.

<table>
<tbody>
<tr>
<td><a href="../docs/img/coder/01-project-library.png"><img src="../docs/img/coder/01-project-library.png" alt="Coder project library with search, sorting, pinning, New project and Import" width="300"></a><p><strong>01 · Project library.</strong><br>Find, sort and pin local projects, or start a project and import a folder or ZIP. The sample card shows a two-file C++ project.</p></td>
<td><a href="../docs/img/coder/02-starter-catalog.png"><img src="../docs/img/coder/02-starter-catalog.png" alt="Coder starter catalog filtered to local program languages" width="300"></a><p><strong>02 · Starter catalog.</strong><br>Filter the searchable starter list by category. The Programs view groups Python, C, C++, Java, Kotlin and other local runtimes.</p></td>
</tr>
<tr>
<td><a href="../docs/img/coder/03-project-setup.png"><img src="../docs/img/coder/03-project-setup.png" alt="New C++ project setup sheet with project name and Create action" width="300"></a><p><strong>03 · Project setup.</strong><br>Name the project before creating its starter files. Creating a workspace does not execute its code.</p></td>
<td><a href="../docs/img/coder/04-cpp-editor.png"><img src="../docs/img/coder/04-cpp-editor.png" alt="C++ source editor with a starter program and Run action" width="300"></a><p><strong>04 · Source editor.</strong><br>Edit `main.cpp` with line numbers, syntax colors, a selected run target and visible run options.</p></td>
</tr>
<tr>
<td><a href="../docs/img/coder/05-file-explorer.png"><img src="../docs/img/coder/05-file-explorer.png" alt="Coder file explorer listing main.cpp and its local header" width="300"></a><p><strong>05 · File explorer.</strong><br>Filter the project tree and switch between source files without leaving the editor.</p></td>
<td><a href="../docs/img/coder/06-run-options.png"><img src="../docs/img/coder/06-run-options.png" alt="C++ run options for language standard and standard input" width="300"></a><p><strong>06 · Run options.</strong><br>Choose a C++ standard and provide standard input before execution; the terminal can reuse the source snapshot.</p></td>
</tr>
<tr>
<td><a href="../docs/img/coder/07-terminal-success.png"><img src="../docs/img/coder/07-terminal-success.png" alt="Completed C++ terminal run showing Hello, C++ and exit code zero" width="300"></a><p><strong>07 · Terminal.</strong><br>A completed local Clang/WASI run reports exit code, compile and execution times, and selectable output.</p></td>
<td><a href="../docs/img/coder/08-settings.png"><img src="../docs/img/coder/08-settings.png" alt="Coder theme, editor-size, wrapping and tools settings" width="300"></a><p><strong>08 · Editor settings.</strong><br>Choose a palette, preview text size, control wrapping and review keyboard and offline-tool help.</p></td>
</tr>
<tr>
<td><a href="../docs/img/coder/09-web-editor.png"><img src="../docs/img/coder/09-web-editor.png" alt="Interactive website project open in Coder with HTML source and Preview action" width="300"></a><p><strong>09 · Web project.</strong><br>Work on a local HTML starter and choose Preview when the signed Colibry Browser companion is available.</p></td>
<td><a href="../docs/img/coder/10-browser-handoff.png"><img src="../docs/img/coder/10-browser-handoff.png" alt="Coder console explaining that Colibry Browser must be installed for web previews" width="300"></a><p><strong>10 · Browser handoff.</strong><br>Without the matching Browser app, Coder stops the preview and explains what to install instead of silently falling back.</p></td>
</tr>
</tbody>
</table>

## Run a program

Choose **New project → C++**, then **Run**. Coder opens Terminal
and loads Clang locally. The starter includes `message.h` and prints
`Hello, C++!`. The screen shows elapsed time, compile and execution times,
and the program's exit code. Tap a linked diagnostic to return to its source
line. **Stop** interrupts execution and keeps any output already received.
**Copy** and **Clear** act on the displayed transcript. Swipe the Terminal
toolbar to change font size or turn off **Follow** while reading earlier lines.

To try input, replace `main.cpp` with:

```cpp
#include <iostream>
int main() {
    int number;
    if (!(std::cin >> number)) return 1;
    std::cout << number * 2 << '\n';
}
```

In **Run options**, choose the C++ standard, enter `21` and tap **Apply**.
Run to see `42`. In Terminal choose **Input** to repeat the run
with different text. **Run again** reuses the same source snapshot. Go back
to **Editor** to change the source or save different project defaults.
Input is supplied before execution. Clang returns output when the program
exits. The transcript is limited to 64,000 characters or 500 output events.

Python, Java, Kotlin, C#, Go, Rust, Elixir, Dart console programs and
TypeScript checks also use Terminal. Compiled programs show tool timings
when supplied, otherwise elapsed load and task time or total time. The runner
keeps the original source snapshot in memory for reruns, and starts a fresh
renderer for each execution. SQLite keeps its results
grid and Flutter keeps its widget view inside Coder. Only web previews can
open Colibry Browser.

## Preview a website

1. Choose **New project → Interactive website**. Open **Files** and edit
   `public/style.css` or `public/ui/card.js`. Select `public/index.html` and
   tap **Preview**. Tap **Next plant** to exercise modules, JSON and DOM events.
   Preview a CSS file alone to try it against sample markup. Choose the HTML
   entry to see the stylesheet and scripts together on your own page.
2. Try **Field guide → Task · Website**. Review the tasks and run them.
   SQLite seeds the database and selects rows, Python imports `labels.py`
    and generates JSON, and the website reads it. Return to the editor and review the
   proposed files. Choose **Apply** to keep them or **Discard** to leave the
   saved project unchanged.
3. Try **Garden API → Task · Garden**. A React component calls a local
   `@Get` method on a NestJS controller. Each tap changes the result.
4. **Console** shows browser messages. **Reload** refreshes the same site.
   Return to the editor and preview again to include changes. Coder limits
   local task startup and execution to two minutes.

Pin projects to keep them at the top of **Projects**. Search by name or entry
file, or sort by recent activity, name or file count. **New project** lets you
filter starters by category and search within a category.

Use **Import** for a copy of a folder or ZIP. Pick a source file in the
target selector or define tasks under **••• → Edit tasks**. **File** can
also make the current file the target and run or preview it. Opening a project
doesn't run its code. Edits autosave privately after a short pause. Export
from **••• → Export ZIP** before uninstalling. A ZIP contains the project's
files and any `.colibry/project.json`. The ZIP excludes editor state, the Input
box and project language standard preferences. External folders are never
updated automatically.

Use **Files** to filter paths. Tap the line and column indicator to jump to
a line. The expand icon enters focus mode; tap it again or press Back to
restore the tabs and controls. **Settings** previews text size and theme
changes. Terminal, the built-in preview controls and SQLite results follow
the selected theme. Websites keep their own styles.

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
For C/C++, `std` (for example `gnu++20`) overrides the project standard.
An input override from Terminal applies only to the last task.
Python runs from the project root and only proposes files named in `outputs`.
Use `controllers` for a list of exported `.controller.ts` files in a TSX task.

## Compatibility

Desktop browser checks exercise the editor, data pipeline, web examples
and C++ compilation, input, output and diagnostics.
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
| C, C++ · experimental | Clang/WASI for `.c`, `.cpp`, `.cc` and `.cxx`, quoted local headers and optional `sources` combined into one translation unit. GNU C11/17/23 and C++11/14/17/20/23. |
| Java, Kotlin · experimental | One source file per run. Java uses javac/TeaVM with optional `mainClass`. Kotlin uses K2/Wasm. Requires WebAssembly GC. |
| C#/.NET, Elixir · experimental | Roslyn/Blazor console source and AtomVM/Popcorn script evaluation. No NuGet or Mix restore. |
| Dart, Flutter · experimental | Local Dart web compiler with project Dart files; Flutter web widget preview in the tool's WebView sandbox. No native plugins or APK packaging. |
| Go, Rust · experimental | GopherJS main file and bundled packages; Miri with Rust 2021 source modules and an in-memory WASI filesystem. No cgo, Cargo or native crate builds. |

## Local preview and trust

Coder ships no Chromium binary. Its editor and runner use separate Android
System WebViews with different data directories. Only the trusted editor has
the project bridge. The runner receives a snapshot of the selected project
and can propose changes for review. For console programs the isolated WebView
hosts the toolchain offscreen. Native Android controls show the output and
remain available during execution. Coder requests no internet permission.

**Colibry Browser** is required for previews of HTML, CSS, JS, MJS,
TS, JSX and TSX. Both applications check the signing certificate. A read-only URI
grant shares one temporary archive. An HTML preview includes the selected
site directory, excluding hidden paths, common key/database extensions and
recognized non-web source files. Module and CSS previews include project JS,
TS, CSS, JSON, compatible assets,
input and runtime scripts. Keep secrets outside projects and inspect imported
tasks before running them.

Browser serves the snapshot from memory on a random `*.localhost` origin
bound to `127.0.0.1`. It restricts navigation, resource loading, permissions
and workers. Stop or leave the window to end the private session. Browser has
network permission for regular browsing; the preview policy still needs
device-level isolation tests. Only preview trusted projects. If Browser is
missing or incompatible, Coder stops the preview and explains how to retry.

## Editing and runtime input

Use **Select all → Delete** to clear a text file or **Select all → Paste** to
replace it. Copy and Cut work on the selection. Undo reverses edits. Terminal
shows line and character counts and offers **Top** and **End**.

For C++, add `data/name.txt` to the project and open it with
`std::ifstream input("data/name.txt");` after including `<fstream>`.
Paths start at the project root. WASI receives a new snapshot each run.
Writes inside the sandbox do not edit the project or the original folder.

## Packaging and validation

Use the [suite release workflow](../RELEASE.md), selection `16,20,24` for
Browser, Android Center and Coder. Coder uses SDK 36, Java 17 and Python 3.9+
(`CODER_PYTHON` can point at the executable). The Gradle preparation task
reads [packs.lock](tools/packs.lock) and [prepare.py](tools/prepare.py).
It fetches pinned archives and supporting files on the build host, verifies
SHA-256, copies selected files without invoking npm scripts and redirects
Flutter CanvasKit to local assets. It also escapes apostrophes in Kotlin's
generated module URLs and registers the Elixir callbacks before starting
the single-threaded AtomVM. The selected assets total approximately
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
python -B test-tools/check_coder_browser.py --firefox --clang --compiled
```

The last check needs the verified cache and Playwright's Chromium and Firefox.
It uses a mock editor host and a Firefox loopback fixture. Before a release,
test the real Android handoff, archive boundaries, offline requests, app
switching, recovery, resource exhaustion, Stop and every experimental starter
on supported ARM64 hardware. Check both paired and standalone installations.
