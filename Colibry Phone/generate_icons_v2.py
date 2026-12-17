#!/usr/bin/env python3
"""
Generate authentic brand-style and skeuomorphic preset icons.
KEEP: icon_htc, icon_pro, icon_modern, icon_minimal, icon_material, icon_oxygen, icon_aurora, icon_default
RECREATE: samsung, huawei, android, ios, pixel, oneui, miui, classic, dialer, call, contact, retro, neon
"""

import os
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance

SIZE = 1024
ASSETS = "assets"

# ---------------------------------------------------------------------------
# Core helpers
# ---------------------------------------------------------------------------
def make_mask_circle(size):
    m = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(m)
    d.ellipse([0, 0, size-1, size-1], fill=255)
    return m

def make_mask_rounded(size, radius_factor=0.22):
    m = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(m)
    r = int(size * radius_factor)
    d.rounded_rectangle([0, 0, size-1, size-1], radius=r, fill=255)
    return m

def make_mask_squircle(size, factor=0.22):
    return make_mask_rounded(size, factor)

def add_drop_shadow(draw, size, shadow_radius=40, opacity=60):
    """Not used directly; we composite shadow layers instead."""
    pass

def glossy_highlight(bg_draw, size, intensity=80):
    """Add a top glossy highlight bar (skeuomorphic effect)."""
    h = int(size * 0.35)
    for y in range(h):
        alpha = int(intensity * (1 - y / h))
        bg_draw.line([(0, y), (size, y)], fill=(255, 255, 255, alpha), width=1)

def inner_shadow_circle(draw, size, color=(0,0,0,40), width=8):
    """Draw a subtle inner ring shadow for depth."""
    r = size // 2 - width // 2
    cx = size // 2
    for i in range(width):
        alpha = int(50 * (1 - i / width))
        c = (*color[:3], alpha)
        draw.ellipse([cx - r + i, cx - r + i, cx + r - i, cx + r - i], outline=c, width=1)

def inner_shadow_rounded(draw, size, radius_factor=0.22, color=(0,0,0,50), width=6):
    r = int(size * radius_factor)
    for i in range(width):
        alpha = int(60 * (1 - i / width))
        c = (*color[:3], alpha)
        draw.rounded_rectangle([i, i, size-1-i, size-1-i], radius=max(0, r-i), outline=c, width=1)

def draw_phone_handset(draw, cx, cy, scale, color, thickness=1.0):
    """Draw a classic phone handset shape centered at (cx, cy)."""
    s = scale
    # Handset outline points (relative to center)
    points = [
        (cx - 0.18*s, cy - 0.35*s),  # top left ear
        (cx - 0.28*s, cy - 0.15*s),  # ear curve
        (cx - 0.30*s, cy + 0.05*s),  # left side
        (cx - 0.22*s, cy + 0.25*s),  # lower left
        (cx - 0.08*s, cy + 0.42*s),  # bottom left mouth
        (cx + 0.05*s, cy + 0.48*s),  # bottom mouth tip
        (cx + 0.20*s, cy + 0.38*s),  # bottom right mouth
        (cx + 0.32*s, cy + 0.15*s),  # right lower
        (cx + 0.30*s, cy - 0.10*s),  # right side
        (cx + 0.15*s, cy - 0.30*s),  # top right
        (cx + 0.02*s, cy - 0.38*s),  # top center
    ]
    draw.polygon(points, fill=color)
    # Inner highlight for depth
    hl = [(x, y - 0.03*s) for x, y in points]
    hl_color = (*color[:3], 60) if len(color) == 4 else (*color, 60)
    draw.polygon(hl, fill=hl_color)

def draw_simple_phone(draw, cx, cy, scale, color):
    """Simple flat phone handset for modern icons."""
    s = scale
    # Main body
    draw.polygon([
        (cx - 0.15*s, cy - 0.45*s),
        (cx + 0.05*s, cy - 0.35*s),
        (cx + 0.25*s, cy - 0.05*s),
        (cx + 0.28*s, cy + 0.15*s),
        (cx + 0.15*s, cy + 0.35*s),
        (cx - 0.05*s, cy + 0.45*s),
        (cx - 0.22*s, cy + 0.25*s),
        (cx - 0.28*s, cy + 0.05*s),
        (cx - 0.22*s, cy - 0.20*s),
    ], fill=color)

