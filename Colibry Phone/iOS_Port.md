# iOS Porting Plan for Flutter Phone

## Overview

This document outlines the steps required to port the Flutter Phone app from Android to iOS. The Flutter UI layer (~60% of the codebase) is fully reusable, but the entire native telephony stack must be rebuilt using Apple's frameworks.

**Status:** Not started  
**Minimum iOS version target:** 15.0  
**Requirements:** Mac with Xcode 15+, Apple Developer account ($99/year)  
**Estimated effort:** 1-2 weeks

---

## Phase 1: iOS Scaffolding

1. **Generate iOS project:**
   ```
   flutter create --platforms=ios .
   ```

2. **Set minimum iOS version** in `ios/Podfile`:
   ```ruby
   platform :ios, '15.0'
   ```

3. **Configure `ios/Runner/Info.plist`** with required permissions:
   ```xml
   <key>NSContactsUsageDescription</key>
   <string>This app needs access to contacts to display and call your contacts.</string>
   <key>NSMicrophoneUsageDescription</key>
   <string>This app needs microphone access for phone calls.</string>
   <key>NSSpeechRecognitionUsageDescription</key>
   <string>This app uses speech recognition for dialing.</string>
   <key>NSCameraUsageDescription</key>
   <string>This app uses the camera for contact photos.</string>
   <key>NSPhotoLibraryUsageDescription</key>
   <string>This app uses photos for contact avatars and custom icons.</string>
   <key>UIBackgroundModes</key>
   <array>
       <string>audio</string>
       <string>voip</string>
   </array>
   ```

4. **Remove Android-only dependency** from `pubspec.yaml`:
   - `flutter_displaymode` — iOS manages refresh rate automatically (wrap with platform check)

5. **Update `ios/Podfile`** for CallKit:
   ```ruby
   target 'Runner' do
     use_frameworks!
     use_modular_headers!
     flutter_install_all_ios_pods File.dirname(File.realpath(__FILE__))
   end

   target 'CallDirectoryExtension' do
     use_frameworks!
   end
   ```

---

## Phase 2: Swift Native Code

### 2.1 `ios/Runner/AppDelegate.swift` — Platform Channels

Rewrite all Android MethodChannels as Swift handlers:

| Android Channel | iOS Equivalent |
|---|---|
| `com.colibry.phone/calls` | FlutterMethodChannel + CallKit actions |
| `com.colibry.phone/call_events` | FlutterEventChannel + CXProvider callbacks |
| `com.colibry.phone/call_intent` | Not needed — single Flutter engine |
| `com.colibry.phone/icon` | `UIApplication.shared.setAlternateIconName()` |
| `com.colibry.phone/permissions` | `PHPhotoLibrary`, `AVCaptureDevice`, `CNContactStore` |
| `com.colibry.phone/dialer` | Incoming calls via CallKit CXProvider |

### 2.2 `ios/Runner/CallManager.swift` — CallKit Integration

```swift
import CallKit

class CallManager: NSObject {
    static let shared = CallManager()
    let provider: CXProvider
    let callController: CXCallController

    // Implement:
    func reportIncomingCall(id: UUID, number: String, name: String)
    func startCall(id: UUID, number: String)
    func answerCall(action: CXAnswerCallAction)
    func endCall(action: CXEndCallAction)
    func setMute(action: CXSetMutedCallAction)
    func setHold(action: CXSetHeldCallAction)
    func sendDTMF(action: CXPlayDTMFCallAction)
}
```

**Key CallKit features needed:**
- `CXProviderConfiguration` with `supportsVideo: false`, `supportedHandleTypes: [.phoneNumber]`
- `CXProviderDelegate` methods for call lifecycle
- Audio session management (`AVAudioSession`)

### 2.3 `ios/Runner/CallDirectoryExtension/` — Call Blocking

iOS does not allow runtime call screening like Android. Instead, create a Call Directory Extension:

- Implement `CXCallDirectoryProvider` with a static list of blocked numbers
- On iOS, blocked numbers must be pre-registered in the extension
- The Flutter app syncs the blocked numbers list to the extension via `CXCallDirectoryManager`

**Limitations:**
- Maximum 2 million entries
- Updates require user approval
- Cannot block calls dynamically at runtime

### 2.4 `ios/Runner/Info.plist` — Alternate App Icons

Pre-register alternate icons (iOS does not support runtime bitmap icons like Android):

```xml
<key>CFBundleIcons</key>
<dict>
    <key>CFBundlePrimaryIcon</key>
    <dict>
        <key>CFBundleIconFiles</key>
        <array>
            <string>AppIcon60x60</string>
        </array>
    </dict>
    <key>CFBundleAlternateIcons</key>
    <dict>
        <key>IconClassic</key>
        <dict>
            <key>CFBundleIconFiles</key>
            <array>
                <string>IconClassic</string>
            </array>
        </dict>
        <key>IconDark</key>
        <dict>
            <key>CFBundleIconFiles</key>
            <array>
                <string>IconDark</string>
            </array>
        </dict>
    </dict>
</dict>
```

---

## Phase 3: Dart Adaptation

### 3.1 Platform Detection

Add `import 'dart:io' show Platform;` and use `Platform.isIOS` to branch behavior:

- **CallService**: On iOS, all call actions go through CallKit channels instead of InCallService
- **Navigation**: No separate call activity — use route-based navigation within the same Flutter engine
- **Permissions**: Skip Android-only permissions (overlay, manage own calls, write settings)

