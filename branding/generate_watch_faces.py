"""Generates the Watch Face Format XML for the ten Colibry watch faces.

Run from anywhere:  python branding/generate_watch_faces.py
The output lives in Colibry Watch/watchface/src/<flavor>/res/raw/watchface.xml.
"""
from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image, ImageColor, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "Colibry Watch" / "watchface" / "src"

INK = "#ff2b2a1c"
PAPER = "#ffe8e9cb"
WHITE = "#ffffffff"

BLOCKS = ["#ff8a2be2", "#ff00a6a6", "#ffd43f00", "#ff007a4d", "#ffb0006e"]


def rect(x, y, w, h, r, color, alpha=255, hide=True):
    variant = '\n      <Variant mode="AMBIENT" target="alpha" value="0"/>' if hide else ""
    return (
        f'    <PartDraw x="{x:.0f}" y="{y:.0f}" width="{w:.0f}" height="{h:.0f}" '
        f'pivotX="0.5" pivotY="0.5" alpha="{alpha}">{variant}\n'
        f'      <RoundRectangle x="0" y="0" width="{w:.0f}" height="{h:.0f}" '
        f'cornerRadiusX="{r:.0f}" cornerRadiusY="{r:.0f}">\n'
        f'        <Fill color="{color}"/>\n'
        f'      </RoundRectangle>\n'
        f'    </PartDraw>'
    )


def circle(cx, cy, d, color, alpha=255, hide=True):
    return rect(cx - d / 2, cy - d / 2, d, d, d / 2, color, alpha, hide)


def text(x, y, w, h, value, size, color, weight="NORMAL", alpha=255, hide=True):
    variant = '\n      <Variant mode="AMBIENT" target="alpha" value="0"/>' if hide else ""
    return (
        f'    <PartText x="{x:.0f}" y="{y:.0f}" width="{w:.0f}" height="{h:.0f}" '
        f'pivotX="0.5" pivotY="0.5" alpha="{alpha}">{variant}\n'
        f'      <Text align="CENTER" ellipsis="FALSE">\n'
        f'        <Font family="SYNC_TO_DEVICE" size="{size}" weight="{weight}" '
        f'slant="NORMAL" color="{color}">{value}</Font>\n'
        f'      </Text>\n'
        f'    </PartText>'
    )


def clock(y, h, size, color, light=False):
    if not light:
        return (
            f'    <DigitalClock x="75" y="{y}" width="300" height="{h}" '
            f'pivotX="0.5" pivotY="0.5">\n'
            f'      <TimeText x="0" y="0" width="300" height="{h}" format="hh:mm" '
            f'hourFormat="SYNC_TO_DEVICE" align="CENTER">\n'
            f'        <Font family="SYNC_TO_DEVICE" size="{size}" weight="NORMAL" '
            f'slant="NORMAL" color="{color}"/>\n'
            f'      </TimeText>\n'
            f'    </DigitalClock>'
        )
    return (
        f'    <DigitalClock x="75" y="{y}" width="300" height="{h}" '
        f'pivotX="0.5" pivotY="0.5">\n'
        f'      <TimeText x="0" y="0" width="300" height="{h}" format="hh:mm" '
        f'hourFormat="SYNC_TO_DEVICE" align="CENTER">\n'
        f'        <Variant mode="AMBIENT" target="alpha" value="0"/>\n'
        f'        <Font family="SYNC_TO_DEVICE" size="{size}" weight="NORMAL" '
        f'slant="NORMAL" color="{color}"/>\n'
        f'      </TimeText>\n'
        f'      <TimeText x="0" y="0" width="300" height="{h}" format="hh:mm" '
        f'hourFormat="SYNC_TO_DEVICE" align="CENTER" alpha="0">\n'
        f'        <Variant mode="AMBIENT" target="alpha" value="255"/>\n'
        f'        <Font family="SYNC_TO_DEVICE" size="{size}" weight="NORMAL" '
        f'slant="NORMAL" color="{WHITE}"/>\n'
        f'      </TimeText>\n'
        f'    </DigitalClock>'
    )


def doc(bg, parts, clock_type="DIGITAL"):
    return (
        '<?xml version="1.0"?>\n'
        '<WatchFace width="450" height="450" clipShape="CIRCLE">\n'
        f'  <Metadata key="CLOCK_TYPE" value="{clock_type}"/>\n'
        f'  <Scene backgroundColor="{bg}">\n'
        '    <Variant mode="AMBIENT" target="backgroundColor" value="#ff000000"/>\n'
        + "\n".join(parts)
        + "\n  </Scene>\n</WatchFace>\n"
    )


def write(face, content):
    path = OUT / face / "res" / "raw" / "watchface.xml"
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")


