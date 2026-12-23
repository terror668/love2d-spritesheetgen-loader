#!/usr/bin/env python3
"""Writes the image fixtures of this test suite with the Python standard library only.

tests/fixtures/rotated.png + rotated.json
    A 64x32 atlas in the shape TexturePacker writes: one plain frame, one trimmed, one rotated and
    trimmed, one rotated and untrimmed. TexturePacker stores a rotated frame turned 90 degrees
    clockwise, so it occupies height x width in the sheet while the JSON gives its upright size.
examples/sheet.png + examples/export.json
    A 4 x 16x16 uniform grid for the example, described like a SpriteSheetGen export.json.
"""
import json
import math
import os
import struct
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))


def png(width, height, rows):
    raw = b"".join(b"\x00" + bytes(row) for row in rows)

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)

    header = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")


def write(name, width, height, rows):
    with open(os.path.join(ROOT, name), "wb") as f:
        f.write(png(width, height, rows))


def quadrant(i, j, w, h):
    """Four opaque colours, one per quadrant: red, green, blue, yellow. Tells any orientation apart."""
    left, top = i * 2 < w, j * 2 < h
    return (255, 0, 0) if left and top else (0, 255, 0) if top else (0, 0, 255) if left else (255, 255, 0)


def rotated_atlas():
    width, height = 64, 32
    rows = [bytearray(width * 4) for _ in range(height)]

    def put(x, y, rgb):
        if 0 <= x < width and 0 <= y < height:
            rows[y][x * 4:x * 4 + 4] = bytes(rgb) + b"\xff"

    frames = [
        # name, x, y, w, h, rotated, trimmed, (sss.x, sss.y), (source.w, source.h), pivot
        ("plain.png", 0, 0, 8, 12, False, False, (0, 0), (8, 12), None),
        ("trimmed.png", 10, 0, 10, 8, False, True, (3, 5), (20, 16), None),
        ("turned.png", 24, 0, 10, 6, True, True, (2, 1), (16, 10), (0.5, 0.5)),
        ("turned_plain.png", 34, 0, 9, 5, True, False, (0, 0), (9, 5), None),
    ]
    out = {}
    for name, x, y, w, h, rotated, trimmed, (sx, sy), (sw, sh), pivot in frames:
        for i in range(w):
            for j in range(h):
                if rotated:  # upright pixel (i, j) lies at (x + h - 1 - j, y + i): turned 90 degrees clockwise
                    put(x + h - 1 - j, y + i, quadrant(i, j, w, h))
                else:
                    put(x + i, y + j, quadrant(i, j, w, h))
        frame = {
            "frame": {"x": x, "y": y, "w": w, "h": h},
            "rotated": rotated,
            "trimmed": trimmed,
            "spriteSourceSize": {"x": sx if trimmed else 0, "y": sy if trimmed else 0, "w": w, "h": h},
            "sourceSize": {"w": sw, "h": sh},
        }
        if pivot:
            frame["pivot"] = {"x": pivot[0], "y": pivot[1]}
        out[name] = frame
    write("tests/fixtures/rotated.png", width, height, rows)
    sheet = {
        "frames": out,
        "meta": {"app": "tests/fixtures/make_fixtures.py", "image": "rotated.png", "format": "RGBA8888", "size": {"w": width, "h": height}, "scale": "1"},
    }
    with open(os.path.join(ROOT, "tests/fixtures/rotated.json"), "w") as f:
        f.write(json.dumps(sheet, indent=2) + "\n")


def example_sheet():
    size, count = 16, 4
    rows = [bytearray(size * count * 4) for _ in range(size)]
    for k in range(count):
        radius = 3 + k
        for y in range(size):
            for x in range(size):
                if math.hypot(x + 0.5 - size / 2, y + 0.5 - size / 2) <= radius:
                    rows[y][(k * size + x) * 4:(k * size + x) * 4 + 4] = b"\xff\x8c\x00\xff"
    write("examples/sheet.png", size * count, size, rows)
    manifest = {
        "frameWidth": size, "frameHeight": size, "columns": count, "rows": 1, "frameCount": count,
        "fps": 8, "width": size * count, "height": size, "animationName": "pulse",
        "settings": {"ends": False},
    }
    with open(os.path.join(ROOT, "examples/export.json"), "w") as f:
        f.write(json.dumps(manifest, indent=2) + "\n")


if __name__ == "__main__":
    rotated_atlas()
    example_sheet()
    print("wrote tests/fixtures/rotated.png, tests/fixtures/rotated.json, examples/sheet.png, examples/export.json")