def create_gradient_bg(size, colors, direction="diag"):
    """Create a gradient background image."""
    img = Image.new("RGBA", (size, size), colors[0])
    if len(colors) == 1:
        return img
    arr = np.zeros((size, size, 4), dtype=np.uint8)
    if direction == "diag":
        for y in range(size):
            for x in range(size):
                t = (x + y) / (2 * size)
                t = max(0, min(1, t))
                r = int(colors[0][0] * (1-t) + colors[1][0] * t)
                g = int(colors[0][1] * (1-t) + colors[1][1] * t)
                b = int(colors[0][2] * (1-t) + colors[1][2] * t)
                arr[y, x] = [r, g, b, 255]
    elif direction == "vert":
        for y in range(size):
            t = y / size
            r = int(colors[0][0] * (1-t) + colors[1][0] * t)
            g = int(colors[0][1] * (1-t) + colors[1][1] * t)
            b = int(colors[0][2] * (1-t) + colors[1][2] * t)
            arr[y, :] = [r, g, b, 255]
    elif direction == "radial":
        cx, cy = size//2, size//2
        max_d = math.sqrt(cx**2 + cy**2)
        for y in range(size):
            for x in range(size):
                d = math.sqrt((x-cx)**2 + (y-cy)**2)
                t = d / max_d
                r = int(colors[0][0] * (1-t) + colors[1][0] * t)
                g = int(colors[0][1] * (1-t) + colors[1][1] * t)
                b = int(colors[0][2] * (1-t) + colors[1][2] * t)
                arr[y, x] = [r, g, b, 255]
    return Image.fromarray(arr)

# ---------------------------------------------------------------------------
# Icon builders
# ---------------------------------------------------------------------------

def build_samsung_old(size=SIZE):
    """Samsung TouchWiz style: green glossy circle, white phone with highlight."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = size // 2
    # Background gradient (Samsung green)
    bg = create_gradient_bg(size, [(0x3B, 0xE3, 0x6C), (0x1D, 0xA3, 0x46)], "radial")
    # Mask to circle
    mask = make_mask_circle(size)
    bg.putalpha(mask)
    img = Image.alpha_composite(img, bg)
    d = ImageDraw.Draw(img)
    # Inner shadow ring
    inner_shadow_circle(d, size)
    # Glossy highlight (top 30%)
    glossy_highlight(d, size, intensity=70)
    # Phone icon (white, slightly embossed)
    phone_layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    pd = ImageDraw.Draw(phone_layer)
    draw_simple_phone(pd, cx, cx, size * 0.55, (255, 255, 255, 240))
    # Slight shadow under phone
    shadow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    draw_simple_phone(sd, cx + 3, cx + 5, size * 0.55, (0, 0, 0, 80))
    img = Image.alpha_composite(img, shadow)
    img = Image.alpha_composite(img, phone_layer)
    # Strong specular highlight at top
    spec = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    sd = ImageDraw.Draw(spec)
    for y in range(int(size*0.18)):
        a = int(100 * (1 - y/(size*0.18)))
        sd.ellipse([size*0.15, y, size*0.85, y+size*0.12], fill=(255,255,255,a))
    img = Image.alpha_composite(img, spec)
    # Re-mask
    img.putalpha(mask)
    return img

def build_huawei_old(size=SIZE):
    """Huawei EMUI style: teal glossy circle, white phone."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    bg = create_gradient_bg(size, [(0x1C, 0xD3, 0xA2), (0x0E, 0x8A, 0x6E)], "radial")
    mask = make_mask_circle(size)
    bg.putalpha(mask)
    img = Image.alpha_composite(img, bg)
    d = ImageDraw.Draw(img)
    inner_shadow_circle(d, size)
    glossy_highlight(d, size, intensity=60)
    cx = size // 2
    # Phone
    phone = Image.new("RGBA", (size, size), (0,0,0,0))
    pd = ImageDraw.Draw(phone)
    draw_simple_phone(pd, cx, cx, size*0.55, (255,255,255,245))
    # Subtle shadow
    sh = Image.new("RGBA", (size, size), (0,0,0,0))
    sd = ImageDraw.Draw(sh)
    draw_simple_phone(sd, cx+2, cx+4, size*0.55, (0,0,0,60))
    img = Image.alpha_composite(img, sh)
    img = Image.alpha_composite(img, phone)
    img.putalpha(mask)
    return img

