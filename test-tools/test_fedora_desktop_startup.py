"""Exercise the packaged guest startup script with stand-ins for the X11 programs."""

import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


SCRIPT = (Path(__file__).resolve().parents[1] / "Colibry Desktop/android/app/src/main"
          / "assets/fedora-desktop.sh")


@unittest.skipUnless(os.name == "posix", "requires Unix sockets and a POSIX shell")
class FedoraDesktopStartup(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.session = Path(self.temp.name)
        shutil.copy(SCRIPT, self.session / "start.sh")
        self.program("xauth", 'test -f "$XAUTHORITY"')
        self.program("xdpyinfo", 'test -S "$XDG_RUNTIME_DIR/rfb"')
        self.program("dbus-uuidgen", 'test "$1" = --ensure')
        self.program("python3", 'cat >/dev/null')
        self.program("xdg-user-dirs-update", ":")
        self.program("dbus-run-session", 'test "$*" = "-- startxfce4" || exit 1\nshift\nexec "$@"')
        self.program("startxfce4", """
test "$XDG_SESSION_TYPE" = x11 && test "$DISPLAY" = :95 &&
    test "$MOZ_DISABLE_CONTENT_SANDBOX" = 1 && test "$MOZ_SHM_NO_SEALS" = 1 || exit 1
touch "$XDG_RUNTIME_DIR/wm-started"
while [ ! -f "$XDG_RUNTIME_DIR/ready" ]; do sleep 0.05; done
""")
        self.program("xprop", """test -f "$XDG_RUNTIME_DIR/wm-started" || exit 1
echo '_NET_SUPPORTING_WM_CHECK(WINDOW): window id # 0x400004'""")
        self.program("Xvnc", f"""exec "{sys.executable}" - "$@" <<'PY'
import os, socket, sys, time
args = sys.argv[1:]
assert args[args.index('-rfbport') + 1] == '-1'
assert args[args.index('-nolisten') + 1] == 'tcp'
assert args[args.index('-rfbunixmode') + 1] == '0600'
assert args[args.index('-geometry') + 1] == '1920x1080'
assert args[args.index('-FrameRate') + 1] == '30'
sock = socket.socket(socket.AF_UNIX)
sock.bind(args[args.index('-rfbunixpath') + 1])
time.sleep(30)
PY""")

    def program(self, name, command):
        path = self.session / name
        path.write_text(f"#!/bin/sh\n{command}\n")
        path.chmod(0o700)

    def run_session(self, *args):
        with subprocess.Popen(
            ["sh", self.session / "start.sh", *(args or (":95", "1920x1080"))],
            env={**os.environ, "PATH": f"{self.session}:{os.environ['PATH']}"},
            stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE,
            text=True,
        ) as child:
            try:
                child.wait(timeout=6)
                return child.returncode, child.stderr.read()
            finally:
                if child.poll() is None:
                    child.terminate()

    def test_publishes_ready_for_xfce_and_finishes_on_logout(self):
        code, log = self.run_session()
        self.assertEqual(code, 0, log)
        self.assertTrue((self.session / "logged-out").exists())
        self.assertTrue((self.session / "ready").exists())

    def test_server_failure_is_reported_before_connect(self):
        self.program("Xvnc", "exit 1")
        code, log = self.run_session()
        self.assertNotEqual(code, 0)
        self.assertIn("Xvnc exited", log)
        self.assertFalse((self.session / "ready").exists())

    def test_session_failure_does_not_advertise_ready(self):
        self.program("startxfce4", "exit 1")
        code, log = self.run_session()
        self.assertNotEqual(code, 0)
        self.assertIn("exited during startup", log)
        self.assertFalse((self.session / "ready").exists())

    def test_running_session_reports_server_exit_instead_of_logout(self):
        xserver = self.session / "Xvnc"
        xserver.write_text(xserver.read_text().replace(
            "time.sleep(30)",
            "while not os.path.exists(os.path.join(os.path.dirname(args[args.index('-rfbunixpath') + 1]), 'ready')):\n"
            "    time.sleep(0.05)",
        ))
        self.program("startxfce4", 'touch "$XDG_RUNTIME_DIR/wm-started"\nexec sleep 30')
        code, log = self.run_session()
        self.assertNotEqual(code, 0)
        self.assertIn("Xvnc stopped while the desktop was running", log)
        self.assertFalse((self.session / "logged-out").exists())

    def test_decoder_failure_is_reported_before_starting_xfce(self):
        self.program("python3", 'cat >/dev/null; echo "PNG decoder unavailable" >&2; exit 1')
        code, log = self.run_session()
        self.assertNotEqual(code, 0)
        self.assertIn("PNG decoder unavailable", log)
        self.assertIn("Repair Fedora desktop", (self.session / "failure").read_text())
        self.assertFalse((self.session / "wm-started").exists())

    def test_glycin_bwrap_failure_retries_and_passes_mode_to_desktop(self):
        self.program("python3", """cat >/dev/null
if [ ! -x "$XDG_RUNTIME_DIR/glycin-probe/bwrap" ]; then
    echo 'Loader process exited early: "bwrap" "--unshare-all"' >&2
    exit 1
fi
case "$PATH" in "$XDG_RUNTIME_DIR/glycin-probe:"*) ;; *) exit 1 ;; esac
"$XDG_RUNTIME_DIR/glycin-probe/bwrap" --unshare-all --die-with-parent --seccomp 10 /usr/bin/true 2>"$XDG_RUNTIME_DIR/probe-log" && exit 1
grep -q 'No permissions to create a new namespace' "$XDG_RUNTIME_DIR/probe-log"
""")
        self.program("startxfce4", """case "$PATH" in "$XDG_RUNTIME_DIR/glycin-probe:"*) ;; *) exit 1 ;; esac
touch "$XDG_RUNTIME_DIR/wm-started"
while [ ! -f "$XDG_RUNTIME_DIR/ready" ]; do sleep 0.05; done""")
        code, log = self.run_session()
        self.assertEqual(code, 0, log)
        self.assertIn("without their extra sandbox", log)
        self.assertTrue((self.session / "ready").exists())

    def test_glycin_retry_failure_does_not_start_desktop(self):
        self.program("python3", """cat >/dev/null
echo 'Loader process exited early: "bwrap" "--unshare-all"' >&2
exit 1""")
        code, log = self.run_session()
        self.assertNotEqual(code, 0)
        self.assertIn("compatibility mode", log)
        self.assertFalse((self.session / "ready").exists())

    def test_full_desktop_setup_checks_decoding_after_cache_updates(self):
        for tool in ("dnf", "update-mime-database", "gdk-pixbuf-query-loaders-64", "gtk-update-icon-cache"):
            self.program(tool, 'echo "${0##*/} $*" >> "$XDG_RUNTIME_DIR/steps"')
        self.program("python3", 'cat >/dev/null; echo "check-icons" >> "$XDG_RUNTIME_DIR/steps"; exit 1')
        code, _ = self.run_session("--prepare")
        self.assertNotEqual(code, 0)
        steps = (self.session / "steps").read_text().splitlines()
        self.assertIn("@xfce-desktop-environment", steps[0])
        self.assertIn("glycin-loaders", steps[0])
        self.assertEqual(steps[-1], "check-icons")
        self.assertTrue((self.session / "failure").is_file())
        self.assertFalse((self.session / "ready").exists())

    def test_debian_and_lubuntu_install_their_desktop_and_audio(self):
        self.program("apt-get", 'echo "$*" >> "$XDG_RUNTIME_DIR/steps"')
        self.program("python3", "exit 1")
        for distro in ("debian", "ubuntu"):
            with self.subTest(distro=distro):
                code, log = self.run_session("--prepare", distro)
                self.assertEqual(code, 0, log)
                steps = (self.session / "steps").read_text().splitlines()
                self.assertEqual(steps[-2], "update")
                self.assertIn("tigervnc-standalone-server", steps[-1])
                self.assertIn("pulseaudio", steps[-1])
                self.assertIn("lubuntu-default-settings" if distro == "ubuntu" else "xfce4", steps[-1])

    def test_lubuntu_starts_lxqt_with_lubuntu_defaults(self):
        (self.session / "Xvnc").rename(self.session / "Xtigervnc")
        self.program("dbus-run-session", 'test "$*" = "-- startlxqt" || exit 1\nshift\nexec "$@"')
        self.program("startlxqt", """
test "$XDG_CURRENT_DESKTOP" = LXQt || exit 1
case "$XDG_CONFIG_DIRS" in /etc/xdg/xdg-Lubuntu:*) ;; *) exit 1 ;; esac
touch "$XDG_RUNTIME_DIR/wm-started"
while [ ! -f "$XDG_RUNTIME_DIR/ready" ]; do sleep 0.05; done
""")
        code, log = self.run_session(":95", "1920x1080", "ubuntu")
        self.assertEqual(code, 0, log)
        self.assertTrue((self.session / "logged-out").exists())

    def test_debian_starts_private_audio_and_uses_xtigervnc(self):
        (self.session / "Xvnc").rename(self.session / "Xtigervnc")
        self.program("python3", "exit 1")
        self.program("pulseaudio", """
test "$PULSE_SERVER" = "unix:$XDG_RUNTIME_DIR/pulse.sock" || exit 1
grep -q 'module-pipe-sink .*format=s16le rate=48000 channels=2' "$XDG_RUNTIME_DIR/audio.pa" || exit 1
mkfifo "$XDG_RUNTIME_DIR/audio.pcm"
""")
        self.program("startxfce4", """
test "$PULSE_SERVER" = "unix:$XDG_RUNTIME_DIR/pulse.sock" || exit 1
for attempt in $(seq 1 50); do
    test ! -p "$XDG_RUNTIME_DIR/audio.pcm" || break
    sleep 0.02
done
test -p "$XDG_RUNTIME_DIR/audio.pcm" || exit 1
touch "$XDG_RUNTIME_DIR/wm-started"
while [ ! -f "$XDG_RUNTIME_DIR/ready" ]; do sleep 0.05; done
""")
        code, log = self.run_session(":95", "1920x1080", "debian", "--audio")
        self.assertEqual(code, 0, log)
        self.assertTrue((self.session / "ready").exists())

    def test_alpine_installs_xfce_and_audio_from_apk(self):
        self.program("grep", 'test "$3" = /etc/apk/repositories')
        self.program("apk", 'echo "$*" > "$XDG_RUNTIME_DIR/steps"')
        code, log = self.run_session("--prepare", "alpine")
        self.assertEqual(code, 0, log)
        packages = (self.session / "steps").read_text().split()
        self.assertEqual(packages[:2], ["add", "--no-cache"])
        self.assertTrue({"xfce4", "tigervnc", "pulseaudio"} <= set(packages))


if __name__ == "__main__":
    unittest.main()
