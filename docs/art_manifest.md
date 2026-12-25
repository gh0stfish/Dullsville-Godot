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
| `dullsville_type.fnt` | typewriter, for writing on paper: speech, answers, names. Same metrics as regular | 9, 18, 27 |
| `dullsville_type_italic.fnt` | the same, slanted: what Todd is thinking | 9, 18, 27 |
| `dullsville_small.fnt` | labels, signs, prices, CCTV readout. 5 px capitals (lower case shows as capitals) | 5, 10, 15 |
| `dullsville_small_outline.fnt` | small with outline | 5, 10, 15 |

Glyphs are white, so `font_color` tints them; the baked outline stays dark. Bitmap fonts ignore `outline_size`, so use the
`_outline` fonts instead. Imports use `scaling_mode = 2` (integer only). ASCII plus … — ‘ ’ “ ” °.
Scripts: `tools/libresprite/draw_fonts.js`; the typewriter pair is `draw_type_font.js`.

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

**Paper dialogue (in use, `scripts/ui/story_ui.gd`)** — script `tools/libresprite/draw_paper_ui.js`. The middles of the
nine-slices repeat (axis stretch = Tile), so the paper grain and torn edge keep their shape.

| File | Size | How to use |
|---|---|---|
| `card.png` | 116x84 | nine-slice, margins left 4, top 16, right 16, bottom 4: index card for speech and answers |
| `scrap.png` | 104x76 | nine-slice, margins left 4, top 8, right 4, bottom 4: torn scrap for Todd's thoughts |
| `photo.png` | 72x78 | the print; the 64x64 portrait sits at (4, 4) over its dusk sky |
| `photo_corners.png` | 76x82 | album corners, over the portrait, at (-2, -2) from the photo |
| `cup_ring.png`, `next_mark.png`, `pick_mark.png` | 35x35, 7x4, 4x7 | white, tinted in code |

Shaders in `assets/materials/`: `ui_paper` (ruled lines, lamplight, light on the picked answer), `ui_photo` (faded
portraits), `ui_dim` (the game behind goes dim and pale while Todd thinks). `panel_thought`, `name_tab`, `portrait_frame`, `next_arrow`,
`panel`, `choice_cursor` and `choice_highlight` above are the old look and no longer used by the game.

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

**Paper list, prompts and evidence tag (in use, `scripts/ui/story_ui.gd`)** — same script as the paper dialogue,
`draw_paper_ui.js`. The nine-slice middles repeat (Tile), and the game draws each one's shadow.

| File | Size | How to use |
|---|---|---|
| `objective/list.png` | 104x60 | nine-slice, margins left 4, top 4, right 4, bottom 8: the torn-off to-do list |
| `objective/tick_box.png`, `tick.png` | 8x8 | white, tinted in code; the tick goes at (1, -1) from its box |
| `objective/evidence_tag.png` | 89x24 | nine-slice, margins left 37, right 4, always 24 tall; the tag starts at x 17, after its string |
| `prompts/label.png` | 16x17 | nine-slice margins 3: every small label (`scripts/ui/paper_label.gd`): prompts, the inspect view's part names, key hints and Done |
| `prompts/key_cap.png` | 9x11 | nine-slice margins 2: dark cap for the key's letter (small font), or on touch an `icon_*` |
| `pause/folder.png` | 120x40 | nine-slice, margins left 98, top 18, right 6, bottom 6: the pause menu's case folder; the tab is the top 13 px. The page in it is `dialogue/card.png` |
| `story/slip.png` | 104x34 | nine-slice, margins left 4, top 8, right 4, bottom 8: the slip between scenes, torn top and bottom (`show_card()` in `story_ui.gd`) |
| `touch/stick_ring.png`, `touch/stick_well.png` | 60x60 | the touch stick: the ring a cup left, and the dark inside it. White, tinted in `touch_controls.gd` |
| `touch/stick_knob.png` | 28x28 | the disc of paper that moves |
| `touch/rewind.png` | 8x7 | rewind on the CCTV's touch notes, white, tinted; flipped for fast-forward |

