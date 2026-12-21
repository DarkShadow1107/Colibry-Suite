"""Generate Colibry launcher artwork and its preview without building apps."""

import argparse
import base64
from functools import lru_cache
import html
from io import BytesIO
import json
from pathlib import Path
import re
from statistics import median
from urllib.parse import quote
import xml.etree.ElementTree as ET

from PIL import Image, ImageChops, ImageColor, ImageDraw, ImageFilter, ImageOps

ROOT = Path(__file__).resolve().parent.parent
BRANDING = ROOT / "branding"
ANDROID = "http://schemas.android.com/apk/res/android"
GRID = 108
SCALE = 5
SIZE = GRID * SCALE
DENSITIES = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
PATH_TOKENS = re.compile(r"[MLCZ]|-?\d+(?:\.\d+)?")
AMBER_MATERIALS = {
    "face": ("#FFE2A9", "#FFA746", "#E27632"),
    "fold": ("#FFC263", "#ED842C", "#BC450F"),
    "back": ("#DD5E1C", "#A73B12", "#762509"),
    "pale": ("#FFF8DC", "#FFE2A4", "#FFB461"),
    "light": ("#FFFFEA", "#FFF2C6", "#FFCD83"),
    "ink": ("#A84916", "#87300D", "#582209"),
}


def contours(path):
    """Sample the straight edges and cubic curves used by the icon shapes."""
    tokens = iter(PATH_TOKENS.findall(path))
    for command in tokens:
        if command == "M":
            points = [(float(next(tokens)), float(next(tokens)))]
        elif command == "L":
            points.append((float(next(tokens)), float(next(tokens))))
        elif command == "C":
            x0, y0 = points[-1]
            x1, y1, x2, y2, x3, y3 = (float(next(tokens)) for _ in range(6))
            for step in range(1, 25):
                t = step / 24
                u = 1 - t
                points.append((
                    u**3 * x0 + 3 * u**2 * t * x1 + 3 * u * t**2 * x2 + t**3 * x3,
                    u**3 * y0 + 3 * u**2 * t * y1 + 3 * u * t**2 * y2 + t**3 * y3,
                ))
        elif command == "Z":
            yield points


def shape_mask(geometry):
    mask = Image.new("L", (SIZE, SIZE))
    draw = ImageDraw.Draw(mask)
    if len(geometry) == 1:
        for index, polygon in enumerate(contours(geometry[0])):
            draw.polygon([(x * SCALE, y * SCALE) for x, y in polygon], fill=255 if index == 0 else 0)
    else:
        x, y, width, height, *radius = geometry
        bounds = tuple(round(v * SCALE) for v in (x, y, x + width, y + height))
        if radius:
            draw.rounded_rectangle(bounds, radius=radius[0] * SCALE, fill=255)
        else:
            draw.ellipse(bounds, fill=255)
    return mask


def mix(first, second, amount):
    return tuple(round(a + (b - a) * amount) for a, b in zip(first, second))


def materials(palette):
    light, color, dark = map(ImageColor.getrgb, palette)
    cream = (255, 250, 231)
    shadow = (32, 19, 28)
    return {
        "face": (light, mix(light, color, .62), mix(color, dark, .23)),
        "fold": (mix(light, color, .60), color, mix(color, dark, .79)),
        "back": (color, mix(color, dark, .70), mix(dark, shadow, .25)),
        "pale": (mix(light, cream, .76), mix(light, cream, .51), mix(light, color, .22)),
        "light": (cream, mix(cream, light, .46), mix(light, color, .34)),
        "ink": (mix(dark, shadow, .40), mix(dark, shadow, .53), mix(dark, shadow, .72)),
    }


def lighting_field():
    # A bright upper-left shoulder and a deeper lower edge, like the source folder.
    field = Image.new("L", (GRID, GRID))
    field.putdata([
        255 - round((x * .32 + y * .92) * 255 / ((GRID - 1) * 1.24))
        for y in range(GRID) for x in range(GRID)
    ])
    return field.resize((SIZE, SIZE), Image.Resampling.BICUBIC)


