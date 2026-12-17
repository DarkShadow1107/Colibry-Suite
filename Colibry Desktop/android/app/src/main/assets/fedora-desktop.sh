#!/bin/sh
set -eu
umask 077
export XDG_RUNTIME_DIR="${0%/*}"
distro="${3:-fedora}"
# Fedora 44 decodes PNG/SVG via Glycin. Exercise the same GResource and
# GdkPixbuf API that libwnck asserts on, rather than just listing loaders.
check_desktop_icons() {
    python3 - <<'PY'
import ctypes
import gi

gi.require_version("GdkPixbuf", "2.0")
from gi.repository import GdkPixbuf

ctypes.CDLL("libwnck-3.so.0")
icon = GdkPixbuf.Pixbuf.new_from_resource("/org/gnome/libwnck/default_icon.png")
if icon.get_width() < 1 or icon.get_height() < 1:
    raise RuntimeError("libwnck returned an empty fallback icon")

# Adwaita's symbolic icons also depend on a working SVG decoder.
svg = GdkPixbuf.PixbufLoader.new_with_type("svg")
svg.write(b'<svg xmlns="http://www.w3.org/2000/svg" width="8" height="8"><rect width="8" height="8"/></svg>')
svg.close()
if svg.get_pixbuf() is None:
    raise RuntimeError("GTK returned an empty SVG icon")
PY
}

ensure_desktop_icons() {
    log="$XDG_RUNTIME_DIR/icon-check.log"
    if check_desktop_icons 2>"$log"; then
        return 0
    fi
    cat "$log" >&2
    # Only try the compatibility fallback on the observed Glycin bwrap error.
    if ! grep -Fq 'Loader process exited early' "$log" ||
       ! grep -Fq '"bwrap"' "$log" ||
       ! grep -Fq -- '--unshare-all' "$log"; then
        return 1
    fi
    echo 'Glycin compatibility mode: image decoders run without their extra sandbox. Open only trusted images.' >&2
    mkdir -p "$XDG_RUNTIME_DIR/glycin-probe"
    cat > "$XDG_RUNTIME_DIR/glycin-probe/bwrap" <<'SH'
#!/bin/sh
# Glycin 2.1 probes bwrap with /usr/bin/true. Report namespace denial for
# that probe only; never execute arbitrary bwrap commands without isolation.
unshare=no
parent=no
seccomp=no
last=
for arg do
    case "$arg" in
        --unshare-all) unshare=yes ;;
        --die-with-parent) parent=yes ;;
        --seccomp) seccomp=yes ;;
    esac
    last=$arg
done
if [ "$unshare" = yes ] && [ "$parent" = yes ] && [ "$seccomp" = yes ] && [ "$last" = /usr/bin/true ]; then
    echo 'No permissions to create a new namespace' >&2
    exit 1
fi
exec /usr/bin/bwrap "$@"
SH
    chmod 700 "$XDG_RUNTIME_DIR/glycin-probe/bwrap"
    export PATH="$XDG_RUNTIME_DIR/glycin-probe:$PATH"
    check_desktop_icons
}

fail() {
    printf '%s\n' "$1" > "$XDG_RUNTIME_DIR/failure"
    printf '%s desktop: %s\n' "$distro" "$1" >&2
    exit 1
}

install_keyboard_launcher() {
    # One launcher picks the best keyboard actually installed in the guest:
    # Onboard (layouts, suggestions), Florence (lighter GTK), xvkbd (smallest
    # full keyboard) or matchbox-keyboard (Alpine).
    mkdir -p /usr/local/bin
    cat > /usr/local/bin/colibry-keyboard <<'SH'
#!/bin/sh
for kb in onboard florence xvkbd matchbox-keyboard; do
    command -v "$kb" >/dev/null 2>&1 || continue
    case "$kb" in
        onboard) exec onboard ;;
        florence) exec florence ;;
        xvkbd) exec xvkbd -no-jump-pointer ;;
        *) exec matchbox-keyboard ;;
    esac
