"""Writes the transparent PNGs that draw_todd.js paints into (MCP scripts can't create sprites)."""
import struct, sys, zlib
from pathlib import Path

def blank_png(path, w, h):
    raw = b"".join(b"\x00" + bytes(w * 4) for _ in range(h))
    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    data = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw)) + chunk(b"IEND", b""))
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    Path(path).write_bytes(data)

if __name__ == "__main__":
    out = Path(__file__).resolve().parents[2] / "assets" / "characters" / "todd"
    for outfit in ("coat", "uniform"):  # 6 columns x 8 rows of 16x32 frames
        blank_png(out / f"todd_{outfit}.png", 96, 256)
        blank_png(out / f"todd_{outfit}_actions.png", 336, 128)  # 21 columns x 4 rows
    for mood in ("normal", "angry", "tired", "surprised"):
        blank_png(out / f"todd_portrait_{mood}.png", 64, 64)
        blank_png(out / f"todd_portrait_uniform_{mood}.png", 64, 64)
    if len(sys.argv) > 1:  # optional preview folder for 4x copies
        prev = Path(sys.argv[1])
        for outfit in ("coat", "uniform"):
            blank_png(prev / f"todd_{outfit}_x4.png", 384, 1024)
            blank_png(prev / f"todd_{outfit}_actions_x4.png", 1344, 512)
        for mood in ("normal", "angry", "tired", "surprised"):
            blank_png(prev / f"todd_portrait_uniform_{mood}_x4.png", 256, 256)
