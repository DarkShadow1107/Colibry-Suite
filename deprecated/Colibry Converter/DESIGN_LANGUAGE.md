# Zenith Design Language

> A reusable design system extracted from **Zenith Audio** — a glassmorphic, dark-mode, neon-accented audio app for Android. This document is the single source of truth for applying the same visual language to a media player (or any other audio-related app).

---

## 1. Design Philosophy

Zenith is **dark, glass, and neon**. The look is engineered around three pillars:

1. **Frosted glass** — every surface is a translucent layer that lets the background bleed through. Borders are hairline, fills are 5-15% white over the base.
2. **Neon accents** — saturated, glowing colors (cyan, purple, pink, green, orange) sit on top of the dark base. Each theme defines exactly three accent colors that work in concert.
3. **Soft motion** — every element fades and slides into place with `flutter_animate`. No hard cuts.

The aesthetic is engineered to feel **premium, focused, and ambient** — the app is meant to be looked at while music plays, not interacted with constantly.

---

## 2. Color System

### 2.1 Base Palette (always dark)

| Token | Hex | Usage |
|---|---|---|
| `background` | `#07050E` | App root background |
| `backgroundCard` | `#100D1F` | Glass card base fill |
| `glassWhite` | `#10FFFFFF` | 6% white — primary glass overlay |
| `glassWhiteSelected` | `#1EFFFFFF` | 12% white — selected/hover glass |
| `glassBorder` | `#1AFFFFFF` | 10% white — hairline borders |
| `glassBorderFocused` | `#40FFFFFF` | 25% white — focus / pressed state |
| `glassShadow` | `#33000000` | 20% black — drop shadow under glass |
| `textPrimary` | `#FFFFFF` | Headings, primary text |
| `textSecondary` | `#B3FFFFFF` | 70% white — labels, descriptions |
| `textMuted` | `#66FFFFFF` | 40% white — hints, footer, disabled |

**Rule:** Never use a fully opaque light surface. Even "solid" cards must have a translucent overlay so the background gradient is visible.

### 2.2 Universal Accents

These are the project's signature colors. Use them across the app for the slider color picker, status indicators, and cross-theme elements:

```
#00E5FF   cyan      — info, primary action accent
#8A2BE2   purple    — brand, secondary action accent
#FF2E93   pink      — destructive, love/record
#1E88E5   blue      — links, neutral
#00FF88   mint      — success, online
#FFA500   orange    — warning
#FFFF00   yellow    — attention
#00FFE0   aqua      — variant of cyan
#FF007F   hot pink  — variant of pink
#80FF00   lime      — variant of green
#00A86B   emerald   — variant of green
#D43F00   burnt     — variant of orange
#FFCC00   gold      — variant of yellow
```

### 2.3 Themes

Every accent that touches the UI is driven by the **active theme**. A theme is five colors:

```dart
class ZenithThemeColors {
  Color background;     // canvas behind glass
  Color backgroundCard; // base of glass card
  Color primary;        // dominant accent (slider tracks, buttons)
  Color secondary;      // active/selected (preset names, checkmarks)
  Color tertiary;       // tertiary accent (3rd knob color, hints)
}
```

#### Built-in themes

| Name | Primary | Secondary | Tertiary | Vibe |
|---|---|---|---|---|
| **Midnight Aurora** (default) | `#8A2BE2` purple | `#00FFE0` aqua | `#FF2E93` pink | neon city night |
| **Emerald Abyss** | `#00A86B` emerald | `#00FF88` mint | `#80FF00` lime | deep jungle |
| **Solar Flare** | `#D43F00` burnt orange | `#FFA500` orange | `#FFCC00` gold | sunset on metal |
| **Cyberpunk Neon** | `#FF007F` hot pink | `#00FFE0` aqua | `#FFFF00` yellow | vaporwave |

**Rule for new themes:**
- `background` and `backgroundCard` must be **very dark** (luminance < 15%). The contrast is what makes the accents pop.
- All three accents must be **saturated and bright** (luminance > 50%). Pastels do not work — they get washed out by the glass overlay.
- The three accents must be **visually distinct in hue** (ideally 90-120° apart on the color wheel) so the three-knob and three-swatch UI never feels muddy.

