# Dullsville pixel art manifest

Everything here was drawn in LibreSprite by the scripts in `tools/libresprite/` and is **not wired into the game yet**.
All PNGs import lossless with no mipmaps and 3D auto-compression off: keep it that way, or key colours and pixels break.
World art is at the game's **16 px per metre**. UI art is at **1x**, meant for a UI drawn at a whole-number scale
(2x at 1152x648, 3x at 1728x972). Use nearest-neighbour filtering everywhere.

Redraw any group with `tools/libresprite/run_pixel_script.sh <script> [preview_folder]` (UI, store, street), or as noted.

---

## 1. Fonts — `assets/ui/fonts/` (BMFont `.fnt` + `.png`)

| File | Use | Sizes (whole multiples only) |
|---|---|---|
| `dullsville_regular.fnt` | dialogue, choices, menus. Caps 7 px, x-height 5, descenders 2, line 11 | 9, 18, 27 |
| `dullsville_regular_outline.fnt` | the same with a baked 1 px dark outline, for text straight over the game (prompt, objective, cards) | 9, 18, 27 |
| `dullsville_small.fnt` | labels, signs, prices, CCTV readout. 5 px capitals (lower case shows as capitals) | 5, 10, 15 |
| `dullsville_small_outline.fnt` | small with outline | 5, 10, 15 |

Glyphs are white, so `font_color` tints them; the baked outline stays dark. Bitmap fonts ignore `outline_size`, so use the
`_outline` fonts instead. Imports use `scaling_mode = 2` (integer only). ASCII plus … — ‘ ’ “ ” °.
Script: `tools/libresprite/draw_fonts.js`.

## 2. Dialogue UI — `assets/ui/dialogue/`

| File | Size | How to use |
|---|---|---|
| `panel.png` | 16x16 | nine-slice, margins 4: the dialogue box (dark, sand edge) |
| `panel_thought.png` | 16x16 | nine-slice, margins 4: Todd's thoughts (navy, dotted mint edge) |
| `name_tab.png` | 12x12 | nine-slice, margins 4: speaker name tab |
| `portrait_frame.png` | 70x70 | frame around a 64x64 portrait; the portrait sits at (3, 3) |
| `next_arrow.png` | 14x7 | 2 frames of 7x7 (hframes 2): "press to continue" arrow, bobs |
| `choice_cursor.png` | 16x7 | 2 frames of 8x7: the choice pointer, nudges right |
| `choice_highlight.png` | 8x8 | nine-slice, margins 2: bar behind the picked choice |

## 3. Interaction UI — `assets/ui/prompts/`, `assets/ui/touch/`, `assets/ui/objective/`

- **Key caps** (`prompts/key_*.png`, 12 px tall): `e c m q f r` (11 wide), `left right up down` (11), `esc tab` (17),
  `space shift enter` (25). Show the key for the action, e.g. `[E] Take the mop`.
- **Action icons** (`prompts/icon_*.png`, 9x9): `talk look use take door sit shelf`. Pick by what the interaction does.
- `prompts/prompt_panel.png` 10x10, nine-slice margins 4: background behind a prompt.
- **Touch controls** (`touch/`): `joystick_base.png` 48x48 + `joystick_knob.png` 22x22, `button_action.png` /
  `button_action_pressed.png` 32x32, `button_pause.png` 22x22, `button_back.png` 22x22.
- **Objective** (`objective/`): `marker.png` 36x12 = 4 frames of 9x12, a turning diamond: use as a billboard Sprite3D
  (pixel_size 1/16) in place of the BoxMesh in `objective_marker.gd`. `arrow.png` 9x9 points right: rotate it at the
  screen edge when the target is off screen. `panel.png` 12x12 nine-slice margins 4 + `icon.png` 7x9 for the objective text.

## 4. CCTV footage overlay — `assets/ui/cctv/`

| File | Size | Use |
|---|---|---|
| `rec_dot.png` | 14x7 | 2 frames of 7x7: lit / dim. Blink beside the timestamp while playing |
| `cam_plate.png` | 10x10 | nine-slice margins 3: behind "CAM 1 FRONT" (small font, mint) |
| `icons.png` | 54x9 | 6 frames of 9x9: play, pause, rewind, fast-forward, stop, mark |
| `scrub_bar.png` / `scrub_fill.png` | 8x5 | nine-slice margins 2: tape timeline, empty / played |
| `playhead.png` | 5x11 | the timeline head |
| `mark_flag.png` | 7x11 | where Todd marked a moment |
| `corner_brackets.png` | 24x24 | nine-slice margins 8, centre empty: camera-viewfinder corners over the feed |
| `tape_icon.png` | 13x9 | VHS tape, next to the tape label |