# --------------------------------------------------------------------- faces


def tetris():
    parts = [
        text(95, 42, 260, 44, "TETRIS", 28, INK, "ULTRA_BOLD"),
        clock(88, 130, 86, INK, light=True),
        rect(125, 228, 200, 176, 10, INK),
        rect(133, 236, 184, 160, 6, PAPER),
    ]
    rng = random.Random(1989)
    grid = [[0] * 8 for _ in range(7)]
    for _ in range(26):
        grid[rng.randrange(7)][rng.randrange(8)] = rng.randrange(1, 6)
    for row in range(7):
        for col in range(8):
            value = grid[row][col]
            if value:
                parts.append(rect(137 + col * 22, 240 + row * 22, 20, 20, 4, BLOCKS[value - 1]))
    parts.append(text(78, 300, 70, 24, "BAT", 13, INK, "BOLD"))
    parts.append(text(302, 300, 70, 24, "LVL", 13, INK, "BOLD"))
    parts.append(text(95, 416, 260, 24, "COLIBRY", 14, INK, "BOLD"))
    return doc(PAPER, parts)


def flip():
    parts = []
    for index in range(12):
        angle = math.radians(index * 30)
        x = 225 + math.sin(angle) * 190 - 3
        y = 225 - math.cos(angle) * 190 - 9
        parts.append(rect(x, y, 6, 18 if index % 3 == 0 else 10, 3, "#66ffffff"))
    for index in range(4):
        x = 56 + index * 86
        parts.append(rect(x, 150, 80, 112, 14, "#ffede6d6"))
        parts.append(rect(x + 10, 158, 60, 96, 8, "#ff1a1420"))
        parts.append(rect(x + 10, 204, 60, 3, 1, "#ffede6d6"))
    parts.append(clock(165, 90, 62, WHITE))
    parts.append(rect(150, 300, 150, 26, 13, "#ffffffff", hide=False))
    parts.append(text(150, 300, 150, 26, "COLIBRY", 14, "#ff120c18", "BOLD", hide=False))
    parts.append(text(150, 350, 150, 20, "FLIP CLOCK", 12, "#99ffffff", "BOLD"))
    return doc("#ff120c18", parts)


def aurora():
    parts = [
        rect(20, 150, 410, 90, 45, "#66ff00e0"),
        rect(80, 220, 320, 74, 37, "#668a2be2"),
        rect(10, 100, 290, 62, 31, "#55ff2e93"),
        rect(140, 260, 240, 54, 27, "#4400ffe0"),
        circle(90, 95, 8, "#cc00ffe0"),
        circle(340, 300, 6, "#aaff2e93"),
        circle(320, 120, 5, "#99ffffff"),
        clock(165, 100, 72, WHITE),
        text(150, 330, 150, 22, "AURORA", 14, "#aa00ffe0", "BOLD"),
    ]
    return doc("#ff050912", parts)


def orbit():
    parts = [
        circle(225, 225, 382, "#40ff00e0"),
        circle(225, 225, 352, "#ff080312"),
        circle(225, 225, 300, "#408a2be2"),
        circle(225, 225, 278, "#ff080312"),
        circle(225, 225, 230, "#40ff2e93"),
        circle(225, 225, 212, "#ff080312"),
    ]
    for index, (radius, color) in enumerate([(191, "#ffff00e0"), (150, "#ff8a2be2"), (115, "#ffff2e93")]):
        angle = math.radians(40 + index * 120)
        parts.append(circle(225 + math.cos(angle) * radius, 225 + math.sin(angle) * radius, 16, color))
    parts.append(clock(175, 90, 58, WHITE))
    parts.append(text(150, 290, 150, 22, "ORBIT", 14, "#aa8a2be2", "BOLD"))
    return doc("#ff080312", parts)


def analog():
    parts = [
        circle(225, 225, 430, "#ff1a1226"),
        circle(225, 225, 400, "#ff0f0714"),
    ]
    for index in range(12):
        angle = math.radians(index * 30)
        length = 20 if index % 3 == 0 else 12
        x = 225 + math.sin(angle) * 178 - 2
        y = 225 - math.cos(angle) * 178 - length / 2
        parts.append(rect(x, y, 4, length, 2, "#ccffffff" if index % 3 == 0 else "#55ffffff", hide=False))
    parts.append(
        '    <AnalogClock x="0" y="0" width="450" height="450">\n'
        '      <HourHand resource="hour_hand" x="215" y="55" width="20" height="190" '
        'pivotX="0.5" pivotY="0.921" />\n'
        '      <MinuteHand resource="minute_hand" x="217" y="25" width="16" height="220" '
        'pivotX="0.5" pivotY="0.9" />\n'
        '      <SecondHand resource="second_hand" x="221" y="5" width="8" height="245" '
        'pivotX="0.5" pivotY="0.857" tintColor="#ffff2e93" />\n'
        '    </AnalogClock>'
    )
    parts.append(text(140, 320, 170, 24, "HERITAGE", 14, "#99ffffff", "BOLD", hide=False))
    return doc("#ff0f0714", parts, clock_type="ANALOG")


