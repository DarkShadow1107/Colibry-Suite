"""Materialize checksummed browser distributions as APK assets. No npm or install scripts."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import tarfile
import tempfile
import urllib.request

LOCK = Path(__file__).with_name("packs.lock")
SKIA = "https://www.gstatic.com/flutter-canvaskit/c3edad8766a937c49d66380894017cad401aab51/"
EXTRAS = {
    "wasm-rustc/LICENSE-MIT": ("https://raw.githubusercontent.com/rust-lang/rust/1.79.0/LICENSE-MIT", "23f18e03dc49df91622fe2a76176497404e46ced8a715d9d2b67a7446571cca3"),
    "wasm-rustc/COPYRIGHT": ("https://raw.githubusercontent.com/rust-lang/rust/1.79.0/COPYRIGHT", "bd0581fef622b3d8b25836cf70feb7e1a7a6171ea9e440b46dfda74c46a0ed0d"),
    "go2js/Go-LICENSE": ("https://raw.githubusercontent.com/golang/go/go1.22.0/LICENSE", "2d36597f7117c38b006835ae7f537487207d8ec407aa9d9980794b2030cbc067"),
    "blazor-wasm/dotnet-LICENSE": ("https://raw.githubusercontent.com/dotnet/runtime/v10.0.0/LICENSE.TXT", "cfc21f5e8bd655ae997eec916138b707b1d290b83272c02a95c9f821b8c87310"),
    "blazor-wasm/dotnet-NOTICES": ("https://raw.githubusercontent.com/dotnet/runtime/v10.0.0/THIRD-PARTY-NOTICES.TXT", "66f1d4e44973185519bb4aa8a9718eb22fc7af2cc532e3ae9cfc4c127ee7fc54"),
    "canvas/canvaskit.js": (SKIA + "canvaskit.js", "bb559f6080c7d312ac2a912b4abec9f68ff3d3022d4a603c7796b9b31460642b"),
    "canvas/canvaskit.wasm": (SKIA + "canvaskit.wasm", "1d42d365e6be036370e9c590058a057579044be2ded349d9f0c334bd896ea921"),
    "canvas/chromium/canvaskit.js": (SKIA + "chromium/canvaskit.js", "b43573c1766a2744b8882bde0d335c6f709182b2e9dc18aa9863f88ae8ba470b"),
    "canvas/chromium/canvaskit.wasm": (SKIA + "chromium/canvaskit.wasm", "da09af497b34f31338fbd7a504dc3c2e2377dd1ce5960fc23a0cd7bf0475a398"),
    "canvas/LICENSE": ("https://raw.githubusercontent.com/google/skia/main/LICENSE", "5f787c1dee3c56547f09ccc2906ab5f5293c4d8dd6c8654e573216c38e908dbd"),
    "pyodide/LICENSE": ("https://raw.githubusercontent.com/pyodide/pyodide/0.27.7/LICENSE", "1f256ecad192880510e84ad60474eab7589218784b9a50bc7ceee34c2b91f1d5"),
    "pyodide/python-LICENSE": ("https://raw.githubusercontent.com/python/cpython/v3.12.7/LICENSE", "3b2f81fe21d181c499c59a256c8e1968455d6689d269aa85373bfb6af41da3bf"),
}


def sources():
    for line in LOCK.read_text(encoding="utf-8").splitlines():
        if line and not line.startswith("#"):
            package, version, digest = line.split()
            name = package.split("/")[-1]
            yield name, f"https://registry.npmjs.org/{package}/-/{name}-{version}.tgz", digest


def fetch(cache, url, digest, offline):
    dest = cache / digest
    if dest.exists() and hashlib.sha256(dest.read_bytes()).hexdigest() == digest:
        return dest
    if offline:
        raise ValueError(f"Missing verified offline dependency: {url}")
    print("Retrieving", url, flush=True)
    with tempfile.TemporaryDirectory(dir=cache) as tmp:
        part = Path(tmp) / "download"
        with urllib.request.urlopen(url, timeout=120) as stream, part.open("wb") as out:
            shutil.copyfileobj(stream, out)
        if hashlib.sha256(part.read_bytes()).hexdigest() != digest:
            raise ValueError(f"Digest mismatch: {url}")
        part.replace(dest)
    return dest


def wanted(name, path):
    if "license" in path.lower() or "notice" in path.lower() or path == "package.json":
        return True
    if path.endswith(".map"):
        return False
    if name == "kotlin-wasm" and path.startswith("assets/js/"):
        return False
    if name == "wasm-rustc":
        return path.endswith((".rlib.gz", ".wasm.gz"))
    if name == "sql.js":
        return path in ("dist/sql-wasm.js", "dist/sql-wasm.wasm")
    if name == "common":
        return path.endswith(".js")
    prefixes = {
        "codemirror": ("lib/", "mode/", "addon/"),
        "typescript": ("lib/typescript.js", "lib/lib."),
        "pyodide": ("pyodide", "python_stdlib.zip"),
        "react": ("umd/react.production.min.js",),
        "react-dom": ("umd/react-dom.production.min.js",),
        "reflect-metadata": ("Reflect.js",),
        "blazor-wasm": ("_framework/", "refs.zip", "razor.zip", "blazor-wasm.js"),
        "go2js": ("build/pkg/", "build/go2js"),
        "browser-elixir": ("public/wasm/", "runtime/wasm/"),
    }
    return path.startswith(prefixes.get(name, ("dist/", "assets/")))


def transformed(name, path, data):
    if name == "clang-wasm" and path == "dist/clang-wasm.global.js":
        # 0.3.0 has a WASI files option but the public run wrapper drops it.
        # Forward per-call data to the sandbox only, never the compiler sysroot.
        for before, after in (
            (b'T={code:l,input:f??""', b'T={files:u.files,code:l,input:f??""'),
            (b'function kr(n,{args:e,input:t})', b'function kr(n,{args:e,input:t,files:projectFiles})'),
            (b'j_(n,{args:e,stdin:Dr(t)', b'j_(n,{files:projectFiles,args:e,stdin:Dr(t)'),
        ):
            if data.count(before) != 1:
                raise ValueError("Check pinned Clang WASI file forwarding")
            data = data.replace(before, after)
    if name == "browser-elixir" and path == "public/wasm/popcorn_iframe.js":
        # The included single-threaded VM registers its Elixir receiver
        # synchronously. Install the iframe's interop callbacks before boot.
        args = b'arguments: ["/data/bundle.avm"],'
        ready = b'return resultPromise;'
        if data.count(args) != 1 or data.count(ready) != 1:
            raise ValueError("Check AtomVM startup ordering")
        data = data.replace(args, b'noInitialRun: true,').replace(
            ready, b'Module.callMain(["/data/bundle.avm"]); return resultPromise;')
    if name == "kotlin-wasm" and path == "dist/kotlin-wasm.global.js":
        # 0.4.1 nests JS data URLs in single-quoted imports. encodeURIComponent
        # leaves apostrophes intact, breaking the generated Wasm glue.
        original = b'"data:text/javascript;charset=utf-8,"+encodeURIComponent(e)'
        if data.count(original) != 1:
            raise ValueError("Check Kotlin's generated module URL encoding")
        data = data.replace(original, original + b""".replaceAll("'", "%27")""")
    if name == "dart-wasm" and path.endswith(".js"):
        # Resolve Flutter's renderer from the same private origin, including srcdoc.
        data = data.replace(SKIA.encode(), b"/_tools/canvas/")
    return data


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path)
    parser.add_argument("--offline", action="store_true")
    args = parser.parse_args()
    cache = Path(os.environ.get("CODER_CACHE", Path.home() / ".gradle/colibry-coder"))
    cache.mkdir(parents=True, exist_ok=True)
    tools = args.output / "tools"
    if tools.exists():
        shutil.rmtree(tools)
    tools.mkdir(parents=True)

    def save(key, data):
        if "\\" in key or ":" in key or any(p in ("", ".", "..") for p in key.split("/")):
            raise ValueError(key)
        # AAPT ignores underscore directories and treats .gz specially.
        dest = tools / (key.replace("/_framework/", "/framework/") + ".asset")
        dest.parent.mkdir(parents=True, exist_ok=True)
        with dest.open("xb") as out:
            out.write(data)

    rust_libraries = []
    for name, url, digest in sources():
        with tarfile.open(fetch(cache, url, digest, args.offline), "r:gz") as archive:
            for entry in archive:
                path = entry.name.removeprefix("package/")
                if entry.isfile() and wanted(name, path):
                    if name == "wasm-rustc" and path.endswith(".rlib.gz"):
                        rust_libraries.append(path)
                    save(name + "/" + path, transformed(name, path, archive.extractfile(entry).read()))
    save("wasm-rustc/libraries.json", json.dumps(sorted(rust_libraries)).encode())
    for key, (url, digest) in EXTRAS.items():
        save(key, fetch(cache, url, digest, args.offline).read_bytes())
    save("packs.lock", LOCK.read_bytes())


if __name__ == "__main__":
    main()
