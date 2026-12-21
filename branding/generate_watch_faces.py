"""Generate Colibry's WFF layouts, shared preview artwork and picker thumbnails.

Run with Python, Pillow and numpy. The installed face and phone preview use the same
450-unit scene descriptions and image files that are packaged into WFF.
"""
import json
import math
import random
from pathlib import Path
from xml.etree import ElementTree as ET

import numpy as np
from PIL import Image, ImageColor, ImageDraw, ImageFilter, ImageFont

WATCH = Path(__file__).resolve().parents[1] / "Colibry Watch"
OUT = WATCH / "watchface/src"
ART = WATCH / "app/src/main/assets/dials"
FONT = WATCH / "app/src/main/res/font"
PALETTES = {
    "": ("#0f071d", "#8a2be2", "#00ffe0", "#ff2e93"),
    "emerald": ("#041812", "#00a86b", "#00ff88", "#80ff00"),
    "solar": ("#1b0700", "#d43f00", "#ffa500", "#ffcc00"),
    "cyberpunk": ("#120216", "#ff007f", "#00ffe0", "#ffff00"),
    "nothing": ("#000000", "#ff0000", "#ffffff", "#ff3333"),
}
TITLES = {
    "tetris": "Paper Blocks", "flip": "Flip Clock", "aurora": "Aurora Glass",
    "orbit": "Neon Orbit", "analog": "Heritage Analog", "digital": "Quiet Digital",
    "equalizer": "Pulse Equalizer", "starfield": "Starlight", "matrix": "Neon Matrix",
    "tetromino": "Neon Cascade",
    "pulse": "Pulse Trace", "stride": "Stride", "summit": "Summit", "relay": "Relay",
    "tempo": "Tempo", "oxygen": "Oxygen Lab", "lanes": "Fast Lanes", "target": "Daily Target",
    "vitals": "Vital Signs", "trail": "Trail Map", "studio": "Studio", "circuit": "Circuit",
    "eclipse": "Eclipse", "ridge": "Blue Hour", "metro": "Metro", "vinyl": "Vinyl",
}
SAMPLES = {"time": "10:08", "date": "Thu · 17 Dec", "battery": "86%", "day": "17", "seconds": "32",
           "hours": "10", "minutes": "08", "heart": "72", "steps": "6420", "goal": "10000",
           "progress": "64%", "alerts": "3", "vo2": "44.2", "zone": "EET"}
FIELDS = {"date": ("%s · %d %s", ["DAY_OF_WEEK_S", "DAY", "MONTH_S"]),
          "battery": ("%d%%", ["BATTERY_PERCENT"]), "day": ("%d", ["DAY"]),
          "heart": ("%s", ["HEART_RATE_Z"]), "steps": ("%d", ["STEP_COUNT"]),
          "goal": ("%d", ["STEP_GOAL"]), "progress": ("%d%%", ["STEP_PERCENT"]),
          "alerts": ("%d", ["UNREAD_NOTIFICATION_COUNT"]), "zone": ("%s", ["TIMEZONE_ABB"])}
WHITE, MUTED, INK = "#ffffff", "#ccd0dd", "#131423"
S = 2  # Supersample the dial artwork, not the clock text.


def mix(a, b, t):
    return "#" + "".join(f"{round(x + (y - x) * t):02x}"
                         for x, y in zip(ImageColor.getrgb(a), ImageColor.getrgb(b)))


def xy(*values):
    return tuple(round(v * S) for v in values)


def point(radius, angle):
    return xy(225 + radius * math.sin(angle), 225 - radius * math.cos(angle))


def blank(w=450, h=450):
    return Image.new("RGBA", xy(w, h))


def glow(bg, accent, strength):
    y, x = np.ogrid[-225:225:1/S, -225:225:1/S]
    light = np.maximum(0, 1 - np.hypot(x, y + 34) / 275) ** 1.6
    rgb = np.array(ImageColor.getrgb(bg)) + light[..., None] * np.array(ImageColor.getrgb(accent)) * strength
    return Image.fromarray(rgb.clip(0, 255).astype("uint8")).convert("RGBA")


def label(draw, center, text, size, color, weight="bold"):
    font = ImageFont.truetype(str(FONT / f"outfit_{weight}.ttf"), size * S)
    draw.text(xy(*center), text, font=font, anchor="mm", fill=color)


def bezel(draw, color):
    for i in range(60):
        major = i % 5 == 0
        angle = math.tau * i / 60
        draw.line([point(183 if major else 195, angle), point(202, angle)],
                  color if major else "#646276", (4 if major else 2) * S)