def build_android_old(size=SIZE):
    """Old Android style: green glossy circle with white phone/robot head."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    bg = create_gradient_bg(size, [(0x3D, 0xDC, 0x84), (0x00, 0xC9, 0xDB)], "radial")
    mask = make_mask_circle(size)
    bg.putalpha(mask)
    img = Image.alpha_composite(img, bg)
    d = ImageDraw.Draw(img)
    inner_shadow_circle(d, size)
    glossy_highlight(d, size, intensity=65)
    cx = size // 2
    # Robot head shape (old Android style)
    robot = Image.new("RGBA", (size, size), (0,0,0,0))
    rd = ImageDraw.Draw(robot)
    s = size * 0.45
    # Head dome
    rd.ellipse([cx - s*0.5, cx - s*0.5, cx + s*0.5, cx + s*0.2], fill=(255,255,255,240))
    # Body rectangle
    rd.rounded_rectangle([cx - s*0.45, cx - s*0.05, cx + s*0.45, cx + s*0.45], radius=15, fill=(255,255,255,240))
    # Antennas
    rd.polygon([(cx - s*0.3, cx - s*0.4), (cx - s*0.45, cx - s*0.65), (cx - s*0.15, cx - s*0.45)], fill=(255,255,255,240))
    rd.polygon([(cx + s*0.3, cx - s*0.4), (cx + s*0.45, cx - s*0.65), (cx + s*0.15, cx - s*0.45)], fill=(255,255,255,240))
    # Eyes
    rd.ellipse([cx - s*0.22, cx - s*0.32, cx - s*0.08, cx - s*0.18], fill=(0x3D,0xDC,0x84,255))
    rd.ellipse([cx + s*0.08, cx - s*0.32, cx + s*0.22, cx - s*0.18], fill=(0x3D,0xDC,0x84,255))
    img = Image.alpha_composite(img, robot)
    img.putalpha(mask)
    return img

def build_ios_old(size=SIZE):
    """Pre-iOS 7 style: green glossy rounded square, white phone with highlight bar."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    # Stronger green
    bg = create_gradient_bg(size, [(0x4C, 0xD9, 0x64), (0x28, 0xA7, 0x45)], "vert")
    mask = make_mask_rounded(size, 0.20)
    bg.putalpha(mask)
    img = Image.alpha_composite(img, bg)
    d = ImageDraw.Draw(img)
    inner_shadow_rounded(d, size, 0.20)
    # Very strong glossy highlight (iOS style bar)
    h = int(size * 0.30)
    for y in range(h):
        a = int(110 * (1 - y/h))
        d.line([(0, y), (size, y)], fill=(255, 255, 255, a), width=1)
    # Bottom inner shadow
    for y in range(size - h, size):
        a = int(30 * (y - (size - h)) / h)
        d.line([(0, y), (size, y)], fill=(0, 0, 0, a), width=1)
    cx = size // 2
    # Phone
    phone = Image.new("RGBA", (size, size), (0,0,0,0))
    pd = ImageDraw.Draw(phone)
    draw_simple_phone(pd, cx, cx, size*0.50, (255,255,255,250))
    sh = Image.new("RGBA", (size, size), (0,0,0,0))
    sd = ImageDraw.Draw(sh)
    draw_simple_phone(sd, cx+2, cx+5, size*0.50, (0,0,0,70))
    img = Image.alpha_composite(img, sh)
    img = Image.alpha_composite(img, phone)
    # White specular bar at top
    spec = Image.new("RGBA", (size, size), (0,0,0,0))
    sd = ImageDraw.Draw(spec)
    for y in range(int(size*0.12)):
        a = int(140 * (1 - y/(size*0.12)))
        sd.rounded_rectangle([size*0.08, y, size*0.92, y+size*0.06], radius=size*0.04, fill=(255,255,255,a))
    img = Image.alpha_composite(img, spec)
    img.putalpha(mask)
    return img