## 5. Store details — `assets/environment/store/` (16 px/m, sized to each prop)

Put each on the prop's visible face (a textured quad 0.005 m proud of the face, or the face's material). Keep roughness
away from 0.95 (the edge shader treats 0.95 as walls). Several replace a Label3D, whose text is now in the art.

| File | Size | Goes on (scene node) |
|---|---|---|
| `price_board.png` | 64x13 | store `Fixtures/Counter/PriceBoard` (replaces the "TODAY'S DEALS" label) |
| `sale_poster.png`, `lotto_poster.png` | 10x14 | `Fixtures/SideWall/SalePoster`, `LottoPoster` |
| `drinks_offer.png` | 19x6 | front of `Fixtures/SideWall/DrinksOffer`, `DrinksOffer2`, `DrinksOffer3` |
| `aisle1_sign.png` … `aisle3_sign.png` | 22x10 | `Fixtures/Aisles/Sign1` … `Sign3`, both faces (replaces "AISLE n") |
| `coffee_sign.png` | 26x7 | `Fixtures/CoffeeStation/Sign` |
| `staff_sign.png` | 22x5 | `Fixtures/BackWall/StaffSign` |
| `notice_board.png` | 19x13 | `Fixtures/BackWall/NoticeBoard` |
| `staff_rota_paper.png` | 5x6 | `Fixtures/BackWall/StaffRota` |
| `wet_floor_sign.png` | 5x10 | both faces of `Fixtures/Entrance/WetFloorSignA`, `B` |
| `register_screen.png` | 6x4 | `Fixtures/Counter/RegisterScreen` |
| `window_poster.png` | 18x16 | inside of the shop window (`Fixtures/SideWall/WindowGlass`) |
| `staff_rota_board.png` | 16x11 | staff room `BackWallThings/Rota` |
| `calendar.png` | 6x9 | staff room `BackWallThings/Calendar` (+ `CalendarTop`) |
| `monitor_screen.png` | 11x8 | staff room `RightWallThings/Monitor*` screen faces |

**Product strips** (variants side by side; pick a tile per item): `crisps.png` 4 tiles 4x5, `cans.png` 4 tiles 3x4,
`bottles.png` 4 tiles 2x6, `magazines.png` 4 tiles 5x7, `scratch_cards.png` 6 tiles 2x3, `sweets.png` 4 tiles 2x2.
For item faces in `shelf_unit.gd` / `bin_fill.gd` / the magazine rack. (The cereal box is the textured Blender prop.)
Script: `draw_store_details.js`.

## 6. Street extras — `assets/environment/street_details/` (16 px/m)

- `wall/` (front-on, as quads on wall faces): `poster_gig` 10x14, `poster_torn` 14x14, `to_let_board` 26x11,
  `graffiti_a/_b/_c` 24x10, `neon_open` 40x9 = 2 frames of 20x9 (lit / flickered off; swap now and then).
- `signs/` (upright billboards, **base of the pole on the bottom row** like the trees): `bus_stop` 14x44,
  `no_parking` 10x40, `speed_limit` 14x42, `one_way` 14x38. `street_name_plate` 28x7 is blank: wall-mounted, put the
  name on it with a Label3D in `dullsville_small` (no street names are decided).
- `ground/` (top-down, flat quads just above the pavement, like the tree pits): `litter` 24x4 = 6 tiles of 4x4 (cup,
  can, crisp packet, paper, receipt, cap), `cig_ends` 8x4, `gum` 8x6, `leaves` 14x9, `puddle_a/_b/_c` (18x10, 12x8, 24x12),
  `cracks` 16x16.
- `props/` (upright billboards, base on the bottom row): `bin_bags` 18x14, `cardboard_boxes` 16x14,
  `pigeon` 60x9 = 6 frames of 10x9 facing left (idle, idle head-bob, peck, peck, walk, walk; flip_h for right),
  `pigeon_flying` 28x9 = 2 frames of 14x9 (wings up / down).