---

## 3. Typography

| Style | Use case | Size | Weight | Letter spacing |
|---|---|---|---|---|
| `titleSmall` | Modal titles, section heads | 16 | 600 (semi-bold) | 1.0-1.2 (tracked) |
| `bodyLarge` | Big numbers (time, percentage) | 18 | 500 | 0 |
| `bodyMedium` | List items, button text | 14 | 400 | 0 |
| `bodySmall` | Helper text, hints | 12 | 400 | 0 |
| `labelSmall` | Section labels (always UPPERCASE) | 11 | 600 | 1.0 |

**Rules:**
- All section labels are **UPPERCASE with 1.0-1.2 letter-spacing**. They sit in `textSecondary` color.
- Numbers (volume %, dB values) are always **bold** and use the theme's `secondary` color when active, `textMuted` when disabled.
- Never use italics. Never use underlined text. Both feel out of place in the glass aesthetic.

---

## 4. Iconography

- Use **Lucide icons** (`package:lucide_icons`) exclusively.
- Default icon size in the app: **18-20 px** for nav and toolbars, **14-16 px** for inline / dense contexts.
- Default icon color: theme's `secondary` for active, `textMuted` for inactive, `textPrimary` for important standalone icons.
- For "delete / destructive" actions use `LucideIcons.x` (not a trash can) — the X feels softer and matches the glass language.
- For "selected / current" use `LucideIcons.check`.

Common icon set used:
```
chevronDown    preset / theme / settings openers
plus           add (preset, custom)
x              close / delete
shield         privacy
palette        theme
check          selected
settings       settings cog (used in top-right)
```

---

## 5. Components

### 5.1 Glass Card

The base container. Every screen, modal, and grouped widget is wrapped in one.

```dart
Container(
  decoration: BoxDecoration(
    color: GlassColors.glassWhite,                    // 6% white
    borderRadius: BorderRadius.circular(20),
    border: Border.all(color: GlassColors.glassBorder, width: 0.5),
    boxShadow: [
      BoxShadow(color: GlassColors.glassShadow, blurRadius: 20, offset: Offset(0, 4)),
    ],
  ),
  padding: EdgeInsets.all(20),
  child: ...,
)
```

- **Radius:** 20 for cards, 12 for inline blocks, 24 for the top of a bottom sheet
- **Padding:** 20-24 inside cards, 12-16 inside tight blocks
- **Border:** always 0.5-1.0 px hairline, `glassBorder`
- **Shadow:** optional, 20 px blur, 4 px y-offset, 20% black

### 5.2 Bottom Sheet Modal

Used for all selection-style interactions (preset list, theme picker, privacy policy).

```
┌─────────────────────────────┐
│           ───               │  ← 36×4 px grab handle, white24, centered
│                             │
│  [icon]  TITLE              │  ← titleSmall, theme.secondary, tracked
│                             │
│  ─────────────────────      │  (optional hairline divider)
│                             │
│  ▢  Row item 1              │
│  ▣  Row item 2  ✓           │  ← active row gets theme.primary border
│  ▢  Row item 3              │
│  ...                        │
│                             │
│       [   CLOSE   ]         │  (optional full-width button at bottom)
└─────────────────────────────┘
```

- **Max height:** 60-75% of screen height
- **Background:** theme's `backgroundCard` (not glassWhite — full opacity so content is readable)
- **Top corners:** 24 px radius
- **List rows:** 3 px vertical margin, 12 px row padding, 12 px corner radius
- **Active row:** background `t.primary` at 18% alpha, border `t.primary` at 1.2 px, label color `t.secondary`, weight bold, optional check icon on the right

### 5.3 Slider

There are two slider styles in the app:

#### Vertical EQ slider (primary interaction)
- Track width: 4 px
- Active track: `t.secondary` (or custom slider color, or rainbow gradient)
- Thumb: 16 px circle, white core, with a 1.5 px `glassBorder` ring
- Range: -12 dB to +12 dB (mapped to 0.0-1.0 in the model)
- Zero line: faint `glassBorder` horizontal line at 50% height

