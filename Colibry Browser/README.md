# Colibry Browser · 0.98.0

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

## Ask Agent

On a regular HTTPS tab tap the sparkle button beside the address bar or
choose **Menu → Ask Agent**. The tab stays visible under both panels.
Tap **Expand** for longer replies and **Show page** to return to the shorter
panel. The panel expands to fit the keyboard. Review the address and
up to 80,000 characters, then send a question. Answers and follow-ups appear
inside Browser. Install Agent 0.72.0 or later signed with the same certificate,
download **LFM 3 Omni 2B** and enable **Read a link** and **Browser-assisted reading**.
Browser uses only Omni. The Chat model selected in Agent stays unchanged.
Private tabs are excluded.

Use the panel's history button to reopen saved Browser chats, even from a
regular start tab. Agent encrypts questions, answers and reusable page excerpts
on this phone. Reopened chats use saved excerpts. Rename or delete chats in
Agent. Continuing a chat in Agent creates a separate Work conversation.
**Temporary chat** keeps the conversation in memory until the panel closes.
Leaving Browser closes the panel and stops pending work.

When direct reading is blocked in Work, Agent can use a dated approved
excerpt or ask to read a matching regular tab already loaded in Browser.
Approval and text review happen in Agent. Neither app opens the other app's
interface or navigates a tab for this request.

The reader extracts the title, rendered text and table cells from the main
document on request. It excludes form controls, editable regions and embedded
frames. Check the preview: visible account details and private text can still
appear. Cookies and browser storage are never sent to Agent.

## Coder previews

With the same signing certificate, Coder can open a private GeckoView session in
Browser. The preview activity accepts a read-only grant for one temporary archive
from Coder. It checks the caller and signature and serves the files from memory
on `127.0.0.1` with a random port and a fresh, unpredictable `.localhost` host.
Only same-site requests are allowed. The session has no normal tab, downloads,
page sharing or history entry. Stop or leave the foreground to close the session
and listener. The console records a bounded number of local page messages.

## Engine and settings limits

The installed Android engine is the Mozilla GeckoView AAR pinned in `android/app/build.gradle.kts`. The Developer screen's Granite option is stage 0 and continues to render with Gecko; it is not an alternate working browser engine. There is no system-WebView fallback.

Browser ships a built-in GeckoView extension for reviewed page sharing. It has no background script. External Firefox add-ons from addons.mozilla.org cannot be installed.

Engine/privacy controls are limited to behavior currently implemented in Gecko or the browser navigation layer. Legacy preference fields for Secure DNS, DNT, image blocking, third-party-cookie rules, force-dark, and other unsupported engine behavior remain for data compatibility but are not presented as working features. Tracking protection is Gecko's built-in protection, not a guarantee that every ad is blocked.

## Source layout

- `lib/ui/screens/browser_screen.dart`: browser chrome, navigation policy, tabs, permissions, downloads, and external links.
- `lib/ui/widgets/granite/granite_view.dart`: Flutter controller and platform-view bridge.
- `android/app/src/main/kotlin/.../granite/GranitePlatformView.kt`: GeckoView session lifecycle and native download streaming.
- `lib/providers/`: persisted settings, tabs, history, bookmarks, and download state.

The Gecko download bridge and external-intent/new-window flow have host-side regression coverage. Native engine behavior, large/slow downloads, Android file opening, and process/background lifecycle still require device verification; no app or Gradle build was run for this pass.
