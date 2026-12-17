#!/usr/bin/env python3
"""
Generate authentic brand-style and skeuomorphic preset icons v3.
Uses a proper phone handset shape drawn with curves.
"""

import os
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SIZE = 1024
ASSETS = "assets"

def mask_circle(size):
    m = Image.new("L", (size, size), 0)
    ImageDraw.Draw(m).ellipse([0, 0, size-1, size-1], fill=255)
    return m

def mask_rounded(size, rf=0.22):
    m = Image.new("L", (size, size), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, size-1, size-1], radius=int(size*rf), fill=255)
    return m

def grad(size, colors, direction="diag"):
    img = Image.new("RGBA", (size, size), colors[0])
    if len(colors) == 1:
        return img
    arr = np.zeros((size, size, 4), dtype=np.uint8)
    if direction == "diag":
        for y in range(size):
            for x in range(size):
                t = min(1.0, (x+y)/(2*size))
                r = int(colors[0][0]*(1-t) + colors[1][0]*t)
                g = int(colors[0][1]*(1-t) + colors[1][1]*t)
                b = int(colors[0][2]*(1-t) + colors[1][2]*t)
                arr[y, x] = [r, g, b, 255]
    elif direction == "vert":
        for y in range(size):
            t = y/size
            r = int(colors[0][0]*(1-t) + colors[1][0]*t)
            g = int(colors[0][1]*(1-t) + colors[1][1]*t)
            b = int(colors[0][2]*(1-t) + colors[1][2]*t)
            arr[y, :] = [r, g, b, 255]
    elif direction == "radial":
        cx, cy = size//2, size//2
        md = math.sqrt(cx**2 + cy**2)
        for y in range(size):
            for x in range(size):
                t = min(1.0, math.sqrt((x-cx)**2+(y-cy)**2)/md)
                r = int(colors[0][0]*(1-t) + colors[1][0]*t)
                g = int(colors[0][1]*(1-t) + colors[1][1]*t)
                b = int(colors[0][2]*(1-t) + colors[1][2]*t)
                arr[y, x] = [r, g, b, 255]
    elif direction == "horiz":
        for x in range(size):
            t = x/size
            r = int(colors[0][0]*(1-t) + colors[1][0]*t)
            g = int(colors[0][1]*(1-t) + colors[1][1]*t)
            b = int(colors[0][2]*(1-t) + colors[1][2]*t)
            arr[:, x] = [r, g, b, 255]
    return Image.fromarray(arr)

