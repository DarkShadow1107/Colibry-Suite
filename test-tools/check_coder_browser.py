"""Exercise unbuilt Coder web sources in Chromium with cached, verified tools.

Requires Playwright Chromium and CODER_CACHE (defaults to the Gradle cache).
Add --firefox for a loopback test of the private Browser preview policy in Gecko.
No Android SDK, external network, generated assets or installed app needed.
"""
import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import os
from pathlib import Path
import sys
import tarfile
from threading import Thread
from urllib.parse import unquote, urlsplit
from uuid import uuid4

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[1]
CODER = ROOT / "Colibry Coder"
ASSETS = CODER / "app/src/main/assets"
sys.path.insert(0, str(CODER / "tools"))
import prepare


def check_firefox(pw, tools, starters, site):
    """Exercise the site and component handoff with Firefox and a local HTTP fixture."""
    browser_dir = ROOT / "Colibry Browser/android/app/src/main"
    script = (browser_dir / "assets/coder-console.js").read_bytes()
    server_src = (browser_dir / "kotlin/com/colibry/browser/PreviewServer.kt").read_text(encoding="utf-8")
    policy = server_src.split("val policy = ", 1)[1].split("val head = ", 1)[0]
    policy = "".join(json.loads(part.strip().removesuffix("+").strip()) for part in policy.strip().splitlines())
    messages = []
    files = {path: data.encode() for path, data in site.items()}

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def do_GET(self):
            url = urlsplit(self.path)
            path = unquote(url.path[1:])
            if self.headers.get("Host") != authority:
                self.send_error(403)
                return
            if path == ".coder/log":
                messages.append(unquote(url.query))
                self.send_response(204)
                self.end_headers()
                return
            if path == ".coder/console.js":
                body = script
            elif path.startswith("_tools/"):
                body = tools.get(path[7:])
            else:
                body = files.get(path)
            if body is None:
                self.send_error(404)
                return
            if path.endswith(".html"):
                body = body.replace(b"<!doctype html>", b'<!doctype html><script src="/.coder/console.js"></script>', 1)
            mime = {"html": "text/html", "js": "text/javascript", "css": "text/css",
                    "json": "application/json", "svg": "image/svg+xml"}[path.split(".")[-1]]
            self.send_response(200)
            self.send_header("Content-Type", mime + "; charset=utf-8")
            self.send_header("Content-Security-Policy", policy)
            self.send_header("X-Content-Type-Options", "nosniff")
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(body)

    with ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
        authority = f"{uuid4()}.localhost:{server.server_port}"
        origin = "http://" + authority
        Thread(target=server.serve_forever, daemon=True).start()
        browser = pw.firefox.launch(executable_path=os.environ.get("CODER_FIREFOX"))
        try:
            page = browser.new_page(viewport={"width": 390, "height": 800})
            page.set_default_timeout(10000)
            page.goto(origin + "/index.html")
            page.get_by_text("Parsley", exact=True).wait_for()
            with page.expect_response(lambda r: "/.coder/log?" in r.url and "Sage" in r.url):
                page.click("button")
            assert page.inner_text("#name") == "Sage"
            assert any("Showing Sage" in msg for msg in messages)
            assert page.evaluate("typeof RTCPeerConnection") == "undefined"
            assert page.evaluate("fetch('http://127.0.0.1:1/').then(()=>false,()=>true)")
            for name in ("index.html", "run.js", "web.js", "runtime.js"):
                files["_run/" + name] = (ASSETS / "runner" / name).read_bytes()
            files["_run/input.json"] = json.dumps({
                "browserSession": True, "entry": "main.tsx", "files": starters["Garden API"],
                "controllers": ["api/garden.controller.ts"]
            }).encode()
            page.goto(origin + "/_run/index.html")
            page.click("button")
            page.get_by_text("Basil", exact=True).wait_for()
            page.click("button")
            page.get_by_text("Mint", exact=True).wait_for()
        finally:
            browser.close()
            server.shutdown()
    print("Firefox loopback fixture: HTML, modules, fetch, console, React and local GET controller passed.")


