"""Coder registration, handoff restrictions and offline pack integrity. No Android builds."""
import hashlib
import importlib.util
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
CODER = ROOT / "Colibry Coder"
APP = CODER / "app/src/main"
BROWSER = ROOT / "Colibry Browser/android/app/src/main"
ANDROID = "{http://schemas.android.com/apk/res/android}"
PERMISSION = "com.colibry.browser.permission.CODER_PREVIEW"
spec = importlib.util.spec_from_file_location("coder_packs", CODER / "tools/prepare.py")
packs = importlib.util.module_from_spec(spec)
spec.loader.exec_module(packs)


class CoderTest(unittest.TestCase):
    def test_phone_only(self):
        app, = [a for a in json.loads((ROOT / "apps.json").read_text(encoding="utf-8"))["apps"] if a["Num"] == 24]
        self.assertEqual((app["Package"], app["Type"], app["SupportedAbis"]), ("com.colibry.coder", "native", ["arm64-v8a"]))
        center = ROOT / "Colibry Center"
        phone = center / "android/app/src/main"
        catalog = json.loads((phone / "assets/suite.json").read_text(encoding="utf-8"))["apps"]
        self.assertEqual(len(catalog), 22)
        self.assertIn(app, catalog)
        self.assertIn(app["Package"], [p.get(ANDROID + "name") for p in ET.parse(phone / "AndroidManifest.xml").findall("queries/package")])
        wear = ROOT / "Colibry Center WearOS/app/src/main/assets/suite.json"
        self.assertNotIn(app["Package"], wear.read_text(encoding="utf-8"))
        self.assertTrue((center / "assets/icons/24.png").is_file())
        self.assertIn("0.98.0+102", (center / "pubspec.yaml").read_text())

    def test_private_handoff(self):
        coder = ET.parse(APP / "AndroidManifest.xml")
        browser = ET.parse(BROWSER / "AndroidManifest.xml")
        self.assertEqual([p.get(ANDROID + "name") for p in coder.findall("uses-permission")], [PERMISSION])
        permission, = [p for p in browser.findall("permission") if p.get(ANDROID + "name") == PERMISSION]
        self.assertEqual(permission.get(ANDROID + "protectionLevel"), "signature")
        preview, = [p for p in browser.findall("application/activity") if p.get(ANDROID + "name") == ".CoderPreviewActivity"]
        self.assertEqual(preview.get(ANDROID + "permission"), PERMISSION)
        provider = coder.find("application/provider")
        self.assertEqual(provider.get(ANDROID + "exported"), "false")
        self.assertEqual(ET.parse(APP / "res/xml/preview_files.xml").find("cache-path").get("path"), "preview/")
        android = APP / "java/com/colibry/coder"
        runner = (android / "RunActivity.kt").read_text(encoding="utf-8")
        self.assertNotIn("addJavascriptInterface", runner)
        self.assertIn("preview.direct(request)", runner)
        send = (android / "BrowserPreview.kt").read_text(encoding="utf-8")
        self.assertIn("checkSignatures", send)
        self.assertIn("FLAG_GRANT_READ_URI_PERMISSION", send)
        self.assertNotIn("FLAG_GRANT_WRITE_URI_PERMISSION", send)
        src = BROWSER / "kotlin/com/colibry/browser"
        activity = (src / "CoderPreviewActivity.kt").read_text(encoding="utf-8")
        for condition in ("callingPackage != coder", "checkSignatures", "usePrivateMode(true)", "server?.close()"):
            self.assertIn(condition, activity)
        server = (src / "PreviewServer.kt").read_text(encoding="utf-8")
        for condition in ("byteArrayOf(127, 0, 0, 1)", 'headers["host"] != authority', "UUID.randomUUID()",
                          "Cache-Control: no-store", "405 Method Not Allowed", "connect-src 'self'", "worker-src 'none'"):
            self.assertIn(condition, server)

    def test_cache_integrity(self):
        pins = list(packs.sources())
        self.assertEqual(len(set(n for n, _, _ in pins)), len(pins))
        for url, digest in [(url, digest) for _, url, digest in pins] + list(packs.EXTRAS.values()):
            self.assertTrue(url.startswith("https://"))
            self.assertRegex(digest, r"^[0-9a-f]{64}$")
        with TemporaryDirectory() as directory:
            cache = Path(directory)
            digest = hashlib.sha256(b"valid").hexdigest()
            dest = cache / digest
            dest.write_bytes(b"corrupt")
            with self.assertRaises(ValueError):
                packs.fetch(cache, "https://invalid.invalid/", digest, True)
            dest.write_bytes(b"valid")
            self.assertEqual(packs.fetch(cache, "https://invalid.invalid/", digest, True), dest)
        self.assertEqual(packs.transformed("dart-wasm", "sandbox.js", packs.SKIA.encode()), b"/_tools/canvas/")


if __name__ == "__main__":
    unittest.main()
