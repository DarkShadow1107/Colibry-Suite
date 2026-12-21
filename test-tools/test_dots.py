"""Verify Dots' offline Android contract and phone-only Center registration."""
import json
from pathlib import Path
import unittest
import xml.etree.ElementTree as ET


ROOT = Path(__file__).resolve().parents[1]
DOTS = ROOT / "Colibry Dots"
ANDROID = "{http://schemas.android.com/apk/res/android}"


class DotsTest(unittest.TestCase):
    def test_phone_registry_and_artwork(self):
        registry = json.loads((ROOT / "apps.json").read_text(encoding="utf-8"))
        app, = [a for a in registry["apps"] if a["Num"] == 23]
        self.assertEqual((app["Dir"], app["Type"], app["Package"]),
                         (DOTS.name, "native", "com.colibry.dots"))
        center = ROOT / "Colibry Center"
        phone = center / "android/app/src/main"
        bundled = json.loads((phone / "assets/suite.json").read_text(encoding="utf-8"))
        self.assertIn(app, bundled["apps"])
        queries = ET.parse(phone / "AndroidManifest.xml").findall("queries/package")
        self.assertIn(app["Package"], [p.get(ANDROID + "name") for p in queries])
        wear = ROOT / "Colibry Center WearOS/app/src/main/assets/suite.json"
        self.assertNotIn(app["Package"], wear.read_text(encoding="utf-8"))
        for path in [center / "assets/icons/23.png", DOTS / "icon.png", DOTS / "icon.svg"]:
            self.assertTrue(path.is_file(), path)

    def test_only_ride_permissions_and_protected_services(self):
        manifest = ET.parse(DOTS / "app/src/main/AndroidManifest.xml")
        self.assertEqual({tag.get(ANDROID + "name") for tag in manifest.findall("uses-permission")},
                         {"android.permission." + name for name in (
                             "SYSTEM_ALERT_WINDOW", "POST_NOTIFICATIONS",
                             "FOREGROUND_SERVICE", "FOREGROUND_SERVICE_SPECIAL_USE")})
        services = {tag.get(ANDROID + "name"): tag for tag in manifest.findall("application/service")}
        self.assertEqual(set(services), {".RideService", ".RideTileService"})
        ride = services[".RideService"]
        self.assertEqual(ride.get(ANDROID + "exported"), "false")
        self.assertEqual(ride.get(ANDROID + "foregroundServiceType"), "specialUse")
        self.assertEqual(ride.find("property").get(ANDROID + "name"),
                         "android.app.PROPERTY_SPECIAL_USE_FGS_SUBTYPE")
        self.assertEqual(services[".RideTileService"].get(ANDROID + "permission"),
                         "android.permission.BIND_QUICK_SETTINGS_TILE")
        self.assertFalse(manifest.findall("application/receiver"))

    def test_manual_sessions_use_platform_sensors(self):
        project = DOTS / "app"
        gradle = (project / "build.gradle.kts").read_text(encoding="utf-8")
        self.assertNotIn("com.google.android.gms", gradle)
        sources = project / "src/main/java/com/colibry/dots"
        code = "\n".join(p.read_text(encoding="utf-8") for p in sources.glob("*.kt"))
        self.assertNotIn("com.google.android.gms", code)
        self.assertNotIn("ACTIVITY_RECOGNITION", code)
        self.assertNotIn("deadline", code)
        self.assertEqual(code.count("startForegroundService("), 1)
        self.assertIn("activity.hasWindowFocus()", code)
        self.assertIn("Sensor.TYPE_ACCELEROMETER", code)


if __name__ == "__main__":
    unittest.main()