#### Horizontal Effect Knob slider
- Track height: 3 px
- Active track: theme `primary` / `secondary` / `tertiary` depending on the knob
- Thumb: 6 px radius circle, `textPrimary`
- Min: 0, Max: 1
- Label above: `labelSmall` style, 9 px font, `textSecondary`
- Value below: bold `bodySmall`, in the active color

#### Master volume slider
- Track width: 4 px (slightly thicker than effect knobs)
- Active track: theme `secondary`
- Thumb: same as effect knobs
- Percentage label at the right: 36 px wide, bold `bodySmall`

### 5.4 EQ Curve Graph

A custom-painted widget (`CustomPaint`) that sits directly above the band sliders and visualises the EQ shape as a smooth curve.

- Height: 60 px
- Background: same glass treatment as other cards
- Reference lines: 0 dB (center, 50% alpha `glassBorder`), ±6 dB (25% alpha `glassBorder`)
- Curve: Catmull-Rom spline through the 10 band points, smoothed to cubic Bezier
- Stroke: 2.5 px, round caps and joins, theme `secondary` color
- Fill: linear gradient from `t.secondary @ 35%` at the top to `t.secondary @ 0%` at the bottom
- Dots: 3 px filled circles in `t.secondary` at every band position, with a 1.5 px white ring stroke

### 5.5 Effect Knob

The 6 effect knobs are arranged in **2 rows of 3**. Each knob is a 3-line stack:

```
   BASS BOOST         ← label, labelSmall 9px, textSecondary
   ━━●━━━━━━          ← slider (orange / theme.primary)
       60%            ← percentage, bold, in the active color
```

- Color coding by row:
  - Row 1 uses `primary`, `secondary`, `tertiary` in order
  - Row 2 repeats the same three colors so the user learns the pattern

### 5.6 Top Bar

The top bar of any screen follows a fixed layout:

```
┌────────────────────────────────────────────────┐
│ [Z icon 38px] Zenith Audio              [⚙ 18] │
└────────────────────────────────────────────────┘
```

- Brand block on the left: 38 px square app icon + title text
- Settings / actions on the right: square icon button, theme `secondary`
- Total height: 38 px content + 16 px vertical padding

### 5.7 Footer (version)

Pinned to the bottom of the main screen:

```
   ───  Zenith Audio  ·  v0.9 Beta  ───
```

- Center-aligned, `labelSmall` style at 10 px
- Color: `textMuted`
- Track lines on either side: 14 px wide, 1 px tall, `glassBorder`
- 6 px vertical padding

### 5.8 Buttons

Two button types:

#### Primary button
```dart
ElevatedButton(
  style: ElevatedButton.styleFrom(
    backgroundColor: theme.primary,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    minimumSize: Size(double.infinity, 44),
  ),
  child: Text('CLOSE', style: ...bold, textPrimary),
)
```

#### Inline action button
```dart
TextButton.icon(
  icon: Icon(LucideIcons.shield, size: 14, color: theme.secondary),
  label: Text('VIEW', style: bodySmall bold, color: theme.secondary),
)
```

**Rules:**
- 12 px corner radius on all buttons
- 44 px minimum height
- Full-width for primary actions in dialogs/modals
- Inline `TextButton.icon` for secondary actions that sit next to text

### 5.9 Switches

- `Switch.adaptive` for cross-platform feel
- Active thumb: theme `secondary`
- Active track: theme `secondary` at 30% alpha
- Disabled state when an option is not available on the current platform — always with a small orange hint label below

### 5.10 Text fields (single line)

```dart
TextField(
  style: bodyMedium textPrimary,
  decoration: InputDecoration(
    hintText: 'Preset Name...',
    hintStyle: bodyMedium textMuted,
    filled: true,
    fillColor: glassWhite,
    contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: glassBorder),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: accentCyan),
    ),
  ),
)
```

- Filled with `glassWhite` (translucent)
- Cyan focus border (`#00E5FF`)
- 12 px corner radius
- 12 px vertical, 16 px horizontal padding

---

## 6. Motion

