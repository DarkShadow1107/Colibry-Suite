# Zenith Design Language

> A reusable design system for building dark, glassmorphic, neon-accented apps. This document is the single source of truth for applying the Zenith visual language to any app in the product family.

---

## 1. Design Philosophy

Zenith is **dark, glass, and neon**. The look is engineered around three pillars:

1. **Frosted glass** — every surface is a translucent layer that lets the background bleed through. Borders are hairline, fills are 5-15% white over the base. A `BackdropFilter` with gaussian blur creates the true glass illusion.
2. **Neon accents** — saturated, glowing colors (cyan, purple, pink, green, orange) sit on top of the dark base. Each theme defines exactly three accent colors that work in concert.
3. **Soft motion** — every element fades and slides into place. No hard cuts, no bounces, no rotations.

The aesthetic is engineered to feel **premium, focused, and ambient**.

### Current implementation guidance

- Launcher icons draw on the existing app PNGs: deep violet accent-tinted gradients, rounded translucent inner panels, pale marks and restrained depth shadows. Android applies its adaptive icon mask; keep each mark inside the platform safe area and keep monochrome assets shadow-free for themed icons. Preserve custom Phone icon aliases. Follow `apps.json` for release scope.
- Prefer a few well-separated glass surfaces over nested live backdrop blurs. Use a translucent tint or zero-blur fallback on dense lists, lower-end devices and reduced-transparency surfaces; readable contrast takes precedence over translucency.
- Shared glass surfaces use a subtle highlight and stop using backdrop blur in high-contrast mode, where the fill is composited against the theme background for readability. Avoid treating high contrast as a device-performance benchmark.
- Motion must respect reduced-motion settings and app/route visibility. Never animate an offscreen decorative background solely for visual effect.
- Use platform-standard touch targets and semantics, including accessible labels for icon-only actions; do not rely on color alone for status.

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

These are the project's signature colors. Use them across the app for color pickers, status indicators, and cross-theme elements:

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

### 2.3 Theme Colors

Every accent that touches the UI is driven by the **active theme**. A theme is five colors:

```dart
class ZenithThemeColors {
  Color background;     // canvas behind glass
  Color backgroundCard; // base of glass card
  Color primary;        // dominant accent (slider tracks, buttons)
  Color secondary;      // active/selected highlight
  Color tertiary;       // tertiary accent (3rd knob color, hints)
}
```

#### Built-in themes

| Name | Background | Card | Primary | Secondary | Tertiary | Vibe |
|---|---|---|---|---|---|---|---|
| **Midnight Aurora** (default) | `#0F071D` | `#160D25` | `#8A2BE2` purple | `#00FFE0` aqua | `#FF2E93` pink | neon city night |
| **Emerald Abyss** | `#041812` | `#08261E` | `#00A86B` emerald | `#00FF88` mint | `#80FF00` lime | deep jungle |
| **Solar Flare** | `#1B0700` | `#260D04` | `#D43F00` burnt orange | `#FFA500` orange | `#FFCC00` gold | sunset on metal |
| **Cyberpunk Neon** | `#120216` | `#1E0424` | `#FF007F` hot pink | `#00FFE0` aqua | `#FFFF00` yellow | vaporwave |
| **Nothing Phone** | `#000000` | `#0A0A0A` | `#FF0000` red | `#FFFFFF` white | `#FF3333` light red | minimalist dark |

**Rule for new themes:**
- `background` and `backgroundCard` must be **very dark** (luminance < 15%). The contrast is what makes the accents pop.
- All three accents must be **saturated and bright** (luminance > 50%). Pastels do not work — they get washed out by the glass overlay.
- The three accents must be **visually distinct in hue** (ideally 90-120° apart on the color wheel) so UI with multiple colored elements never feels muddy.

**Nothing Phone theme special rules:**
- This theme uses **no animated gradient background** — the background is pure black (`#000000`) with a subtle dot-matrix pattern overlay instead.
- The three accent colors are not hue-distinct; they use different values of red/white intentionally for a monochromatic, industrial look.
- Glassmorphism is still present but more subtle: lower opacity on glass overlays (use `glassWhite` at 4% instead of 6%), thinner borders.
- The red accent is the only saturated color. White is used for highlights and selected states. Pure black provides maximum contrast.

---

## 3. Typography