def make_phone_shape(size):
    """Draw a proper curved phone handset into a transparent image."""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy = size // 2, size // 2
    s = size * 0.5
    
    # Phone handset traced with ~30 points for smooth curves
    # Coordinates relative to center, scaled by s
    pts = [
        (cx - 0.18*s, cy - 0.42*s),  # 0  top-left earpiece
        (cx - 0.10*s, cy - 0.46*s),  # 1  top earpiece
        (cx + 0.02*s, cy - 0.44*s),  # 2  top-right earpiece
        (cx + 0.10*s, cy - 0.36*s),  # 3  right of earpiece
        (cx + 0.14*s, cy - 0.24*s),  # 4  ear-body junction right
        (cx + 0.16*s, cy - 0.10*s),  # 5  body upper-right
        (cx + 0.14*s, cy + 0.05*s),  # 6  body mid-right
        (cx + 0.12*s, cy + 0.18*s),  # 7  body lower-right
        (cx + 0.16*s, cy + 0.30*s),  # 8  right of mouthpiece
        (cx + 0.12*s, cy + 0.40*s),  # 9  bottom-right mouthpiece
        (cx + 0.03*s, cy + 0.46*s),  # 10 bottom center-right
        (cx - 0.08*s, cy + 0.46*s),  # 11 bottom center-left
        (cx - 0.16*s, cy + 0.40*s),  # 12 bottom-left mouthpiece
        (cx - 0.18*s, cy + 0.30*s),  # 13 left of mouthpiece
        (cx - 0.14*s, cy + 0.18*s),  # 14 body lower-left
        (cx - 0.12*s, cy + 0.05*s),  # 15 body mid-left
        (cx - 0.14*s, cy - 0.10*s),  # 16 body upper-left
        (cx - 0.16*s, cy - 0.24*s),  # 17 ear-body junction left
        (cx - 0.14*s, cy - 0.36*s),  # 18 left of earpiece
    ]
    
    # Fill the main body
    d.polygon(pts, fill=(255, 255, 255, 255))
    
    # Add rounded ends using ellipses for the earpiece and mouthpiece
    # Earpiece (top) - make it slightly rounded
    ear_rx, ear_ry = s * 0.14, s * 0.10
    d.ellipse([cx - ear_rx, cy - 0.42*s - ear_ry, cx + ear_rx, cy - 0.42*s + ear_ry], fill=(255,255,255,255))
    
    # Mouthpiece (bottom) - make it slightly rounded  
    mouth_rx, mouth_ry = s * 0.16, s * 0.10
    d.ellipse([cx - mouth_rx, cy + 0.42*s - mouth_ry, cx + mouth_rx, cy + 0.42*s + mouth_ry], fill=(255,255,255,255))
    
    # Inner curved highlight for depth (skeuomorphic)
    hl_pts = [(x, y - 0.02*s) for x, y in pts]
    hl = Image.new("RGBA", (size, size), (0,0,0,0))
    hld = ImageDraw.Draw(hl)
    hld.polygon(hl_pts, fill=(255,255,255,40))
    # Round the highlight ends too
    hld.ellipse([cx - ear_rx, cy - 0.44*s - ear_ry, cx + ear_rx, cy - 0.44*s + ear_ry], fill=(255,255,255,40))
    hld.ellipse([cx - mouth_rx, cy + 0.40*s - mouth_ry, cx + mouth_rx, cy + 0.40*s + mouth_ry], fill=(255,255,255,40))
    img = Image.alpha_composite(hl, img)
    
    return img

def make_phone_shadow(size, offset=5):
    """Create a drop shadow of the phone shape."""
    phone = make_phone_shape(size)
    # Shift alpha to create shadow
    arr = np.array(phone)
    shadow = np.zeros_like(arr)
    shadow[:, :, 3] = (arr[:, :, 3] * 0.3).astype(np.uint8)
    shadow_img = Image.fromarray(shadow)
    # Offset the shadow
    shadow_img = shadow_img.transform(
        (size, size), Image.Transform.AFFINE,
        (1, 0, -offset, 0, 1, offset),
        resample=Image.Resampling.BILINEAR
    )
    return shadow_img

def apply_glossy_bar(img, intensity=100, height_factor=0.25):
    """Add a top glossy highlight bar within the existing alpha mask."""
    size = img.size[0]
    bar = Image.new("RGBA", (size, size), (0,0,0,0))
    d = ImageDraw.Draw(bar)
    h = int(size * height_factor)
    for y in range(h):
        a = int(intensity * (1 - y/h))
        d.line([(0, y), (size, y)], fill=(255, 255, 255, a), width=1)
    # Only apply where original image has content
    alpha = img.split()[3]
    bar.putalpha(alpha)
    return Image.alpha_composite(img, bar)

def inner_ring_circle(d, size, width=8):
    cx = size // 2
    r = size // 2 - width
    for i in range(width):
        a = int(50 * (1 - i/width))
        d.ellipse([cx-r+i, cx-r+i, cx+r-i, cx+r-i], outline=(0,0,0,a), width=1)

def inner_ring_rounded(d, size, rf=0.22, width=6):
    r = int(size * rf)
    for i in range(width):
        a = int(60 * (1 - i/width))
        d.rounded_rectangle([i, i, size-1-i, size-1-i], radius=max(0, r-i), outline=(0,0,0,a), width=1)

def composite_masked(bg, fg, mask):
    result = Image.alpha_composite(bg, fg)
    result.putalpha(mask)
    return result

# ---------------------------------------------------------------------------
# Builders
# ---------------------------------------------------------------------------

