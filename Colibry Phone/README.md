# Flutter Phone - Premium Dialer for Android

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Android](https://img.shields.io/badge/Android-7%2B%20(API%2024)-3DDC84?logo=android&logoColor=white)](https://developer.android.com)
[![Version](https://img.shields.io/badge/Version-0.96.3--Beta-orange)](#)

A modern, glass-morphism phone dialer and contact management app built with Flutter for Android.

---

## Requirements

- **Platform**: Android 7.0+ (API 24)
- **Flutter SDK**: 3.x (latest stable)
- **Java**: 21+

---

## Features

### Dialer
- Haptic keypad with visual feedback
- Speed dial shortcuts (2-9)
- In-call DTMF keypad

### Call Experience
- Incoming calls request their window even with a covered proximity sensor.
  If Android keeps the panel dark, Phone retries when uncovered.
- Android 12+ supplies the call notification background and text colors.
- For a persistent **Decline / Answer** banner over navigation and other
  apps, allow **Settings → Permissions → Display over other apps** and use
  **Automatic** or **Heads-up card**. The banner stays until ringing ends
  and leaves the rest of the screen usable. Android handles alerts on the
  lock screen, during Do Not Disturb, and without overlay access. Some
  apps and system screens can hide overlays.
- Incoming calls use one notification without periodic reposts. On Android
  16+, the system plays the default ringtone unless a custom tone or
  ringtone volume gesture needs the local player. Do Not Disturb still applies.
- Pickup quieting checks for a stable resting position, lift and sustained
  tilt during the same ring. Pocket mode can boost the current player while
  the proximity sensor is covered. Neither feature changes the system slider.
  If a previous release left it low, use **Settings → Sound & Vibration →
  Ring volume** to choose your preferred level once.
- Calls prefer the handset when the initial route is speaker. Connected
  headsets and explicit speaker choices are preserved.
- Animated call backgrounds (Gradient, Pulse, Wave, Particles, Aurora, Mesh, Custom image)
- Call control buttons: mute, speaker, hold, keypad
- Proximity-aware call screen: the display turns off at the ear and wakes as
  soon as the phone is pulled away, even over the lock screen
- Call waiting: answering a second call holds the active conversation first
- Answer/reject incoming calls
- Post-call end screen with call-back and quick message, auto-closing after
  five seconds (the countdown pauses as soon as you interact)
- In-call DTMF keypad with editable (backspace) input

### Contacts
- Alphabetical sorting with favorites
- Swipe-to-call and swipe-to-message with contact pill actions
- Contact detail view with WhatsApp integration
- Contact photo display
- Edit contacts including photo picker

Games are available in [Colibry Game Center](../Colibry%20Game%20Center/).

### Themes & Appearance
- **Frosted Glass**: iOS-style translucent blur across the entire app
- **Material UI**: Google Material Design 3
- **Customize**: User-selectable accent color and personalization
- **Animations**: Smooth transitions with configurable styles
- **App Icon**: Multi-alias dynamic launcher icon switcher with custom editor
- **Call Background**: Configurable animated backgrounds + custom image

### Settings
- Custom ringtone import
- Animation speed control
- Dynamic launcher icon switcher with custom editor
- Call background style picker
- Blocked numbers management
- Default app selection (Phone / WhatsApp)

---

## Getting Started

```bash
flutter pub get
flutter run
```

### Build Release APK
```bash
flutter build apk --target-platform=android-arm64
```

---

## Tech Stack

- Flutter 3.x / Dart 3.x
- AGP 8.9.1 / Gradle 8.11.1
- NDK 28.2.13676358
- `flutter_contacts`, `call_log`, `permission_handler`, `image_picker`, `file_picker`
- `url_launcher`, `share_plus`, `shared_preferences`

---

## Permissions

The app requests the following permissions:

| Permission | Purpose |
|---|---|
| Phone | Place and manage calls |
| Contacts | Read and display contacts |
| Microphone | In-call audio |
| Camera | Contact photo capture |
| Notifications | Incoming call notifications (Android 13+) |
| Overlay | Incoming call screen overlay |
| Storage/Audio | Custom ringtone import |

---

## iOS Porting

See [iOS_Port.md](iOS_Port.md) for the full iOS porting plan.

---

*Version 0.96.3 Beta - Android 7+ (API 24)*