| Style | Use case | Size | Weight | Letter spacing |
|---|---|---|---|---|
| `titleLarge` | Headings | 32 | 700 (bold) | -0.8 |
| `titleMedium` | Section titles, app name | 24 | 600 (semi-bold) | -0.4 |
| `titleSmall` | Modal titles, section heads | 18 | 600 (semi-bold) | 0 |
| `bodyLarge` | Big numbers (time, percentage) | 16 | 400 (regular) | 0 |
| `bodyMedium` | List items, button text | 14 | 400 | 0 |
| `bodySmall` | Helper text, hints | 12 | 400 | 0 |
| `labelLarge` | Button labels, uppercase | 14 | 600 | 0.2 |
| `labelSmall` | Section labels (always UPPERCASE) | 10 | 700 (bold) | 1.2 |

**Font:** Outfit — clean, geometric, modern sans-serif.

**Rules:**
- All section labels are **UPPERCASE with 1.0-1.2 letter-spacing**. They sit in `textSecondary` color.
- Numbers are always **bold** and use the theme's `secondary` color when active, `textMuted` when disabled.
- Body copy uses a relaxed line height (1.35-1.45) so paragraphs breathe like a native reading surface.
- Never use italics or underlined text. Both feel out of place in the glass aesthetic.
- Use at most 5 font sizes per screen.

---

## 4. Iconography

- Use **Lucide icons** exclusively.
- Default icon size: **18-20 px** for nav and toolbars, **14-16 px** for inline / dense contexts.
- Default icon color: theme's `secondary` for active, `textMuted` for inactive, `textPrimary` for important standalone icons.
- For "delete / destructive" actions use `x` (not a trash can) — the X feels softer and matches the glass language.
- For "selected / current" use `check`.
- Common icons across all Zenith apps: `chevronDown`, `plus`, `x`, `check`, `settings`, `palette`.

---

## 5. App Shell & Layout

### 5.1 Animated Background

Every screen should sit on top of a slow-moving animated gradient that uses the active theme's three accent colors. This is the foundation of the glass illusion — without it, glass surfaces look like plain semi-transparent overlays.

**Pattern:** Three large radial gradient blobs orbiting at different speeds and positions on a dark canvas:
- Blob 1 (primary): top-left area, slow orbit
- Blob 2 (tertiary): bottom-right area, slow orbit, offset phase
- Blob 3 (secondary): center area, counter-rotating at a different speed
- Alpha: 30-35% at center, fading to 0% at edge (blobs should never be fully opaque)
- Loop duration: 20-30 seconds

The background is not interactive — it sits behind all content and provides the "depth" that glass surfaces reveal.

### 5.2 Layout Strategy

- **Wide screens (>= 1000px):** Centered column with `maxWidth: 520`, non-scrolling
- **Narrow screens (< 1000px):** Scrollable column with bounce physics
- **Screen padding:** 24 px horizontal, 16 px vertical

---

## 6. Components

### 6.1 Glass Container

The base building block. Every grouped surface in the app is wrapped in one.

```dart
GlassContainer(
  borderRadius: 26,        // default
  blur: 20,                // BackdropFilter sigmaX/sigmaY
  padding: EdgeInsets.all(20),
  borderWidth: 0.6,
  color: GlassColors.glassWhite,   // 6% white overlay
  borderColor: GlassColors.glassBorder,
  child: ...,
)
```

- **Radius:** 26 for top-level cards, 20 for inside cards, 12 for inline blocks
- **Padding:** 20-24 inside cards, 12-16 inside tight blocks
- **Border:** always a 0.6-1.0 px hairline in `glassBorder`
- **Shadow:** 24 px blur, 10 px y-offset, -8 px spread, 20% black
- **BackdropFilter:** `ImageFilter.blur(sigmaX: 20, sigmaY: 20)` — this is what creates the true frosted glass effect by blurring whatever is behind the container

### 6.2 Top Bar / Header

```
┌──────────────────────────────────────────────────┐
│ [◉ 38px icon] APP NAME                  [⚙ 18] │
│                TAGLINE (optional)                 │
└──────────────────────────────────────────────────┘
```

- **App icon:** 38 px circle with gradient (`primary → secondary`), white inner icon size 18. Drop shadow using `secondary` at 30% alpha.
- **Title:** `titleMedium` with weight w900, letter-spacing 1.0, fontSize 18
- **Subtitle (optional):** `labelSmall` style, fontSize 9, theme `secondary` color
- **Settings button:** 38 px circle with `glassWhite` fill, `glassBorder` stroke, settings icon size 18
- **Total height:** 38 px content + padding

### 6.3 Selector / Dropdown (Pill Style)

A compact pill-shaped control that triggers a bottom sheet selection:

```
┌────────────────────────────────────────────────────┐
│ SECTION LABEL                    [=== toggle]      │
│ ┌──────────────────────────────────────────────┐   │
│ │ ●  Current Selection                   ▼    │   │
│ └──────────────────────────────────────────────┘   │
└────────────────────────────────────────────────────┘
```

- **Section label:** `labelSmall` style, theme `primary` color
- **Pill:** 40 px tall, `primary` at 15% alpha background, `primary` at 40% alpha border, 10 px radius
- **Text:** Current value in `bodyMedium`, theme `secondary`, bold
- **Icons:** Context-appropriate (list, chevronDown)
- **Dropdown:** Always `showModalBottomSheet` (never a page push)

### 6.4 Slider

Two slider styles:

#### Vertical slider (for stacked controls like EQ bands)
- Track width: 6 px
- Active track: theme-dependent or user-chosen color
- Inactive track: `glassWhiteSelected`
- Thumb: 10 px radius circle, `textPrimary`
- Overlay: active color at 20% alpha, 20 px radius
- Value label above: `bodySmall`, weight 600, active color when non-zero, `textMuted` at zero
- Secondary label below: `bodyMedium`, bold, `textPrimary`

#### Horizontal slider (for continuous controls like volume, effects)
- Track height: 3 px
- Active track: theme color
- Thumb: 6 px radius circle, `textPrimary`
- Label above (optional): `labelSmall`, fontSize 9, `textSecondary`
- Value below (optional): `bodySmall`, bold, active color

### 6.5 Custom Paint (Data Visualization)

Use `CustomPaint` for any data visualization (waveforms, graphs, curves). Pattern:

- **Container:** Glass-like background at 15% alpha, 12 px radius, 0.5 px border
- **Reference lines:** `glassBorder` at 25-50% alpha, varying stroke widths
- **Data curve:** Smooth (Catmull-Rom spline → cubic Bezier), 2.5 px stroke, round caps/joins
- **Fill under curve:** Linear gradient from active color at 35% alpha to 0%
- **Data points:** 3 px filled circles in active color, 1.5 px white ring stroke
- **Performance:** Wrap in `RepaintBoundary`

### 6.6 Settings Dialog

A `Dialog` wrapped in `GlassContainer` for all settings/configuration screens:

```
┌─────────────────────────────────┐
│        SECTION TITLE            │
│                                 │
│ LABEL                           │
│ ┌─────────────────────────── ▼ ┐│
│ │ ◉ ◉ ◉  Value               ││
│ └──────────────────────────────┘│
│                                 │
│ LABEL                           │
│ ☐ Toggle option                 │
│ ○ ○ ○ ○ ○ ○  (inline picker)   │
│                                 │
│ ──────────────────────────────  │
│                                 │
│ ┌─────────────────────────────┐ │
│ │         CLOSE               │ │
│ └─────────────────────────────┘ │
└─────────────────────────────────┘
```

- **Max width:** 420 px
- **Sections separated by `Divider(color: glassBorder, height: 1)`**
- **Labels:** `labelSmall`, `textSecondary`
- **Primary action button at bottom:** Full-width, `ElevatedButton` with `theme.primary`

### 6.7 Bottom Sheet Modal

Used for all selection-style interactions (lists, pickers, info).

```
┌─────────────────────────────┐
│           ───               │  ← 36×4 px grab handle
│                             │
│  [icon]  TITLE              │  ← titleSmall, theme.secondary, tracked
│                             │
│  ─────────────────────      │  (optional divider)
│                             │
│  ⊙  Row item 1              │
│  ⊙  Row item 2  ✓          │  ← selected row
│  ⊙  Row item 3              │
│  ...                        │
│                             │
│       [   CLOSE   ]         │  (optional full-width button)
└─────────────────────────────┘
```

- **Max height:** 60-75% of screen height
- **Background:** theme's `backgroundCard` (full opacity for readability)
- **Top corners:** 24 px radius
- **Grab handle:** 36×4 px, `Colors.white24`, centered, 2 px radius
- **List rows:** 3 px vertical margin, 12-14 px row padding, 12 px corner radius
- **Active row:** background `t.primary` at 18% alpha, border `t.primary` at 1.2 px, label `t.secondary` bold, optional check icon

### 6.8 Buttons

#### Primary button
- Full-width in modals/dialogs
- Background: theme `primary`
- Corner radius: 12 px
- Minimum height: 44 px
- Text: `bodyMedium`, bold, `textPrimary`