Use `package:flutter_animate` for all entrance animations.

| Element | Animation |
|---|---|
| App shell | `fadeIn 400ms` + `slideY -0.2` |
| Main content card | `fadeIn 600ms delay 100ms` + `slideY 0.05` |
| Modal bottom sheet | native (slide up) |
| Slider thumbs | `animate` on value change for a tiny scale pulse |
| Snackbar / toast | `fadeIn 200ms` + `slideY -0.1` |

**Rule:** Animations are subtle. Nothing should fly across the screen, nothing should rotate, nothing should bounce. The motion is "soft fade + small slide" only.

---

## 7. Spacing & Layout

- **Screen padding:** 16 px outer, 20-24 px inside cards
- **Between cards:** 16 px
- **Inside cards between sections:** 14-20 px
- **Between buttons in a row:** 12 px
- **Icon + text spacing:** 8-10 px

**Responsive:** Use a single centered column with `maxWidth: 520` for phones and tablets. On wider screens, the content stays centered and doesn't stretch.

---

## 8. The Six DSP Effects (Names & Order)

For any audio-related app that wants to feel native to the Zenith family, the six effects appear in **2 rows of 3** with these exact labels and color roles:

| Row | Slot 1 | Slot 2 | Slot 3 |
|---|---|---|---|
| 1 | **BASS BOOST** | **SURROUND** | **LOUDNESS** |
| 2 | **CLARITY** | **DYNAMIC** | **AMBIANCE** |

Colors:
- Row 1: `primary` | `secondary` | `tertiary`
- Row 2: `primary` | `secondary` | `tertiary`

A media player should expose the same six so users have a single mental model.

---

## 9. Sound to "Look Like"

When in doubt, the visual reference is:

- **Audio UX:** FXSound, Bongiovi DPS, PowerAmp Equalizer
- **General glass:** Apple iOS 26 "Liquid Glass", Windows 11 Acrylic
- **Neon palette:** Cyberpunk 2077, Synthwave album art, Vaporwave
- **Motion:** Lottie "fade + slide" patterns, not bouncy spring physics

If a UI element doesn't feel like it could appear in any of those references, simplify it.

---

## 10. Do's and Don'ts

### Do
- Use the active theme's `secondary` for any "current / selected" indicator
- Show the app's color palette somewhere user-visible (theme picker, footer accent)
- Persist the user's choice of theme, slider color, and rainbow mode
- Make every selectable list open in a bottom sheet modal, never a page push
- Animate new elements fading and sliding in

### Don't
- Don't use a fully white or fully opaque background anywhere
- Don't use Material's default primary color (purple) — it conflicts with `accentPurple`
- Don't use red for destructive — use `accentPink` (`#FF2E93`)
- Don't use more than 5 fonts sizes in one screen
- Don't put more than 6-8 items in a single modal list — use a section header instead
- Don't use the SnackBar's default black background — always override to `glassWhite`

---

## 11. Quick-Start Tokens (copy-paste)

```dart
class GlassColors {
  static const Color background = Color(0xFF07050E);
  static const Color backgroundCard = Color(0xFF100D1F);
  static const Color accentPurple = Color(0xFF8A2BE2);
  static const Color accentCyan = Color(0xFF00E5FF);
  static const Color accentPink = Color(0xFFFF2E93);
  static const Color accentBlue = Color(0xFF1E88E5);
  static const Color glassWhite = Color(0x10FFFFFF);
  static const Color glassWhiteSelected = Color(0x1EFFFFFF);
  static const Color glassBorder = Color(0x1AFFFFFF);
  static const Color glassBorderFocused = Color(0x40FFFFFF);
  static const Color glassShadow = Color(0x33000000);
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xB3FFFFFF);
  static const Color textMuted = Color(0x66FFFFFF);
}

class ZenithThemeColors {
  final Color background, backgroundCard, primary, secondary, tertiary;
  const ZenithThemeColors({
    required this.background,
    required this.backgroundCard,
    required this.primary,
    required this.secondary,
    required this.tertiary,
  });
}
```

That's the whole system. Apply it and the new app will feel like a sibling of Zenith Audio.