def digital():
    parts = [
        clock(145, 160, 118, WHITE),
        rect(145, 310, 160, 5, 2, "#ff00ffe0"),
        text(125, 336, 200, 24, "COLIBRY", 16, "#99ffffff", "BOLD"),
        circle(365, 120, 8, "#ffff2e93"),
    ]
    return doc("#ff0a0812", parts)


def equalizer():
    parts = []
    colors = ["#ff00ffe0", "#ff8a2be2", "#ffff2e93"]
    for index in range(24):
        height = 24 + int(abs(math.sin(index * 0.7)) * 96)
        x = 25 + index * 17
        color = colors[index % 3]
        parts.append(rect(x, 400 - height, 10, height, 5, color, 220))
    clock_parts = [clock(170, 90, 66, WHITE), text(150, 272, 150, 22, "PULSE", 14, "#aa00ffe0", "BOLD")]
    return doc("#ff06040c", parts + clock_parts)


def starfield():
    parts = []
    rng = random.Random(7)
    for _ in range(58):
        x, y = rng.randrange(30, 420), rng.randrange(30, 420)
        size = rng.choice([3, 3, 4, 5, 7])
        alpha = rng.choice(["44", "66", "99", "cc", "ff"])
        color = rng.choice(["#ffffff", "#00ffe0", "#8a2be2"])
        parts.append(circle(x, y, size, f"#{alpha}{color[1:]}"))
    parts.append(circle(340, 95, 58, "#ff1a2a4a"))
    parts.append(circle(340, 95, 44, "#ff03040a"))
    parts.append(clock(175, 90, 62, WHITE))
    parts.append(text(150, 286, 150, 22, "STARLIGHT", 14, "#aa8a2be2", "BOLD"))
    return doc("#ff03040a", parts)


def matrix():
    parts = []
    rng = random.Random(27)
    for column in range(14):
        x = 20 + column * 30
        for row in range(9):
            if rng.random() < 0.25:
                continue
            y = rng.randrange(60, 380)
            shade = rng.choice(["#3300ff66", "#6600ff66", "#aa00ff66", "#dd00ff88"])
            parts.append(rect(x, y, 8, 14, 2, shade))
    parts.append(rect(95, 172, 260, 112, 18, "#dd020503"))
    parts.append(clock(185, 84, 62, "#ffb6ffcf"))
    parts.append(text(150, 300, 150, 22, "MATRIX", 14, "#aa00ff66", "BOLD"))
    return doc("#ff020503", parts)


def tetromino():
    parts = []
    rng = random.Random(27)
    heights = [0] * 12
    for column in range(12):
        height = rng.randrange(0, 4)
        heights[column] = height
        for row in range(height):
            parts.append(rect(58 + column * 28, 400 - row * 28, 26, 26, 5, BLOCKS[(column + row) % 5], 210))
    parts.append(clock(108, 100, 76, WHITE))
    parts.append(text(150, 225, 150, 22, "TETROMINO", 14, "#aa8a2be2", "BOLD"))
    return doc("#ff0a0714", parts)


FACES = {
    "tetris": tetris,
    "flip": flip,
    "aurora": aurora,
    "orbit": orbit,
    "analog": analog,
    "digital": digital,
    "equalizer": equalizer,
    "starfield": starfield,
    "matrix": matrix,
    "tetromino": tetromino,
}


def hand(name, width, height, inset, color):
    # Watch face hands are bitmap assets; vector XML is not accepted by the
    # Watch Face Push validator for hand resources.
    image = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    tip = width / 2
    points = [
        (tip, 0),
        (width - inset, height * 0.14),
        (tip + inset, height),
        (tip - inset, height),
        (inset, height * 0.14),
    ]
    draw.polygon(points, fill=ImageColor.getrgb(color) + (255,))
    path = OUT / "main" / "res" / "drawable-nodpi" / f"{name}.png"
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path)


def main():
    for face, builder in FACES.items():
        write(face, builder())
    hand("hour_hand", 20, 190, 4, "#ffffff")
    hand("minute_hand", 16, 220, 3, "#ffffff")
    hand("second_hand", 8, 245, 1, "#ff2e93")
    print(f"Generated {len(FACES)} Watch Face Format faces in {OUT}")


if __name__ == "__main__":
    main()
