"""Saves the text files a LibreSprite drawing script prints between `FILE <path>` and `ENDFILE`
lines (LibreSprite scripts can't write text files themselves). Usage: python split_files_from_log.py log.txt"""
import sys
from pathlib import Path

out, lines, saved = None, [], 0
for line in open(sys.argv[1], encoding="utf-8"):
    line = line.rstrip("\n")
    if line.startswith("FILE "):
        out, lines = line[5:].strip(), []
    elif line == "ENDFILE" and out:
        Path(out).parent.mkdir(parents=True, exist_ok=True)
        Path(out).write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
        out, saved = None, saved + 1
    elif out:
        lines.append(line)
print(f"saved {saved} files")
