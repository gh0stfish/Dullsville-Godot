// Draws Dullsville's UI art in LibreSprite: dialogue box, interaction prompts and icons, touch
// controls, objective marker, and the CCTV footage overlay. Everything is drawn at 1x for a UI
// shown at a whole-number scale (2x at 1152x648, 3x at 1728x972...). Nine-slice pieces list
// their margins in assets/ui/README.md.
// Run: tools/libresprite/run_pixel_script.sh draw_ui.js [preview_folder]

var PREVIEW_NAME = 'ui_preview';
var PREVIEW_BG = 'grey';

// Panel frame: transparent corner, black outline, a sand line, then the dark fill.
function panel(img, edge, fill, dotted) {
  var w = img.w, h = img.h;
  img.rect(1, 1, w - 2, h - 2, fill);
  img.frame(0, 0, w, h, OUTLINE);
  for (var x = 2; x < w - 2; x++) if (!dotted || x % 2 === 0) { img.set(x, 1, edge); img.set(x, h - 2, edge); }
  for (var y = 2; y < h - 2; y++) if (!dotted || y % 2 === 0) { img.set(1, y, edge); img.set(w - 2, y, edge); }
  img.set(1, 1, OUTLINE); img.set(w - 2, 1, OUTLINE); img.set(1, h - 2, OUTLINE); img.set(w - 2, h - 2, OUTLINE);
  img.set(0, 0, null); img.set(w - 1, 0, null); img.set(0, h - 1, null); img.set(w - 1, h - 1, null);
  for (x = 2; x < w - 2; x++) img.set(x, 2, 'slate'); // a lit inner edge along the top
}

// A key cap with a label in the small font: lit top face, darker front edge.
function keycap(img, label) {
  var w = img.w, h = img.h;
  img.rect(1, 1, w - 2, h - 2, 'grey');
  img.rect(1, 1, w - 2, h - 4, 'silver');
  img.rect(2, 1, w - 4, 1, 'cream');
  img.frame(0, 0, w, h, OUTLINE);
  img.set(0, 0, null); img.set(w - 1, 0, null); img.set(0, h - 1, null); img.set(w - 1, h - 1, null);
  if (typeof label === 'string') textCentered(img, w / 2, 2, label, OUTLINE, 'small');
  else img.stamp(label, Math.floor((w - label[0].length) / 2), 2, { '#': OUTLINE });
}
var ARROWS = {
  left: ['.#...', '##...', '#####', '##...', '.#...'],
  right: ['...#.', '...##', '#####', '...##', '...#.'],
  up: ['..#..', '.###.', '#####', '..#..', '..#..'].map(function (r, i) { return i === 2 ? '#.#.#' : r; }),
  down: ['..#..', '..#..', '#.#.#', '.###.', '..#..']
};

// 9x9 action icons shown next to an interact prompt.
var ICONS = {
  talk: ['.#####.', '#ccccc#', '#c.c.c#', '#ccccc#', '.####c#', '....#c#', '.....##'],
  look: ['.###...', '#ccc#..', '#cwc#..', '#ccc#..', '.###o..', '....oo.', '.....oo'],
  use: ['..##...', '.#cc#..', '.#cc###', '##cccc#', '#ccccc#', '#cccc#.', '.####..'],
  take: ['.#.#.#.', '#c#c#c#', '#ccccc#', '#ccccc#', '.#ccc#.', '..###..', '.......'],
  door: ['.#####.', '#ccccc#', '#ccccc#', '#cccwc#', '#ccccc#', '#ccccc#', '#######'],
  sit: ['#......', '#c.....', '#c.....', '#cccccc', '#######', '#.....#', '#.....#'],
  shelf: ['#######', '#.c.c.#', '#######', '#c.cc.#', '#######', '#.....#', '#.....#']
};