def shifted(mask, x, y):
    result = Image.new("L", mask.size)
    result.paste(mask, (round(x * SCALE), round(y * SCALE)))
    return result


def composite_color(image, color, mask, opacity):
    layer = Image.new("RGBA", image.size, color)
    layer.putalpha(mask.point(lambda value: round(value * opacity)))
    image.alpha_composite(layer)


def render(icon):
    custom_materials = icon.get("palette")
    colors = (materials(custom_materials) if custom_materials else
              {role: tuple(map(ImageColor.getrgb, stops)) for role, stops in AMBER_MATERIALS.items()})
    lighting = lighting_field()
    layers = []
    silhouette = Image.new("L", (SIZE, SIZE))
    for material, *geometry in icon["layers"]:
        mask = shape_mask(geometry)
        palette = colors[material] if isinstance(material, str) else tuple(map(ImageColor.getrgb, material))
        layers.append((mask, palette))
        silhouette = ImageChops.lighter(silhouette, mask)

    image = Image.new("RGBA", silhouette.size)
    shadow = shifted(silhouette, .6, 2.0).filter(ImageFilter.GaussianBlur(2.0 * SCALE))
    composite_color(image, "#1D1021" if custom_materials else "#45200E", shadow, .55)
    edge = shifted(silhouette, .35, 1.0).filter(ImageFilter.GaussianBlur(.42 * SCALE))
    composite_color(image, "#2A1825" if custom_materials else "#57260C", edge, .40)

    painted = Image.new("L", silhouette.size)
    grades = {}
    for mask, palette in layers:
        contact = shifted(mask, .70, 1.18).filter(ImageFilter.GaussianBlur(.8 * SCALE))
        composite_color(image, "#2C1327" if custom_materials else "#6A2B0D", ImageChops.multiply(contact, painted), .36)
        if custom_materials and palette not in grades:
            top, middle, bottom = palette
            grades[palette] = ImageOps.colorize(lighting, bottom, top, mid=middle, midpoint=116)
        if custom_materials:
            surface = grades[palette].convert("RGBA")
            surface.putalpha(mask)
            image.alpha_composite(surface)
        else:
            # Run the gradient across the object itself, including small keys
            # and petals, so highlights don't depend on their canvas position.
            bounds = mask.getbbox()
            left, top, right, bottom = bounds
            field = lighting.resize((right - left, bottom - top), Image.Resampling.BICUBIC)
            bright, middle, shade = palette
            surface = ImageOps.colorize(field, shade, bright, mid=middle, midpoint=116).convert("RGBA")
            surface.putalpha(mask.crop(bounds))
            image.alpha_composite(surface, (left, top))

        rim = ImageChops.subtract(mask, shifted(mask, .50, .58))
        composite_color(image, "#FFF4DD", rim, .32 if custom_materials else .58)
        bottom_rim = ImageChops.subtract(mask, shifted(mask, -.18, -.56))
        composite_color(image, "#592834" if custom_materials else "#80330E", bottom_rim, .22)
        painted = ImageChops.lighter(painted, mask)

    return image.resize((512, 512), Image.Resampling.LANCZOS)


def adaptive_art(image):
    """Center the colored silhouette in Android's 66/108 safe circle."""
    size = 432
    alpha = image.getchannel("A")
    center = image.width / 2
    radius = max(
        ((x - center)**2 + (y - center)**2)**.5
        for y in range(image.height)
        for x in range(image.width)
        if alpha.getpixel((x, y)) >= 127
    )
    side = min(size, round(image.width * (size * 64 / GRID / 2) / radius))
    artwork = image.resize((side, side), Image.Resampling.LANCZOS)
    result = Image.new("RGBA", (size, size))
    offset = (size - side) // 2
    result.paste(artwork, (offset, offset))
    mono = Image.new("RGBA", result.size, "white")
    mono.putalpha(result.getchannel("A").point(lambda value: max(0, min(255, (value - 100) * 3))))
    return result, mono


