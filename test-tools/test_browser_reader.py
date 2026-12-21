"""Exercise the bundled reader on local HTML with a stand-in for the Gecko port."""
import json
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

try:
    from playwright.sync_api import sync_playwright
except ImportError:
    sync_playwright = None

ROOT = Path(__file__).resolve().parents[1]
BROWSER = ROOT / "Colibry Browser"
ASSETS = BROWSER / "android/app/src/main/assets/page-reader"
PORT = """
window.messages = [];
window.browser = {
  extension: { inIncognitoContext: false },
  runtime: { connectNative(name) {
    if (name !== 'colibry_page') throw Error(name);
    return {
      onMessage: { addListener(fn) { window.requestText = fn; } },
      onDisconnect: { addListener() {} },
      postMessage(value) { window.messages.push(value); },
      disconnect() {}
    };
  }}
};
"""


class BrowserIntegration(unittest.TestCase):
    def test_scoped_extension(self):
        manifest = json.loads((ASSETS / "manifest.json").read_text())
        script, = manifest["content_scripts"]
        self.assertEqual(script["matches"], ["https://*/*"])
        self.assertFalse(script["all_frames"])
        self.assertEqual(script["js"], ["reader.js"])
        self.assertFalse({"cookies", "history", "tabs", "webRequest"} & set(manifest["permissions"]))
        self.assertNotIn("background", manifest)

    def test_pairing_and_versions(self):
        src = BROWSER / "android/app/src/main/kotlin/com/colibry/browser"
        share = (src / "PageSharing.kt").read_text(encoding="utf-8")
        provider = (src / "OpenTabProvider.kt").read_text(encoding="utf-8")
        self.assertIn("callingPackage != AGENT", provider)
        self.assertIn('reader.document == extras?.getString("document")', provider)
        self.assertIn("packageManager.checkSignatures", provider)
        self.assertIn("packageManager.checkSignatures", share)
        self.assertIn("activity.bindService", share)
        for term in ("startActivity", "loadUri(", "getCookies", "evaluateJavascript"):
            self.assertNotIn(term, share + provider)
        self.assertIn("if (privateMode) null else PageReader", (src / "granite/GranitePlatformView.kt").read_text())
        self.assertIn("0.98.0+105", (BROWSER / "pubspec.yaml").read_text())
        self.assertIn("0.98.0", (BROWSER / "lib/core/constants.dart").read_text(encoding="utf-8"))
        self.assertTrue((BROWSER / "releases/0.98.0+105.md").is_file())
        self.assertIn("versionCode >= 81", share)
        self.assertTrue((BROWSER / "releases/0.97.0+104.md").is_file())
        self.assertTrue((BROWSER / "releases/0.96.3+103.md").is_file())
        self.assertTrue((BROWSER / "releases/0.96.1+101.md").is_file())
        self.assertTrue((BROWSER / "releases/0.96.2+102.md").is_file())

    def test_regular_tab_button_and_page_visibility(self):
        ui = BROWSER / "lib/ui"
        screen = (ui / "screens/browser_screen.dart").read_text(encoding="utf-8")
        bar = (ui / "widgets/url_bar.dart").read_text(encoding="utf-8")
        self.assertIn("widget.onAgent != null && !widget.isIncognito", bar)
        self.assertIn("tooltip: 'Ask Agent'", bar)
        self.assertIn("tabs.activeTabId == tab.id", screen)
        self.assertIn("RouteObserver<PageRoute<dynamic>>", screen)
        self.assertIn("navigatorObservers: [browserPageObserver]", (BROWSER / "lib/main.dart").read_text())
        self.assertIn("widget.active && _foreground && _routeVisible", screen)
        self.assertNotIn("ModalRoute.isCurrentOf", screen)

    def test_page_chat_always_uses_omni(self):
        service = (ROOT / "Colibry Agent/app/src/main/java/com/colibry/agent/BrowserChatService.kt").read_text(encoding="utf-8")
        self.assertIn('it.id == "omni" && it.current(this) != null', service)
        self.assertNotIn('"selected"', service)
        self.assertIn('"cancel" -> return JSONObject()', service)
        panel = (BROWSER / "lib/ui/screens/agent_page.dart").read_text(encoding="utf-8")
        for token in ("LFM 3 Omni 2B", "turn.usage", "Copy answer", "Temporary chat", "SelectableText.rich"):
            self.assertIn(token, panel)

    def test_signature_permission(self):
        browser = ET.parse(BROWSER / "android/app/src/main/AndroidManifest.xml")
        agent = ET.parse(ROOT / "Colibry Agent/app/src/main/AndroidManifest.xml")
        a = "{http://schemas.android.com/apk/res/android}"
        permission = "com.colibry.agent.permission.PAGE_CHAT"
        self.assertEqual(agent.find("permission").get(a+"name"), permission)
        self.assertEqual(agent.find("permission").get(a+"protectionLevel"), "signature")
        for manifest, tag, name in [(browser, "provider", ".OpenTabProvider"), (agent, "service", ".BrowserChatService")]:
            component, = [e for e in manifest.findall("application/" + tag) if e.get(a+"name") == name]
            self.assertEqual(component.get(a+"permission"), permission)
            self.assertIn(permission, [e.get(a+"name") for e in manifest.findall("uses-permission")])


