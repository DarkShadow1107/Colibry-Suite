# Colibry launcher icons

`colibry-icon-reference.jpg` is the supplied 15-icon sheet. For those apps, `icons.json` records the crop origins: the generator preserves the original tile artwork and removes the beige background and labels outside it. Files uses the original `files.png` directly. Audio and Converter are absent from the sheet and retain their existing artwork.

Regenerate from any working directory with `python branding/generate_icons.py`. Pillow is required. This only generates branding and launcher resources; it never invokes Flutter or Gradle. `python branding/generate_icons.py --check` validates derivatives without writing them. Preview the suite in `index.html`.

The [gallery](index.html) groups Android, Wear OS and archived projects. Edit `gallery.html.in` for layout changes, then regenerate. Each icon opens the full-size PNG; the SVG previews embed the same pixels. Phone's default `launcher_icon` is refreshed while preset aliases and custom-icon files are preserved.

[`backups/amber-object-icons.zip`](backups/amber-object-icons.zip) and [`backups/layered-launcher-icons.zip`](backups/layered-launcher-icons.zip) hold earlier artwork, previews, generators, and launcher resources at their original project-relative paths.

## Offline typography

Outfit weights 100–900 and the SIL Open Font License are bundled under `packages/zenith_ui/assets/fonts/`. Google Fonts resolves these asset basenames locally, including app-local typography helpers. Reproduce them with `python branding/fetch_fonts.py` (requires fonttools); the upstream revision and source checksum are pinned. This avoids startup font downloads and late font swaps.