def png_bytes(image):
    buffer = BytesIO()
    image.save(buffer, format="PNG", optimize=True)
    return buffer.getvalue()


@lru_cache(maxsize=1)
def reference_sheet():
    with Image.open(BRANDING / "colibry-icon-reference.jpg") as sheet:
        return sheet.convert("RGB")


def extract_sheet_icon(origin):
    """Keep the original tile colors and recover transparency at its perimeter."""
    sheet = reference_sheet()
    x, y = origin
    size = 256
    if not (0 <= x <= sheet.width - size and 0 <= y <= sheet.height - size):
        raise ValueError(f"Reference crop outside the icon sheet: {origin}")
    crop = sheet.crop((x, y, x + size, y + size))
    red, _, blue = crop.split()
    chroma = ImageChops.subtract(red, blue)
    solid = chroma.point(lambda value: 255 if value >= 72 else 0)
    left, top, right, bottom = solid.getbbox()
    if not (0 < left < right < size and 0 < top < bottom < size):
        raise ValueError(f"Reference tile must have space around its silhouette: {origin}")

    # Fill the tile's light lettering and symbols; transparency is only
    # connected to the outside of the artwork.
    ImageDraw.floodfill(solid, (0, 0), 128)
    solid = solid.point(lambda value: 0 if value == 128 else 255)
    rim = solid.filter(ImageFilter.MaxFilter(5))
    neighbor_chroma = chroma.filter(ImageFilter.MaxFilter(5))
    corners = [crop.getpixel(point) for point in ((0, 0), (size - 1, 0), (0, size - 1), (size - 1, size - 1))]
    background = tuple(round(median(channel)) for channel in zip(*corners))
    paper_chroma = background[0] - background[2]
    pixels = []
    for rgb, inside, nearby, delta, foreground_delta in zip(
        crop.getdata(), solid.getdata(), rim.getdata(), chroma.getdata(), neighbor_chroma.getdata()
    ):
        if inside:
            pixels.append((*rgb, 255))
        elif nearby and delta > paper_chroma + 5:
            opacity = min(1.0, (delta - paper_chroma) / max(1, foreground_delta - paper_chroma))
            unmatted = tuple(
                min(255, max(0, round((source - paper * (1 - opacity)) / opacity)))
                for source, paper in zip(rgb, background)
            )
            pixels.append((*unmatted, round(opacity * 255)))
        else:
            pixels.append((0, 0, 0, 0))
    result = Image.new("RGBA", crop.size)
    result.putdata(pixels)
    return result


def bitmap_xml(name):
    return (f'<bitmap xmlns:android="{ANDROID}" android:src="@drawable/{name}" '
            'android:gravity="fill" android:filter="true"/>\n')


def launcher_xml(background, foreground, monochrome):
    return (
        f'<adaptive-icon xmlns:android="{ANDROID}">\n'
        f'    <background android:drawable="@drawable/{background}"/>\n'
        f'    <foreground android:drawable="@drawable/{foreground}"/>\n'
        f'    <monochrome android:drawable="@drawable/{monochrome}"/>\n'
        '</adaptive-icon>\n'
    )


def preview_name(app):
    # Keep the original Island artwork URL stable across the project rename.
    return "Island" if app["Name"] == "Island" else Path(app["Dir"]).name


def design_name(app):
    return "Center" if app["Name"] == "Center-WearOS" else app["Name"]