done
SH
    chmod 755 /usr/local/bin/colibry-keyboard
    mkdir -p /usr/local/share/applications
    cat > /usr/local/share/applications/colibry-onscreen-keyboard.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=On-screen Keyboard
Comment=Type with a virtual keyboard
Icon=input-keyboard
Exec=colibry-keyboard
TryExec=colibry-keyboard
Terminal=false
Categories=Utility;Accessibility;
EOF
}

# Firefox is the browser Colibry tunes for PRoot. Ubuntu ships it as a snap,
# which cannot run here, so that guest uses Mozilla's official APT repository.
install_firefox() {
    case "$1" in
        fedora)
            dnf --assumeyes install firefox || echo 'Firefox could not be installed.' >&2
            ;;
        debian)
            apt-get -y install firefox-esr || echo 'Firefox ESR could not be installed.' >&2
            ;;
        ubuntu)
            apt-get -y install wget gnupg || return 0
            install -d -m 0755 /etc/apt/keyrings
            wget -q https://packages.mozilla.org/apt/repo-signing-key.gpg \
                -O /etc/apt/keyrings/packages.mozilla.org.asc || return 0
            echo 'deb [signed-by=/etc/apt/keyrings/packages.mozilla.org.asc] https://packages.mozilla.org/apt mozilla main' \
                > /etc/apt/sources.list.d/mozilla.list
            printf 'Package: *\nPin: origin packages.mozilla.org\nPin-Priority: 1000\n' \
                > /etc/apt/preferences.d/mozilla
            apt-get update
            apt-get -y install firefox || echo 'Firefox could not be installed.' >&2
            ;;
        alpine)
            apk add --no-cache firefox || echo 'Firefox could not be installed.' >&2
            ;;
        manjaro)
            pacman -S --noconfirm --needed firefox || echo 'Firefox could not be installed.' >&2
            ;;
        kali)
            apt-get -y install firefox-esr || echo 'Firefox ESR could not be installed.' >&2
            ;;
        opensuse)
            zypper --non-interactive install MozillaFirefox || echo 'Firefox could not be installed.' >&2
            ;;
        arch)
            pacman -S --noconfirm --needed firefox || echo 'Firefox could not be installed.' >&2
            ;;
    esac
}

set_default_browser() {
    command -v xdg-settings >/dev/null 2>&1 || return 0
    for browser in firefox.desktop firefox-esr.desktop dillo.desktop; do
        if [ -f "/usr/share/applications/$browser" ]; then
            xdg-settings set default-web-browser "$browser" 2>/dev/null || :
            return 0
        fi
    done
}

ensure_alpine_community() {
    if ! grep -Eq '^[^#]+/community/?$' /etc/apk/repositories; then
        sed -n 's,^\([^#].*\)/main/*$,\1/community,p' /etc/apk/repositories \
            > "$XDG_RUNTIME_DIR/community-repositories"
        cat "$XDG_RUNTIME_DIR/community-repositories" >> /etc/apk/repositories
    fi
}