def build_base(size, colors, mask_fn, direction="diag", phone_scale=0.55):
    """Common builder: gradient bg + masked + phone + shadow."""
    bg = grad(size, colors, direction)
    mask = mask_fn(size)
    bg.putalpha(mask)
    
    img = Image.new("RGBA", (size, size), (0,0,0,0))
    img = Image.alpha_composite(img, bg)
    
    # Phone shadow
    shadow = make_phone_shadow(size)
    img = Image.alpha_composite(img, shadow)
    
    # Phone
    phone = make_phone_shape(size)
    # Scale phone if needed (simple resize/center)
    if phone_scale != 1.0:
        new_s = int(size * phone_scale)
        phone = phone.resize((new_s, new_s), Image.Resampling.LANCZOS)
        # Center it
        temp = Image.new("RGBA", (size, size), (0,0,0,0))
        temp.paste(phone, ((size - new_s)//2, (size - new_s)//2), phone)
        phone = temp
    
    img = Image.alpha_composite(img, phone)
    img.putalpha(mask)
    return img

def build_skeuo(size, colors, mask_fn, direction="vert"):
    """Skeuomorphic: glossy highlight bar + inner shadow + phone."""
    img = build_base(size, colors, mask_fn, direction)
    d = ImageDraw.Draw(img)
    
    # Inner shadow ring
    if mask_fn == mask_circle:
        inner_ring_circle(d, size)
    else:
        inner_ring_rounded(d, size, 0.20 if mask_fn == mask_rounded else 0.22)
    
    # Strong glossy bar
    img = apply_glossy_bar(img, intensity=120, height_factor=0.28)
    
    # Specular spot at top
    spec = Image.new("RGBA", (size, size), (0,0,0,0))
    sd = ImageDraw.Draw(spec)
    for y in range(int(size*0.12)):
        a = int(160 * (1 - y/(size*0.12)))
        # Use rounded rectangle for specular highlight
        sd.rounded_rectangle([size*0.10, y, size*0.90, y+size*0.06], radius=int(size*0.05), fill=(255,255,255,a))
    alpha = img.split()[3]
    spec.putalpha(alpha)
    img = Image.alpha_composite(img, spec)
    
    # Bottom dark gradient for depth
    dark = Image.new("RGBA", (size, size), (0,0,0,0))
    dd = ImageDraw.Draw(dark)
    h = int(size * 0.20)
    for y in range(size - h, size):
        a = int(40 * ((y - (size - h)) / h))
        dd.line([(0, y), (size, y)], fill=(0,0,0,a), width=1)
    alpha = img.split()[3]
    dark.putalpha(alpha)
    img = Image.alpha_composite(img, dark)
    
    img.putalpha(mask_fn(size))
    return img

def build_flat(size, colors, mask_fn, direction="diag"):
    """Modern flat: simple gradient + phone."""
    return build_base(size, colors, mask_fn, direction)

# Specific icons

def build_samsung_old(size=SIZE):
    return build_skeuo(size, [(0x3B, 0xE3, 0x6C), (0x1D, 0xA3, 0x46)], mask_circle, "radial")

def build_huawei_old(size=SIZE):
    return build_skeuo(size, [(0x1C, 0xD3, 0xA2), (0x0E, 0x8A, 0x6E)], mask_circle, "radial")

def build_android_old(size=SIZE):
    return build_skeuo(size, [(0x3D, 0xDC, 0x84), (0x00, 0xC9, 0xDB)], mask_circle, "radial")

def build_ios_old(size=SIZE):
    return build_skeuo(size, [(0x4C, 0xD9, 0x64), (0x28, 0xA7, 0x45)], mask_rounded, "vert")

def build_miui_old(size=SIZE):
    return build_skeuo(size, [(0xFF, 0x8A, 0x00), (0xE6, 0x4A, 0x19)], mask_rounded, "vert")

def build_classic(size=SIZE):
    return build_skeuo(size, [(0x03, 0x81, 0xFE), (0x00, 0x53, 0xD6)], mask_rounded, "vert")

def build_samsung_new(size=SIZE):
    return build_flat(size, [(0x3B, 0xE3, 0x6C), (0x1D, 0xA3, 0x46)], mask_rounded, "diag")

def build_huawei_new(size=SIZE):
    return build_flat(size, [(0x1C, 0xD3, 0xA2), (0x0E, 0x8A, 0x6E)], mask_circle, "radial")

def build_android_new(size=SIZE):
    return build_flat(size, [(0x00, 0xC9, 0xDB), (0x00, 0x7A, 0x87)], mask_circle, "radial")

def build_ios_new(size=SIZE):
    return build_flat(size, [(0x4C, 0xD9, 0x64), (0x28, 0xA7, 0x45)], mask_rounded, "diag")

def build_pixel_new(size=SIZE):
    img = Image.new("RGBA", (size, size), (255, 255, 255, 255))
    mask = mask_circle(size)
    img.putalpha(mask)
    d = ImageDraw.Draw(img)
    cx = size // 2
    # Blue inner circle
    r = int(size * 0.38)
    d.ellipse([cx - r, cx - r, cx + r, cx + r], fill=(0x1A, 0x73, 0xE8, 255))
    # White phone in center
    phone = make_phone_shape(size)
    phone_scaled = phone.resize((int(size*0.42), int(size*0.42)), Image.Resampling.LANCZOS)
    temp = Image.new("RGBA", (size, size), (0,0,0,0))
    temp.paste(phone_scaled, ((size - phone_scaled.size[0])//2, (size - phone_scaled.size[1])//2 + int(size*0.02)), phone_scaled)
    img = Image.alpha_composite(img, temp)
    # Google dots at top
    dr = size // 55
    spacing = size // 16
    start_x = cx - 1.5 * spacing
    colors = [(0xEA,0x43,0x35), (0xFB,0xBC,0x05), (0x34,0xA8,0x53), (0x42,0x85,0xF4)]
    for i, c in enumerate(colors):
        d.ellipse([start_x + i*spacing - dr, size*0.10 - dr,
                    start_x + i*spacing + dr, size*0.10 + dr], fill=(*c, 255))
    img.putalpha(mask)
    return img

def build_oneui_new(size=SIZE):
    return build_flat(size, [(0xA7, 0x8B, 0xFA), (0x4F, 0x46, 0xE5)], mask_rounded, "diag")

def build_miui_new(size=SIZE):
    return build_flat(size, [(0xFF, 0x8A, 0x00), (0xE6, 0x4A, 0x19)], mask_rounded, "diag")

def build_dialer(size=SIZE):
    img = build_flat(size, [(0x34, 0xC7, 0x59), (0x1E, 0x9E, 0x40)], mask_rounded, "diag")
    d = ImageDraw.Draw(img)
    cx = size // 2
    # Dialpad dots
    dot_r = size // 55
    spacing = size // 10
    sx = cx - spacing
    sy = cx - spacing * 1.5
    for row in range(3):
        for col in range(3):
            x = sx + col * spacing
            y = sy + row * spacing
            d.ellipse([x-dot_r, y-dot_r, x+dot_r, y+dot_r], fill=(255,255,255,140))
    # Re-apply phone on top (already in base)
    img.putalpha(mask_rounded(size))
    return img

def build_call(size=SIZE):
    img = build_flat(size, [(0xFF, 0x95, 0x00), (0xE0, 0x7B, 0x00)], mask_rounded, "diag")
    d = ImageDraw.Draw(img)
    cx = size // 2
    # Signal arcs on right
    acx, acy = cx + size*0.22, cx
    for i in range(2):
        r = size*0.10 + i*size*0.09
        d.arc([acx-r, acy-r, acx+r, acy+r], start=-50, end=50, fill=(255,255,255,200), width=size//50)
    img.putalpha(mask_rounded(size))
    return img

def build_contact(size=SIZE):
    img = build_flat(size, [(0x8B, 0x5C, 0xF6), (0x6D, 0x28, 0xD9)], mask_rounded, "diag")
    d = ImageDraw.Draw(img)
    cx = size // 2
    # Person silhouette
    head_r = size // 14
    d.ellipse([cx - head_r, cx - size*0.20 - head_r, cx + head_r, cx - size*0.20 + head_r], fill=(255,255,255,200))
    d.polygon([
        (cx - size*0.18, cx + size*0.02),
        (cx + size*0.18, cx + size*0.02),
        (cx + size*0.24, cx + size*0.20),
        (cx - size*0.24, cx + size*0.20),
    ], fill=(255,255,255,200))
    # Phone overlay (smaller, at bottom)
    phone = make_phone_shape(size)
    phone_small = phone.resize((int(size*0.30), int(size*0.30)), Image.Resampling.LANCZOS)
    temp = Image.new("RGBA", (size, size), (0,0,0,0))
    temp.paste(phone_small, ((size - phone_small.size[0])//2, size - phone_small.size[1] - int(size*0.08)), phone_small)
    img = Image.alpha_composite(img, temp)
    img.putalpha(mask_rounded(size))
    return img

def build_retro(size=SIZE):
    img = Image.new("RGBA", (size, size), (0,0,0,0))
    bg = grad(size, [(0xF5, 0x9E, 0x0B), (0xD9, 0x77, 0x06)], "radial")
    mask = mask_circle(size)
    bg.putalpha(mask)
    img = Image.alpha_composite(img, bg)
    d = ImageDraw.Draw(img)
    cx = size // 2
    # Outer ring (retro dial style)
    d.ellipse([size*0.08, size*0.08, size*0.92, size*0.92], outline=(255,255,255,120), width=size//60)
    # 8 holes in a circle
    dot_r = size // 45
    ring_r = size * 0.28
    for i in range(8):
        angle = math.radians(i * 45)
        x = cx + ring_r * math.cos(angle)
        y = cx + ring_r * math.sin(angle)
        d.ellipse([x-dot_r, y-dot_r, x+dot_r, y+dot_r], fill=(255,255,255,180))
    # Center phone (smaller)
    phone = make_phone_shape(size)
    phone_small = phone.resize((int(size*0.35), int(size*0.35)), Image.Resampling.LANCZOS)
    temp = Image.new("RGBA", (size, size), (0,0,0,0))
    temp.paste(phone_small, ((size - phone_small.size[0])//2, (size - phone_small.size[1])//2), phone_small)
    img = Image.alpha_composite(img, temp)
    img.putalpha(mask)
    return img

def build_neon(size=SIZE):
    img = build_flat(size, [(0xEC, 0x48, 0x99), (0x8B, 0x5C, 0xF6)], mask_rounded, "diag")
    cx = size // 2
    # Glowing signal bars
    bars = Image.new("RGBA", (size, size), (0,0,0,0))
    bd = ImageDraw.Draw(bars)
    bar_w = size // 55
    sx = cx + size*0.15
    base_y = cx + size*0.12
    heights = [0.22, 0.42, 0.62, 0.85]
    alphas = [120, 180, 230, 255]
    for i, (h, a) in enumerate(zip(heights, alphas)):
        h_px = int(size * 0.16 * h)
        x = sx + i * size*0.05
        bd.rounded_rectangle([x-2, base_y - h_px - 2, x+bar_w+2, base_y+2], radius=4, fill=(255,255,255,50))
        bd.rounded_rectangle([x, base_y - h_px, x+bar_w, base_y], radius=3, fill=(255,255,255,a))
    img = Image.alpha_composite(img, bars)
    # Neon glow around phone
    glow = make_phone_shape(size)
    glow = glow.resize((int(size*0.58), int(size*0.58)), Image.Resampling.LANCZOS)
    temp = Image.new("RGBA", (size, size), (0,0,0,0))
    temp.paste(glow, ((size - glow.size[0])//2, (size - glow.size[1])//2), glow)
    # Color the glow cyan
    arr = np.array(temp)
    arr[:, :, 0] = (arr[:, :, 3] > 0) * 200  # R
    arr[:, :, 1] = (arr[:, :, 3] > 0) * 255  # G
    arr[:, :, 2] = (arr[:, :, 3] > 0) * 255  # B
    temp = Image.fromarray(arr)
    temp = temp.filter(ImageFilter.GaussianBlur(radius=20))
    img = Image.alpha_composite(img, temp)
    img.putalpha(mask_rounded(size))
    return img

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
        "icon_oneui.png":   build_samsung_new,
        "icon_pixel.png":   build_pixel_new,
    }
    for fn, builder in icons.items():
        print(f"Generating {fn}...")
        img = builder(SIZE)
        out = os.path.join(ASSETS, fn)
        img.save(out, "PNG")
        print(f"  Saved")
    print("\nDone!")

if __name__ == "__main__":
    generate()