def cascade(dest, paper, palette):
    """Simulate a board offline: WFF packages cannot execute a game engine."""
    bg, a, b, c = palette
    columns, rows = (8, 9) if paper else (12, 8)
    rng = random.Random(columns)
    cells = {}
    frames = []
    pitch = 6
    colors = [a, b, c, mix(a, WHITE, .52), mix(b, c, .45)]

    def frame(falling=(), color=WHITE, flash=()):
        img = Image.new("RGB", (columns*pitch, rows*pitch), bg)
        draw = ImageDraw.Draw(img)
        for x, y in cells.keys() | set(falling):
            fill = WHITE if y in flash else cells.get((x, y), color)
            px, py = pitch*x, pitch*(rows-1-y)
            draw.rectangle((px, py, px+4, py+4), fill)
            draw.line((px+1, py, px+3, py), mix(fill, WHITE, .5))
        frames.append(img)

    def rotate(shape):
        return [(y, max(p[0] for p in shape)-x) for x, y in shape]

    # Each wave tiles a band with complementary clusters. Shuffle independent
    # stacks, keeping each cap after its base. The last clear joins the first drop.
    elbow = [(0, 0), (1, 0), (0, 1)]
    stair = [(0, 0), (1, 0), (2, 0), (0, 1), (1, 1), (0, 2)]
    for wave in range(4):
        stacks = []
        x = 0
        while x < columns:
            width = rng.choice([n for n in (2, 3, 4) if columns-x >= n and columns-x-n != 1])
            if wave % 2 == 0:
                base = [(i, 0) for i in range(width)] + [(0, 1)]
                cap = [(i, 0) for i in range(width-1)]
                stacks.append([(x, base), (x+1, cap)])
            elif width == 3:
                stacks.append([(x, stair), (x+1, rotate(rotate(elbow)))])
            else:
                base = [(i, 0) for i in range(width)] + [(0, 1), (0, 2)]
                cap = [(i, j) for i in range(width-1) for j in range(2)]
                stacks.append([(x, base), (x+1, cap)])
            x += width
        while stacks:
            stack = rng.choice(stacks)
            target, shape = stack.pop(0)
            if not stack:
                stacks.remove(stack)
            color = rng.choice(colors)
            initial = rotate(rotate(rotate(shape)))
            x = (columns - max(i for i, _ in initial) - 1) // 2
            y = rows - max(j for _, j in initial + shape) - 1
            frame([(x+i, y+j) for i, j in initial], color)
            while True:
                x += (target > x) - (target < x)
                falling = [(x+i, y+j) for i, j in shape]
                assert all(0 <= i < columns and 0 <= j < rows and (i, j) not in cells for i, j in falling)
                frame(falling, color)
                if x == target and any(j == 0 or (i, j-1) in cells for i, j in falling):
                    break
                if y > 3 or x == target:
                    y -= 1
            cells.update(dict.fromkeys(falling, color))
            cleared = [j for j in range(rows) if all((i, j) in cells for i in range(columns))]
            if cleared:
                frame(flash=cleared)
                cells = {(i, j-sum(row < j for row in cleared)): col
                         for (i, j), col in cells.items() if j not in cleared}
                frame()
        assert not cells
    assert len(frames) * frames[0].width * frames[0].height * 4 < 7_000_000
    frames[0].save(dest / "cascade.gif", save_all=True, append_images=frames[1:], duration=160, loop=0)
    return frames[len(frames)//3]


def dial(face, theme):
    bg, a, b, c = PALETTES[theme]
    dest = ART / (face + theme) / "drawable-nodpi"
    dest.mkdir(parents=True, exist_ok=True)
    parts = []
    thumb = blank()

    def image(name, img, x=0, y=0, motion="", speed=0):
        w, h = img.width // S, img.height // S
        img.resize((w, h), Image.Resampling.LANCZOS).save(dest / f"{name}.webp", quality=94)
        parts.append(dict(kind="image", name=name, x=x, y=y, w=w, h=h, motion=motion, speed=speed))
        thumb.alpha_composite(img, xy(x, y))

    def text(kind, y, size, color=WHITE, weight="normal", x=225, width=380):
        parts.append(dict(kind=kind, x=x, y=y, size=size, color=color, weight=weight, w=width))
        label(ImageDraw.Draw(thumb), (x, y), SAMPLES[kind], size, color,
              "regular" if weight == "normal" else weight)

    base = glow(bg, a, .32)
    d = ImageDraw.Draw(base)
    if face in ("tetris", "tetromino"):
        paper = face == "tetris"
        if paper:
            ground = mix(b, "#fff5d5", .79)
            d.rectangle(xy(0, 0, 450, 450), ground)
            for x in range(0, 450, 18):
                for y in range(0, 450, 18):
                    d.ellipse(xy(x, y, x+2, y+2), mix(ground, INK, .17))
            d.ellipse(xy(15, 15, 435, 435), outline=INK, width=3*S)
            label(d, (225, 58), "B L O C K S", 19, INK, "black")
        else:
            label(d, (225, 58), "C A S C A D E", 16, b)
        w, h = (152, 171) if paper else (228, 152)
        left, top = 225-w//2, 219
        if paper:
            d.rounded_rectangle(xy(141, 211, 309, 398), 9*S, fill=bg, outline=INK, width=3*S)
            label(d, (92, 250), "BAT", 13, INK)
            label(d, (358, 250), "SEC", 13, INK)
        else:
            d.rounded_rectangle(xy(left-6, top-6, left+w+6, top+h+6), 7*S, bg, outline=a, width=2*S)
        image("dial", base)
        still = cascade(dest, paper, PALETTES[theme])
        still.save(dest / "cascade_still.webp", lossless=True)
        thumb.paste(still.resize(xy(w, h), Image.Resampling.NEAREST), xy(left, top))
        parts.append(dict(kind="cascade", x=left, y=top, w=w, h=h))
        ink = INK if paper else WHITE
        text("time", 118, 80, ink, "bold" if paper else "light")
        text("date", 176, 21, ink)
        if paper:
            text("battery", 278, 20, ink, "bold", 92, 82)
            text("seconds", 278, 20, ink, "bold", 358, 82)
        else:
            text("battery", 398, 19, MUTED)
    elif face in ("pulse", "stride", "summit", "relay", "tempo", "oxygen",
                  "lanes", "target", "vitals", "trail", "studio", "circuit"):
        # Labels belong to the themed artwork. Values are separate live WFF layers.
        values = []

        def metric(kind, x, y, size=32, width=128):
            caption = {"heart": "BPM", "steps": "STEPS", "goal": "GOAL", "progress": "DAILY",
                       "battery": "POWER", "alerts": "UNREAD", "vo2": "VO2 MAX", "zone": "ZONE"}[kind]
            label(d, (x, y-size//2-14), caption, 15, b)
            values.append((kind, y, size, WHITE, "bold", x, width))

        def track(y):
            d.rounded_rectangle(xy(95, y, 355, y+10), 5*S, mix(bg, b, .2))
            bar = blank(260, 10)
            ImageDraw.Draw(bar).rounded_rectangle(xy(0, 0, 260, 10), 5*S, b)
            return bar

        def panel(x, y, w, h, color):
            d.rounded_rectangle(xy(x-w/2, y-h/2, x+w/2, y+h/2), 20*S,
                                mix(bg, color, .13), outline=mix(bg, color, .5), width=2*S)

        bar_y = None
        if face == "pulse":
            bezel(d, b)
            metric("heart", 225, 118, 52)
            trace = [(64, 185), (144, 185), (159, 173), (173, 195), (188, 152),
                     (207, 209), (224, 172), (242, 185), (386, 185)]
            d.line([xy(x, y) for x, y in trace], b, 4*S)
            values += [("time", 254, 79, WHITE, "bold")]
            metric("steps", 225, 350, 29)
        elif face == "stride":
            for i in range(3):
                d.arc(xy(18+12*i, 18+12*i, 432-12*i, 432-12*i), 115, 245, [a, b, c][i], 6*S)
            values += [("time", 111, 63), ("date", 162, 22, MUTED)]
            metric("steps", 225, 241, 68, 294)
            bar_y = 292
            metric("progress", 162, 357, 26)
            metric("goal", 288, 357, 26)
        elif face in ("summit", "trail"):
            if face == "summit":
                for i, color in enumerate((a, c, b)):
                    points = [(0, 250), (88, 125), (132, 167), (208, 76), (276, 144), (320, 108), (450, 253)]
                    d.polygon([xy(x, y+i*27) for x, y in points] + [xy(450, 321), xy(0, 321)], mix(bg, color, .26))
                    d.line([xy(x, y+i*27) for x, y in points], color, 3*S)
                d.rectangle(xy(0, 285, 450, 450), bg)
                values += [("time", 230, 82, WHITE, "bold"), ("date", 58, 20)]
                metric("steps", 147, 343)
                metric("heart", 303, 343)
            else:
                for i in range(22):
                    d.line([xy(x, 68+i*16+35*math.sin(x/55+i*.19)+12*math.cos(x/27))
                            for x in range(0, 452, 3)], mix(bg, b, .16+i*.009), 2*S)
                d.ellipse(xy(62, 62, 388, 388), fill=bg, outline=b, width=3*S)
                values += [("time", 211, 76), ("date", 266, 20)]
                metric("zone", 225, 137, 24, 164)
                metric("steps", 225, 333, 27)
        elif face == "relay":
            for i in range(36):
                angle = math.tau*i/36
                d.line([point(190, angle), point(212, angle+.032)], [a, b, c][i//12], 7*S)
            values += [("time", 150, 88, WHITE, "bold")]
            for x, kind, color in [(143, "heart", c), (307, "steps", b)]:
                panel(x, 255, 148, 88, color)
                metric(kind, x, 269, 34)
            values += [("date", 343, 21)]
        elif face == "tempo":
            for i in range(60):
                angle = math.tau*i/60
                d.line([point(180 if i%5 else 167, angle), point(203, angle)], b if i%5 else c, 4*S)
            d.line(xy(223, 122, 223, 328), mix(bg, b, .45), 2*S)
            values += [("hours", 173, 84, WHITE, "bold", 147, 134),
                       ("minutes", 268, 84, MUTED, "light", 147, 134)]
            metric("heart", 298, 186, 36)
            metric("steps", 298, 288, 29)
        elif face == "oxygen":
            for i in range(3):
                d.arc(xy(80+i*11, 40+i*11, 370-i*11, 330-i*11), 202, 338, [b, a, c][i], 6*S)
            metric("vo2", 225, 151, 34, 214)
            values += [("time", 226, 82, WHITE, "bold")]
            d.line(xy(225, 299, 225, 361), b, 2*S)
            metric("heart", 151, 345)
            metric("steps", 299, 345)
        elif face == "lanes":
            values += [("time", 118, 72, WHITE, "bold")]
            for i, (kind, title) in enumerate([("steps", "STEPS"), ("heart", "BPM"), ("battery", "POWER")]):
                y = 201+63*i
                panel(225, y, 284, 54, [b, a, c][i])
                label(d, (151, y), title, 17, b)
                values.append((kind, y, 29, WHITE, "bold", 288, 142))
        elif face == "target":
            for i in range(3):
                r = 196-i*19
                d.arc(xy(225-r, 225-r, 225+r, 225+r), 130, 410, [a, c, b][i], 9*S)
            metric("progress", 225, 151, 38)
            values += [("time", 222, 74, WHITE, "bold")]
            bar_y = 270
            metric("steps", 225, 344, 36)
        elif face == "vitals":
            panel(225, 126, 234, 84, a)
            metric("vo2", 225, 139, 29, 206)
            values += [("time", 226, 86), ("battery", 396, 20)]
            for x, kind in [(150, "steps"), (300, "heart")]:
                panel(x, 323, 134, 83, b)
                metric(kind, x, 336, 31)
        elif face == "studio":
            d.ellipse(xy(14, 14, 436, 436), outline=a, width=4*S)
            values += [("date", 94, 23), ("time", 190, 110, WHITE, "light")]
            d.rounded_rectangle(xy(108, 264, 342, 268), 2*S, b)
            metric("alerts", 151, 336, 34)
            metric("steps", 299, 336, 34)
        else:
            for i in range(4):
                d.arc(xy(17, 17, 433, 433), i*90+6, i*90+84, [a, b, c, b][i], 8*S)
            values += [("time", 220, 84, WHITE, "bold")]
            for i, kind in enumerate(("battery", "alerts", "heart", "steps")):
                x, y = 149+(i%2)*152, 120+(i//2)*210
                panel(x, y, 138, 82, [a, b, c, b][i])
                metric(kind, x, y+13, 30)
        if bar_y is not None:
            bar = track(bar_y)
        image("dial", base)
        if bar_y is not None:
            image("progress", bar, 95, bar_y, "progress")
            thumb.paste(base.crop(xy(261, bar_y, 355, bar_y+10)), xy(261, bar_y))
        for value in values:
            text(*value)
    elif face == "eclipse":
        for r in range(196, 124, -1):
            d.ellipse(xy(225-r, 225-r, 225+r, 225+r), fill=mix(bg, a, ((196-r)/72)**2))
        d.ellipse(xy(99, 99, 351, 351), fill=b)
        d.ellipse(xy(85, 84, 346, 345), fill=bg)
        d.ellipse(xy(306, 302, 326, 322), fill=WHITE)
        image("dial", base)
        text("time", 215, 72, WHITE, "light")
        text("date", 266, 18, MUTED)
    elif face == "ridge":
        d.ellipse(xy(159, 180, 291, 312), fill=b)
        for i in range(6):
            crest = [xy(x, 227 + 28*i + math.sin(x/64+i*2)*28 + math.cos(x/27+i)*9) for x in range(0, 455, 5)]
            d.polygon(crest + [xy(455, 450), xy(0, 450)], fill=mix(a, bg, .13+i*.16))
            d.line(crest, mix(c, bg, i*.16), S)
        image("dial", base)
        text("date", 78, 20)
        text("time", 133, 76, WHITE, "bold")
        text("zone", 385, 19, MUTED, "bold")
    elif face == "metro":
        for x, color, shift in [(75, a, 0), (93, b, 22), (111, c, 44)]:
            d.line([xy(x, 0), xy(x, 254-shift), xy(x+92, 346-shift), xy(450, 346-shift)], color, 7*S)
            for y in (122, 181, 240-shift):
                d.ellipse(xy(x-6, y-6, x+6, y+6), bg, WHITE, 2*S)
        label(d, (219, 227), "STEPS", 16, b)
        label(d, (319, 227), "POWER", 16, c)
        image("dial", base)
        text("time", 166, 68, WHITE, "bold", 259, 280)
        text("steps", 258, 25, WHITE, "normal", 219, 94)
        text("battery", 258, 25, WHITE, "normal", 319, 94)
        text("date", 378, 18)
    elif face == "vinyl":
        for r in range(108, 214, 5):
            d.ellipse(xy(225-r, 225-r, 225+r, 225+r), outline=mix(bg, a, .32 + .15*math.sin(r/8)), width=2*S)
        d.ellipse(xy(122, 122, 328, 328), mix(bg, a, .42), b, 2*S)
        image("dial", base)
        shine = blank()
        brush = ImageDraw.Draw(shine)
        for r in range(116, 212, 5):
            for start in (12, 192):
                brush.arc(xy(225-r, 225-r, 225+r, 225+r), start, start+28, mix(a, c, (r-116)/100), 2*S)
        image("grooves", shine, motion="rotate", speed=6)
        text("time", 219, 58, WHITE, "bold")
        text("date", 264, 15, MUTED)
    elif face == "analog":
        bezel(d, b)
        d.ellipse(xy(14, 14, 436, 436), outline=mix(a, bg, .4), width=2*S)
        for value, x, y in [("12", 225, 71), ("3", 379, 225), ("6", 225, 379), ("9", 71, 225)]:
            label(d, (x, y), value, 30, WHITE, "medium")
        label(d, (225, 138), "C O L I B R Y", 14, b)
        d.rounded_rectangle(xy(303, 206, 349, 244), 6*S, WHITE)
        image("dial", base)
        text("day", 225, 22, INK, "bold", 326, 46)
        text("battery", 318, 19, MUTED)
        for name, angle, width, length, tail in [
            ("hour_hand", 304, 16, 103, 17), ("minute_hand", 48, 10, 161, 19),
            ("second_hand", 156, 6, 178, 32),
        ]:
            parts.append(dict(kind="hand", name=name, w=width, length=length, tail=tail))
            hand = Image.open(OUT / f"main/res/drawable-nodpi/{name}.png").resize(xy(width, length+tail))
            layer = blank()
            layer.alpha_composite(hand, xy(225-width/2, 225-length))
            thumb.alpha_composite(layer.rotate(-angle, resample=Image.Resampling.BICUBIC))
        hub = blank(18, 18)
        ImageDraw.Draw(hub).ellipse(xy(0, 0, 18, 18), INK, outline=b, width=4*S)
        image("hub", hub, 216, 216)
    elif face == "flip":
        bezel(d, b)
        label(d, (225, 91), "C O L I B R Y", 15, b)
        d.rounded_rectangle(xy(118, 291, 332, 336), 22*S, mix(bg, a, .45))
        image("dial", base)
        for x, kind in [(142, "hours"), (308, "minutes")]:
            card = blank(154, 120)
            cd = ImageDraw.Draw(card)
            cd.rounded_rectangle(xy(0, 0, 154, 120), 14*S, "#f5efe0")
            cd.rounded_rectangle(xy(0, 58, 154, 120), 14*S, "#e5ddcc")
            cd.rectangle(xy(0, 58, 154, 77), "#e5ddcc")
            image(kind, card, x-77, 149, "flip" if kind == "minutes" else "")
            text(kind, 209, 94, INK, "bold", x, 154)
        seams = blank(320, 3)
        ImageDraw.Draw(seams).rectangle(xy(0, 0, 320, 3), "#14111b99")
        image("seams", seams, 65, 208)
        text("battery", 124, 19, MUTED)
        text("date", 313, 22, WHITE, "bold", width=204)
    else:
        if face == "digital":
            d.rounded_rectangle(xy(183, 297, 267, 302), 2*S, b)
            d.arc(xy(16, 16, 434, 434), 220, 320, a, 3*S)
        if face == "orbit":
            for radius, color in [(128, a), (165, b), (201, c)]:
                d.ellipse(xy(225-radius, 225-radius, 225+radius, 225+radius),
                          outline=mix(bg, color, .52), width=2*S)
        image("dial", base)
        if face == "aurora":
            for layer, color in enumerate([a, b, c]):
                wave = blank(450, 520)
                wd = ImageDraw.Draw(wave)
                for line in range(44):
                    path = [xy(x, 135 + 103*layer + line*1.25 +
                               54*math.sin(x/90 + layer*2 + line/98)) for x in range(0, 452, 3)]
                    wd.line(path, color + f"{round(165*(1-line/44)):02x}", 2*S)
                image(f"ribbon{layer}", wave.filter(ImageFilter.GaussianBlur(3*S)),
                      0, -35, "wave", [1, -2, 3][layer])
        if face == "orbit":
            for i, (radius, color, rate) in enumerate([(128, a, 6), (165, b, -6), (201, c, 12)]):
                ring = blank()
                rd = ImageDraw.Draw(ring)
                for j in range(3+i):
                    x, y = point(radius, i*1.45 + j*math.tau/(3+i))
                    for r, fill in [(12, color+"44"), (6, color), (2, WHITE)]:
                        rd.ellipse((x-r*S, y-r*S, x+r*S, y+r*S), fill)
                image(f"orbit{i}", ring, motion="rotate", speed=rate)
        if face == "equalizer":
            for k in range(2):
                ring = blank()
                rd = ImageDraw.Draw(ring)
                for i in range(k, 60, 2):
                    angle = i*math.tau/60
                    height = 16 + 38*abs(math.sin(i*.65))
                    colors = (a, b, c, a)
                    color = mix(colors[i//20], colors[i//20+1], i%20/20)
                    rd.line([point(148, angle), point(148+height, angle)], color, 6*S)
                image(f"bars{k}", ring, motion="pulse", speed=1 if k else -1)
        if face == "starfield":
            stars = blank()
            sd = ImageDraw.Draw(stars)
            rng = random.Random(7)
            for _ in range(130):
                angle, radius = rng.uniform(0, math.tau), rng.uniform(118, 226)
                sd.line([point(radius-14, angle), point(radius, angle)], rng.choice([b, WHITE, c])+"80", S)
                x, y = point(radius, angle)
                r = rng.choice([2, 3, 5])
                sd.ellipse((x-r, y-r, x+r, y+r), WHITE)
            image("stars", stars, motion="rotate", speed=6)
        if face == "matrix":
            rng = random.Random(27)
            rain = blank(450, 650)
            rd = ImageDraw.Draw(rain)
            for col in range(20):
                shift = rng.randrange(10)
                for row in range(10):
                    glyph = rng.choice("013579ABCDE")
                    color = mix(bg, b, 1-((row+shift) % 10)*.095)
                    for offset in range(0, 650, 200):
                        label(rd, (16+22*col, offset+row*20+10), glyph, 16, color)
            image("rain", rain, 0, -200, "rain", 200)
            panel = blank(286, 148)
            ImageDraw.Draw(panel).rounded_rectangle(xy(0, 0, 285, 147), 18*S, bg, outline=b, width=2*S)
            image("panel", panel, 82, 151)
        if face in ("aurora", "equalizer"):
            badge = blank(160, 30)
            label(ImageDraw.Draw(badge), (80, 15), "A U R O R A" if face == "aurora" else "P U L S E", 16, b)
            image("badge", badge, 145, 137)
        size = {"digital": 122, "orbit": 67, "matrix": 76, "aurora": 89}.get(face, 78)
        text("time", 212, size, WHITE, "bold" if face == "matrix" else "light")
        text("date", 334 if face == "digital" else 267, 21, WHITE, width=228)
        if face == "digital":
            text("battery", 108, 21, MUTED)
    thumb.resize((360, 360), Image.Resampling.LANCZOS).save(dest / "preview.webp", quality=92)
    return parts


def element(parent, tag, **attrs):
    return ET.SubElement(parent, tag, {k: str(v) for k, v in attrs.items()})


def motion(part, node):
    t = "[SECOND_MILLISECOND]"
    speed = part["speed"]

    def transform(target, value):
        element(node, "Transform", target=target, value=value)

    kind = part["motion"]
    if kind == "rotate":
        transform("angle", f"{speed} * {t}")
    elif kind == "pulse":
        for axis in ["scaleX", "scaleY"]:
            transform(axis, f"1 + {speed * .055} * sin({t} * 3.141593)")
    elif kind == "wave":
        transform("y", f"-35 + 28 * sin({speed} * {t} * 0.314159)")
    elif kind == "progress":
        node.set("pivotX", "0")
        transform("scaleX", "[STEP_PERCENT] / 100.0")
    elif kind == "rain":
        transform("y", f"-200 + 50 * ({t} % 4)")
    elif kind == "flip":
        transform("scaleY", f"clamp(0.08 + 2.8 * {t}, 0.08, 1)")


def ambient_layout(face, parts):
    # Keep the dial's clock placement without seconds, animation or sensor data.
    clocks = []
    for part in parts:
        if part["kind"] not in ("hours", "minutes", "time"):
            continue
        clocks.append(dict(part, color="#959da8", weight="light", size=min(part["size"], 80),
                           y=max(145, part["y"])))
    if not clocks:
        clocks.append(dict(kind="time", x=225, y=225, w=360, size=68, weight="light", color="#959da8"))
    if face == "tempo":
        for clock in clocks:
            clock["x"] = 225
    y = 355 if face == "tempo" else 116 if min(clock["y"] for clock in clocks) >= 210 else 326
    return clocks + [dict(kind="date", x=225, y=y, w=280, size=20, weight="normal", color="#737b86")]


def wff(face, parts):
    root = ET.Element("WatchFace", width="450", height="450", clipShape="CIRCLE")
    element(root, "Metadata", key="CLOCK_TYPE", value="ANALOG" if face == "analog" else "DIGITAL")
    scene = element(root, "Scene", backgroundColor="#ff000000")
    normal = element(scene, "Group", name="interactive", x=0, y=0, width=450, height=450)
    element(normal, "Variant", mode="AMBIENT", target="alpha", value=0)
    analog = None
    for part in parts:
        kind, width = part["kind"], part["w"]
        if kind == "image":
            node = element(normal, "PartImage", x=part["x"], y=part["y"], width=width,
                           height=part["h"], pivotX=.5, pivotY=.5)
            if part["motion"]:
                element(node, "Variant", mode="AMBIENT", target="alpha", value=0)
            motion(part, node)
            element(node, "Image", resource=part["name"])
        elif kind == "cascade":
            node = element(normal, "PartAnimatedImage", x=part["x"], y=part["y"], width=width, height=part["h"])
            element(node, "Variant", mode="AMBIENT", target="alpha", value=0)
            element(node, "AnimationController", play="ON_VISIBLE", repeat="TRUE", resumePlayBack="FALSE",
                    beforePlaying="HIDE", afterPlaying="HIDE")
            element(node, "AnimatedImage", resource="cascade", format="AGIF", thumbnail="cascade_still")
        elif kind == "vo2":
            # VO2 max is provider data, not a native WFF expression.
            bounds = dict(x=0, y=0, width=width, height=58)
            slot = element(scene, "ComplicationSlot", slotId=1, supportedTypes="SHORT_TEXT EMPTY",
                           x=part["x"]-width//2, y=part["y"]-29, width=width, height=58, isCustomizable="TRUE")
            element(slot, "BoundingBox", **bounds)
            for status in ("SHORT_TEXT", "EMPTY"):
                comp = element(slot, "Complication", type=status)
                text = element(element(comp, "PartText", **bounds), "Text", align="CENTER", maxLines=1)
                font = element(text, "Font", family="SYNC_TO_DEVICE", size=part["size"], color=WHITE, weight="BOLD")
                if status == "SHORT_TEXT":
                    template = element(font, "Template")
                    template.text = "%s"
                    element(template, "Parameter", expression="[COMPLICATION.TEXT]")
                else:
                    font.text = "—"
            element(slot, "Variant", mode="AMBIENT", target="alpha", value=0)
        elif kind == "hand":
            if analog is None:
                analog = element(normal, "AnalogClock", x=0, y=0, width=450, height=450)
            length = part["length"]
            height = length + part["tail"]
            tag = part["name"].split("_")[0].title() + "Hand"
            element(analog, tag, resource=part["name"], x=225-width//2, y=225-length,
                    width=width, height=height, pivotX=.5, pivotY=round(length/height, 6))
        else:
            size = part["size"]
            height = 2*round(size*.72)
            bounds = dict(x=part["x"]-width//2, y=part["y"]-height//2, width=width, height=height)
            if kind in ("time", "hours", "minutes", "seconds"):
                container = normal
                if kind == "minutes":
                    container = element(normal, "Group", name="minuteCard", **bounds, pivotX=.5, pivotY=.5)
                    motion(dict(motion="flip", speed=0), container)
                    bounds.update(x=0, y=0)
                clock = element(container, "DigitalClock", **bounds)
                text = element(clock, "TimeText", x=0, y=0, width=width, height=height,
                               format={"time": "hh:mm", "hours": "hh", "minutes": "mm", "seconds": "ss"}[kind],
                               hourFormat="SYNC_TO_DEVICE", align="CENTER")
            else:
                text = element(element(normal, "PartText", **bounds), "Text", align="CENTER", maxLines=1)
            font = element(text, "Font", family="SYNC_TO_DEVICE", size=size,
                           weight=part["weight"].upper(), color=part["color"])
            if kind in FIELDS:
                fmt, fields = FIELDS[kind]
                template = element(font, "Template")
                template.text = fmt
                for field in fields:
                    element(template, "Parameter", expression=f"[{field}]")
    ambient = element(scene, "Group", name="ambient", x=0, y=0, width=450, height=450, alpha=0)
    element(ambient, "Variant", mode="AMBIENT", target="alpha", value=255)
    for part in ambient_layout(face, parts):
        w, h = part["w"], 2*round(part["size"]*.72)
        box = dict(x=part["x"]-w//2, y=part["y"]-h//2, width=w, height=h)
        if part["kind"] == "date":
            text = element(element(ambient, "PartText", **box), "Text", align="CENTER", maxLines=1)
        else:
            fmt = {"time": "hh:mm", "hours": "hh", "minutes": "mm"}[part["kind"]]
            text = element(element(ambient, "DigitalClock", **box), "TimeText", x=0, y=0, width=w, height=h,
                           format=fmt, hourFormat="SYNC_TO_DEVICE", align="CENTER")
        font = element(text, "Font", family="SYNC_TO_DEVICE", size=part["size"],
                       weight=part["weight"].upper(), color=part["color"])
        if part["kind"] == "date":
            template = element(font, "Template")
            template.text = FIELDS["date"][0]
            for field in FIELDS["date"][1]:
                element(template, "Parameter", expression=f"[{field}]")
    return root


def main(reuse_art=False):
    ambient = {}
    for face, title in TITLES.items():
        source = ART / f"{face}.json"
        if reuse_art and source.exists():
            layout = json.loads(source.read_text(encoding="utf-8"))
        else:
            layout = dial(face, "")
            for theme in list(PALETTES)[1:]:
                if dial(face, theme) != layout:
                    raise ValueError(f"{face} layout differs for {theme}")
            source.write_text(json.dumps(layout, indent=2) + "\n", encoding="utf-8")
        ambient[face] = ambient_layout(face, layout)
        res = OUT / face / "res"
        (res / "values").mkdir(parents=True, exist_ok=True)
        (res / "raw").mkdir(exist_ok=True)
        (res / "values/strings.xml").write_text(
            f'<resources><string name="app_name">{title}</string></resources>\n', encoding="utf-8")
        root = wff(face, layout)
        if root.find(".//ComplicationSlot") is not None:
            # Override the default non-editable picker metadata for these flavors.
            (res / "xml").mkdir(exist_ok=True)
            info = ET.parse(OUT / "main/res/xml/watch_face_info.xml")
            info.find("Editable").set("value", "true")
            info.write(res / "xml/watch_face_info.xml", encoding="utf-8", xml_declaration=True)
        ET.indent(root)
        # Indentation in mixed-content Template/Font elements is visible text.
        for template in root.iter("Template"):
            for param in template:
                param.tail = None
            template.tail = None
        for font in root.iter("Font"):
            if len(font):
                font.text = None
        (res / "raw/watchface.xml").write_text(ET.tostring(root, encoding="unicode") + "\n", encoding="utf-8")
    (ART.parent / "ambient.json").write_text(json.dumps(ambient, indent=2) + "\n", encoding="utf-8")
    print(f"Generated {len(TITLES)} layouts in {len(PALETTES)} themes.")


if __name__ == "__main__":
    main()