def build_miui_old(size=SIZE):
    """Old MIUI style: orange glossy rounded square."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    bg = create_gradient_bg(size, [(0xFF, 0x8A, 0x00), (0xE6, 0x4A, 0x19)], "vert")
    mask = make_mask_rounded(size, 0.20)
    bg.putalpha(mask)
    img = Image.alpha_composite(img, bg)
    d = ImageDraw.Draw(img)
    inner_shadow_rounded(d, size, 0.20)
    glossy_highlight(d, size, intensity=75)
    cx = size // 2
    phone = Image.new("RGBA", (size, size), (0,0,0,0))
    pd = ImageDraw.Draw(phone)
    draw_simple_phone(pd, cx, cx, size*0.50, (255,255,255,245))
    sh = Image.new("RGBA", (size, size), (0,0,0,0))
    sd = ImageDraw.Draw(sh)
    draw_simple_phone(sd, cx+2, cx+4, size*0.50, (0,0,0,60))
    img = Image.alpha_composite(img, sh)
    img = Image.alpha_composite(img, phone)
    img.putalpha(mask)
    return img

def build_samsung_new(size=SIZE):
    """Samsung OneUI modern: flat green squircle, simple white phone."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    bg = create_gradient_bg(size, [(0x3B, 0xE3, 0x6C), (0x1D, 0xA3, 0x46)], "diag")
    mask = make_mask_squircle(size, 0.22)
    bg.putalpha(mask)
    img = Image.alpha_composite(img, bg)
    d = ImageDraw.Draw(img)
    cx = size // 2
    # Flat simple phone
    draw_simple_phone(d, cx, cx, size*0.55, (255,255,255,255))
    # Subtle white inner glow ring
    d.rounded_rectangle([size*0.08, size*0.08, size*0.92, size*0.92], radius=int(size*0.18), outline=(255,255,255,30), width=2)
    img.putalpha(mask)
    return img

def build_huawei_new(size=SIZE):
    """Huawei modern: flat teal circle, simple white phone."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    bg = create_gradient_bg(size, [(0x1C, 0xD3, 0xA2), (0x0E, 0x8A, 0x6E)], "radial")
    mask = make_mask_circle(size)
    bg.putalpha(mask)
    img = Image.alpha_composite(img, bg)
    d = ImageDraw.Draw(img)
    cx = size // 2
    draw_simple_phone(d, cx, cx, size*0.55, (255,255,255,255))
    img.putalpha(mask)
    return img

def build_android_new(size=SIZE):
    """Android Material: flat green circle, simple white phone."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    bg = create_gradient_bg(size, [(0x00, 0xC9, 0xDB), (0x00, 0x7A, 0x87)], "radial")
    mask = make_mask_circle(size)
    bg.putalpha(mask)
    img = Image.alpha_composite(img, bg)
    d = ImageDraw.Draw(img)
    cx = size // 2
    # Simple phone (more abstract)
    s = size * 0.50
    d.polygon([
        (cx - 0.08*s, cy - 0.42*s),
        (cx + 0.12*s, cy - 0.32*s),
        (cx + 0.28*s, cy - 0.05*s),
        (cx + 0.30*s, cy + 0.15*s),
        (cx + 0.18*s, cy + 0.38*s),
        (cx - 0.02*s, cy + 0.45*s),
        (cx - 0.20*s, cy + 0.28*s),
        (cx - 0.28*s, cy + 0.05*s),
        (cx - 0.20*s, cy - 0.18*s),
    ], fill=(255,255,255,255))
    # Actually let's use draw_simple_phone for consistency
    # Re-draw
    draw_simple_phone(d, cx, cx, size*0.55, (255,255,255,255))
    img.putalpha(mask)
    return img