if [ "$1" = --prepare ]; then
    umask 022
    distro="${2:-fedora}"
    if [ "$distro" != fedora ]; then
        printf '%s\n' 'COLIBRY_PHASE:Installing desktop packages'
        case "$distro" in
            ubuntu|debian)
                export DEBIAN_FRONTEND=noninteractive
                apt-get update
                if [ "$distro" = ubuntu ]; then
                    # The Lubuntu desktop packages and defaults, without the
                    # host boot/display manager, PipeWire server or Snap stack.
                    set -- lxqt-core openbox lubuntu-default-settings lubuntu-artwork \
                        qterminal featherpad pavucontrol-qt
                else
                    set -- xfce4 xfce4-terminal mousepad
                fi
                apt-get -y --no-install-recommends install "$@" tigervnc-standalone-server xvkbd \
                    dbus-daemon dbus-x11 xauth x11-utils xdg-user-dirs fonts-dejavu \
                    x11-xkb-utils xkb-data pulseaudio pulseaudio-utils libasound2-plugins
                apt-get -y install onboard || echo 'Onboard keyboard unavailable; xvkbd will be used.' >&2
                install_keyboard_launcher
                install_firefox "$distro"
                set_default_browser
                ;;
            alpine)
                ensure_alpine_community
                apk add --no-cache xfce4 xfce4-terminal mousepad tigervnc matchbox-keyboard onboard dbus xauth xdpyinfo xprop \
                    xdg-user-dirs font-dejavu pulseaudio pulseaudio-utils alsa-plugins-pulse
                install_keyboard_launcher
                install_firefox alpine
                set_default_browser
                ;;
            manjaro)
                # Manjaro ARM is rolling: upgrade first so the base and the
                # desktop packages come from one consistent snapshot.
                pacman -Syu --noconfirm
                pacman -S --noconfirm --needed xfce4 xfce4-terminal mousepad tigervnc \
                    xorg-xauth xorg-xdpyinfo xorg-xprop xdg-user-dirs ttf-dejavu \
                    dbus pulseaudio pulseaudio-alsa
                pacman -S --noconfirm --needed onboard || echo 'Onboard keyboard unavailable.' >&2
                install_keyboard_launcher
                install_firefox manjaro
                set_default_browser
                ;;
            kali)
                export DEBIAN_FRONTEND=noninteractive
                apt-get update
                apt-get -y --no-install-recommends install xfce4 xfce4-terminal mousepad tigervnc-standalone-server xvkbd \
                    dbus-daemon dbus-x11 xauth x11-utils xdg-user-dirs fonts-dejavu \
                    x11-xkb-utils xkb-data pulseaudio pulseaudio-utils libasound2-plugins
                apt-get -y install onboard || echo 'Onboard keyboard unavailable; xvkbd will be used.' >&2
                install_keyboard_launcher
                install_firefox kali
                set_default_browser
                ;;
            opensuse)
                zypper --non-interactive refresh
                zypper --non-interactive install -t pattern xfce
                zypper --non-interactive install tigervnc xfce4-terminal mousepad xauth xdpyinfo xprop \
                    xdg-user-dirs dejavu-fonts pulseaudio
                zypper --non-interactive install onboard || echo 'Onboard keyboard unavailable.' >&2
                install_keyboard_launcher
                install_firefox opensuse
                set_default_browser
                ;;
            arch)
                # Arch Linux ARM is rolling: upgrade before adding packages.
                pacman -Syu --noconfirm
                pacman -S --noconfirm --needed xfce4 xfce4-terminal mousepad tigervnc \
                    xorg-xauth xorg-xdpyinfo xorg-xprop xdg-user-dirs ttf-dejavu \
                    dbus pulseaudio pulseaudio-alsa
                pacman -S --noconfirm --needed onboard || echo 'Onboard keyboard unavailable.' >&2
                install_keyboard_launcher
                install_firefox arch
                set_default_browser
                ;;
            alpine-tiny)
                ensure_alpine_community
                apk add --no-cache openbox tint2 dillo xterm tigervnc matchbox-keyboard onboard dbus xauth xdpyinfo xprop \
                    xdg-user-dirs font-dejavu pulseaudio pulseaudio-utils alsa-plugins-pulse
                # Minimal desktop: Openbox with a panel and a browser-first
                # menu using the lightest GUI browser (Dillo).
                mkdir -p /etc/xdg/openbox
                cat > /etc/xdg/openbox/menu.xml <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<openbox_menu xmlns="http://openbox.org/3.4/menu">
<menu id="root-menu" label="Openbox">
  <item label="Dillo browser"><action name="Execute"><command>dillo</command></action></item>
  <item label="Terminal"><action name="Execute"><command>xterm</command></action></item>
  <item label="On-screen keyboard"><action name="Execute"><command>colibry-keyboard</command></action></item>
  <separator/>
  <item label="Log out"><action name="Exit"><prompt>no</prompt></action></item>
</menu>
</openbox_menu>
EOF
                cat > /etc/xdg/openbox/autostart <<'EOF'