#### Inline action button
- `TextButton.icon` style
- Icon: 14 px, theme `secondary`
- Label: `bodySmall`, bold, theme `secondary`
- Compact visual density

**Rules:**
- 12 px corner radius on all buttons
- 44 px minimum height

### 6.9 Toggles / Switches

- `Switch.adaptive` for cross-platform feel
- Active thumb: theme `secondary`
- Active track: theme `secondary` at 30% alpha
- Inactive thumb: white at 60% alpha
- Inactive track: white at 12% alpha
- Disabled state: show a small orange hint label below explaining why

### 6.10 Text Fields

Single line input fields:

- Fill: `glassWhite` (translucent)
- Hint text: `bodyMedium`, `textMuted`
- Content text: `bodyMedium`, `textPrimary`
- Padding: 16 px horizontal, 12 px vertical
- Border: `glassBorder`, 12 px radius
- Focus border: `accentCyan` (`#00E5FF`)
- **No underline style** — use `OutlineInputBorder` always

### 6.11 Footer

Pinned to the bottom of the main screen:

```
   ───  App Name  ·  vX.X  ───
```

- Center-aligned, `labelSmall` style at 10 px
- Color: `textMuted`
- Track lines on either side: 14 px wide, 1 px tall, `glassBorder`
- 6 px vertical padding

### 6.12 Color Swatch

Small colored circles for theme/color previews:

```dart
Container(
  width: 14-16,
  height: 14-16,
  decoration: BoxDecoration(
    color: themeColor,
    shape: BoxShape.circle,
    boxShadow: [BoxShadow(color: color.withOpacity(0.55), blurRadius: 4)],
  ),
)
```

Used in groups of 3 (primary, secondary, tertiary) for theme selection.

### 6.13 Color Picker (Inline)

A row of colored circles for user selection:

- Circle size: 32×32 px
- Selected: 2.5 px white border + colored glow shadow at 50% alpha
- Unselected: transparent border

### 6.14 Divider

Hairline separator between sections inside cards:

```dart
Divider(color: GlassColors.glassBorder, height: 1)
```

---

## 7. Motion

| Element | Animation |
|---|---|
| App shell | `fadeIn 400ms` + `slideY begin: -0.2` |
| Content card | `fadeIn 500-600ms delay 100ms` + `slideY begin: 0.05` |
| Bottom sheet modal | Native slide up |
| Dialog | Native |
| Snackbar / toast | `SnackBarBehavior.floating` |
| Background gradient | 20-30 second ambient orbit loop (no entrance animation) |
| List items | Staggered fade + small slide if appropriate |
| Slider thumb | Tiny scale pulse on value change |

**Rules:**
- All transitions are **fade + small slide** (max 20 px offset). Nothing flies across the screen, rotates, or bounces.
- Entrance animations use `flutter_animate` or equivalent.
- Delays should be used for staggered entrances (50-100 ms between items).

---

## 8. Spacing & Layout

- **Screen padding:** 24 px horizontal, 16 px vertical
- **Between cards/groups:** 16 px
- **Inside cards between sections:** 14-20 px
- **Between buttons in a row:** 10-12 px
- **Icon + text spacing:** 8-12 px
- **Max content width:** 520 px (centered on wide screens)

---

## 9. Design References

When in doubt, the visual reference is:

- **Glass aesthetic:** Apple iOS "Liquid Glass", Windows 11 Acrylic, Frosted glass UI
- **Neon palette:** Cyberpunk 2077, Synthwave album art, Vaporwave
- **Motion:** Fade + slide patterns, not spring physics

If a UI element doesn't feel like it could appear in any of those references, simplify it.

---

## 10. Do's and Don'ts

### Do
- Use the active theme's `secondary` for any "current / selected" indicator
- Show the app's color palette somewhere user-visible (theme picker, footer accent)
- Persist the user's choice of theme and customization
- Make every selectable list open in a bottom sheet modal, never a page push
- Animate new elements fading and sliding in
- Use `glassWhite` for SnackBar backgrounds (not default black)
- Wrap custom painters in `RepaintBoundary` for performance
- Use bounce physics for scrollable content
- Wrap the app in an animated gradient background

### Don't
- Don't use a fully white or fully opaque background anywhere
- Don't use Material's default primary color (purple) — it conflicts with `accentPurple`
- Don't use red for destructive — use `accentPink` (`#FF2E93`)
- Don't use more than 5 font sizes in one screen
- Don't put more than 6-8 items in a single modal list without section headers
- Don't use the default SnackBar background — always override to `glassWhite`
- Don't use italics or underlined text
- Don't use full-opacity backgrounds on glass cards
- Don't animate with bounce, rotation, or extreme movement

