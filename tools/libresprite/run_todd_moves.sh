#!/usr/bin/env bash
# Draws Todd's run and mop frames (draw_todd_moves.js) in LibreSprite batch mode, no MCP needed:
#   tools/libresprite/run_todd_moves.sh [preview_folder]
# Only writes todd_coat_moves.png and todd_uniform_moves.png (+ 4x previews if a folder is given).
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
LS="/c/Program Files/LibreSprite/libresprite.exe"
PREVIEW_DIR="${1:-}"
TMP="$(mktemp -d)"
build() {
  { cat "$HERE/draw_todd.js"
    [ -n "$PREVIEW_DIR" ] && echo "PREVIEW = '$PREVIEW_DIR/';"
    cat "$HERE/draw_todd_moves.js"; echo "$1"; } > "$TMP/run.js"
  "$LS" --batch --script "$TMP/run.js" 2>&1 | grep -vE "^(Loading|Using loader|Reading file|Invalid default)" || true
}
[ -n "$PREVIEW_DIR" ] && mkdir -p "$PREVIEW_DIR"
build 'listMoveBlanks();' > "$TMP/blanks.txt"
if grep -qi "error" "$TMP/blanks.txt"; then cat "$TMP/blanks.txt"; exit 1; fi
python "$HERE/make_blanks_from_list.py" "$TMP/blanks.txt"
build 'drawToddMoves();' > "$TMP/log.txt"
grep -iE "error|wrote" "$TMP/log.txt" || true
rm -rf "$TMP"
