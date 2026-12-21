"""Offline source checks for the Phone Telecom and Flutter integration."""
from pathlib import Path
import re
import unittest

PHONE = Path(__file__).resolve().parents[1] / "Colibry Phone"
KT = PHONE / "android/app/src/main/kotlin/com/colibry/phone"


def source(name):
    return (KT / f"{name}.kt").read_text(encoding="utf-8")


class PhoneChecks(unittest.TestCase):
    def test_persistent_call_banner(self):
        banner = source("IncomingCallBanner")
        service = source("PhoneInCallService")
        helper = source("CallNotificationHelper")
        for check in ("Settings.canDrawOverlays", "FLAG_NOT_FOCUSABLE", "FLAG_NOT_TOUCH_MODAL",
                      "FLAG_SECURE", "isKeyguardLocked == false", "CallManager::answerCall",
                      "CallManager::rejectCall", "CallManager.getCurrentCall() === value",
                      "value.state == Call.STATE_RINGING", "removeViewImmediate"):
            self.assertIn(check, banner)
        self.assertNotIn("postDelayed", banner)
        self.assertIn("!locked && !fullScreen && !silenced", service)
        self.assertIn("private fun endIncomingAlert() {\n        banner.dismiss()", service)
        self.assertIn("banner = banner.owns(call)", service)
        self.assertIn("incoming && !banner && callStyleAllowed", helper)
        self.assertIn("incoming && !banner) builder.setCustomHeadsUpContentView", helper)
        self.assertIn("banner -> if (audible) BANNER_RING_CHANNEL else ONGOING_CHANNEL_ID", helper)

    def test_motion_belongs_to_the_current_ring(self):
        service = source("PhoneInCallService")
        selection = service.split("private fun selectRinger", 1)[1].split("private fun handleOutgoing", 1)[0]
        for reset in ("quietApplied = false", "motionArmed = false", "restingSince = 0L", "faceUp = false"):
            self.assertIn(reset, selection)
        self.assertIn("ringtone?.quiet()", service)
        self.assertIn("player.setVolume(0.35f, 0.35f)", source("CallRingtone"))
        self.assertIn("liftStarted != 0L", service)
        self.assertIn("now - uprightSince >= 150_000_000L", service)
        self.assertNotIn("getSharedPreferences", service.split("override fun onSensorChanged", 1)[1])

    def test_ring_slider_is_never_written(self):
        for path in KT.glob("*.kt"):
            self.assertNotRegex(path.read_text(encoding="utf-8"),
                                r"\b(setStreamVolume|adjustStreamVolume|adjustVolume|setRingerMode)\s*\(")
        manifest = (PHONE / "android/app/src/main/AndroidManifest.xml").read_text(encoding="utf-8")
        self.assertNotIn("android.permission.WRITE_SETTINGS", manifest)
        self.assertIn("Settings.ACTION_SOUND_SETTINGS", source("MainActivity"))

    def test_single_alert_and_wake_recovery(self):
        service = source("PhoneInCallService")
        self.assertNotIn("notificationRefresh", service)
        self.assertIn("Notification.FLAG_INSISTENT", source("CallNotificationHelper"))
        self.assertIn("Build.VERSION.SDK_INT >= 36 && custom.isNullOrBlank()", service)
        self.assertIn("!CallManager.callWindowFocused", service)
        self.assertIn("handsetCall && earpiece && !callIsRinging", service)
        wake = source("IncomingCallWake")
        self.assertIn("covered && !near", wake)
        self.assertIn("!isDark() && CallManager.callWindowFocused", wake)
        self.assertIn("Sensor.TYPE_PROXIMITY, true", wake)
        self.assertIn("if (--retriesLeft <= 0)", wake)
        self.assertIn("if (covered) waitingForUncover = true", wake)
        self.assertNotIn("retry == null || covered", wake)
        self.assertIn("if (uncoverBudgetUsed) return", wake)
        incoming = service.split("private fun handleIncoming", 1)[1].split("private fun shouldSilence", 1)[0]
        self.assertNotIn("earCovered", incoming)
        self.assertIn("call.state == Call.STATE_RINGING", incoming)
        self.assertIn("if (!silenced) incomingWake.begin", incoming)
        self.assertIn("val wake = ringing || !CallManager.earCovered", source("CallActivity"))
        self.assertTrue((PHONE / "releases/0.96.3+103.md").is_file())

    def test_audio_routes_and_release(self):
        service = source("PhoneInCallService")
        self.assertIn("CallManager.toggleSpeaker(false, initial = true)", service)
        self.assertIn("if (faceUp && z < -7f)", service)
        self.assertIn("!startRoutePending || CallManager.routeChosen", service)
        self.assertIn('"speaker" to speakerActive', source("CallManager"))
        self.assertIn("onSpeakerChanged.listen", (PHONE / "lib/screens/call_screen.dart").read_text(encoding="utf-8"))
        version = re.search(r"^version: (\S+)", (PHONE / "pubspec.yaml").read_text(), re.M).group(1)
        self.assertTrue((PHONE / "releases" / f"{version}.md").is_file())
        self.assertIn(version.split("+")[0], (PHONE / "lib/screens/settings_screen.dart").read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main()