Script: `draw_street_details.js`. Trees: `scenes/props/street_tree.tscn` (already a scene).

## 7. Animations — actions sheets

Every character sheet now has a matching **`<name>_actions.png`**: 16x32 frames, **21 columns x 4 rows**
(rows: down, left, right, up; diagonals should use left/right). Same layout for Todd and NPCs:

| Col | Name | Col | Name | Col | Name |
|---|---|---|---|---|---|
| 0 | talk_a (hand to chest) | 7 | fidget_a (glance left) | 14 | swap_tuck (second box into coat) |
| 1 | talk_b (hand out) | 8 | fidget_b (glance right, bob) | 15 | sit |
| 2 | browse_a (reach to shelf) | 9 | swap_glance_left | 16 | carry_idle |
| 3 | browse_b (reach, look) | 10 | swap_glance_right | 17–20 | carry_walk_1–4 |
| 4 | browse_c (hand forward) | 11 | swap_into_coat (hand to coat) | | |
| 5 | pay_a (hand out) | 12 | swap_box_out (box in hand) | | |
| 6 | pay_b (both hands out) | 13 | swap_place (box onto shelf) | | |

- **Todd**: `assets/characters/todd/todd_coat_actions.png`, `todd_uniform_actions.png` (336x128). The carried box is
  already drawn in. Columns 9–14 repeat his idle (he doesn't do the swap).
- **NPC parts**: every part in `assets/characters/parts/<kind>/` has `<file>_actions.png` (336x128, key colours), built
  and recoloured exactly like the walk sheets, same layer order.
- **Held items** (real colours, NOT key colours, draw on top of everything, never recolour):
  `assets/characters/parts/items/cereal_box_<gender>_<build>_actions.png` (the swapped box, in his hand on columns 12–13,
  half hidden in the coat on 14) and `carry_box_<gender>_<build>_actions.png` (columns 16–20).
- **The stranger's swap** reads best as: glance left (0.5 s) → glance right (0.5 s) → into coat (0.4 s) → box out
  (0.4 s) → place (0.6 s, facing the shelf: row "up" when the shelf is above him on screen) → glance (0.3 s) →
  tuck (0.5 s) → walk on. Play it whenever `is_interacting` is true during his recording, so the CCTV ghost shows it too.
- Suggested speeds: talk 4 fps (loop 0–1 while a line is shown), browse 3 fps, pay 3 fps, fidget every 3–6 s idle,
  carry walk 10 fps like the walk.
Scripts: `draw_npc_parts.js` (ACTIONS list), `draw_todd.js` (buildActions).

## 8. Mouse cursors — `assets/ui/cursors/`

Detective set, 16x16 at 1x plus pre-scaled `_2x` (32x32) and `_3x` (48x48): the OS draws hardware cursors at their
own size, so pick the copy that matches the UI scale. Hotspot = the click point, at 1x (multiply by the scale):

| File | Hotspot | Use |
|---|---|---|
| `pointer` | (0, 0) | default arrow |
| `inspect` | (6, 6) | over something that can be inspected (magnifying glass) |
| `inspect_active` | (6, 6) | while clicking / zooming in (gold glass with +) |
| `inspect_blocked` | (6, 6) | can't inspect that (grey glass, red slash) |
| `hand_open` | (8, 7) | over an object that can be turned or dragged in the inspect view |
| `hand_grab` | (8, 8) | while dragging / turning it |
| `talk` | (3, 3) | over someone to talk to |

```gdscript
const CURSOR_DIR := "res://assets/ui/cursors/"
func set_cursor(name: String, shape := Input.CURSOR_ARROW) -> void:
	var scale := clampi(int(get_window().size.y / 324), 1, 3)          # match the UI scale
	var file := name if scale == 1 else "%s_%dx" % [name, scale]
	var hotspots := {"pointer": Vector2(0, 0), "inspect": Vector2(6, 6), "inspect_active": Vector2(6, 6),
		"inspect_blocked": Vector2(6, 6), "hand_open": Vector2(8, 7), "hand_grab": Vector2(8, 8), "talk": Vector2(3, 3)}
	Input.set_custom_mouse_cursor(load(CURSOR_DIR + file + ".png"), shape, hotspots[name] * scale)
```
Custom cursors show in the game window when the project or a scene runs from the editor (not in the editor
viewport). Phones/tablets have no cursor. Script: `draw_cursors.js`.
