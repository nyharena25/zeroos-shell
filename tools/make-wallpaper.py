#!/usr/bin/env python3
"""Generate the ZeroOS wallpaper: near-black base, two restrained glows, dithered against banding.

Standard library only. The character is never part of the wallpaper: Zero's body is a separate
process (docs/agent/06). Usage: make-wallpaper.py OUT.png [WIDTH HEIGHT]
"""
import math
import random
import struct
import sys
import zlib


def glow(x, y, cx, cy, radius):
    d = math.hypot(x - cx, y - cy) / radius
    return math.exp(-d * d * 2.2)


def render(width, height):
    rng = random.Random(7)  # fixed seed: the same file every build
    rows = []
    aspect = width / height
    for j in range(height):
        v = j / (height - 1)
        row = bytearray([0])  # PNG filter type 0
        for i in range(width):
            u = i / (width - 1)
            x = u * aspect
            # Base: near-black, slightly lighter towards the bottom.
            r, g, b = 7 + 4 * v, 6 + 4 * v, 13 + 8 * v
            # Violet glow, lower right (where the reference image places the companion's space).
            k = glow(x, v, 0.70 * aspect, 0.66, 0.75)
            r += 26 * k; g += 13 * k; b += 54 * k
            # Deep navy glow, upper left.
            k = glow(x, v, 0.18 * aspect, 0.22, 0.60)
            r += 4 * k; g += 7 * k; b += 22 * k
            n = rng.random() - 0.5  # one-level dither
            row += bytes(max(0, min(255, int(c + n + 0.5))) for c in (r, g, b))
        rows.append(bytes(row))
    return b"".join(rows)


def write_png(path, width, height, raw):
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))

    header = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n")
        f.write(chunk(b"IHDR", header))
        f.write(chunk(b"IDAT", zlib.compress(raw, 9)))
        f.write(chunk(b"IEND", b""))


def main():
    out = sys.argv[1]
    width, height = (int(sys.argv[2]), int(sys.argv[3])) if len(sys.argv) == 4 else (2560, 1440)
    write_png(out, width, height, render(width, height))


if __name__ == "__main__":
    main()