def app_outputs(app, icon):
    app_dir = app["Dir"]
    if app_dir == "Colibry Watch":
        # One source icon feeds the phone companion and the Wear OS face.
        resource_roots = [
            ROOT / app_dir / "app/src/main/res",
            ROOT / app_dir / "wear/src/main/res",
        ]
    elif (ROOT / app_dir / "android/app/src/main/res").is_dir():
        resource_roots = [ROOT / app_dir / "android/app/src/main/res"]
    else:
        # Native Gradle projects keep Android resources in app/src/main/res.
        resource_roots = [ROOT / app_dir / "app/src/main/res"]
    launcher = "launcher_icon" if app["Name"] == "Phone" else "ic_launcher"
    source = BRANDING / icon["source"] if "source" in icon else None
    if source or "sheet_crop" in icon:
        if source:
            original = source.read_bytes()
            with Image.open(BytesIO(original)) as image:
                art = image.convert("RGBA")
            if art.width != art.height:
                raise ValueError(f"{source} must be square")
        else:
            art = extract_sheet_icon(icon["sheet_crop"])
            original = png_bytes(art)
        # A bitmap keeps the full supplied silhouette. Android launchers may
        # still apply their own normalization when displaying it.
        icon_xml = bitmap_xml("colibry_launcher_art")
        for resources in resource_roots:
            yield resources / "drawable-nodpi/colibry_launcher_art.png", original
    else:
        art = render(icon)
        original = png_bytes(art)
        foreground, monochrome = adaptive_art(art)
        if app["Name"] == "Island":
            background_name, foreground_name, mono_name = (
                "island_icon_background", "island_icon_foreground", "island_icon_monochrome",
            )
        elif app_dir == "Colibry Watch":
            background_name, foreground_name, mono_name = (
                "watch_icon_background", "watch_icon_foreground", "watch_icon_monochrome",
            )
        else:
            background_name, foreground_name, mono_name = (
                "zenith_icon_background", "zenith_mark", "zenith_mark_monochrome",
            )
        icon_xml = launcher_xml(background_name, foreground_name, mono_name)
        for resources in resource_roots:
            yield resources / "drawable-nodpi/colibry_launcher_art.png", png_bytes(foreground)
            yield resources / "drawable-nodpi/colibry_launcher_mono.png", png_bytes(monochrome)
            yield resources / f"drawable/{foreground_name}.xml", bitmap_xml("colibry_launcher_art")
            yield resources / f"drawable/{mono_name}.xml", bitmap_xml("colibry_launcher_mono")
            yield resources / f"drawable/{background_name}.xml", (
                f'<shape xmlns:android="{ANDROID}" android:shape="rectangle">'
                '<solid android:color="#00000000"/></shape>\n'
            )

    for resources in resource_roots:
        for suffix in ("", "_round"):
            yield resources / f"mipmap-anydpi-v26/{launcher}{suffix}.xml", icon_xml
        fallback_xml = [
            resources / f"mipmap-anydpi/{launcher}{suffix}.xml" for suffix in ("", "_round")
        ] + [resources / f"drawable/{launcher}.xml"]
        fallback_xml = [path for path in fallback_xml if path.is_file()]
        if fallback_xml:
            yield resources / "drawable-nodpi/colibry_launcher_full.png", original
            for path in fallback_xml:
                yield path, bitmap_xml("colibry_launcher_full")
        for density, dimension in DENSITIES.items():
            png = png_bytes(art.resize((dimension, dimension), Image.Resampling.LANCZOS))
            for suffix in ("", "_round"):
                yield resources / f"mipmap-{density}/{launcher}{suffix}.png", png
            legacy = resources / f"mipmap-{density}/{launcher}_legacy.png"
            if legacy.is_file():
                yield legacy, png

    yield BRANDING / f"generated/{preview_name(app)}.png", original
    if "Num" in app and app.get("Target", "phone") == "phone":
        yield ROOT / "Colibry Center/assets/icons" / f'{app["Num"]}.png', png_bytes(
            art.resize((144, 144), Image.Resampling.LANCZOS)
        )
    # Preserve the existing SVG preview URLs. Using the same pixels keeps the
    # soft shadows and the original Files artwork identical in both previews.
    encoded = base64.b64encode(original).decode("ascii")
    yield BRANDING / f"generated/{preview_name(app)}.svg", (
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 108 108">'
        f'<image width="108" height="108" href="data:image/png;base64,{encoded}"/></svg>\n'
    )