tint2 &
EOF
                install_keyboard_launcher
                set_default_browser
                ;;
            *) fail 'Unknown distribution.' ;;
        esac
        exit 0
    fi
    # Use Fedora's environment (including the application groups) on top
    # of the verified aarch64 root; no display manager/system boot is needed.
    printf '%s\n' 'COLIBRY_PHASE:Installing desktop packages'
    dnf --assumeyes --refresh --setopt=install_weak_deps=True install @xfce-desktop-environment tigervnc-x11-server xvkbd \
        xfce4-terminal mousepad Thunar adwaita-icon-theme hicolor-icon-theme shared-mime-info \
        gdk-pixbuf2 glycin-loaders glycin-libs bubblewrap python3-gobject-base libwnck3 \
        xdg-user-dirs /usr/bin/gtk-update-icon-cache /usr/bin/dbus-run-session \
        /usr/bin/dbus-daemon /usr/bin/dbus-uuidgen /usr/bin/xprop /usr/bin/xdpyinfo /usr/bin/xauth
    # dnf install may retain an older installed decoder. Use the matching
    # Fedora updates, including Glycin's namespace-availability detection.
    printf '%s\n' 'COLIBRY_PHASE:Updating image loaders'
    dnf --assumeyes upgrade gdk-pixbuf2 glycin-libs glycin-loaders bubblewrap
    printf '%s\n' 'COLIBRY_PHASE:Preparing desktop icons'
    update-mime-database /usr/share/mime
    gdk-pixbuf-query-loaders-64 --update-cache
    for theme in Adwaita hicolor; do
        gtk-update-icon-cache --force --ignore-theme-index "/usr/share/icons/$theme"
    done
    printf '%s\n' 'COLIBRY_PHASE:Checking desktop icons'
    ensure_desktop_icons || fail "GTK cannot decode the required PNG or SVG icons in this guest. See the loader error in Fedora output."
    # Optional richer keyboards; xvkbd remains the guaranteed fallback.
    for kb in onboard florence; do
        dnf --assumeyes install "$kb" || echo "$kb is unavailable; xvkbd will be used." >&2
    done
    install_keyboard_launcher
    install_firefox fedora
    set_default_browser
    exit 0
fi

export DISPLAY="$1"
geometry="$2"
# Firefox's content sandbox and sealed shared-memory handles can fail inside
# Android PRoot. Apply compatibility settings only to the desktop session.
# Both settings reduce Firefox's security guarantees.
export MOZ_DISABLE_CONTENT_SANDBOX=1
export MOZ_SHM_NO_SEALS=1
unset SESSION_MANAGER DBUS_SESSION_BUS_ADDRESS WAYLAND_DISPLAY
export XDG_SESSION_TYPE=x11 GDK_BACKEND=x11
if [ "$distro" = ubuntu ]; then
    desktop=startlxqt
    export XDG_CURRENT_DESKTOP=LXQt XDG_SESSION_DESKTOP=Lubuntu DESKTOP_SESSION=Lubuntu
    export XDG_CONFIG_DIRS="/etc/xdg/xdg-Lubuntu:${XDG_CONFIG_DIRS:-/etc/xdg}"
    export XDG_DATA_DIRS="/usr/share/Lubuntu:${XDG_DATA_DIRS:-/usr/local/share:/usr/share}"
elif [ "$distro" = alpine-tiny ]; then
    desktop=openbox-session
    export XDG_CURRENT_DESKTOP=OPENBOX
else
    desktop=startxfce4
    export XDG_CURRENT_DESKTOP=XFCE
fi
export TERM=xterm-256color
# Android starts this script by absolute path in a new app-private bind mount.
export XAUTHORITY="$XDG_RUNTIME_DIR/Xauthority"
touch "$XAUTHORITY"
cookie=$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')
xauth -q -f "$XAUTHORITY" add "$DISPLAY" MIT-MAGIC-COOKIE-1 "$cookie"
dbus-uuidgen --ensure
if [ "$distro" = fedora ]; then
    ensure_desktop_icons || fail "GTK cannot decode the desktop icons. Choose Repair Fedora desktop in recovery; see Fedora output for the loader error."