---

## 11. Quick-Start Tokens (copy-paste)

```dart
// —————————— GlassColors ——————————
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

// —————————— ZenithThemeColors ——————————
class ZenithThemeColors {
  final Color background;
  final Color backgroundCard;
  final Color primary;
  final Color secondary;
  final Color tertiary;

  const ZenithThemeColors({
    required this.background,
    required this.backgroundCard,
    required this.primary,
    required this.secondary,
    required this.tertiary,
  });
}

// —————————— Text Styles ——————————
class GlassTextStyles {
  static TextStyle get titleLarge => GoogleFonts.outfit(
    fontSize: 32, fontWeight: FontWeight.bold,
    color: GlassColors.textPrimary, letterSpacing: -0.5,
  );
  static TextStyle get titleMedium => GoogleFonts.outfit(
    fontSize: 24, fontWeight: FontWeight.w600,
    color: GlassColors.textPrimary, letterSpacing: -0.2,
  );
  static TextStyle get titleSmall => GoogleFonts.outfit(
    fontSize: 18, fontWeight: FontWeight.w600,
    color: GlassColors.textPrimary,
  );
  static TextStyle get bodyLarge => GoogleFonts.outfit(
    fontSize: 16, fontWeight: FontWeight.w400,
    color: GlassColors.textSecondary,
  );
  static TextStyle get bodyMedium => GoogleFonts.outfit(
    fontSize: 14, fontWeight: FontWeight.w400,
    color: GlassColors.textSecondary,
  );
  static TextStyle get bodySmall => GoogleFonts.outfit(
    fontSize: 12, fontWeight: FontWeight.w400,
    color: GlassColors.textMuted,
  );
  static TextStyle get labelLarge => GoogleFonts.outfit(
    fontSize: 14, fontWeight: FontWeight.w600,
    color: GlassColors.textPrimary, letterSpacing: 0.5,
  );
  static TextStyle get labelSmall => GoogleFonts.outfit(
    fontSize: 10, fontWeight: FontWeight.bold,
    color: GlassColors.textMuted, letterSpacing: 1.0,
  );
}

// —————————— Glass Container ——————————
GlassContainer({
  required Widget child,
  double borderRadius = 24,
  double blur = 20,
  EdgeInsetsGeometry padding = const EdgeInsets.all(20),
  double borderWidth = 1.0,
  Color? color,
  Color? borderColor,
}) {
  return Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(borderRadius),
      boxShadow: const [
        BoxShadow(
          color: GlassColors.glassShadow,
          blurRadius: 30,
          spreadRadius: -5,
          offset: Offset(0, 15),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: color ?? GlassColors.glassWhite,
            borderRadius: BorderRadius.circular(borderRadius),
            border: Border.all(
              color: borderColor ?? GlassColors.glassBorder,
              width: borderWidth,
            ),
          ),
          child: child,
        ),
      ),
    ),
  );
}

// —————————— Animated Background ——————————
// Three orbiting radial gradient blobs at 30-35% alpha
// 25-second animation loop, CustomPaint with GradientMeshPainter
// Blobs use theme.primary, theme.secondary, theme.tertiary
```

That's the whole system. Apply it and the new app will feel like a sibling of the Zenith family.
---

## 12. Apple-Leaning Refinement (2026 pass)

The suite keeps its neon-glass identity but adopts Apple's restraint:

- **Type:** tighter tracking on large titles (-0.8 / -0.4), relaxed body line-height (1.35-1.45), and labels at 0.2 / 1.2 tracking. Prefer one large left-aligned title per screen with supporting copy in `textSecondary`.
- **Structure:** large title, one hero action, then grouped inset cards. Settings-style content is a single rounded container with hairline dividers inset past the leading icon, not a stack of floating cards.
- **Material:** 0.6 px hairline borders, a 26 px top-level radius, and a softer 24/10/-8 shadow. Keep backdrop blur sparse and reduce it on dense lists.
- **Color:** let one theme accent lead a screen; use the other two for state rather than decoration.
- **Motion:** short damped springs with no bounce, fade plus an 8-20 px slide, always respecting reduced motion.
- **Touch:** 48 dp targets, generous padding, and semantic labels for every icon-only action.

These tokens are applied in `packages/zenith_ui`, the app-local glass/type copies, Island's native design system, and the Colibry Watch shared theme. `Colibry Browser` and the Watch companion follow the same hierarchy: a quiet header, one search or primary surface, then grouped content.