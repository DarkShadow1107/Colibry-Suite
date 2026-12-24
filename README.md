# Colibry Suite

**25 independently versioned apps for Android phones, tablets and Wear OS.** Install a single tool or put several together. [Colibry Center](#center) checks which releases fit your device, shows what changed and hands installation to Android.

[Explore the apps](#explore-the-apps) · [Install](#installation) · [GitHub Releases](https://github.com/DarkShadow1107/Colibry-Suite/releases) · [Coder](#coder) · [Screenshots](#screenshot-gallery) · [Archive](#archive) · [Development](#development)

| Where to start | What you can do |
|---|---|
| [Browser](#browser) + [Agent](#agent) | Read a page, review the excerpt you want to share and ask follow-up questions on your phone with a local model. |
| [Notes](#notes) + [PDF](#pdf) | Capture a checklist or a sketch, export a document, then open the PDF to annotate it and share a copy. |
| [Files](#files) + [Files Wear OS](#files-wear-os) | Start the watch's FTP server and connect from the phone to move media over trusted Wi-Fi. |
| [Watch](#watch) + [Center Wear OS](#center-wear-os) | Install the receiver on your watch, pick a design and palette on your phone, and send the face to your wrist. |
| [Calendar](#calendar) + [Clock](#clock) + [Weather](#weather) | Plan a trip, compare the time at your destination and check the hourly forecast before leaving. |

## Explore the apps

Select an icon or name for a feature guide, setup tips, source and release notes. The project numbers match the [build menu](apps.json). **23 phone and tablet entries** and **3 watch entries** represent 25 projects because Watch has a companion on both devices.

[Start here](#start-here) · [Daily routines](#daily-routines) · [Files and writing](#files-and-writing) · [Communication and entertainment](#communication-and-entertainment) · [On your wrist](#on-your-wrist)

| [<img src="branding/generated/Colibry%20Center.png" width="76" alt="Center">](#center) | [<img src="branding/generated/Colibry%20Agent.png" width="76" alt="Agent">](#agent) | [<img src="branding/generated/Colibry%20Browser.png" width="76" alt="Browser">](#browser) | [<img src="branding/generated/Colibry%20Desktop.png" width="76" alt="Desktop">](#desktop) | [<img src="branding/generated/Colibry%20Dots.png" width="76" alt="Dots">](#dots) |
|:---:|:---:|:---:|:---:|:---:|
| [Center](#center) | [Agent](#agent) | [Browser](#browser) | [Desktop](#desktop) | [Dots](#dots) |
| [<img src="branding/generated/Colibry%20Calendar.png" width="76" alt="Calendar">](#calendar) | [<img src="branding/generated/Colibry%20Clock.png" width="76" alt="Clock">](#clock) | [<img src="branding/generated/Colibry%20Calculator.png" width="76" alt="Calculator">](#calculator) | [<img src="branding/generated/Colibry%20Weather.png" width="76" alt="Weather">](#weather) | [<img src="branding/generated/Colibry%20Health.png" width="76" alt="Health">](#health) |
| [Calendar](#calendar) | [Clock](#clock) | [Calculator](#calculator) | [Weather](#weather) | [Health](#health) |
| [<img src="branding/generated/Colibry%20Files.png" width="76" alt="Files">](#files) | [<img src="branding/generated/Colibry%20Notes.png" width="76" alt="Notes">](#notes) | [<img src="branding/generated/Colibry%20PDF.png" width="76" alt="PDF">](#pdf) | [<img src="branding/generated/Colibry%20Password%20Manager.png" width="76" alt="Password Manager">](#password-manager) | [<img src="branding/generated/Colibry%20Keyboard.png" width="76" alt="Keyboard">](#keyboard) |
| [Files](#files) | [Notes](#notes) | [PDF](#pdf) | [Password Manager](#password-manager) | [Keyboard](#keyboard) |
| [<img src="branding/generated/Colibry%20Phone.png" width="76" alt="Phone">](#phone) | [<img src="branding/generated/Island.png" width="76" alt="Island">](#island) | [<img src="branding/generated/Colibry%20Gallery.png" width="76" alt="Gallery">](#gallery) | [<img src="branding/generated/Colibry%20Player.png" width="76" alt="Player">](#player) | [<img src="branding/generated/Colibry%20Game%20Center.png" width="76" alt="Game Center">](#game-center) |
| [Phone](#phone) | [Island](#island) | [Gallery](#gallery) | [Player](#player) | [Game Center](#game-center) |

| [<img src="branding/generated/Colibry%20Coder.png" width="76" alt="Coder">](#coder) | [<img src="branding/generated/Colibry%20Watch.png" width="76" alt="Watch">](#watch) | [<img src="branding/generated/Colibry%20Center%20WearOS.png" width="76" alt="Center Wear OS">](#center-wear-os) | [<img src="branding/generated/Colibry%20Files%20WearOS.png" width="76" alt="Files Wear OS">](#files-wear-os) | [<img src="branding/generated/Colibry%20UI.png" width="76" alt="Colibry UI">](#ui) |
|:---:|:---:|:---:|:---:|:---:|
| [Coder](#coder) | [Watch](#watch) | [Center Wear OS](#center-wear-os) | [Files Wear OS](#files-wear-os) | [UI](#ui) |

## Installation

1. Open [GitHub Releases](https://github.com/DarkShadow1107/Colibry-Suite/releases), expand **Assets** and find the newest release containing the Center package for your device. A partial release may contain only a few updated apps.
2. Install the APK on the intended device. If Android asks, allow installs from the app opening the download. For subsequent installations through Center, grant that permission to Center itself.
3. Open Center and select **Check for updates**. Choose an app, read its notes and confirm the Android installer prompt. Center verifies the signed catalog and the downloaded APK.

| Device | First download | Check before installing |
|---|---|---|
| Android phone or tablet | `Colibry-Center-arm64-v8a.apk` | Android 8+ and an ARM64 Android installation. Individual apps can require a newer OS, extra storage or specific hardware. |
| Wear OS watch | `Colibry-Center-WearOS-armeabi-v7a.apk` | API 30+, support for the published ABI and a system package installer. See the [watch setup guide](Colibry%20Center%20WearOS/README.md). |
| Single app | Its device-specific APK from the same repository | Check the package, minimum OS and processor architecture. Phone and watch builds serve different devices. |

**Reading the catalog:** The bundled library can show projects before their first compatible beta. **No published beta yet** means installation is pending. Source and per-app notes can be newer than public downloads. Use the version offered by Center or the actual release assets to determine availability.

**Keeping data:** Update over the existing installation when the package and signer match. If migrating from an older package ID, restore items from Trash and export important data before removing the old app. Check the [compatibility table](RELEASE.md#android-compatibility) for platform requirements.

## Start here

### Center

**20 · Android 8+ · `com.colibry.center`**

Use Center as the phone and tablet library. Open it to see which apps are installed, what needs updating and which releases your device can run.

| Task | How it works |
|---|---|
| Find an app | Search the bundled library and open an entry to compare installed and available versions, download size and release notes. |
| Update several apps | **Update all** queues the work. Confirm each installation in Android. Center handles its own update last. |
| Manage downloads | Restrict downloads to Wi-Fi, retry interrupted work and clear cached APKs from Settings. Clearing downloads leaves installed apps in place. |
| Stay current | Enable daily checks and notifications, or check manually. A fresh catalog and new packages require a connection. |

<p><a href="docs/img/center/05-theme-panel.png"><img src="docs/img/center/05-theme-panel.png" alt="Center themes: Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon and Nothing Phone." width="100%"></a></p>
<p><strong>Available themes:</strong> Midnight Aurora · Emerald Abyss · Solar Flare · Cyberpunk Neon · Nothing Phone.</p>

[Center source](Colibry%20Center/) · [Release notes](Colibry%20Center/releases/) · [All apps ↑](#explore-the-apps)

### Agent

**22 · Android 12+ · ARM64 · `com.colibry.agent`**

Agent runs models on your phone. In **Models**, review the license and download just the pack you need. The project targets 8 GB RAM and 10 GB free internal storage for setup. For voice and vision, 12 GB RAM is recommended.

| Model pack | Download | Choose it for |
|---|---:|---|
| LFM 3 1.7B | 1.10 GB | Text conversations and questions about documents |
| LFM 3 Audio 2B | 1.27 GB | Speech, audio files and text |
| LFM 3 Omni 2B | 1.39 GB | Images, speech, text and [Browser page chat](#browser) |

| Workspace | What to try |
|---|---|
| Chat and Work | Compare CSV data, search project files or review a proposed calendar, message or share action before continuing. |
| Thinking | Open **Tools → Thinking** in regular text or Omni chat. Low, High and Max give the model progressively more time within its context window. The status shows task progress; the answer includes available source references. |
| Try a tool | Ask “What is 42 divided by 2?” with Calculator enabled, or “Search my project for invoice” in a project. Check the tool result alongside the answer. Network searches still require review. |
| Live | Use a speech-capable pack for voice conversations. Audio and Omni include their speech components. |
| Context & device | Choose a context size per model or leave it on Auto. The prompt, attachments, previous turns and reply share that space. On supported Snapdragon devices, compare CPU and Adreno performance. |

Installed models can answer offline. Model downloads and requests to outside services, such as a web search, need connectivity. Review generated answers and proposed actions before using them.

<p><a href="docs/img/agent/05-theme-panel.png"><img src="docs/img/agent/05-theme-panel.png" alt="Agent theme selections: Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon and Nothing Phone. Android keeps these FLAG_SECURE captures black." width="100%"></a></p>
<p><strong>Available themes:</strong> Midnight Aurora · Emerald Abyss · Solar Flare · Cyberpunk Neon · Nothing Phone. Android returns black captures for this protected screen; the secure flag was not bypassed.</p>

[Agent source and model guide](Colibry%20Agent/) · [Release notes](Colibry%20Agent/releases/) · [All apps ↑](#explore-the-apps)

### Browser

**16 · Android 8+ · `com.colibry.browser`**

Browser uses Mozilla GeckoView to render sites. Search open tabs by title or URL, switch between regular and private sessions, and choose Google, Bing or DuckDuckGo for address-bar searches.

| Area | Controls and behavior |
|---|---|
| Navigation | Save bookmarks and start-page shortcuts, find text on a page, request a desktop site and restore regular tabs. |
| Coder | Open a local website or component from [Coder](#coder) in a private GeckoView window. Inspect the console, reload or stop to return to the editor. |
| Privacy | Adjust tracker protection, HTTPS-only navigation, site restrictions and JavaScript. Private tabs skip remote search suggestions and page chat. |
| Downloads | Track progress, cancel a transfer or open the finished file. Files live in Browser's app-specific Downloads folder. A file explicitly saved in private mode remains on disk after the tab closes. |
| Ask Agent | On a regular HTTPS tab, tap the sparkle beside the address bar. Review the URL and excerpt, ask a question and expand the panel for longer replies. **Temporary chat** keeps the conversation in memory until the panel closes. |

For page chat, install Agent 0.72.0 or later with the same signing certificate, download **LFM 3 Omni 2B** and enable **Read a link** and **Browser-assisted reading** in Agent.

<p><a href="docs/img/browser/05-theme-panel.png"><img src="docs/img/browser/05-theme-panel.png" alt="Browser themes: Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon and Nothing Phone." width="100%"></a></p>
<p><strong>Available themes:</strong> Midnight Aurora · Emerald Abyss · Solar Flare · Cyberpunk Neon · Nothing Phone.</p>

[Browser source](Colibry%20Browser/) · [Release notes](Colibry%20Browser/releases/) · [All apps ↑](#explore-the-apps)

### Desktop

**13 · Android 14+ · `com.colibry.desktop`**

Use an external monitor as a workspace while the phone remains available for controls. First check whether Android lists the monitor as a separate presentation display. Some wireless receivers support mirroring only.

| Area | What to expect |
|---|---|
| Connection | Choose a supported wired or wireless display. Screen capture for casting requires explicit consent. |
| Launcher | Search by app or package name. Prefix matches appear first; press Enter to launch the first result. |
| Linux desktop | On ARM64, **Install Fedora** downloads the base system and Xfce. Allow at least 6 GB of free space. Start the session on the selected monitor. |
| Windows 11 ARM64 · experimental | [Tiny11 setup](Colibry%20Desktop/WINDOWS.md) offers the archived Core image or a custom ISO from Tiny11 Builder on Windows. Offline QEMU emulation is for disposable tests only. Allow 20–24 GB free. Android boot is unverified. |
| Interrupted setup | Choose **Download or resume Tiny11 Core** or import an identical local ISO. Desktop verifies the entire image before attaching it. Repair checks replacement tools and preserves the virtual disk. |
| Input and recovery | Use the phone as a touchpad to click, drag and scroll. Keyboard and mouse support depends on Android's input routing. Stop from the notification and export guest files before removing a runtime. |

<p><a href="docs/img/desktop/05-theme-panel.png"><img src="docs/img/desktop/05-theme-panel.png" alt="Desktop's fixed dark appearance across display setup, desktop choices, Windows setup, device guidance and recovery screens." width="100%"></a></p>
<p><strong>Appearance:</strong> one fixed dark palette; Desktop has no theme picker. The five screenshots show different app sections, not theme choices.</p>

[Desktop source](Colibry%20Desktop/) · [Display setup](Colibry%20Desktop/DESKTOP.md) · [Release notes](Colibry%20Desktop/releases/) · [All apps ↑](#explore-the-apps)

### Dots

**23 · Android 12+ · `com.colibry.dots`**

For passengers, **Start ride → Enable GPS speed** adds continuous travel cues. Point the top edge forward. Above **5 km/h**, dots flow opposite the direction of travel: at 10 km/h forward they move down, and when traveling right they move left. Fresh readings at or below 5 km/h settle the dots. Without a usable heading, Dots assumes forward travel. If speed is unavailable, the original motion sensors follow short movements of the phone.

**For passengers only. Never use while driving.** If you feel worse, stop the dots, put your phone down and look outside.

| Step | What to do |
|---|---|
| Preview | Compare still dots, a four-direction demo and live sensors without granting overlay access. Appearance starts with six groups of four dots. Change the group count, dots per group, strength, size, contrast, opacity and fading. |
| Start | Allow **Display over other apps** and **Ride controls** notifications. Confirm you are a passenger. Live motion sensing starts with the ride. |
| During a ride | Pause, resume, recenter or stop. The Quick Settings tile stops an active ride or opens the passenger check. Rides and pauses have no preset time limit. |
| Privacy and safety | Precise location is optional. Dots uses GPS during active rides and live previews, keeps readings in memory and saves no route. Locking the phone or severe heat suspends cues. Never use while driving. |

<p><a href="docs/img/dots/05-theme-panel.png"><img src="docs/img/dots/05-theme-panel.png" alt="Dots themes: Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon and Nothing Phone." width="100%"></a></p>
<p><strong>Available themes:</strong> Midnight Aurora · Emerald Abyss · Solar Flare · Cyberpunk Neon · Nothing Phone.</p>

[Dots guide and source](Colibry%20Dots/) · [Release notes](Colibry%20Dots/releases/) · [All apps ↑](#explore-the-apps)

## Daily routines

### Calendar

**01 · Android 8+ · `com.colibry.calendar`**

Use the month grid to choose a date, switch to the hourly timeline to find an opening and check the agenda for what comes next.

| Area | Features |
|---|---|
| Views | Day, week, month and agenda layouts cover everything from overlapping appointments to a list of upcoming events. |
| Event details | Record a title, description and location. Use colors and categories to distinguish work, family and personal plans. |
| Repetition | Choose daily, weekly, monthly, yearly or custom recurrence. Set a reminder ahead of the event and allow notifications for alerts. |
| At a glance | Show ISO week numbers in month view, switch to 24-hour time or add a home screen widget for upcoming events and tasks. |

<p><a href="docs/img/calendar/05-theme-panel.png"><img src="docs/img/calendar/05-theme-panel.png" alt="Calendar themes: Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon and Nothing Phone." width="100%"></a></p>
<p><strong>Available themes:</strong> Midnight Aurora · Emerald Abyss · Solar Flare · Cyberpunk Neon · Nothing Phone.</p>

[Calendar source](Colibry%20Calendar/) · [Release notes](Colibry%20Calendar/releases/) · [All apps ↑](#explore-the-apps)

### Clock

**03 · Android 8+ · `com.colibry.clock`**

Set a weekday wake-up schedule, check a colleague's local time or compare laps from a training session.

| Tool | Features |
|---|---|
| Alarms | Name an alarm, select repeat days and set snooze behavior. Check Android's alarm and notification settings if alerts are blocked. |
| World clock | Search cities and compare times across time zones with daylight-saving adjustments. Choose an analog or digital display. |
| Timer | Start a countdown and follow the circular progress indicator to see how much time remains. |
| Stopwatch | Record individual laps while the overall elapsed time continues. |

<p><a href="docs/img/clock/05-theme-panel.png"><img src="docs/img/clock/05-theme-panel.png" alt="Clock themes: Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon and Nothing Phone." width="100%"></a></p>
<p><strong>Available themes:</strong> Midnight Aurora · Emerald Abyss · Solar Flare · Cyberpunk Neon · Nothing Phone.</p>

[Clock source](Colibry%20Clock/) · [Release notes](Colibry%20Clock/releases/) · [All apps ↑](#explore-the-apps)

### Calculator

**02 · Android 8+ · `com.colibry.calculator`**

Preview an expression as you type, recall a value from memory and return to earlier calculations in saved history.

| Mode | Tools |
|---|---|
| Standard and scientific | Arithmetic, memory controls, trigonometry, logarithms and powers |
| Mathematics | Equation solving, function graphs, statistics, matrices and complex numbers |
| Programming | Number-base conversions and programmer calculations |
| Everyday calculators | Dates, age, loan payments, tips and BMI |
| Conversion | Convert units locally. Currency conversion fetches exchange rates online and caches recent results. Check the rate timestamp before relying on it. |

<p><a href="docs/img/calculator/05-theme-panel.png"><img src="docs/img/calculator/05-theme-panel.png" alt="Calculator themes: Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon and Nothing Phone." width="100%"></a></p>
<p><strong>Available themes:</strong> Midnight Aurora · Emerald Abyss · Solar Flare · Cyberpunk Neon · Nothing Phone.</p>

[Calculator source](Colibry%20Calculator/) · [Release notes](Colibry%20Calculator/releases/) · [All apps ↑](#explore-the-apps)

### Weather

**09 · Android 8+ · `com.colibry.weather`**

Save cities you visit regularly or use the device location. Compare the next few hours with the longer forecast before choosing when to head out.

| View | What it shows |
|---|---|
| Current conditions | Temperature, humidity, wind and UV index against an animated scene that reflects the weather |
| Forecast | Hourly changes, a precipitation chart and daily highs and lows |
| Local context | Air quality, weather warnings, a wind compass, sunrise and sunset times, and the moon phase |
| Home screen and offline use | Widgets show forecast information. When a refresh fails, the app labels the saved forecast. New data needs a connection. |

<p><a href="docs/img/weather/05-theme-panel.png"><img src="docs/img/weather/05-theme-panel.png" alt="Weather themes: Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon and Nothing Phone." width="100%"></a></p>
<p><strong>Available themes:</strong> Midnight Aurora · Emerald Abyss · Solar Flare · Cyberpunk Neon · Nothing Phone.</p>

[Weather source](Colibry%20Weather/) · [Release notes](Colibry%20Weather/releases/) · [All apps ↑](#explore-the-apps)

### Health

**19 · Android 8+ · `com.colibry.health`**

Review daily activity, record a workout and track habits in a local journal. The dashboard brings steps, distance, active minutes and goal streaks together.

| Area | What you can track |
|---|---|
| Activity | Compare step counts over 14 days. Record running, walking, cycling, strength, yoga or swimming sessions. Outdoor distance can use GPS with permission. |
| Wellness | Log sleep, weight, body measurements and cycles. Add heart-rate readings manually or use compatible hardware. Follow guided breathing patterns. |
| Nutrition | Record meals, water, calories and protein, carbohydrate and fat totals. |
| Health Connect | Open **You → Connect**, choose read permissions and sync. Steps, distance, active energy, exercise, sleep, heart rate and weight form a local history. Health refreshes while open. |
| History | Select **Browse Health Connect history** for source-labelled records, including hydration, blood glucose, oxygen saturation and nutrition. Additional categories are read on demand. Allow older history separately on supported devices. |
| Data control | Records stay on the device. Export or import JSON from the profile and keep backups private. Treat calculated scores and estimates as wellness information. |

If history is empty, check that your tracker writes to Health Connect and that Health has read access to the same categories. Return to **You** and sync again. Revoking a permission stops future reads; use **Delete all** to remove existing local entries. Manual exports contain sensitive health data.

<p><a href="docs/img/health/05-theme-panel.png"><img src="docs/img/health/05-theme-panel.png" alt="Health themes: Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon and Nothing Phone." width="100%"></a></p>
<p><strong>Available themes:</strong> Midnight Aurora · Emerald Abyss · Solar Flare · Cyberpunk Neon · Nothing Phone.</p>

[Health source](Colibry%20Health/) · [Release notes](Colibry%20Health/releases/) · [All apps ↑](#explore-the-apps)

## Files and writing

### Files

**04 · Android 8+ · `com.colibry.files`**

Start with a storage volume, a recent item or a category such as images, documents, archives or APKs. Breadcrumbs show the current location and keep navigation within the storage root.

| Area | Features and limits |
|---|---|
| Browse | Switch between list and grid, show hidden files, search, sort and mark frequent folders as favorites. The storage analyzer breaks usage down by category. |
| Organize | Select multiple items to copy, move, share or trash them. Compress files to ZIP or extract an archive into a folder. |
| Recover | Undo a deletion or restore items from Trash. Retention defaults to 30 days and is configurable. Restore anything important before uninstalling Files, which removes its private Trash. |
| Network | Save FTP or explicit FTPS profiles, browse remote folders and transfer files in either direction. Prefer FTPS, which verifies the server certificate. Plain FTP exposes both credentials and file contents on the network. |

<p><a href="docs/img/files/05-theme-panel.png"><img src="docs/img/files/05-theme-panel.png" alt="Files themes: Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon and Nothing Phone." width="100%"></a></p>
<p><strong>Available themes:</strong> Midnight Aurora · Emerald Abyss · Solar Flare · Cyberpunk Neon · Nothing Phone.</p>

[Files source](Colibry%20Files/) · [Release notes](Colibry%20Files/releases/) · [All apps ↑](#explore-the-apps)

### Notes

**06 · Android 8+ · `com.colibry.notes`**

Start a typed note, checklist or ink page from quick capture. Edits save locally, and the editor shows when saving finishes.

| Tool | What to try |
|---|---|
| Writing | Format text with Markdown, check word and character counts or turn a list of errands into checkable tasks. |
| Drawing | Write with a stylus or finger on plain, ruled, graph or dotted paper. Change pen and highlighter widths, erase strokes and undo changes. |
| Organization | Use folders for larger topics and labels across folders. Pin active notes, archive finished work or restore deleted notes from Trash. |
| Search | Search titles, body text, labels, tasks and attachment names. Put a phrase in quotes or filter for unfinished tasks. |
| Export | Choose a format that fits the next step: plain text or Markdown for editing, PDF for reading, and CSV or JSON for structured data. |

<p><a href="docs/img/notes/05-theme-panel.png"><img src="docs/img/notes/05-theme-panel.png" alt="Notes themes: Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon and Nothing Phone." width="100%"></a></p>
<p><strong>Available themes:</strong> Midnight Aurora · Emerald Abyss · Solar Flare · Cyberpunk Neon · Nothing Phone.</p>

[Notes source](Colibry%20Notes/) · [Release notes](Colibry%20Notes/releases/) · [All apps ↑](#explore-the-apps)

### PDF

**08 · Android 8+ · `com.colibry.pdf`**

Open a PDF from the Android file picker or another app. The reader uses Apache PDFBox for document rendering and editing.

| Task | Controls |
|---|---|
| Read | Return to recent files, zoom, navigate the document outline or tap the page indicator to jump to a page. |
| Search | Enter a phrase and tap the match counter for page numbers and excerpts. Select a result to go directly to it. Text search depends on the document containing extractable text. |
| Mark up | Highlight a passage, add text or notes and draw a handwritten signature. An ink signature is a visible mark on the page. |
| Finish | Rotate, add or delete pages. **Save a copy** to keep your edits and share the new file while retaining the original. |

<p><a href="docs/img/pdf/05-theme-panel.png"><img src="docs/img/pdf/05-theme-panel.png" alt="PDF themes: Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon and Nothing Phone." width="100%"></a></p>
<p><strong>Available themes:</strong> Midnight Aurora · Emerald Abyss · Solar Flare · Cyberpunk Neon · Nothing Phone.</p>

[PDF source](Colibry%20PDF/) · [Release notes](Colibry%20PDF/releases/) · [All apps ↑](#explore-the-apps)

### Password Manager

**12 · Android 8+ · `com.colibry.passwordmanager`**

Create a local vault with a master password. On first launch, deselect the sample data option to start with an empty vault.

| Area | How it works |
|---|---|
| Entries | Store logins, cards, identities and secure notes. Group entries into folders and use favorites or search to find them. |
| Passwords | Generate a new password for an account and review saved entries with the local password health tools. |
| Protection | Vault storage uses AES-256-GCM. Configure automatic locking and privacy masking. Copied secrets are scheduled for clipboard clearing after 30 seconds. |
| Recovery | The app keeps a previous encrypted vault locally. The backup screen currently offers guidance only. There is no cloud sync or account-based password reset. Keep the master password safe. |

<p><a href="docs/img/password-manager/05-theme-panel.png"><img src="docs/img/password-manager/05-theme-panel.png" alt="Password Manager theme selections: Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon and Nothing Phone. Android keeps these FLAG_SECURE captures black." width="100%"></a></p>
<p><strong>Available themes:</strong> Midnight Aurora · Emerald Abyss · Solar Flare · Cyberpunk Neon · Nothing Phone. Android returns black captures for this protected screen; the secure flag was not bypassed.</p>

[Password Manager source](Colibry%20Password%20Manager/) · [Release notes](Colibry%20Password%20Manager/releases/) · [All apps ↑](#explore-the-apps)

### Keyboard

**17 · Android 7+ · `com.colibry.keyboard`**

Enable Keyboard in Android's input-method settings, then select it as the active keyboard. The configuration app includes a preview; the keyboard itself runs as a native Android input method.

| Action | Gesture or setting |
|---|---|
| Change language | Hold **Space** to choose a language or keyboard. English and Romanian suggestions are computed locally. |
| Correct a word | Slide horizontally on **Space** to move the insertion point. Swipe left from **Backspace** to delete the previous word. |
| Reuse text | Enable clipboard capture if needed. History removes duplicates and keeps up to 500 entries. Consider what you copy before enabling it. |
| Adjust appearance | Try the layout and theme in the preview before returning to the app where you are typing. Ten themes are available: **Light Clean**, **Dark Clean**, **Ocean Blue**, **Forest Green**, **Sunset Orange**, **Midnight Purple**, **Coral Pink**, **Slate Gray**, **Neon Cyber** and **Paper White**. The panel shows five representative choices. |

<p><a href="docs/img/keyboard/05-theme-panel.png"><img src="docs/img/keyboard/05-theme-panel.png" alt="Keyboard theme previews: Light Clean, Dark Clean, Ocean Blue, Forest Green and Sunset Orange; five of the ten available themes." width="100%"></a></p>
<p><strong>Available themes:</strong> Light Clean · Dark Clean · Ocean Blue · Forest Green · Sunset Orange · Midnight Purple · Coral Pink · Slate Gray · Neon Cyber · Paper White.</p>

[Keyboard source](Colibry%20Keyboard/) · [Release notes](Colibry%20Keyboard/releases/) · [All apps ↑](#explore-the-apps)

## Communication and entertainment

### Phone

**10 · Android 7+ · `com.colibry.phone`**

Choose Phone as the default dialer for Android Telecom call handling. Grant contacts access to show names, photos and favorites.

| Area | Controls |
|---|---|
| Contacts and dialing | Edit contact details, swipe to call or message, return recent calls and assign speed dial to keys 2 through 9. |
| Incoming calls | Choose a full-screen or heads-up experience. The persistent answer/decline card requires overlay access. Android controls lock-screen alerts and Do Not Disturb. |
| In a call | Mute, switch audio routes, hold a call or open the keypad for automated menus. The proximity sensor turns the screen off at your ear. |
| After a call | Call back or write a quick message from the call summary. Interacting with the summary pauses its closing countdown. |

<p><a href="docs/img/phone/05-theme-panel.png"><img src="docs/img/phone/05-theme-panel.png" alt="Phone themes: Frosted Glass, One UI, Pixel, Material UI and Zenith." width="100%"></a></p>
<p><strong>Available themes:</strong> Frosted Glass · One UI · Pixel · Material UI · Zenith.</p>

[Phone source](Colibry%20Phone/) · [Release notes](Colibry%20Phone/releases/) · [All apps ↑](#explore-the-apps)

### Island

**14 · Android 8+ · `com.colibry.island`**

Island keeps a compact status capsule visible over other apps. Expand it to control an activity, then collapse it to return to the foreground app.

| Area | Features and setup |
|---|---|
| Live activities | Follow navigation, calls, timers, transfers and charging. Use media controls or read lyrics when the current player supplies them. |
| Notifications | Read alerts and reply from the capsule when the originating notification provides a reply action. |
| Permissions | Review the Android accessibility service and notification listener before enabling them. They provide access to sensitive on-screen events and notifications. Island works offline. |
| Appearance | Choose English, French, Spanish or the system language. Match capsule colors to a suite theme or customize borders and colors. Camera-cutout placement requires Android 11+ and a reported cutout. |

<p><a href="docs/img/island/05-theme-panel.png"><img src="docs/img/island/05-theme-panel.png" alt="Island themes: Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon and Nothing Phone." width="100%"></a></p>
<p><strong>Available themes:</strong> Midnight Aurora · Emerald Abyss · Solar Flare · Cyberpunk Neon · Nothing Phone.</p>

[Island source](Colibry%20Island/) · [Release notes](Colibry%20Island/releases/) · [All apps ↑](#explore-the-apps)

### Gallery

**05 · Android 8+ · `com.colibry.gallery`**

Find an image by album, date, name or path. Jump to a date on the timeline, compare shots in the full-screen viewer and mark favorites before editing.

| Area | What you can do |
|---|---|
| Library | Adjust thumbnail size, filter images, videos or GIFs, select several items and inspect the storage breakdown. Android media permissions determine what is visible. |
| Photo details | Inspect dimensions, camera, lens, shutter speed, ISO and aperture where recorded. Access to original location metadata requires separate permission. |
| Color and light | Inspect dominant colors and RGB/luminance histograms. Adjust highlights, shadows, contrast, saturation, temperature and tint. |
| Editing | Crop to a ratio, rotate, flip, apply a filter and compare edits with undo and redo. Full-resolution export runs in the background. |

<p><a href="docs/img/gallery/05-theme-panel.png"><img src="docs/img/gallery/05-theme-panel.png" alt="Gallery themes: Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon and Nothing Phone." width="100%"></a></p>
<p><strong>Available themes:</strong> Midnight Aurora · Emerald Abyss · Solar Flare · Cyberpunk Neon · Nothing Phone.</p>

[Gallery source](Colibry%20Gallery/) · [Release notes](Colibry%20Gallery/releases/) · [All apps ↑](#explore-the-apps)

### Player

**07 · Android 7+ · `com.colibry.player`**

Open a single track, select several videos or add a whole folder. Player uses `media_kit` and libmpv for playback. The project also has a [Windows guide](Colibry%20Player/WINDOWS.md).

| Area | Features |
|---|---|
| Library | Search, sort and drag items to reorder them. Choose whether the library persists between sessions. |
| Playback | Play local files or streams, select subtitle tracks, change speed, shuffle or loop and set a sleep timer. Remote streams and online lyrics need a connection. |
| Sound | Adjust the ten-band equalizer. Tap or drag the spectrum timeline to seek through a track. |
| Visualization | Choose bars, mirror, wave or dots and adjust smoothing and sensitivity. Video tracks can display their own playback surface. |

<p><a href="docs/img/player/05-theme-panel.png"><img src="docs/img/player/05-theme-panel.png" alt="Player themes: Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon and Nothing Phone." width="100%"></a></p>
<p><strong>Available themes:</strong> Midnight Aurora · Emerald Abyss · Solar Flare · Cyberpunk Neon · Nothing Phone.</p>

[Player source](Colibry%20Player/) · [Release notes](Colibry%20Player/releases/) · [All apps ↑](#explore-the-apps)

### Game Center

**11 · Android 7+ · `com.colibry.gamecenter`**

Choose from 11 offline games, including the collection originally bundled with Phone. Scores and progress stay on the device. No account is required.

| Pick a style | Games | How they play |
|---|---|---|
| Puzzles | Tetris, 2048, Minesweeper | Clear lines, combine tiles or use numbered clues to flag mines. |
| Two players | Noughts, Connect Four | Pass the phone between turns or play against the computer. |
| Memory | Memory Match, Simon Pulse | Match pairs on different board sizes or repeat a growing sequence. |
| Quick reactions | Reflex, Color Rush | Build combos by choosing the right targets and colors. |
| Arcade | Space Orbit, Flappy Jet | Steer through enemy waves or time taps to clear obstacles. |

<p><a href="docs/img/game-center/05-theme-panel.png"><img src="docs/img/game-center/05-theme-panel.png" alt="Game Center themes: Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon and Nothing Phone." width="100%"></a></p>
<p><strong>Available themes:</strong> Midnight Aurora · Emerald Abyss · Solar Flare · Cyberpunk Neon · Nothing Phone.</p>

[Game Center source](Colibry%20Game%20Center/) · [Release notes](Colibry%20Game%20Center/releases/) · [All apps ↑](#explore-the-apps)

## On your wrist

### Watch

**15 · Android 8+ phone companion · Wear OS 6 for Watch Face Push · `com.colibry.watch`**

Choose from **26 faces and five palettes** on the phone. Preview an analog dial, a large digital layout or an activity-focused design before sending it to the paired watch.

| Step | What happens |
|---|---|
| Pair | Install both companion apps. For Watch Face Push, open Watch on Wear OS 6 (API 36) and allow activation. Use version 0.96.1 or later on both devices for separate theme controls. |
| Personalize | **Face theme** saves a palette for the selected face. The app palette button changes the phone interface independently. Preview the always-on appearance before sending. |
| Transfer | Tap **Send to watch** or enable auto-send for face and color changes. The receiver checks the package and reports the result. The installed face runs independently of the phone. |
| Switch | Watch Face Push gives Watch one slot. Sending another face replaces that slot. If you switched providers or declined activation, select the Colibry face manually in the watch's face picker. |

<p><a href="docs/img/watch/05-theme-panel.png"><img src="docs/img/watch/05-theme-panel.png" alt="Watch app themes: Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon and Nothing Phone." width="100%"></a></p>
<p><strong>Phone app themes:</strong> Midnight Aurora · Emerald Abyss · Solar Flare · Cyberpunk Neon · Nothing Phone.</p>

[Watch source and face list](Colibry%20Watch/) · [Release notes](Colibry%20Watch/releases/) · [All apps ↑](#explore-the-apps)

### Center Wear OS

**21 · Wear OS API 30+ · `com.colibry.center.wear`**

Manage watch software directly on the watch. The watch catalog includes **Watch**, **Files** and **Center**. The round-screen cards show installed and available versions alongside download progress.

| Task | How it works |
|---|---|
| First install | Sideload the watch APK, allow installation from Center and confirm the watch has a system installer. |
| Updates | Check manually or enable daily notifications. Open an entry to review its notes. **Update all** handles one installed app at a time and updates Center last. |
| Downloads | Enable Wi-Fi-only downloads. Canceling installation leaves the verified package available for retry. A successful installation removes the download. |
| Settings | Clear cached files and select one of the five suite themes. The watch remembers its own choice. |

<p><a href="docs/img/center-wearos/05-theme-panel.png"><img src="docs/img/center-wearos/05-theme-panel.png" alt="Center Wear OS themes: Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon and Nothing Phone." width="100%"></a></p>
<p><strong>Available themes:</strong> Midnight Aurora · Emerald Abyss · Solar Flare · Cyberpunk Neon · Nothing Phone.</p>

[Center Wear OS source](Colibry%20Center%20WearOS/) · [Release notes](Colibry%20Center%20WearOS/releases/) · [All apps ↑](#explore-the-apps)

### Files Wear OS

**18 · Wear OS API 30+ · `com.colibry.files.wear`**

Browse watch storage, connect to another device or let a phone transfer files to the watch. The watch interface focuses on individual files. Batch operations and archive tools are available in [Files for Android](#files).

| Mode | What to do |
|---|---|
| Watch storage | Browse shared or removable storage, search inside a folder, check free space and long-press for actions. Declining all-files access limits local browsing to app folders. |
| FTP client | Enter a host, port and start folder or paste an FTP address. The watch remembers the address and username. It discards the password. |
| FTP server | Start the built-in server, connect one client from a trusted Wi-Fi network and stop it when the transfer finishes. Plain FTP sends credentials and files without encryption. |
| APKs | Select **APKs only**, verify the source, name and size, then choose **Install** or **Save to downloads**. Android asks for installation approval. Use Center for verified suite updates. |

<p><a href="docs/img/files-wearos/05-theme-panel.png"><img src="docs/img/files-wearos/05-theme-panel.png" alt="Files Wear OS themes: Midnight, Emerald, Solar, Cyberpunk and Nothing." width="100%"></a></p>
<p><strong>Available themes:</strong> Midnight · Emerald · Solar · Cyberpunk · Nothing.</p>

[Files Wear OS source](Colibry%20Files%20WearOS/) · [Release notes](Colibry%20Files%20WearOS/releases/) · [All apps ↑](#explore-the-apps)

## Programming

### Coder

**24 · Android 12+ · ARM64 · `com.colibry.coder`**

Coder is an offline IDE for small projects. Select **Run** for a program or **Preview** for a web target. Try **Field guide** to run SQL, process the results with Python and display them on an interactive website. The editor and local tools require a recent Android System WebView. Android runtime compatibility is pending device testing.

| Area | Features and limits |
|---|---|
| Workspace | Pin and sort projects, search starters or import a folder or ZIP. Filter nested files, edit in focus mode, search across files and review generated files before saving them. |
| Programs | Terminal shows progress, compiler timings, linked diagnostics and copyable results. Adjust text size, pause scrolling or rerun the snapshot with new input on supported runtimes. |
| Web | HTML, CSS, JavaScript, TypeScript and React require [Colibry Browser](#browser) 0.98.0+105 or newer with a matching signature. Next.js pages and NestJS GET controllers have limited client previews without a Node server. |
| Replace a file | Tap **Select all → Paste**, or **Delete** to clear the selection. Undo restores the previous text. Binary files are read-only. |
| C++ input | Add `data/input.txt` at the project root and open `std::ifstream input("data/input.txt");` with `<fstream>`. Each run starts from a fresh snapshot. Terminal input is separate from project files. |
| Data | Run Python with sibling imports or inspect SQLite results in a grid. Chain targets in `.colibry/project.json`. |
| Experimental tools | Coder's local tools for C, C++, Java, Kotlin, C#/.NET, Go, Rust, Elixir, Dart and Flutter depend on WebView features and available memory. See the compatibility notes for each runner. |

<p><a href="docs/img/coder/05-theme-panel.png"><img src="docs/img/coder/05-theme-panel.png" alt="Coder themes: Midnight, Emerald, Solar, Neon and Nothing." width="100%"></a></p>
<p><strong>Available themes:</strong> Midnight · Emerald · Solar · Neon · Nothing. The editor and runner share these five palettes.</p>

[Coder guide and source](Colibry%20Coder/) · [Release notes](Colibry%20Coder/releases/) · [Roadmap](Colibry%20Coder/PLAN.md) · [All apps ↑](#explore-the-apps)

## Archive

These two earlier projects remain available for reference. They are excluded from Center and the 24-app build menu.

[<img src="branding/generated/Colibry%20Audio.png" width="60" alt="Audio">](#audio) [<img src="branding/generated/Colibry%20Converter.png" width="60" alt="Converter">](#converter)

### Audio

[Colibry Audio](deprecated/Colibry%20Audio/) explored system-wide audio processing on Android. For playback controls inside the current suite, see [Player](#player).

| Area | Archived functionality |
|---|---|
| Equalizer | Ten frequency bands from 32 Hz to 16 kHz, with gain adjustable from −12 dB to +12 dB |
| Effects | Listening presets, bass boost, virtualization, loudness and reverb using Android audio effects and native processing |

### Converter

[Colibry Converter](deprecated/Colibry%20Converter/) converted supported video and playlist links into audio files. Only download or convert material you have the right to use.

| Area | Archived functionality |
|---|---|
| Selection | Inspect tracks from a supported link, choose an output format and review local conversion history. |
| Compatibility | Available formats depend on device codecs and bundled encoders. Changes to outside services may prevent retrieval. |

[All apps ↑](#explore-the-apps)

## Development

The [suite overview](SUITE.md) covers 15 Flutter projects and ten native Android projects. Several Flutter apps also use Kotlin for platform features, including Browser's GeckoView integration and Keyboard's input method.

| Repository area | Purpose |
|---|---|
| [`apps.json`](apps.json) | Stable project numbers for the build menu, Android package IDs, device targets and catalog descriptions |
| Each app's `releases/` folder | Independent version names, version codes and user-facing changes. For example, see [Dots 0.4.0+4](Colibry%20Dots/releases/0.4.0+4.md). |
| [`packages/zenith_ui`](packages/zenith_ui/) | Shared Flutter components, themes and typography |
| [`packages/center_android`](packages/center_android/) | Android catalog and installation code used by both Center clients |
| [`branding/`](branding/) | Launcher artwork, the icon generator and an [offline gallery](branding/index.html) to open locally |
| [`test-tools/`](test-tools/) | Repository checks, release script tests and device utilities |

Use PowerShell 7.2+, JDK 17+, Android SDK 36 and the [pinned Flutter SDK](.fvmrc) for Flutter projects. See [RELEASE.md](RELEASE.md) for signing, native dependencies, supported ABIs and publication.

```powershell
# Preview the selection without compiling or publishing.
./build_all.ps1 -Selection '20,23' -LocalOnly -ValidateOnly

# Local diagnostic build of Android Center and Dots.
./build_all.ps1 -Selection '20,23' -LocalOnly -AllowDebugSigning
```

**Keep `-LocalOnly` for local work.** A successful signed build with default publication settings publishes a public beta.

### Design and credits

The [design guide](DESIGN_LANGUAGE.md) covers Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon and Nothing Phone. Shared Flutter components live in [`packages/zenith_ui`](packages/zenith_ui/). The [branding guide](branding/README.md) explains how to regenerate the launcher artwork and offline HTML gallery.

### UI

<img src="Colibry%20UI/icon.png" width="72" alt="Colibry UI">

**25 · Android 12+ · `com.colibry.ui`**

Colibry UI is an optional home launcher with a separate **Personalize** app-drawer entry. Search and pin installed apps, choose a three-to-six-column grid, select one of five Colibry themes, change icon masks and apply a photo to Home or the lock wallpaper through Android. Its settings include lock-screen and Quick Settings previews plus supported Android controls; the previews do not replace system surfaces or toggle device settings. Its optional dimmed clock is a screensaver, not a manufacturer always-on display. Android keeps control of the secure lock screen, system Settings and other protected surfaces.

<p><a href="docs/img/ui/05-theme-panel.png"><img src="docs/img/ui/05-theme-panel.png" alt="Colibry UI themes: Midnight Aurora, Emerald Abyss, Solar Flare, Cyberpunk Neon and Nothing Phone." width="100%"></a></p>
<p><strong>Available themes:</strong> Midnight Aurora · Emerald Abyss · Solar Flare · Cyberpunk Neon · Nothing Phone.</p>

[Launcher guide and source](Colibry%20UI/) · [Release notes](Colibry%20UI/releases/) · [Design plan](Colibry%20UI/PLAN.md) · [All apps ↑](#explore-the-apps)

Thanks to the Flutter and Android communities, Lucide for icons and the designers of [Outfit](packages/zenith_ui/assets/fonts/OFL.txt).

## Screenshot gallery

These captures use the installed prebuilt APKs: phone and tablet screens were taken on the Pixel 7 Pro Android 15 (API 35) emulator, and watch screens on the Wear OS API 33 emulator. No app build was run for the captures. Click an image to open it full-size. Agent and Password Manager protect their windows with `FLAG_SECURE`, so Android returns black screenshots; the protection was not bypassed.

### App overviews

<table>
<tbody>
<tr>
<td><a href="docs/img/calendar/01-overview.png"><img src="docs/img/calendar/01-overview.png" alt="Calendar: Month view for December 2026, with Today navigation, an event summary and a quick Add event action." width="170"></a><p><strong>Calendar.</strong><br>Month view for December 2026, with Today navigation, an event summary and a quick Add event action.</p></td>
<td><a href="docs/img/calculator/01-overview.png"><img src="docs/img/calculator/01-overview.png" alt="Calculator: Standard calculator with memory controls, calculation history access and the numeric keypad." width="170"></a><p><strong>Calculator.</strong><br>Standard calculator with memory controls, calculation history access and the numeric keypad.</p></td>
<td><a href="docs/img/clock/01-overview.png"><img src="docs/img/clock/01-overview.png" alt="Clock: Analog and digital time display with date, time-zone details and tabs for alarms, stopwatch, timer and world clock." width="170"></a><p><strong>Clock.</strong><br>Analog and digital time display with date, time-zone details and tabs for alarms, stopwatch, timer and world clock.</p></td>
</tr>
<tr>
<td><a href="docs/img/files/01-overview.png"><img src="docs/img/files/01-overview.png" alt="Files: Quick Access with shortcuts to Downloads, Camera, Music and Documents, plus the recent-files area." width="170"></a><p><strong>Files.</strong><br>Quick Access with shortcuts to Downloads, Camera, Music and Documents, plus the recent-files area.</p></td>
<td><a href="docs/img/gallery/01-overview.png"><img src="docs/img/gallery/01-overview.png" alt="Gallery: Media library with category filters, search, sort and layout controls, storage summary and thumbnail grid." width="170"></a><p><strong>Gallery.</strong><br>Media library with category filters, search, sort and layout controls, storage summary and thumbnail grid.</p></td>
<td><a href="docs/img/notes/01-overview.png"><img src="docs/img/notes/01-overview.png" alt="Notes: Notebook home with search, one-tap typed, ink and checklist capture, and note organization tabs." width="170"></a><p><strong>Notes.</strong><br>Notebook home with search, one-tap typed, ink and checklist capture, and note organization tabs.</p></td>
</tr>
<tr>
<td><a href="docs/img/player/01-overview.png"><img src="docs/img/player/01-overview.png" alt="Player: Empty tracks library with search, add and playback controls, plus library navigation across the bottom." width="170"></a><p><strong>Player.</strong><br>Empty tracks library with search, add and playback controls, plus library navigation across the bottom.</p></td>
<td><a href="docs/img/pdf/01-overview.png"><img src="docs/img/pdf/01-overview.png" alt="PDF: Empty reader home with the Choose PDF action and a summary of local reading and annotation tools." width="170"></a><p><strong>PDF.</strong><br>Empty reader home with the Choose PDF action and a summary of local reading and annotation tools.</p></td>
<td><a href="docs/img/weather/01-overview.png"><img src="docs/img/weather/01-overview.png" alt="Weather: Overcast conditions with hourly temperatures, precipitation chart and the start of the seven-day forecast; the sample location is shown as Unknown." width="170"></a><p><strong>Weather.</strong><br>Overcast conditions with hourly temperatures, precipitation chart and the start of the seven-day forecast; the sample location is shown as Unknown.</p></td>
</tr>
<tr>
<td><a href="docs/img/phone/01-overview.png"><img src="docs/img/phone/01-overview.png" alt="Phone: Favorites view before contacts are added, with the default-dialer setup callout visible at the bottom." width="170"></a><p><strong>Phone.</strong><br>Favorites view before contacts are added, with the default-dialer setup callout visible at the bottom.</p></td>
<td><a href="docs/img/game-center/01-overview.png"><img src="docs/img/game-center/01-overview.png" alt="Game Center: Offline arcade home with a daily Minesweeper pick, category filters and game cards including Tetris, Noughts and Memory Match." width="170"></a><p><strong>Game Center.</strong><br>Offline arcade home with a daily Minesweeper pick, category filters and game cards including Tetris, Noughts and Memory Match.</p></td>
<td><a href="docs/img/password-manager/01-overview.png"><img src="docs/img/password-manager/01-overview.png" alt="Password Manager: Android returns a black capture because the vault window is protected with FLAG_SECURE. Protected content is not shown and the security flag was not bypassed." width="170"></a><p><strong>Password Manager.</strong><br>Android returns a black capture because the vault window is protected with FLAG_SECURE. Protected content is not shown and the security flag was not bypassed.</p></td>
</tr>
<tr>
<td><a href="docs/img/desktop/01-overview.png"><img src="docs/img/desktop/01-overview.png" alt="Desktop: Linux workspace setup showing display selection and the available ARM64 desktop distributions." width="170"></a><p><strong>Desktop.</strong><br>Linux workspace setup showing display selection and the available ARM64 desktop distributions.</p></td>
<td><a href="docs/img/island/01-overview.png"><img src="docs/img/island/01-overview.png" alt="Island: First-run permission guide for overlay, notification access and optional background operation." width="170"></a><p><strong>Island.</strong><br>First-run permission guide for overlay, notification access and optional background operation.</p></td>
<td><a href="docs/img/watch/01-overview.png"><img src="docs/img/watch/01-overview.png" alt="Watch: Phone companion preview for the Paper Blocks face, with theme selection, face cards and the watch connection status." width="170"></a><p><strong>Watch.</strong><br>Phone companion preview for the Paper Blocks face, with theme selection, face cards and the watch connection status.</p></td>
</tr>
<tr>
<td><a href="docs/img/browser/01-overview.png"><img src="docs/img/browser/01-overview.png" alt="Browser: Browser start page with the address bar, enhanced tracking-protection summary and navigation controls." width="170"></a><p><strong>Browser.</strong><br>Browser start page with the address bar, enhanced tracking-protection summary and navigation controls.</p></td>
<td><a href="docs/img/keyboard/01-overview.png"><img src="docs/img/keyboard/01-overview.png" alt="Keyboard: Keyboard control center with Android setup steps and the live layout preview below." width="170"></a><p><strong>Keyboard.</strong><br>Keyboard control center with Android setup steps and the live layout preview below.</p></td>
<td><a href="docs/img/files-wearos/01-overview.png"><img src="docs/img/files-wearos/01-overview.png" alt="Files Wear OS: Round-screen watch home with Connect to FTP, Downloads and Watch storage actions." width="170"></a><p><strong>Files Wear OS.</strong><br>Round-screen watch home with Connect to FTP, Downloads and Watch storage actions.</p></td>
</tr>
<tr>
<td><a href="docs/img/health/01-overview.png"><img src="docs/img/health/01-overview.png" alt="Health: Private first-run profile and daily-goal setup before tracking starts; no personal values are entered." width="170"></a><p><strong>Health.</strong><br>Private first-run profile and daily-goal setup before tracking starts; no personal values are entered.</p></td>
<td><a href="docs/img/center/01-overview.png"><img src="docs/img/center/01-overview.png" alt="Center: Phone app library with update status, manual check action, search and installed-app cards." width="170"></a><p><strong>Center.</strong><br>Phone app library with update status, manual check action, search and installed-app cards.</p></td>
<td><a href="docs/img/center-wearos/01-overview.png"><img src="docs/img/center-wearos/01-overview.png" alt="Center Wear OS: Round-screen update status and Check for updates action above the Watch apps section; the notification prompt has been dismissed." width="170"></a><p><strong>Center Wear OS.</strong><br>Round-screen update status and Check for updates action above the Watch apps section; the notification prompt has been dismissed.</p></td>
</tr>
<tr>
<td><a href="docs/img/agent/01-overview.png"><img src="docs/img/agent/01-overview.png" alt="Agent: Android returns a black capture because Agent&#x27;s window is protected with FLAG_SECURE. The secure-screen behavior is documented without bypassing it." width="170"></a><p><strong>Agent.</strong><br>Android returns a black capture because Agent&#x27;s window is protected with FLAG_SECURE. The secure-screen behavior is documented without bypassing it.</p></td>
<td><a href="docs/img/dots/01-overview.png"><img src="docs/img/dots/01-overview.png" alt="Dots: Motion-cue home screen with the passenger-only warning, ride and preview actions, and motion-strength controls." width="170"></a><p><strong>Dots.</strong><br>Motion-cue home screen with the passenger-only warning, ride and preview actions, and motion-strength controls.</p></td>
</tr>
</tbody>
</table>

### Coder guided tour

<table>
<tbody>
<tr>
<td><a href="docs/img/coder/01-project-library.png"><img src="docs/img/coder/01-project-library.png" alt="Coder · project library: Search, sort and pin local projects, or start a project and import a folder or ZIP." width="170"></a><p><strong>Coder · project library.</strong><br>Search, sort and pin local projects, or start a project and import a folder or ZIP.</p></td>
<td><a href="docs/img/coder/02-starter-catalog.png"><img src="docs/img/coder/02-starter-catalog.png" alt="Coder · starter catalog: Searchable starter list filtered to local program languages." width="170"></a><p><strong>Coder · starter catalog.</strong><br>Searchable starter list filtered to local program languages.</p></td>
<td><a href="docs/img/coder/03-project-setup.png"><img src="docs/img/coder/03-project-setup.png" alt="Coder · project setup: New C++ project setup with a name and Create action." width="170"></a><p><strong>Coder · project setup.</strong><br>New C++ project setup with a name and Create action.</p></td>
</tr>
<tr>
<td><a href="docs/img/coder/04-cpp-editor.png"><img src="docs/img/coder/04-cpp-editor.png" alt="Coder · C++ editor: Source editor with a starter program, selected run target and visible run action." width="170"></a><p><strong>Coder · C++ editor.</strong><br>Source editor with a starter program, selected run target and visible run action.</p></td>
<td><a href="docs/img/coder/05-file-explorer.png"><img src="docs/img/coder/05-file-explorer.png" alt="Coder · file explorer: Project tree for switching between source files." width="170"></a><p><strong>Coder · file explorer.</strong><br>Project tree for switching between source files.</p></td>
<td><a href="docs/img/coder/06-run-options.png"><img src="docs/img/coder/06-run-options.png" alt="Coder · run options: C++ language-standard and standard-input controls." width="170"></a><p><strong>Coder · run options.</strong><br>C++ language-standard and standard-input controls.</p></td>
</tr>
<tr>
<td><a href="docs/img/coder/07-terminal-success.png"><img src="docs/img/coder/07-terminal-success.png" alt="Coder · terminal result: Completed local run with output, timing and a successful exit code." width="170"></a><p><strong>Coder · terminal result.</strong><br>Completed local run with output, timing and a successful exit code.</p></td>
<td><a href="docs/img/coder/08-settings.png"><img src="docs/img/coder/08-settings.png" alt="Coder · editor settings: Theme, editor size, wrapping and offline-tool settings." width="170"></a><p><strong>Coder · editor settings.</strong><br>Theme, editor size, wrapping and offline-tool settings.</p></td>
<td><a href="docs/img/coder/09-web-editor.png"><img src="docs/img/coder/09-web-editor.png" alt="Coder · web project: Local HTML project open in the editor with the Preview action." width="170"></a><p><strong>Coder · web project.</strong><br>Local HTML project open in the editor with the Preview action.</p></td>
</tr>
<tr>
<td><a href="docs/img/coder/10-browser-handoff.png"><img src="docs/img/coder/10-browser-handoff.png" alt="Coder · Browser handoff: Expected install guidance when the matching Colibry Browser companion is not installed." width="170"></a><p><strong>Coder · Browser handoff.</strong><br>Expected install guidance when the matching Colibry Browser companion is not installed.</p></td>
</tr>
</tbody>
</table>

### UI guided tour

<table>
<tbody>
<tr>
<td><a href="docs/img/ui/01-home.png"><img src="docs/img/ui/01-home.png" alt="UI · home: Launcher setup, wallpaper, pinned-app and screensaver cards." width="170"></a><p><strong>UI · home.</strong><br>Launcher setup, wallpaper, pinned-app and screensaver cards.</p></td>
<td><a href="docs/img/ui/02-app-drawer.png"><img src="docs/img/ui/02-app-drawer.png" alt="UI · app drawer: Searchable app list with pin controls and a separate Personalize entry." width="170"></a><p><strong>UI · app drawer.</strong><br>Searchable app list with pin controls and a separate Personalize entry.</p></td>
<td><a href="docs/img/ui/03-settings.png"><img src="docs/img/ui/03-settings.png" alt="UI · settings: Home role, appearance, icons, wallpaper and screensaver actions." width="170"></a><p><strong>UI · settings.</strong><br>Home role, appearance, icons, wallpaper and screensaver actions.</p></td>
</tr>
<tr>
<td><a href="docs/img/ui/04-appearance.png"><img src="docs/img/ui/04-appearance.png" alt="UI · appearance: Five palettes, display modes and home-grid column controls." width="170"></a><p><strong>UI · appearance.</strong><br>Five palettes, display modes and home-grid column controls.</p></td>
<td><a href="docs/img/ui/05-icons-and-labels.png"><img src="docs/img/ui/05-icons-and-labels.png" alt="UI · icons and labels: Launcher icon-mask and app-label controls." width="170"></a><p><strong>UI · icons and labels.</strong><br>Launcher icon-mask and app-label controls.</p></td>
<td><a href="docs/img/ui/06-android-screensaver-settings.png"><img src="docs/img/ui/06-android-screensaver-settings.png" alt="UI · Android screensaver settings: Android-owned screensaver settings with the optional Colibry UI clock." width="170"></a><p><strong>UI · Android screensaver settings.</strong><br>Android-owned screensaver settings with the optional Colibry UI clock.</p></td>
</tr>
<tr>
<td><a href="docs/img/ui/07-android-home-role-prompt.png"><img src="docs/img/ui/07-android-home-role-prompt.png" alt="UI · Android Home-role prompt: System confirmation for changing the default launcher; the choice was not confirmed." width="170"></a><p><strong>UI · Android Home-role prompt.</strong><br>System confirmation for changing the default launcher; the choice was not confirmed.</p></td>
</tr>
</tbody>
</table>

## License

Colibry Suite uses a [custom license](LICENSE). Review its terms before redistributing the apps or artwork.
