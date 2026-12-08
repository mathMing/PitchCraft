#!/usr/bin/env python3
"""Generates a crisp 1024x1024 Warm Editorial Monument AppIcon (RGB PNG, no alpha) using CoreGraphics/zlib or Pillow fallback."""
import math
import os
import struct
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_PATH = os.path.join(ROOT, "PitchCraft", "Assets.xcassets", "AppIcon.appiconset", "AppIcon.png")


def clamp(v: float) -> int:
    return max(0, min(255, int(round(v))))


def write_png(path: str, width: int, height: int, rgb_bytes: bytearray) -> None:
    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack("!I", len(data)) + tag + data + struct.pack("!I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    raw_rows = bytearray()
    stride = width * 3
    for y in range(height):
        raw_rows.append(0)  # filter type 0
        raw_rows.extend(rgb_bytes[y * stride : (y + 1) * stride])

    ihdr = struct.pack("!IIBBBBB", width, height, 8, 2, 0, 0, 0)  # 8-bit RGB, no alpha
    compressed = zlib.compress(bytes(raw_rows), level=6)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", compressed) + chunk(b"IEND", b"")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(png)


def render_icon(size: int = 1024) -> bytearray:
    buf = bytearray(size * size * 3)
    cx = size * 0.5
    cy = size * 0.54

    # Warm limestone canvas (#F5EFE3) -> subtle sunlit warm vignette
    bg_r, bg_g, bg_b = 245.0, 239.0, 227.0
    arch_r, arch_g, arch_b = 224.0, 213.0, 194.0
    teal_r, teal_g, teal_b = 42.0, 111.0, 119.0
    terra_r, terra_g, terra_b = 200.0, 90.0, 50.0
    gold_r, gold_g, gold_b = 186.0, 134.0, 36.0
    ink_r, ink_g, ink_b = 34.0, 31.0, 27.0

    for y in range(size):
        ny = (y - cy) / size
        row_offset = y * size * 3
        for x in range(size):
            nx = (x - cx) / size
            dist = math.hypot(nx, ny)

            # Soft limestone radial warmth
            vignette = max(0.0, 1.0 - dist * 0.35)
            r = bg_r * (0.94 + 0.06 * vignette)
            g = bg_g * (0.94 + 0.06 * vignette)
            b = bg_b * (0.94 + 0.06 * vignette)

            # Outer carved brass compass ring
            if 0.355 <= dist <= 0.368:
                t = 1.0 - abs(dist - 0.3615) / 0.0065
                r = r * (1 - t) + gold_r * t
                g = g * (1 - t) + gold_g * t
                b = b * (1 - t) + gold_b * t

            # Chladni rose resonance ring inside
            theta = math.atan2(ny, nx)
            rosette_r = 0.255 * (1.0 + 0.16 * math.cos(6.0 * theta))
            rosette_dist = abs(dist - rosette_r)
            if rosette_dist < 0.011:
                t = 1.0 - rosette_dist / 0.011
                r = r * (1 - t) + teal_r * t
                g = g * (1 - t) + teal_g * t
                b = b * (1 - t) + teal_b * t

            # Architectural Horizon Arch above tuning pillars
            if ny < 0.04 and 0.285 <= dist <= 0.312:
                r, g, b = arch_r, arch_g, arch_b

            # Standing-wave horizontal curve across the citadel pillars
            if abs(nx) <= 0.33:
                u = (nx + 0.33) / 0.66
                envelope = math.sin(math.pi * u)
                wave_y = 0.04 + 0.095 * envelope * math.sin(3.0 * math.pi * u)
                d_wave = abs(ny - wave_y)
                if d_wave < 0.014:
                    t = 1.0 - d_wave / 0.014
                    r = r * (1 - t) + terra_r * t
                    g = g * (1 - t) + terra_g * t
                    b = b * (1 - t) + terra_b * t

            # Twin monolithic pillars framing center
            for px in (-0.18, 0.18):
                if abs(nx - px) < 0.032 and -0.14 <= ny <= 0.24:
                    r, g, b = ink_r, ink_g, ink_b
                if math.hypot(nx - px, ny + 0.15) < 0.044:
                    r, g, b = terra_r, terra_g, terra_b

            # Central gold resonance crown orb
            if math.hypot(nx, ny - 0.04) < 0.036:
                r, g, b = gold_r, gold_g, gold_b

            idx = row_offset + x * 3
            buf[idx] = clamp(r)
            buf[idx + 1] = clamp(g)
            buf[idx + 2] = clamp(b)
    return buf


if __name__ == "__main__":
    pixels = render_icon(1024)
    write_png(OUT_PATH, 1024, 1024, pixels)
    print(f"Generated {OUT_PATH} ({os.path.getsize(OUT_PATH)} bytes)")
