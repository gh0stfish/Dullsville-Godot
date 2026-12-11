"""Creates the transparent PNGs a LibreSprite drawing script asks for.

Scripts run through LibreSprite can't create new sprites, so draw_npc_parts.js prints lines like
`BLANK 96 256 C:/.../body/male_slim.png` from listBlanks(); pipe that output (or a file of it) in here.
Existing files are overwritten with blank ones.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_blank_pngs import blank_png  # noqa: E402

count = 0
for line in (open(sys.argv[1]) if len(sys.argv) > 1 else sys.stdin):
    parts = line.split(maxsplit=3)
    if len(parts) == 4 and parts[0] == "BLANK":
        blank_png(parts[3].strip(), int(parts[1]), int(parts[2]))
        count += 1
print(f"created {count} blank PNGs")