def build_ios_new(size=SIZE):
    """Modern iOS: flat green rounded square, simple white phone."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    bg = create_gradient_bg(size, [(0x4C, 0xD9, 0x64), (0x28, 0xA7, 0x45)], "diag")
    mask = make_mask_rounded(size, 0.22)
    bg.putalpha(mask)
    img = Image.alpha_composite(img, bg)
    d = ImageDraw.Draw(img)
    cx = size // 2
    draw_simple_phone(d, cx, cx, size*0.50, (255,255,255,255))
    img.putalpha(mask)
    return img

def build_pixel_new(size=SIZE):
    """Google Pixel: white background with blue inner circle + colored dots."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    # White background
    bg = Image.new("RGBA", (size, size), (255, 255, 255, 255))
    mask = make_mask_circle(size)
    bg.putalpha(mask)
    img = Image.alpha_composite(img, bg)
    d = ImageDraw.Draw(img)
    cx = size // 2
    # Blue inner circle
    r = int(size * 0.38)
    d.ellipse([cx - r, cx - r, cx + r, cx + r], fill=(0x1A, 0x73, 0xE8, 255))
    # White phone in blue circle
    phone = Image.new("RGBA", (size, size), (0,0,0,0))
    pd = ImageDraw.Draw(phone)
    draw_simple_phone(pd, cx, cx + size*0.02, size*0.50, (255,255,255,255))
    img = Image.alpha_composite(img, phone)
    # Google colored dots at top
    dots = Image.new("RGBA", (size, size), (0,0,0,0))
    dd = ImageDraw.Draw(dots)
    dr = size // 55
    spacing = size // 16
    start_x = cx - 1.5 * spacing
    colors = [(0xEA,0x43,0x35), (0xFB,0xBC,0x05), (0x34,0xA8,0x53), (0x42,0x85,0xF4)]
    for i, c in enumerate(colors):
        dd.ellipse([start_x + i*spacing - dr, size*0.12 - dr,
                     start_x + i*spacing + dr, size*0.12 + dr], fill=(*c, 255))
    img = Image.alpha_composite(img, dots)
    img.putalpha(mask)
    return img

def build_oneui_new(size=SIZE):
    """OneUI modern: purple gradient squircle."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    bg = create_gradient_bg(size, [(0xA7, 0x8B, 0xFA), (0x4F, 0x46, 0xE5)], "diag")
    mask = make_mask_squircle(size, 0.22)
    bg.putalpha(mask)
    img = Image.alpha_composite(img, bg)
    d = ImageDraw.Draw(img)
    cx = size // 2
    draw_simple_phone(d, cx, cx, size*0.55, (255,255,255,255))
    img.putalpha(mask)
    return img

def build_miui_new(size=SIZE):
    """MIUI modern: orange/red gradient squircle."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    bg = create_gradient_bg(size, [(0xFF, 0x8A, 0x00), (0xE6, 0x4A, 0x19)], "diag")
    mask = make_mask_squircle(size, 0.22)
    bg.putalpha(mask)
    img = Image.alpha_composite(img, bg)
    d = ImageDraw.Draw(img)
    cx = size // 2
    draw_simple_phone(d, cx, cx, size*0.55, (255,255,255,255))
    img.putalpha(mask)
    return img

