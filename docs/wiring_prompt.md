# Prompt for the Godot session: wire in the new pixel art

Paste everything below the line into the session that works on the Godot code and scenes.

---

New pixel art has been drawn for Dullsville and is ready to wire in. Read `docs/art_manifest.md` first: it lists every
file, its size, frame layout, nine-slice margins and which scene node it belongs on. Don't redraw or re-import any of
it. All PNGs are already lossless, no mipmaps, 3D compression off; keep those settings. Work one area at a time, test
each in the running game, and tell me what you changed. Don't commit unless I ask.

1. **Fonts and dialogue UI** (`scripts/ui/story_ui.gd`).
   - Draw the UI root at a whole-number scale (floor(window height / 324), at least 2) so 1x art and the
     bitmap fonts stay crisp.
   - Use `dullsville_regular` (size 9 × scale) for dialogue and choices, and the `_outline` fonts for text over the
     game (prompt, objective, cards), instead of the default font and `outline_size`.
   - Dialogue box: `StyleBoxTexture` from `ui/dialogue/panel.png` (margins 4), `panel_thought.png` for Todd's
     thoughts, `name_tab.png` behind the name, `portrait_frame.png` around the portrait.
   - Animate `next_arrow.png` while waiting, and `choice_cursor.png` + `choice_highlight.png` for choices.
2. **Interaction UI**.
   - Prompt: key cap + action icon + text, e.g. `key_e` + `icon_take` + "Take the mop", on `prompt_panel.png`.
     Choose the icon from the interaction's kind (talk, look, use, take, door, sit, shelf).
   - On touch devices, show the joystick, action, pause and back buttons from `ui/touch/` wired to the same input
     actions.
   - `objective_marker.gd`: replace the BoxMesh with a billboard Sprite3D using `ui/objective/marker.png` (4 frames,
     pixel_size 1/16); show `objective/arrow.png` at the screen edge when the target is off screen; put the objective
     text on `objective/panel.png` with `objective/icon.png`.
3. **CCTV overlay** (`scripts/ui/footage_ui.gd`).
   - Use the small font for the camera and time labels, on `cctv/cam_plate.png`.
   - Blink `rec_dot.png` while playing, and show the `icons.png` frame for play, pause, rewind or fast-forward.
   - Make the timeline from `scrub_bar`/`scrub_fill`/`playhead`, and put `mark_flag.png` where a mark was made.
   - Frame the feed with `corner_brackets.png` (nine-slice margins 8), and add `tape_icon.png` by a tape label.
4. **Store details** (`scenes/interiors/store.tscn`, `staff_room.tscn` / `tools/build_staff_room.py`).
   - Put each texture from `assets/environment/store/` on its prop's face as the manifest table says (a quad 0.005 m
     proud of the face, nearest filter, roughness not 0.95).
   - Remove the Label3D texts that the art now contains.
   - Use the product strips for item faces in `shelf_unit.gd` / `bin_fill.gd` / the magazine rack, picking tiles at
     random per item.
5. **Animations** (`scripts/characters/character_builder.gd`, `scripts/player/character_sprite.gd`, NPC brains).
   - The builder also builds an **actions sheet** per recipe from each part's `<file>_actions.png` (336x128, same
     layers and recolouring). On top of everything, it lays the matching unrecoloured item overlay from
     `parts/items/` (`cereal_box_*` for the stranger, `carry_box_*` when carrying).
   - `character_sprite.gd` can play an action: switch to the actions sheet (hframes 21, vframes 4,
     frame = row × 21 + column, row from facing with diagonals → left/right), loop or play once, then switch back to
     the walk sheet.
   - Hook it up:
     - **talk** while a character is speaking;
     - **browse** for shoppers at shelf activity spots;
     - **pay** at the till;
     - **fidget** after a few idle seconds;
     - **sit** where someone sits;
     - **carry** (Todd, from `todd_<outfit>_actions.png`) during the shelf task.
   - **The stranger's cereal-box swap** has to be obvious, live and on the CCTV ghost. Play the swap columns 9–14 in
     the order and timings given in the manifest, at the moment of the swap, facing the shelf. Keep or drop the 3D
     held prop: the overlay already shows the box.
6. **Street** (`scripts/exteriors/`, the street scene).
   - Place the street extras from `assets/environment/street_details/`:
     - wall posters, graffiti and the TO LET board on building walls;
     - the OPEN neon on the shop, flickering now and then;
     - pole signs (bus stop near a kerb, no parking, speed limit, one way) as billboards with the base at the origin;
     - litter, cigarette ends, gum, leaves, puddles and cracks as flat decals on pavements and the road edge;
     - bin bags and boxes by doorways;
     - a few pigeons that peck and walk, and fly off (`pigeon_flying`) when someone comes near.
   - Place `street_tree.tscn` instances at the street's `Tree_Spot` markers.
   - Leave the street-name plate blank or with a placeholder Label3D: no street names are decided.
