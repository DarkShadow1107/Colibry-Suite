# Colibry Browser

Colibry Browser is a Flutter browser UI backed on Android by Mozilla GeckoView. Its Kotlin platform view hosts a Gecko runtime/session for each retained tab; Granite is the in-development name of the bridge, not a second rendering engine yet.

## Working features

- Multi-tab browsing, tab switching, bounded warm sessions, tab restoration, and private tabs.
- Private Gecko sessions; private tabs, home suggestions, history entries, and download metadata are not persisted.
- Address/search bar, Google/Bing/DuckDuckGo search selection, bookmarks, history, and start-page shortcuts.
- Address-bar suggestions merged from history, bookmarks and the selected search engine (private tabs never query the engine).
- Tab overview with search across open tab titles and URLs.
- Gecko page find, back/forward/reload/stop, tracker protection, JavaScript control, desktop-site mode, and custom user agent.
- HTTPS-only navigation and configured site restrictions.
- User-gesture external links for `tel:`, `mailto:`, `sms:`, and `geo:`; HTTP(S) pop-up/new-window requests open in a new tab (up to 20 tabs).
- Gecko external responses are streamed into an app-specific Downloads folder with progress, completion/failure state, cancellation, and open-file support.
- Clear Gecko cookies/site storage or cache from the privacy controls.

Downloads remain inside Colibry Browser's app-specific storage rather than the public shared Downloads collection. Explicitly saved private-mode files remain on disk, but their browser download records are memory-only.

## Engine and settings limits

The installed Android engine is the Mozilla GeckoView AAR pinned in `android/app/build.gradle.kts`. The Developer screen's Granite option is stage 0 and continues to render with Gecko; it is not an alternate working browser engine. There is no system-WebView fallback.

Firefox add-ons from addons.mozilla.org cannot be installed: GeckoView exposes only built-in extensions that an app ships itself, and this app ships none. Firefox's extension store is part of the Firefox application layer, not the embeddable engine. Firefox-inspired features are implemented directly instead (find in page, desktop mode, tracking protection, HTTPS-only, suggestions, tab search).

Engine/privacy controls are limited to behavior currently implemented in Gecko or the browser navigation layer. Legacy preference fields for Secure DNS, DNT, image blocking, third-party-cookie rules, force-dark, and other unsupported engine behavior remain for data compatibility but are not presented as working features. Tracking protection is Gecko's built-in protection, not a guarantee that every ad is blocked.

## Source layout

- `lib/ui/screens/browser_screen.dart`: browser chrome, navigation policy, tabs, permissions, downloads, and external links.
- `lib/ui/widgets/granite/granite_view.dart`: Flutter controller and platform-view bridge.
- `android/app/src/main/kotlin/.../granite/GranitePlatformView.kt`: GeckoView session lifecycle and native download streaming.
- `lib/providers/`: persisted settings, tabs, history, bookmarks, and download state.

The Gecko download bridge and external-intent/new-window flow have host-side regression coverage. Native engine behavior, large/slow downloads, Android file opening, and process/background lifecycle still require device verification; no app or Gradle build was run for this pass.