### 3.2 Files Requiring Modification

| File | Changes Required |
|---|---|
| `lib/main.dart` | Remove `flutter_displaymode`, remove `SystemChrome.setEnabledSystemUIMode`, add iOS app lifecycle, no separate `callEntrypoint` |
| `lib/services/call_service.dart` | Same API surface, but on iOS use CallKit channels; `makeCall()` uses `tel:` URL fallback |
| `lib/services/permission_helper.dart` | Remove overlay permission, manage own calls, notification policy; add iOS-specific permission keys |
| `lib/services/phone_utils.dart` | `makeCall()` uses `launchUrl('tel:$number')` on iOS |
| `lib/services/navigation_service.dart` | Remove `launchCallActivity()`, use `Navigator.push` on iOS |
| `lib/call_activity.dart` | `CallOverlay` remains but on iOS it's a route, not a separate activity |
| `lib/screens/home_screen.dart` | Remove default dialer banner/check |
| `lib/screens/settings_screen.dart` | Hide Android-only tiles: DND policy, manage own calls, default dialer, overlay permission |
| `lib/screens/icon_picker_screen.dart` | Use `setAlternateIconName` instead of activity alias + shortcut pinning |
| `lib/screens/ringtone_screen.dart` | Use `AVAudioPlayer` instead of `RingtoneManager` |
| `lib/screens/blocked_numbers_screen.dart` | Sync to Call Directory Extension |
| `lib/screens/call_screen.dart` | Minor: no `finishIfLocked`, no `moveTaskToBack` on iOS |
| `lib/screens/call_end_screen.dart` | No changes needed |

### 3.3 Feature State on iOS

| Feature | Android | iOS | Notes |
|---|---|---|---|
| Make outgoing calls | ✅ `TelecomManager.placeCall()` | ✅ `launchUrl('tel:...')` / CallKit |
| Answer incoming calls | ✅ InCallService | ✅ CallKit CXProvider | Full lock screen UI via CallKit |
| End calls | ✅ InCallService | ✅ CallKit CXEndCallAction |
| Mute/Speaker/Hold | ✅ InCallService | ✅ CallKit CXSetMutedCallAction etc. |
| DTMF | ✅ InCallService | ✅ CallKit CXPlayDTMFCallAction |
| Call log reading | ✅ `call_log` plugin | ❌ Blocked by Apple | Returns empty, show no entries |
| Call blocking | ✅ CallScreeningService | ⚠️ Call Directory Extension | Static list only, user must approve |
| Default dialer | ✅ TelecomManager | ❌ Not possible on iOS |
| System overlay | ✅ Draw over apps | ❌ Not possible on iOS |
| Custom app icons | ✅ Activity alias + bitmap | ⚠️ `setAlternateIconName` | Pre-registered icons only, no bitmaps |
| DND policy | ✅ Full control | ❌ Not exposed to 3rd-party |
| Motion features | ✅ Accelerometer | ⚠️ Core Motion | Quiet ring on pickup, flip for speaker |
| Games (Snake, Tetris, etc.) | ✅ | ✅ | Fully shared, no changes needed |
| Contacts | ✅ flutter_contacts | ✅ flutter_contacts | Works on both platforms |
| Themes | ✅ | ✅ | Fully shared |

---

## Phase 4: Features to Remove/Disable on iOS

These features are fundamentally impossible on iOS:

1. **Call log reading** — Apple blocks all access. Hide call history tab or show empty state.
2. **Default dialer registration** — iOS has no concept. Hide settings tile.
3. **System overlay permission** — iOS forbids drawing over other apps. Remove permission request.
4. **Boot receiver** — iOS has no boot broadcast. Remove.
5. **Dynamic icon pinning** — Use `setAlternateIconName` with pre-registered icons instead.
6. **DND policy access** — iOS does not expose this. Hide settings tile.
7. **Manage own calls permission** — Not applicable on iOS. Remove.
8. **Write settings permission** — Not applicable on iOS. Remove.
9. **Screen wake lock** — Use `UIApplication.isIdleTimerDisabled` instead.

---

## Phase 5: Build & Distribution

1. **Prerequisites:**
   - Xcode 15+ installed on macOS
   - Apple Developer account ($99/year)
   - Physical iPhone for CallKit testing (simulator does not support calls)

2. **Build steps:**
   ```
   flutter build ios --release
   ```
   Then open `ios/Runner.xcworkspace` in Xcode, configure signing, and Archive.

3. **Testing checklist:**
   - [ ] Incoming call via CallKit (lock screen, answer, reject)
   - [ ] Outgoing call via CallKit (dialing, connected, end)
   - [ ] Mute, speaker, hold during call
   - [ ] DTMF keypad during call
   - [ ] Contacts import and display
   - [ ] Blocked numbers sync to Call Directory Extension
   - [ ] Custom app icon switching
   - [ ] Ringtone playback (AVAudioPlayer)
   - [ ] All games work correctly
   - [ ] Theme switching (frosted glass, material)
   - [ ] Landscape/portrait orientation

4. **App Store submission:**
   - Add CallKit entitlement in Apple Developer portal
   - Ensure `Info.plist` has all required usage description strings
   - Privacy nutrition labels for contacts, microphone, photos
   - TestFlight beta testing before public release