@unittest.skipIf(sync_playwright is None, "Install Playwright and Chromium to run local HTML fixtures")
class ReaderFixtures(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.playwright = sync_playwright().start()
        cls.browser = cls.playwright.chromium.launch()

    @classmethod
    def tearDownClass(cls):
        cls.browser.close()
        cls.playwright.stop()

    def setUp(self):
        self.page = self.browser.new_page()
        self.addCleanup(self.page.close)
        self.page.route("**/*", lambda route: route.fulfill(content_type="text/html", body="<body></body>"))
        self.page.goto("https://example.test/listing?id=12345#fragment")
        self.page.evaluate(PORT)

    def read(self):
        self.page.evaluate("requestText({ request: 'one' })")
        return self.page.evaluate("messages.at(-1)")

    def test_dynamic_listing(self):
        self.page.set_content("""
          <title>Car listing</title><h1>Estate</h1>
          <table><tr><th>Mileage</th><td>12,500 km</td></tr></table>
          <form>secret form<input value="secret password"></form>
          <textarea>secret notes</textarea><div hidden>secret hidden</div>
          <p style="display:none">secret css</p><p style="opacity:0">secret css</p>
          <details><summary>More</summary>secret collapsed</details>
          <div contenteditable>secret draft</div><iframe srcdoc="secret frame"></iframe>
          <script>const secret = 123;</script>
        """)
        self.page.add_script_tag(path=str(ASSETS / "reader.js"))
        self.assertEqual(self.page.evaluate("messages.length"), 0)
        self.page.evaluate("document.body.insertAdjacentHTML('beforeend', '<p>EUR 19,900</p>')")
        result = self.read()
        self.assertEqual(result["url"], "https://example.test/listing?id=12345")
        self.assertEqual(result["request"], "one")
        for value in ("Car listing", "Estate", "Mileage | 12,500 km", "EUR 19,900"):
            self.assertIn(value, result["text"])
        self.assertNotIn("secret", result["text"])

    def test_limit_and_denial(self):
        self.page.add_script_tag(path=str(ASSETS / "reader.js"))
        self.page.evaluate("document.body.textContent = 'x'.repeat(100000)")
        self.assertEqual(len(self.read()["text"]), 80000)
        self.page.evaluate("document.title = 'Zugriff verweigert / Access denied'")
        self.assertEqual(self.read()["text"], "")

    def test_private_tab(self):
        self.page.evaluate("browser.extension.inIncognitoContext = true")
        self.page.add_script_tag(path=str(ASSETS / "reader.js"))
        self.assertTrue(self.page.evaluate("typeof requestText === 'undefined'"))

    def test_inactive_tab_requires_approved_request(self):
        self.page.set_content("<p>Loaded listing</p>")
        self.page.add_script_tag(path=str(ASSETS / "reader.js"))
        self.page.evaluate("Object.defineProperty(document, 'visibilityState', {value: 'hidden'})")
        self.assertEqual(self.read()["text"], "")
        self.page.evaluate("requestText({ request: 'two', approvedTab: true })")
        self.assertEqual(self.page.evaluate("messages.at(-1).text"), "Loaded listing")
        self.page.evaluate("window.dispatchEvent(new Event('pagehide'))")
        self.page.evaluate("requestText({ request: 'stale', approvedTab: true })")
        self.assertEqual(self.page.evaluate("messages.length"), 2)

    def test_printed_secrets(self):
        self.page.set_content("""
          <p>Authorization: Bearer secret</p><p>Password: secret</p>
          <p>https://example.test/offer?token=secret</p><div data-private>secret</div>
          <p>Price: EUR 450</p>
        """)
        self.page.add_script_tag(path=str(ASSETS / "reader.js"))
        text = self.read()["text"]
        self.assertNotIn("secret", text)
        self.assertIn("Price: EUR 450", text)


if __name__ == "__main__":
    unittest.main()