function registerOutputs() {
  // --- dialogue ---
  out('assets/ui/dialogue/panel.png', 16, 16, function (img) { panel(img, 'sand', 'black'); });
  out('assets/ui/dialogue/panel_thought.png', 16, 16, function (img) { panel(img, 'mint', 'navy', true); });
  out('assets/ui/dialogue/name_tab.png', 12, 12, function (img) { panel(img, 'sand', 'plum_deep'); });
  out('assets/ui/dialogue/portrait_frame.png', 70, 70, function (img) {
    panel(img, 'sand', 'black');
    for (var y = 3; y < 67; y++) for (var x = 3; x < 67; x++) img.set(x, y, null);
    img.frame(2, 2, 66, 66, OUTLINE);
  });
  out('assets/ui/dialogue/next_arrow.png', 14, 7, function (img) { // 2 frames, 7x7: bobs down
    [0, 1].forEach(function (f) { img.stamp(['#######', '#bbbbb#', '.#bbb#.', '..#b#..', '...#...'], f * 7, 1 + f, { '#': OUTLINE, b: 'butter' }); });
  });
  out('assets/ui/dialogue/choice_cursor.png', 16, 7, function (img) { // 2 frames, 8x7: nudges right
    [0, 1].forEach(function (f) { img.stamp(['##.....', '#b##...', '#bbb##.', '#bbbbb#', '#bbb##.', '#b##...', '##.....'], f * 8 + f, 0, { '#': OUTLINE, b: 'butter' }); });
  });
  out('assets/ui/dialogue/choice_highlight.png', 8, 8, function (img) {
    img.rect(0, 0, 8, 8, 'plum_deep'); img.frame(0, 0, 8, 8, 'mauve');
  });

  // --- interaction prompts: keys ---
  ['E', 'C', 'M', 'Q', 'F', 'R'].forEach(function (k) {
    out('assets/ui/prompts/key_' + k.toLowerCase() + '.png', 11, 12, function (img) { keycap(img, k); });
  });
  [['space', 'SPACE', 25], ['shift', 'SHIFT', 25], ['esc', 'ESC', 17], ['enter', 'ENTER', 25], ['tab', 'TAB', 17]].forEach(function (k) {
    out('assets/ui/prompts/key_' + k[0] + '.png', k[2], 12, function (img) { keycap(img, k[1]); });
  });
  Object.keys(ARROWS).forEach(function (k) {
    out('assets/ui/prompts/key_' + k + '.png', 11, 12, function (img) { keycap(img, ARROWS[k]); });
  });
  // --- interaction prompts: action icons ---
  Object.keys(ICONS).forEach(function (k) {
    out('assets/ui/prompts/icon_' + k + '.png', 9, 9, function (img) {
      img.stamp(ICONS[k], 1, 1, { '#': OUTLINE, c: 'cream', w: 'cyan', o: 'wood' });
    });
  });
  out('assets/ui/prompts/prompt_panel.png', 10, 10, function (img) { panel(img, 'sand', 'black'); });

  // --- touch controls ---
  out('assets/ui/touch/joystick_base.png', 48, 48, function (img) {
    img.disc(23.5, 23.5, 23, OUTLINE); img.disc(23.5, 23.5, 22, 'slate'); img.disc(23.5, 23.5, 20, 'black');
    img.disc(23.5, 23.5, 19, 'navy');
    [[23.5, 6], [23.5, 41], [6, 23.5], [41, 23.5]].forEach(function (p) { img.disc(p[0], p[1], 1.5, 'grey'); });
  });
  out('assets/ui/touch/joystick_knob.png', 22, 22, function (img) {
    img.disc(10.5, 10.5, 10.5, OUTLINE); img.disc(10.5, 10.5, 9.5, 'grey'); img.disc(9.5, 9.5, 7.5, 'silver');
    img.disc(8, 8, 3, 'cream');
  });
  [['button_action', 'grey', 'silver'], ['button_action_pressed', 'slate', 'grey']].forEach(function (b) {
    out('assets/ui/touch/' + b[0] + '.png', 32, 32, function (img) {
      img.disc(15.5, 15.5, 15.5, OUTLINE); img.disc(15.5, 15.5, 14.5, b[1]); img.disc(15.5, b[0].indexOf('pressed') > 0 ? 15.5 : 14.5, 12.5, b[2]);
      img.stamp(ICONS.use, 12, 12, { '#': OUTLINE, c: 'cream' });
    });
  });
  out('assets/ui/touch/button_pause.png', 22, 22, function (img) {
    img.disc(10.5, 10.5, 10.5, OUTLINE); img.disc(10.5, 10.5, 9.5, 'grey'); img.disc(10.5, 10, 8.5, 'silver');
    img.rect(7, 6, 2, 9, OUTLINE); img.rect(12, 6, 2, 9, OUTLINE);
  });
  out('assets/ui/touch/button_back.png', 22, 22, function (img) {
    img.disc(10.5, 10.5, 10.5, OUTLINE); img.disc(10.5, 10.5, 9.5, 'grey'); img.disc(10.5, 10, 8.5, 'silver');
    img.stamp(ARROWS.left, 8, 8, { '#': OUTLINE });
  });

  // --- objective ---
  out('assets/ui/objective/marker.png', 36, 12, function (img) { // 4 frames, 9x12: a turning diamond
    var shapes = [
      ['....#....', '...#b#...', '..#bbb#..', '.#bbbbb#.', '#bbbbbbb#', '.#ddddd#.', '..#ddd#..', '...#d#...', '....#....'],
      ['....#....', '...#b#...', '...#bb#..', '..#bbbb#.', '..#bbbbb#', '..#dddd#.', '...#ddd#.', '...#d#...', '....#....'],
      ['....#....', '....#....', '...#b#...', '...#b#...', '...#b#...', '...#d#...', '...#d#...', '....#....', '....#....'],
      ['....#....', '...#b#...', '..#bb#...', '.#bbbb#..', '#bbbbb#..', '.#dddd#..', '.#ddd#...', '...#d#...', '....#....']
    ];
    shapes.forEach(function (s, f) { img.stamp(s, f * 9, 1, { '#': OUTLINE, b: 'butter', d: 'tan' }); });
  });
  out('assets/ui/objective/arrow.png', 9, 9, function (img) { // points right; rotate in code
    img.stamp(['..#......', '..##.....', '###b#....', '#bbbb#...', '#bbbbb#..', '#bbbb#...', '###b#....', '..##.....', '..#......'], 0, 0, { '#': OUTLINE, b: 'butter' });
  });
  out('assets/ui/objective/panel.png', 12, 12, function (img) { panel(img, 'butter', 'black'); });
  out('assets/ui/objective/icon.png', 7, 9, function (img) {
    img.stamp(['.###.', '#bbb#', '#bbb#', '#bbb#', '.#b#.', '.###.', '.#b#.', '.###.'], 1, 0, { '#': OUTLINE, b: 'butter' });
  });

  // --- CCTV footage overlay ---
  out('assets/ui/cctv/rec_dot.png', 14, 7, function (img) { // 2 frames, 7x7: on, dim (blink)
    img.disc(3, 3, 3, OUTLINE); img.disc(3, 3, 2.3, 'red'); img.set(2, 2, 'blush');
    img.disc(10, 3, 3, OUTLINE); img.disc(10, 3, 2.3, 'plum_deep');
  });
  out('assets/ui/cctv/cam_plate.png', 10, 10, function (img) { img.rect(0, 0, 10, 10, 'black'); img.frame(0, 0, 10, 10, 'teal'); img.frame(1, 1, 8, 8, 'moss'); });
  out('assets/ui/cctv/icons.png', 54, 9, function (img) { // 6 frames, 9x9: play, pause, rewind, ff, stop, mark
    var m = { '#': 'mint' };
    img.stamp(['#......', '###....', '#####..', '#######', '#####..', '###....', '#......'], 1, 1, m);
    img.stamp(['##..##', '##..##', '##..##', '##..##', '##..##', '##..##', '##..##'], 10, 1, m);
    img.stamp(['...#..#', '..##.##', '.######', '#######', '.######', '..##.##', '...#..#'], 19, 1, m);
    img.stamp(['#..#...', '##.##..', '######.', '#######', '######.', '##.##..', '#..#...'], 28, 1, m);
    img.rect(38, 2, 7, 7, 'mint');
    img.stamp(['#....', '####.', '#####', '####.', '#....', '#....', '#....'], 47, 1, { '#': 'butter' });
  });
  out('assets/ui/cctv/scrub_bar.png', 8, 5, function (img) { img.rect(0, 0, 8, 5, 'moss'); img.frame(0, 0, 8, 5, 'black'); img.rect(1, 1, 6, 1, 'teal'); });
  out('assets/ui/cctv/scrub_fill.png', 8, 5, function (img) { img.rect(0, 0, 8, 5, 'mint'); img.frame(0, 0, 8, 5, 'black'); img.rect(1, 1, 6, 1, 'cream'); });
  out('assets/ui/cctv/playhead.png', 5, 11, function (img) { img.rect(1, 0, 3, 11, 'cream'); img.frame(0, 0, 5, 11, 'black'); img.set(0, 0, null); img.set(4, 0, null); img.set(0, 10, null); img.set(4, 10, null); });
  out('assets/ui/cctv/mark_flag.png', 7, 11, function (img) {
    img.stamp(['#.....', '#bbbb.', '#bbbbb', '#bbbb.', '#.....', '#.....', '#.....', '#.....', '#.....', '#.....'], 0, 0, { '#': 'cream', b: 'butter' });
    img.outline(OUTLINE);
  });
  out('assets/ui/cctv/corner_brackets.png', 24, 24, function (img) { // nine-slice, margins 8; centre empty
    var c = 'mint';
    for (var i = 0; i < 6; i++) { img.set(1 + i, 1, c); img.set(1, 1 + i, c); img.set(22 - i, 1, c); img.set(22, 1 + i, c); img.set(1 + i, 22, c); img.set(1, 22 - i, c); img.set(22 - i, 22, c); img.set(22, 22 - i, c); }
  });
  out('assets/ui/cctv/tape_icon.png', 13, 9, function (img) {
    img.rect(0, 0, 13, 9, 'slate'); img.frame(0, 0, 13, 9, OUTLINE); img.rect(2, 2, 9, 3, 'black');
    img.disc(4, 3.5, 1.3, 'mint'); img.disc(8, 3.5, 1.3, 'mint'); img.rect(3, 6, 7, 2, 'sand');
  });
}