def main():
    cache = Path(os.environ.get("CODER_CACHE", Path.home() / ".gradle/colibry-coder"))
    tools = {}
    for name, url, digest in prepare.sources():
        if name not in ("codemirror", "pyodide", "sql.js", "typescript", "react", "react-dom", "common", "reflect-metadata"):
            continue
        with tarfile.open(prepare.fetch(cache, url, digest, True)) as archive:
            for entry in archive:
                path = entry.name.removeprefix("package/")
                if entry.isfile() and prepare.wanted(name, path):
                    tools[name + "/" + path] = archive.extractfile(entry).read()

    snapshot, publication, errors = {}, {}, []

    def serve(route):
        url = urlsplit(route.request.url)
        path = unquote(url.path[1:])
        if url.hostname not in ("editor.coder.invalid", "test.coder.invalid"):
            errors.append(route.request.url)
            route.abort()
            return
        if path.startswith("_tools/"):
            data = tools.get(path[7:])
        elif url.hostname == "editor.coder.invalid":
            base = ROOT / "packages/zenith_ui/assets/fonts" if path.startswith("Outfit-") else ASSETS / "editor"
            data = (base / path).read_bytes() if (base / path).is_file() else None
        elif path == "_run/input.json":
            data = json.dumps(snapshot).encode()
        elif path.startswith("_run/"):
            data = (ASSETS / "runner" / path[5:]).read_bytes()
        else:
            data = publication.get("site", {}).get(path, "").encode()
        if data is None:
            errors.append("Missing " + path)
            route.fulfill(status=404)
            return
        mime = {"html": "text/html", "css": "text/css", "js": "text/javascript", "wasm": "application/wasm",
                "json": "application/json", "ttf": "font/ttf", "svg": "image/svg+xml"}.get(path.split(".")[-1])
        route.fulfill(body=data, content_type=mime or "application/octet-stream", headers={
            "Cross-Origin-Opener-Policy": "same-origin", "Cross-Origin-Embedder-Policy": "require-corp",
            "X-Content-Type-Options": "nosniff",
            "Content-Security-Policy": "default-src 'self'; style-src 'self' 'unsafe-inline'; frame-src 'none'; object-src 'none'; base-uri 'none'; form-action 'none'"
            if url.hostname.startswith("editor") else "default-src 'self' data: blob:; script-src 'self' 'unsafe-inline' 'unsafe-eval' blob: data:; style-src 'self' 'unsafe-inline' data:; connect-src 'self' blob: data:; object-src 'none'; base-uri 'self'; form-action 'self'; worker-src 'self' blob: data:"
        })

    def publish(dialog):
        assert dialog.message == "coder:result"
        publication.update(json.loads(dialog.default_value))
        dialog.accept("ok")

    with sync_playwright() as pw:
        browser = pw.chromium.launch()
        ctx = browser.new_context(viewport={"width": 390, "height": 800})
        ctx.route("**/*", serve)
        page = ctx.new_page()
        page.on("pageerror", lambda e: errors.append(str(e)))
        page.add_init_script("""window.CoderHost={call(action,arg) {
            if(action==='list') return '{"value":[]}';
            if(action==='save') {localStorage.p=JSON.stringify({...JSON.parse(arg),id:'test'}); return '{"value":"test"}'}
            if(action==='read') return JSON.stringify({value:JSON.parse(localStorage.p)});
            if(action==='run') window.runInput=JSON.parse(arg);
            return '{"value":true}';
        }};""")
        page.goto("https://editor.coder.invalid/index.html")
        page.wait_for_function("document.querySelector('.CodeMirror') !== null")
        page.click("#new")
        page.get_by_text("Field guide", exact=True).click()
        page.get_by_text("Create", exact=True).click()
        assert page.input_value("#target") == ":Website"
        page.click("#filesButton")
        page.click("#add")
        page.fill("#body input", "src/sample.txt")
        page.click("#body button.primary")
        page.evaluate("cm.setValue('hello <b>world</b>')")
        page.evaluate("save()")
        page.reload()
        page.wait_for_function("!document.querySelector('#work').hidden")
        assert page.evaluate("cm.getValue()") == "hello <b>world</b>"
        for width in (320, 390, 1024):
            page.set_viewport_size({"width":width, "height":700})
            assert page.evaluate("document.documentElement.scrollWidth <= innerWidth")
        page.click("#run")
        page.click("#body button.primary")
        snapshot.update(page.evaluate("({...runInput,files:project.files})"))
        runner = ctx.new_page()
        runner.on("dialog", publish)
        runner.on("pageerror", lambda e: errors.append(str(e)))
        runner.goto("https://test.coder.invalid/_run/index.html")
        runner.wait_for_function("! /^(Opening|Running)/.test(document.querySelector('#status').textContent)", timeout=45000)
        assert "site" in publication, (runner.locator("body").inner_text(), errors)
        assert "garden.sqlite" in publication["changes"]
        assert "tools/prepare.py" not in publication["site"]
        page.evaluate("files=>coderEvent('generated',JSON.stringify({id:'test',files}))", publication["changes"])
        page.click("#body button.primary")
        assert page.evaluate("JSON.parse(project.files['public/data.json'])[0]") == "Parsley"
        assert page.evaluate("binary('garden.sqlite')")
        assert runner.evaluate("""() => {
          const files={'site/index.html':'','site/.env':'','site/user.key':'','site/.git/config':'',
            'site/nested/p.png':{base64:'AQ=='},'private.txt':'secret','site/_run/input.json':'bad'};
          return Object.keys(publicSite(files,{entry:'site/index.html'}).site);
        }""") == ["index.html", "nested/p.png"]
        assert runner.evaluate("""() => {
          try { order({target:'a',files:{'a.py':'','.colibry/project.json':
            JSON.stringify({targets:{a:{entry:'a.py',depends:['a']}}})}}); }
          catch(e) {return /Circular/.test(e.message)} return false;
        }""")
        runner.goto("https://test.coder.invalid/" + publication["start"])
        assert runner.inner_text("#name") == "Parsley"
        runner.click("button")
        assert runner.inner_text("#name") == "Sage"
        starters = page.evaluate("Object.fromEntries(templates.map(([name,_,files])=>[name,files]))")
        if "--firefox" in sys.argv:
            check_firefox(pw, tools, starters, publication["site"])
        for name, expected in (("JavaScript", "42"), ("TypeScript", "Hello, world!"), ("React", "Count"),
                               ("Next.js pages", "Home"), ("NestJS controller", "GET /api/hello"), ("Garden API", "Pick a plant")):
            files = starters[name]
            snapshot.clear()
            publication.clear()
            snapshot.update(files=files, entry=next(iter(files)))
            if name == "Garden API":
                snapshot["target"] = "Garden"
            runner.goto("https://test.coder.invalid/_run/index.html")
            runner.wait_for_function("! /^(Opening|Running)/.test(document.querySelector('#status').textContent)")
            assert "changes" in publication, (name, runner.inner_text("body"), errors)
            runner.get_by_text(expected, exact=False).first.wait_for(timeout=4000)
            if name == "React":
                runner.click("button")
                runner.get_by_text("Count · 1").wait_for(timeout=4000)
            elif name == "Next.js pages":
                runner.click("a")
                runner.get_by_text("Made on my phone").wait_for(timeout=4000)
            elif name == "NestJS controller":
                runner.click("button")
                runner.get_by_text("Hello from Coder", exact=False).wait_for(timeout=4000)
            elif name == "Garden API":
                runner.click("button")
                runner.get_by_text("Basil", exact=True).wait_for(timeout=4000)
                runner.click("button")
                runner.get_by_text("Mint", exact=True).wait_for(timeout=4000)
        snapshot.clear()
        snapshot.update(files=starters["Garden API"],entry="main.tsx",target="Garden",deferComponent=True)
        publication.clear()
        runner.goto("https://test.coder.invalid/_run/index.html")
        runner.wait_for_function("typeof window.resumeComponent === 'function'")
        assert publication.get("component")
        assert runner.locator("#root").inner_text() == ""
        runner.evaluate("window.resumeComponent()")
        runner.click("button", timeout=4000)
        runner.get_by_text("Basil", exact=True).wait_for(timeout=4000)
        snapshot.clear()
        snapshot.update(files=starters["TypeScript"], entry="main.ts", checkTypes=True)
        for expected in ("No TypeScript errors.", "not assignable"):
            runner.goto("https://test.coder.invalid/_run/index.html")
            runner.wait_for_function("! /^(Opening|Running)/.test(document.querySelector('#status').textContent)")
            assert expected in runner.inner_text("#output"), (runner.inner_text("body"), errors)
            snapshot["files"]["main.ts"] = 'import { greet } from "./hello"; greet(42);'
        assert not errors, errors
        browser.close()
    print("Editor, recovery, task ordering, SQLite -> Python -> HTML, JS modules, TS, React and route previews passed.")


if __name__ == "__main__":
    main()
