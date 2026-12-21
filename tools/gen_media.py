"""Draw the sound recorder's gadget parts (Media/*.tga). Original art, no source images.

Usage: python tools/gen_media.py [--preview <file.png>]
"""
import argparse
import math
import os
import struct
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SAMPLES = 3  # per pixel and axis

BRASS_DARK, BRASS, BRASS_LIGHT = (0.30, 0.18, 0.06), (0.72, 0.50, 0.18), (1.0, 0.86, 0.50)


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def brass(t):
    """Dark to light brass for t from 0 to 1."""
    return mix(BRASS_DARK, BRASS, t * 2) if t < 0.5 else mix(BRASS, BRASS_LIGHT, t * 2 - 1)


def cog(x, y):
    """Ten teeth, a bevelled rim, five holes and a dark well for the lamp. Lit evenly all the way
    round, because the cog turns."""
    r, a = math.hypot(x, y), math.atan2(y, x)
    wave = math.cos(a * 10)
    edge = 0.80 + 0.16 * max(0.0, min(1.0, (wave + 0.25) * 2.6))
    if r > edge:
        return None
    if r > edge - 0.035:
        return brass(0.05)
    if r > 0.74:
        return brass(0.55 + 0.25 * (edge - r))
    if r > 0.69:
        return brass(0.95)
    if r > 0.66:
        return brass(0.15)
    if r < 0.40:
        return (0.05, 0.04, 0.04)
    if r < 0.44:
        return brass(0.92)
    if r < 0.46:
        return brass(0.15)
    step = math.tau / 5
    near = (a + step / 2) % step - step / 2
    bolt = math.hypot(r * math.cos(near) - 0.56, r * math.sin(near))
    if bolt < 0.055:
        return brass(0.95 - bolt * 6)
    if bolt < 0.075:
        return brass(0.08)
    return brass(0.50 + 0.12 * math.sin(r * 90))


def lamp(x, y):
    """A red glass dome in a brass ring, lit from the top left."""
    r = math.hypot(x, y)
    if r > 0.96:
        return None
    light = (-x - y) / (2 * max(r, 0.001)) * 0.7
    if r > 0.80:
        return brass(0.5 + light * (1 if r > 0.88 else -1) * 0.6)
    if r > 0.76:
        return (0.08, 0.02, 0.02)
    colour = mix((1.0, 0.24, 0.16), (0.42, 0.02, 0.02), (r / 0.76) ** 1.6)
    glow = 1 - math.hypot(x - 0.18, y - 0.30) / 0.5
    colour = mix(colour, (1.0, 0.42, 0.28), glow * 0.5)
    shine = 1 - math.hypot((x + 0.24) / 1.5, y + 0.38) / 0.17
    return mix(colour, (1.0, 0.95, 0.92), shine * 1.5 if shine > 0 else 0)


def play(x, y):
    """A brass push button with a triangle cut into it."""
    r = math.hypot(x, y)
    if r > 0.94:
        return None
    light = (-x - y) / (2 * max(r, 0.001)) * 0.7
    if r > 0.88:
        return brass(0.04)
    if r > 0.74:
        return brass(0.55 + light * 0.6)
    if r > 0.70:
        return brass(0.12)
    px = x + 0.06
    if -0.26 < px < 0.40 and abs(y) < (0.40 - px) * 0.62:
        return (0.10, 0.06, 0.03)
    return brass(0.62 - y * 0.28)


def draw(shape, size):
    """Rows of (r, g, b, a) bytes, smoothed by averaging several samples a pixel."""
    rows = []
    for py in range(size):
        row = []
        for px in range(size):
            total, hits = [0.0, 0.0, 0.0], 0
            for sy in range(SAMPLES):
                for sx in range(SAMPLES):
                    colour = shape((px + (sx + 0.5) / SAMPLES) / size * 2 - 1, (py + (sy + 0.5) / SAMPLES) / size * 2 - 1)
                    if colour:
                        hits += 1
                        total = [t + c for t, c in zip(total, colour)]
            alpha = hits / SAMPLES ** 2
            row.append(tuple(int(255 * max(0, min(1, t / hits))) for t in total) + (int(255 * alpha),) if hits else (0, 0, 0, 0))
        rows.append(row)
    return rows


def write_tga(path, rows):
    size = len(rows)
    with open(path, "wb") as fh:
        fh.write(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, size, size, 32, 8))
        for row in reversed(rows):  # stored bottom row first
            fh.write(b"".join(bytes((b, g, r, a)) for r, g, b, a in row))


def write_png(path, images):
    """The parts side by side on dark grey, to look at."""
    height = max(len(rows) for rows in images)
    raw = b""
    for y in range(height):
        raw += b"\0"
        for rows in images:
            for r, g, b, a in rows[y] if y < len(rows) else [(0, 0, 0, 0)] * len(rows):
                raw += bytes(int(c * a / 255 + 40 * (1 - a / 255)) for c in (r, g, b))
    width = sum(len(rows) for rows in images)

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    with open(path, "wb") as fh:
        fh.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
                 + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--preview")
    args = ap.parse_args()
    folder = os.path.join(ROOT, "Media")
    os.makedirs(folder, exist_ok=True)
    images = []
    for name, shape, size in (("Cog", cog, 128), ("Lamp", lamp, 64), ("Play", play, 64)):
        images.append(draw(shape, size))
        write_tga(os.path.join(folder, name + ".tga"), images[-1])
    if args.preview:
        write_png(args.preview, images)
    print(f"{len(images)} textures -> {folder}")


if __name__ == "__main__":
    main()