def build_classic(size=SIZE):
    """Classic: blue glossy rounded square (skeuomorphic)."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    bg = create_gradient_bg(size, [(0x03, 0x81, 0xFE), (0x00, 0x53, 0xD6)], "vert")
    mask = make_mask_rounded(size, 0.20)
    bg.putalpha(mask)
    img = Image.alpha_composite(img, bg)
    d = ImageDraw.Draw(img)
    inner_shadow_rounded(d, size, 0.20)
    glossy_highlight(d, size, intensity=90)
    cx = size // 2
    phone = Image.new("RGBA", (size, size), (0,0,0,0))
    pd = ImageDraw.Draw(phone)
    draw_simple_phone(pd, cx, cx, size*0.52, (255,255,255,250))
    sh = Image.new("RGBA", (size, size), (0,0,0,0))
    sd = ImageDraw.Draw(sh)
    draw_simple_phone(sd, cx+2, cx+5, size*0.52, (0,0,0,70))
    img = Image.alpha_composite(img, sh)
    img = Image.alpha_composite(img, phone)
    # Strong specular highlight
    spec = Image.new("RGBA", (size, size), (0,0,0,0))
    sd = ImageDraw.Draw(spec)
    for y in range(int(size*0.15)):
        a = int(130 * (1 - y/(size*0.15)))
        sd.rounded_rectangle([size*0.10, y, size*0.90, y+size*0.07], radius=size*0.05, fill=(255,255,255,a))
    img = Image.alpha_composite(img, spec)
    img.putalpha(mask)
    return img

def build_dialer(size=SIZE):
    """Dialer: green with 3x3 keypad dots + phone."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    bg = create_gradient_bg(size, [(0x34, 0xC7, 0x59), (0x1E, 0x9E, 0x40)], "diag")
    mask = make_mask_squircle(size, 0.22)
    bg.putalpha(mask)
    img = Image.alpha_composite(img, bg)
    d = ImageDraw.Draw(img)
    cx = size // 2
    # 3x3 dialpad dots in background (subtle)
    dot_r = size // 55
    spacing = size // 10
    start_x = cx - spacing
    start_y = cx - spacing * 1.5
    for row in range(3):
        for col in range(3):
            x = start_x + col * spacing
            y = start_y + row * spacing
            d.ellipse([x-dot_r, y-dot_r, x+dot_r, y+dot_r], fill=(255,255,255,120))
    # Phone icon on top
    phone = Image.new("RGBA", (size, size), (0,0,0,0))
    pd = ImageDraw.Draw(phone)
    draw_simple_phone(pd, cx, cx + size*0.08, size*0.45, (255,255,255,255))
    img = Image.alpha_composite(img, phone)
    img.putalpha(mask)
    return img

def build_call(size=SIZE):
    """Call: orange with signal arcs."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    bg = create_gradient_bg(size, [(0xFF, 0x95, 0x00), (0xE0, 0x7B, 0x00)], "diag")
    mask = make_mask_squircle(size, 0.22)
    bg.putalpha(mask)
    img = Image.alpha_composite(img, bg)
    d = ImageDraw.Draw(img)
    cx = size // 2
    # Phone
    draw_simple_phone(d, cx, cx, size*0.50, (255,255,255,255))
    # Signal arcs on the right
    arcs = Image.new("RGBA", (size, size), (0,0,0,0))
    ad = ImageDraw.Draw(arcs)
    acx, acy = cx + size*0.25, cx
    for i in range(2):
        r = size*0.12 + i*size*0.10
        ad.arc([acx-r, acy-r, acx+r, acy+r], start=-50, end=50, fill=(255,255,255,180), width=size//55)
    img = Image.alpha_composite(img, arcs)
    img.putalpha(mask)
    return img

def build_contact(size=SIZE):
    """Contact: purple with person silhouette."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    bg = create_gradient_bg(size, [(0x8B, 0x5C, 0xF6), (0x6D, 0x28, 0xD9)], "diag")
    mask = make_mask_squircle(size, 0.22)
    bg.putalpha(mask)
    img = Image.alpha_composite(img, bg)
    d = ImageDraw.Draw(img)
    cx = size // 2
    # Person silhouette (head + shoulders)
    person = Image.new("RGBA", (size, size), (0,0,0,0))
    pd = ImageDraw.Draw(person)
    head_r = size // 14
    pd.ellipse([cx - head_r, cx - size*0.22 - head_r, cx + head_r, cx - size*0.22 + head_r], fill=(255,255,255,220))
    # Shoulders
    pd.polygon([
        (cx - size*0.18, cx + size*0.05),
        (cx + size*0.18, cx + size*0.05),
        (cx + size*0.25, cx + size*0.22),
        (cx - size*0.25, cx + size*0.22),
    ], fill=(255,255,255,220))
    # Phone overlay
    phone = Image.new("RGBA", (size, size), (0,0,0,0))
    pdraw = ImageDraw.Draw(phone)
    draw_simple_phone(pdraw, cx, cx + size*0.10, size*0.35, (255,255,255,255))
    img = Image.alpha_composite(img, person)
    img = Image.alpha_composite(img, phone)
    img.putalpha(mask)
    return img

