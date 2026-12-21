#!/usr/bin/env bash
# Runs a Dullsville LibreSprite drawing script in batch mode (no UI, no MCP needed).
#   tools/libresprite/run_pixel_script.sh draw_ui.js [preview_folder]
# 1. asks the script which blank PNGs it needs and creates them,
# 2. draws everything (and a 3x contact sheet into preview_folder, if given),
# 3. saves any text files the script printed (FILE ... ENDFILE).
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
LS="/c/Program Files/LibreSprite/libresprite.exe"
SCRIPT="$1"; PREVIEW_DIR="${2:-}"
TMP="$(mktemp -d)"
build() {
  { [ -n "$PREVIEW_DIR" ] && echo "var PREVIEW = '$PREVIEW_DIR/';"
    awk '/^\/\/ ---- layout/ { exit } { print }' "$HERE/draw_fonts.js"; cat "$HERE/$SCRIPT" "$HERE/pixel_common.js"; echo "$1"; } > "$TMP/run.js"
  "$LS" --batch --script "$TMP/run.js" 2>&1 | grep -vE "^(Loading|Using loader|Reading file|Invalid default)" || true
}
[ -n "$PREVIEW_DIR" ] && mkdir -p "$PREVIEW_DIR"
build 'listBlanks();' > "$TMP/blanks.txt"
if grep -qi "error" "$TMP/blanks.txt"; then cat "$TMP/blanks.txt"; exit 1; fi
python "$HERE/make_blanks_from_list.py" "$TMP/blanks.txt"
build 'drawAll();' > "$TMP/log.txt"
grep -iE "error|wrote" "$TMP/log.txt" || true
python "$HERE/split_files_from_log.py" "$TMP/log.txt" >/dev/null
rm -rf "$TMP"