fi
xdg-user-dirs-update

# Existing Fedora guests may not have the audio server yet. Install it once
# in that guest, without making successful desktop startup depend on audio.
start_audio() {
    if ! command -v pulseaudio >/dev/null 2>&1 && [ "$distro" = fedora ]; then
        echo 'Installing the Fedora desktop audio server…'
        if rpm -q pipewire-pulseaudio >/dev/null; then
            dnf --assumeyes swap pipewire-pulseaudio pulseaudio || return 1
        else
            dnf --assumeyes install pulseaudio || return 1
        fi
    fi
    mkdir -p "$PULSE_RUNTIME_PATH"
    cat > "$XDG_RUNTIME_DIR/audio.pa" <<EOF
.fail
load-module module-native-protocol-unix socket=$XDG_RUNTIME_DIR/pulse.sock auth-anonymous=1
load-module module-pipe-sink sink_name=colibry file=$XDG_RUNTIME_DIR/audio.pcm format=s16le rate=48000 channels=2
set-default-sink colibry
EOF
    exec pulseaudio --daemonize=no --use-pid-file=no --exit-idle-time=-1 --disable-shm \
        -n --file="$XDG_RUNTIME_DIR/audio.pa"
}

if [ "${4:-}" = --audio ]; then
    export PULSE_SERVER="unix:$XDG_RUNTIME_DIR/pulse.sock"
    export PULSE_RUNTIME_PATH="$XDG_RUNTIME_DIR/pulse"
    start_audio &
    audio=$!
fi
case "$distro" in
    ubuntu|debian|kali) xserver=Xtigervnc ;;
    *) xserver=Xvnc ;;
esac
"$xserver" "$DISPLAY" -rfbport -1 -rfbunixpath "$XDG_RUNTIME_DIR/rfb" -rfbunixmode 0600 -nolisten tcp \
    -auth "$XAUTHORITY" -SecurityTypes None -FrameRate 30 -geometry "$geometry" -depth 24 &
server=$!
cleanup() {
    # PRoot also reaps descendants via --kill-on-exit.
    for child in "${session:-}" "$server" "${audio:-}"; do
        if [ -n "$child" ]; then kill "$child" 2>/dev/null || :; fi
    done
}
trap cleanup EXIT
trap 'exit 0' HUP INT TERM

for attempt in $(seq 1 80); do
    if ! kill -0 "$server" 2>/dev/null; then
        fail 'Xvnc exited before the desktop was ready.'
    fi
    if [ -S "$XDG_RUNTIME_DIR/rfb" ] && xdpyinfo >/dev/null 2>&1; then break; fi
    sleep 0.25
done
if ! xdpyinfo >/dev/null 2>&1 || [ ! -S "$XDG_RUNTIME_DIR/rfb" ]; then
    fail 'X11 did not become ready. See the Xvnc log above.'
fi

# Session D-Bus does not require a systemd user manager in the PRoot guest.
dbus-run-session -- "$desktop" &
session=$!
for attempt in $(seq 1 240); do
    if ! kill -0 "$session" || ! kill -0 "$server"; then
        fail 'The desktop session or Xvnc exited during startup. Check the guest output above.'
    fi
    if xprop -root _NET_SUPPORTING_WM_CHECK | grep -Eq 'window id # 0x[1-9a-fA-F][0-9a-fA-F]*'; then
        touch "$XDG_RUNTIME_DIR/ready"
        # If Xvnc exits first, distinguish it from a normal desktop logout.
        while kill -0 "$session" 2>/dev/null; do
            kill -0 "$server" 2>/dev/null || fail "Xvnc stopped while the desktop was running. Check the guest output above."
            sleep 0.25
        done
        wait "$session" || fail "The desktop session exited with status $?. Check the guest output above."
        touch "$XDG_RUNTIME_DIR/logged-out"
        exit 0
    fi
    sleep 0.25
done
fail 'The window manager did not become ready.'