def preview_page(apps):
    groups = {"Android": [], "Wear OS": [], "Archive": []}
    for app in sorted(apps, key=lambda a: a["Name"]):
        group = ("Archive" if "Num" not in app else
                 "Wear OS" if app.get("Target") == "wear" or app["Name"] == "Watch" else "Android")
        name = html.escape(app["Name"].replace("-", " ").replace("WearOS", "Wear OS"))
        path = "generated/" + quote(preview_name(app))
        groups[group].append(
            f'<article><a href="{path}.png"><img src="{path}.png" alt="" width="96" height="96">'
            f'<strong>{name}</strong></a><div><a href="{path}.png" aria-label="{name} PNG">PNG</a>'
            f'<a href="{path}.svg" aria-label="{name} SVG">SVG</a></div></article>'
        )
    sections = []
    for group, cards in groups.items():
        note = {"Android": "Phones and tablets", "Wear OS": "Includes the Watch phone companion",
                "Archive": "Retired apps · excluded from releases"}[group]
        sections.append(f'<section><h2>{group} <span>{len(cards):02d}</span></h2><p>{note}</p>'
                        '<div class="grid">\n' + "\n".join(cards) + '\n</div></section>')
    template = (BRANDING / "gallery.html.in").read_text(encoding="utf-8")
    return template.replace("{{count}}", str(len(apps))).replace("{{sections}}", "\n".join(sections))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true", help="Verify generated assets without writing them")
    parser.add_argument("--exclude", default="", help="Comma-separated app names to leave untouched")
    options = parser.parse_args()
    icons = json.loads((BRANDING / "icons.json").read_text(encoding="utf-8"))
    registry = json.loads((ROOT / "apps.json").read_text(encoding="utf-8"))
    apps = registry["apps"] + [
        {"Dir": directory, "Name": Path(directory).name.removeprefix("Colibry ")}
        for directory in registry["excludedDirectories"]
    ]
    excluded = {name.strip().casefold() for name in options.exclude.split(",") if name.strip()}
    unknown = excluded - {app["Name"].casefold() for app in apps}
    if unknown:
        parser.error("unknown excluded app name(s): " + ", ".join(sorted(unknown)))
    selected = [app for app in apps if app["Name"].casefold() not in excluded]
    failures = []

    def output(path, content):
        if isinstance(content, str):
            if path.suffix in (".xml", ".svg"):
                ET.fromstring(content)
            content = content.encode("utf-8")
        if options.check:
            if not path.is_file() or path.read_bytes() != content:
                failures.append(str(path.relative_to(ROOT)))
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(content)

    for app in selected:
        for path, content in app_outputs(app, icons[design_name(app)]):
            output(path, content)
    if not excluded:
        output(BRANDING / "index.html", preview_page(selected))
        center = {k: registry[k] for k in ("repository", "signerSha256")}
        center["apps"] = [app for app in registry["apps"] if app.get("Target", "phone") == "phone"]
        output(ROOT / "Colibry Center/android/app/src/main/assets/suite.json",
               json.dumps(center, ensure_ascii=False, indent=2) + "\n")
        wear = {k: registry[k] for k in ("repository", "signerSha256")}
        wear["apps"] = []
        for app in registry["apps"]:
            if app.get("Target") == "wear":
                wear["apps"].append({**app, "Name": app["Name"].removesuffix("-WearOS")})
            elif app["Name"] == "Watch":
                wear["apps"].append({**app, "Target": "wear",
                                     "Description": "Receive watch faces from Watch on your phone."})
        assets = ROOT / "Colibry Center WearOS/app/src/main/assets"
        output(assets / "suite.json", json.dumps(wear, ensure_ascii=False, indent=2) + "\n")
        output(assets / "catalog-public.txt",
               (ROOT / "Colibry Center/android/app/src/main/assets/catalog-public.txt").read_bytes())
    if failures:
        raise SystemExit("Icon derivatives out of date:\n" + "\n".join(failures))
    print(f"{'Checked' if options.check else 'Generated'} icons for {len(selected)} apps; no app builds.")


if __name__ == "__main__":
    main()