The other touch buttons are typed notes (`scripts/ui/touch_note.gd`), torn from `objective/list.png`. No longer used by the
game: `objective/panel`, `objective/icon`, `key_e`, `prompt_panel`, and the old `touch/joystick_*` and `touch/button_*`. Shader `ui_lamp` (in `assets/materials/`) is the dark and the warm light behind an inspected object.

**The app icon (in use)** — `assets/ui/app_icon/`, made from Todd's portrait by `tools/app_icon.gd` (run it again if the portrait changes).
`icon.png` 256x256 is the window and the PC game; `android_foreground`, `android_background` and `android_monochrome` are 432x432, set in the
Android export's Launcher Icons. Android cuts its own shape out of them: only the middle 288 px are sure to show.

**The opening screen (in use, `scripts/ui/title_screen.gd`)** — `assets/ui/title/`, same script. The folder's back and tab are
`pause/folder.png`, its page `dialogue/card.png`. Shader `ui_lamplight` is the one lamp over the desk.

| File | Size | How to use |
|---|---|---|
| `desk.png` | 384x174 | three planks, tiles both ways |
| `cover.png` | 104x72 | nine-slice margins 4: the front of the folder, and its other side |
| `casefiles.png`, `casefiles_page.png` | 30 and 20 tall | the series name in slab letters: for the label on the folder, and for the page. White, tinted in the game |
| `dullsville_page.png`, `dullsville_stamp.png` | 26 tall, and with its frame | this game's name: for the page, and as a rubber stamp. White, tinted |
| `clip.png`, `pencil.png` | 10x19, 84x18 | paper clip, pencil |
| `photo.png`, `splash.png` | 180x149, 576x324 | taken from the game by `tools/title_pictures.gd` (run it again if the shop or this screen changes): the shop as an old print, and the shut folder that Godot shows while it starts |

The lettering is worked out by `glyph()` in `draw_paper_ui.js` for any height; it only has the letters of CASEFILES and DULLSVILLE.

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

## People to talk to — `assets/characters/portraits/` (64x64, see-through behind)

`<speaker>_<mood>.png`, moods `normal`, `angry`, `tired`, `surprised`; drawn by `tools/libresprite/draw_portraits.js`.
The speaker is the name in the dialogue files, and a missing mood shows `normal`. So far: `rookie`, `lady`. Todd's are in
`assets/characters/todd/`.

## 5. Store details — `assets/environment/store/` (16 px/m, sized to each prop)

Put each on the prop's visible face (a textured quad 0.005 m proud of the face, or the face's material). Keep roughness
away from 0.95 (the edge shader treats 0.95 as walls). Several replace a Label3D, whose text is now in the art.

| File | Size | Goes on (scene node) |
|---|---|---|
| `price_board.png` | 58x22, one pixel per screen pixel | store `Fixtures/Counter/PriceBoard` (replaces the "TODAY'S DEALS" label) |
| `sale_poster.png`, `lotto_poster.png` | 10x14 | `Fixtures/SideWall/SalePoster`, `LottoPoster` |
| `drinks_offer.png` | 19x6 | front of `Fixtures/SideWall/DrinksOffer`, `DrinksOffer2`, `DrinksOffer3` |
| `aisle1_sign.png` … `aisle3_sign.png` | 22x10 | `Fixtures/Aisles/Sign1` … `Sign3`, both faces (replaces "AISLE n") |
| `coffee_sign.png` | 26x7 | `Fixtures/CoffeeStation/Sign` |
| `staff_sign.png` | 22x5 | `Fixtures/BackWall/StaffSign` |
| `notice_board.png` | 19x13 | `Fixtures/BackWall/NoticeBoard` |
| `staff_rota_paper.png` | 5x6 | `Fixtures/BackWall/StaffRota` |
| `wet_floor_sign.png` | 9x13, one pixel per screen pixel | both faces of `Fixtures/Entrance/WetFloorSignA`, `B` |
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