def build_retro(size=SIZE):
    """Retro: amber with rotary dial dots."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    bg = create_gradient_bg(size, [(0xF5, 0x9E, 0x0B), (0xD9, 0x77, 0x06)], "radial")
    mask = make_mask_circle(size)
    bg.putalpha(mask)
    img = Image.alpha_composite(img, bg)
    d = ImageDraw.Draw(img)
    cx = size // 2
    # Outer ring (retro phone dial style)
    d.ellipse([size*0.08, size*0.08, size*0.92, size*0.92], outline=(255,255,255,100), width=size//70)
    # 8 dots in circle (rotary dial holes)
    dot_r = size // 50
    ring_r = size * 0.28
    for i in range(8):
        angle = math.radians(i * 45)
        x = cx + ring_r * math.cos(angle)
        y = cx + ring_r * math.sin(angle)
        d.ellipse([x-dot_r, y-dot_r, x+dot_r, y+dot_r], fill=(255,255,255,180))
    # Center phone
    phone = Image.new("RGBA", (size, size), (0,0,0,0))
    pd = ImageDraw.Draw(phone)
    draw_simple_phone(pd, cx, cx, size*0.40, (255,255,255,255))
    img = Image.alpha_composite(img, phone)
    img.putalpha(mask)
    return img

def build_neon(size=SIZE):
    """Neon: pink/purple with glowing neon bars."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    bg = create_gradient_bg(size, [(0xEC, 0x48, 0x99), (0x8B, 0x5C, 0xF6)], "diag")
    mask = make_mask_squircle(size, 0.22)
    bg.putalpha(mask)
    img = Image.alpha_composite(img, bg)
    d = ImageDraw.Draw(img)
    cx = size // 2
    # Glowing signal bars on the right
    bars = Image.new("RGBA", (size, size), (0,0,0,0))
    bd = ImageDraw.Draw(bars)
    bar_w = size // 60
    start_x = cx + size*0.18
    base_y = cx + size*0.12
    heights = [0.25, 0.45, 0.65, 0.85]
    alphas = [120, 170, 220, 255]
    for i, (h, a) in enumerate(zip(heights, alphas)):
        h_px = int(size * 0.18 * h)
        x = start_x + i * size*0.055
        # Glow
        bd.rounded_rectangle([x-2, base_y - h_px - 2, x+bar_w+2, base_y+2], radius=4, fill=(255,255,255,40))
        # Bar
        bd.rounded_rectangle([x, base_y - h_px, x+bar_w, base_y], radius=3, fill=(255,255,255,a))
    img = Image.alpha_composite(img, bars)
    # Phone
    phone = Image.new("RGBA", (size, size), (0,0,0,0))
    pd = ImageDraw.Draw(phone)
    draw_simple_phone(pd, cx - size*0.08, cx - size*0.05, size*0.45, (255,255,255,255))
    # Add neon glow around phone
    glow = Image.new("RGBA", (size, size), (0,0,0,0))
    gd = ImageDraw.Draw(glow)
    draw_simple_phone(gd, cx - size*0.08, cx - size*0.05, size*0.48, (255,255,255,60))
    glow = glow.filter(ImageFilter.GaussianBlur(radius=15))
    img = Image.alpha_composite(img, glow)
    img = Image.alpha_composite(img, phone)
    img.putalpha(mask)
    return img

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
def generate():
    icons = {
        "icon_samsung.png": build_samsung_old,
        "icon_huawei.png":  build_huawei_old,
        "icon_android.png": build_android_old,
        "icon_ios.png":     build_ios_old,
        "icon_miui.png":    build_miui_old,
        "icon_classic.png": build_classic,
        "icon_dialer.png":  build_dialer,
        "icon_call.png":    build_call,
        "icon_contact.png": build_contact,
        "icon_retro.png":   build_retro,
        "icon_neon.png":    build_neon,
        # Modern replacements for brands that had separate old vs new
        "icon_oneui.png":   build_samsung_new,
        "icon_pixel.png":   build_pixel_new,
    }

    for filename, builder in icons.items():
        print(f"Generating {filename}...")
        img = builder(SIZE)
        out = os.path.join(ASSETS, filename)
        img.save(out, "PNG")
        print(f"  Saved {out}")

    print("\nAll icons generated!")

if __name__ == "__main__":
    generate()
