// Draws the NPC character parts for Dullsville's modular character system, in LibreSprite.
// Style, proportions and frame layout match Todd (tools/libresprite/draw_todd.js); key colours
// and the original head/hair/beard/hat maps come from scripts/characters/character_parts.gd.
//
// Every part is its own 96x256 PNG (16x32 frames, feet on the bottom row; columns idle,
// walk 1-4, interact; rows down, left, right, up, down-left, down-right, up-left, up-right),
// drawn ONLY in key colours plus the fixed outline and eye colours. The game stacks the parts
// (body > top > bottom > shoes > coat or dress > beard > hair > glasses > hat > bag) and swaps
// each key for the NPC's real colours.
//
// Views: front (down), side (left) and back (up) are drawn; right is the mirror image.
// NPCs don't walk diagonally: the four diagonal rows repeat the side view (left, right, left,
// right), which keeps the 8-row layout character_builder.gd and character_sprite.gd expect.
// Folder names match character_builder.gd: body, tops, bottoms, shoes, bags, hair, beards,
// glasses, hats.
//
// To run (paste into the libresprite-mcp run_script tool, or save to a file and run
// `libresprite.exe --batch --script file.js`), append one of:
//   listBlanks();   prints the blank PNGs needed -> feed to tools/libresprite/make_blanks_from_list.py
//   drawAll();      draws every part (and the previews when PREVIEW is set)
//   Both take part of a path to do only those parts, e.g. listBlanks('hats/cap'); drawAll('hats/cap');
//   countLooks();   prints how many different villagers the parts can make

var ROOT = 'C:/Users/obiuw/Documents/dullsville/';
var OUT = ROOT + 'assets/characters/parts/';
var TODD_SHEET = ROOT + 'assets/characters/todd/todd_uniform.png';
var PREVIEW = null; // a folder: writes the preview PNGs there

var FW = 16, FH = 32, COLS = 6, ROWS = 8, SHEET_W = FW * COLS, SHEET_H = FH * ROWS;

// ---- key colours ------------------------------------------------------------------------
// Exact values of character_parts.gd key(role, level), checked in Godot 4.7.
var SKIN = 0, HAIR = 1, TOP = 2, TOP2 = 3, BOTTOM = 4, SHOES = 5, ACCENT = 6;
var LIGHT = 0, BASE = 1, SHADE = 2, DARK = 3;
var KEYS = [
  [[255, 128, 0], [204, 102, 0], [153, 77, 0], [102, 51, 0]],   // SKIN   hue 30
  [[0, 255, 0], [0, 204, 0], [0, 153, 0], [0, 102, 0]],         // HAIR   hue 120
  [[0, 85, 255], [0, 68, 204], [0, 51, 153], [0, 34, 102]],     // TOP    hue 220
  [[0, 255, 255], [0, 204, 204], [0, 153, 153], [0, 102, 102]], // TOP2   hue 180
  [[170, 0, 255], [136, 0, 204], [102, 0, 153], [68, 0, 102]],  // BOTTOM hue 280
  [[255, 255, 0], [204, 204, 0], [153, 153, 0], [102, 102, 0]], // SHOES  hue 60
  [[255, 0, 0], [204, 0, 0], [153, 0, 0], [102, 0, 0]]          // ACCENT hue 0
];
var OUTLINE_RGB = [27, 20, 24], EYE_RGB = [20, 15, 18];

// Pixel values in a frame: -1 empty, 100 outline, 101 eye, otherwise role * 4 + level.
var EMPTY = -1, O = 100, E = 101;
function K(role, level) { return role * 4 + level; }
function isSkin(v) { return v >= 0 && v < 4; }
var LETTERS = {
  'O': O, 'E': E,
  'k': K(SKIN, LIGHT), 'S': K(SKIN, BASE), 's': K(SKIN, SHADE), 'n': K(SKIN, DARK),
  'j': K(HAIR, LIGHT), 'h': K(HAIR, BASE), 'H': K(HAIR, SHADE), 'd': K(HAIR, DARK),
  'q': K(ACCENT, LIGHT), 'a': K(ACCENT, BASE), 'A': K(ACCENT, SHADE), 'z': K(ACCENT, DARK)
};

// ---- frames -----------------------------------------------------------------------------
function Frame() { this.px = []; for (var i = 0; i < FW * FH; i++) this.px.push(EMPTY); }
Frame.prototype.get = function (x, y) {
  return (x < 0 || y < 0 || x >= FW || y >= FH) ? EMPTY : this.px[y * FW + x];
};
Frame.prototype.put = function (x, y, v) {
  if (x >= 0 && y >= 0 && x < FW && y < FH) this.px[y * FW + x] = v;
};
Frame.prototype.key = function (x, y, role, level) { this.put(x, y, K(role, level)); };
Frame.prototype.stamp = function (rows, top) {
  for (var i = 0; i < rows.length; i++)
    for (var x = 0; x < rows[i].length; x++) {
      var ch = rows[i].charAt(x);
      if (ch === '.') continue;
      if (!(ch in LETTERS)) throw new Error('Unknown letter "' + ch + '"');
      this.put(x, top + i, LETTERS[ch]);
    }
};
Frame.prototype.over = function (other) { // draws `other` on top of this frame
  for (var i = 0; i < FW * FH; i++) if (other.px[i] !== EMPTY) this.px[i] = other.px[i];
  return this;
};
Frame.prototype.filled = function (x, y) { return this.get(x, y) !== EMPTY; };
// Paints every coloured (not outline) pixel of row y.
Frame.prototype.recolourRow = function (y, role, level) {
  for (var x = 0; x < FW; x++) { var v = this.get(x, y); if (v !== EMPTY && v !== O && v !== E) this.key(x, y, role, level); }
};

function mirror(f) {
  var g = new Frame();
  for (var y = 0; y < FH; y++) for (var x = 0; x < FW; x++) g.px[y * FW + x] = f.px[y * FW + FW - 1 - x];
  return g;
}
// The body: every edge pixel becomes outline, like Todd.
function outlineAll(f) {
  var src = f.px.slice();
  var at = function (x, y) { return (x < 0 || y < 0 || x >= FW || y >= FH) ? EMPTY : src[y * FW + x]; };
  for (var y = 0; y < FH; y++)
    for (var x = 0; x < FW; x++) {
      var v = at(x, y);
      if (v === EMPTY || v === O || v === E) continue;
      if (at(x - 1, y) === EMPTY || at(x + 1, y) === EMPTY || at(x, y - 1) === EMPTY || at(x, y + 1) === EMPTY)
        f.put(x, y, O);
    }
}
// Clothes: outlined at the sides, and at the top/bottom only where they meet the background,
// so a top runs straight into the belt and a sleeve straight into the arm (as on Todd).
function outlineClothes(f, body) {
  var src = f.px.slice();
  var at = function (x, y) { return (x < 0 || y < 0 || x >= FW || y >= FH) ? EMPTY : src[y * FW + x]; };
  for (var y = 0; y < FH; y++)
    for (var x = 0; x < FW; x++) {
      var v = at(x, y);
      if (v === EMPTY || v === O || v === E) continue;
      var edge = at(x - 1, y) === EMPTY || at(x + 1, y) === EMPTY ||
        (at(x, y - 1) === EMPTY && !body.filled(x, y - 1)) ||
        (at(x, y + 1) === EMPTY && !body.filled(x, y + 1));
      if (edge) f.put(x, y, O);
    }
}

// ---- bodies: front and back ----------------------------------------------------------------
// Half-widths from the centre line (between columns 7 and 8), including the outline:
// t = torso (its outer column is the crease next to the arm), a = arm, hips = rows 22-25,
// leg = each leg. Male average is Todd: arms 0-2, torso 3-12, legs 3-7 and 8-12.
// Average already fills the 16 px frame, so heavy builds can't be wider: instead the belt
// sits a row lower with the belly over it (`belt`), and the neck is thicker (`neck`).
var GENDERS = ['male', 'female'];
var BUILDS = ['slim', 'average', 'heavy'];
var DIMS = {
  male: {
    slim: { t: 4, a: 3, hips: 4, leg: 4, belt: 22, neck: 2 },
    average: { t: 5, a: 3, hips: 5, leg: 5, belt: 22, neck: 2 },
    heavy: { t: 6, a: 2, hips: 6, leg: 6, belt: 23, neck: 3 }
  },
  female: {
    slim: { t: 3, a: 3, hips: 4, leg: 4, belt: 22, neck: 2 },
    average: { t: 4, a: 3, hips: 5, leg: 4, belt: 22, neck: 2 },
    heavy: { t: 5, a: 3, hips: 6, leg: 5, belt: 23, neck: 3 }
  }
};
// Poses for the 6 columns: idle, walk 1-4, interact. The walk is step, pass, step, pass:
// on a step one foot is up and the arm on that side swings back; on a pass both feet are
// down and the body rises a pixel (bob). Side view: legs apart, near leg in front then the
// far leg, with the near arm swinging the opposite way.
var FRONT_POSES = [{}, { lift: 1, swingBack: 1 }, { bob: true }, { lift: 0, swingBack: 0 }, { bob: true }, { reach: true }];
var BACK_POSES = [{}, { lift: 0, swingBack: 0 }, { bob: true }, { lift: 1, swingBack: 1 }, { bob: true }, { reach: true }];
var SIDE_POSES = [{}, { step: true, swing: 1 }, { bob: true }, { step: true, swing: -1, farFront: true }, { bob: true },
  { reach: true }];

function armEnd(pose) { return pose.reach ? 22 : 24; } // last arm row (outline under the hand)
// An arm swinging back shows its hand a pixel higher.
function armEndSide(pose, side) { return armEnd(pose) - (pose.swingBack === side ? 1 : 0); }
// The pass frames: everything above the hips moves up a pixel, the hip row stretches.
function bob(f) {
  var g = new Frame();
  g.px = f.px.slice();
  for (var y = 0; y <= 24; y++) for (var x = 0; x < FW; x++) g.px[y * FW + x] = f.px[(y + 1) * FW + x];
  return g;
}
function legBottom(side, pose) { return 31 - (pose.lift === side ? 1 : 0); }
function torsoHW(d, y) { return y >= 22 ? d.hips : d.t; }

// One torso row: crease next to the arms, lit on the left, shaded on the right.
function torsoRow(f, y, hw, role, withArms) {
  hw = Math.min(hw, 8);
  var x0 = 8 - hw, x1 = 7 + hw;
  for (var x = x0; x <= x1; x++) {
    var level = BASE;
    if (withArms && (x === x0 || x === x1)) level = DARK;
    else if (x === x0 + 1) level = LIGHT;
    else if (x >= x1 - 1) level = SHADE;
    f.key(x, y, role, level);
  }
}
function armRow(f, y, d, role, level, only) {
  for (var side = 0; side < 2; side++) {
    if (only !== undefined && only !== side) continue;
    for (var i = 0; i < d.a; i++) { // i = 0 is the outer edge
      var x = side === 0 ? 8 - d.t - d.a + i : 7 + d.t + d.a - i;
      f.key(x, y, role, level !== undefined ? level : (i === d.a - 1 ? BASE : SHADE));
    }
  }
}
// Front/back arm as a list of cells from the shoulder out: {x, y, o (order along the arm),
// outer (outermost column), hand}. Pose keys (arrays of sides, 0 = screen left):
//   fwd: hand held forward (foreshortened), up: raised to a shelf, chest: hand brought to the chest.
// `reach` (both hands forward) and `swingBack` (walk) still work.
function armCells(d, pose, s) {
  var cols = [], i, y, cells = [];
  for (i = 0; i < d.a; i++) cols.push(s === 0 ? 8 - d.t - d.a + i : 7 + d.t + d.a - i); // outer -> inner
  var has = function (k) { return pose[k] && pose[k].indexOf(s) >= 0; };
  // `outer` = drawn in shade: every column but the innermost, as the walk sheets always have.
  var row = function (y, o) { cols.forEach(function (x, k) { cells.push({ x: x, y: y, o: o, outer: k < cols.length - 1, hand: false }); }); };
  if (pose.reach || has('fwd')) { for (y = 17; y <= 22; y++) row(y, y - 17); }
  else if (has('up')) { for (y = 14; y >= 9; y--) row(y, 14 - y); }
  else if (has('chest')) {
    for (y = 17; y <= 21; y++) row(y, Math.min(y - 17, 3));
    var dir = s === 0 ? 1 : -1, inner = cols[cols.length - 1];
    [20, 21].forEach(function (yy) { [1, 2].forEach(function (k) { cells.push({ x: inner + dir * k, y: yy, o: 6, outer: false, hand: true }); }); });
  } else { for (y = 17; y <= armEndSide(pose, s); y++) row(y, y - 17); }
  var maxO = 0; cells.forEach(function (c) { maxO = Math.max(maxO, c.o); });
  cells.forEach(function (c) { if (c.o >= maxO - 2) c.hand = true; });
  return { cells: cells, maxO: maxO, mode: (pose.reach || has('fwd')) ? 'fwd' : has('up') ? 'up' : has('chest') ? 'chest' : 'down' };
}
// The furthest an arm's sleeve reaches (cells with o <= this), by sleeve kind.
function sleeveLimit(arm, kind) {
  if (arm.mode === 'chest') return kind === 'long' ? 3 : kind === 'short' ? 2 : 0;
  if (kind === 'long') return arm.maxO - 3;
  if (kind === 'short') return arm.mode === 'up' ? 0 : 2;
  return arm.mode === 'up' ? -1 : 0;
}
// Glancing: the eyes (row 10) move a pixel left or right.
function shiftEyes(f, n) {
  if (!n) return;
  var row = [], x;
  for (x = 3; x <= 12; x++) row.push(f.get(x, 10));
  for (x = 3; x <= 12; x++) {
    var src = x - 3 - n;
    f.put(x, 10, src >= 0 && src < row.length ? row[src] : K(SKIN, BASE));
  }
}
// Sitting, seen from the front or back: the body drops 3 px and the shins are hidden by the thighs.
function sitFront(f) {
  var g = new Frame(), x, y;
  for (y = 0; y <= 25; y++) for (x = 0; x < FW; x++) g.px[(y + 3) * FW + x] = f.px[y * FW + x];
  for (y = 29; y <= 31; y++) for (x = 0; x < FW; x++) if (f.px[y * FW + x] !== EMPTY) g.px[y * FW + x] = f.px[y * FW + x];
  return g;
}

// Heavy builds: the shadow under the belly, on the row above the belt.
function belly(f, d, role) {
  if (d.belt === 22) return;
  for (var x = 10 - d.t; x <= 5 + d.t; x++) f.key(x, d.belt - 1, role, SHADE);
}
function legRow(f, y, d, side, role, level) {
  for (var i = 0; i < d.leg; i++) { // i = 0 is the outer edge
    var x = side === 0 ? 8 - d.leg + i : 7 + d.leg - i;
    if (i === d.leg - 1) f.put(x, y, O); // the line between the legs
    else f.key(x, y, role, level !== undefined ? level : (i === d.leg - 2 ? SHADE : BASE));
  }
}

var HEAD = {
  male: [
    '....OOOOOOOO....',
    '...OSSSSSSSSO...',
    '..OSSSSSSSSSSO..',
    '..OkSSSSSSSSsO..',
    '..OkSSSSSSSSsO..',
    '..OSSSSSSSSSsO..',
    '..OSddSSSSddsO..',
    '.OsSSESSSSESSsO.',
    '.OsSSSSSSSSSSsO.',
    '..OSSSSnnSSSSO..',
    '..OsSSSSSSSSsO..',
    '...OssSSSSssO...'
  ],
  female: [
    '....OOOOOOOO....',
    '...OSSSSSSSSO...',
    '..OSSSSSSSSSSO..',
    '..OkSSSSSSSSsO..',
    '..OkSSSSSSSSsO..',
    '..OSSSSSSSSSsO..',
    '..OSSdSSSSdSsO..',
    '.OsSOESSSSEOSsO.',
    '.OsSSSSSSSSSSsO.',
    '..OSSSSnnSSSSO..',
    '...OsSSSSSSsO...',
    '....OssSSssO....'
  ]
};
// The back of the same heads (the face goes; hair covers most of it).
var HEAD_BACK = {
  male: HEAD.male.slice(0, 6).concat([
    '..OSSSSSSSSSsO..',
    '.OsSSSSSSSSSSsO.',
    '.OsSSSSSSSSSSsO.',
    '..OSSSSSSSSSSO..',
    '..OsSSSSSSSSsO..',
    '...OssSSSSssO...'
  ]),
  female: HEAD.female.slice(0, 6).concat([
    '..OSSSSSSSSSsO..',
    '.OsSSSSSSSSSSsO.',
    '.OsSSSSSSSSSSsO.',
    '..OSSSSSSSSSSO..',
    '...OsSSSSSSsO...',
    '....OssSSssO....'
  ])
};
// The same heads from the side, facing left (rows 3-14).
var HEAD_SIDE = {
  male: [
    '.....OOOOOO.....',
    '....OSSSSSSOO...',
    '...OSSSSSSSSSO..',
    '..OkSSSSSSSSsO..',
    '..OkSSSSSSSSsO..',
    '..OSSSSSSSSSsO..',
    '..OSddSSSSSSsO..',
    '..OSESSSSnsSsO..',
    '.OSSSSSSSssSsO..',
    '..OSSSSSSSSsO...',
    '..OsSSSSSSsO....',
    '...OssSSssO.....'
  ],
  female: [
    '.....OOOOOO.....',
    '....OSSSSSSOO...',
    '...OSSSSSSSSSO..',
    '..OkSSSSSSSSsO..',
    '..OkSSSSSSSSsO..',
    '..OSSSSSSSSSsO..',
    '..OSSdSSSSSSsO..',
    '..OOESSSSnsSsO..',
    '.OSSSSSSSssSsO..',
    '..OSSSSSSSSsO...',
    '...OsSSSSSsO....',
    '....OssSSsO.....'
  ]
};

function drawBody(g, b, pose, view) {
  var d = DIMS[g][b], f = new Frame(), last = armEnd(pose);
  f.stamp(view === 'back' ? HEAD_BACK[g] : HEAD[g], 3);
  if (view !== 'back') shiftEyes(f, pose.eyes);
  torsoRow(f, 15, d.t + d.a - 1, SKIN, false);
  torsoRow(f, 16, d.t + d.a - 1, SKIN, false);
  for (var y = 17; y <= 25; y++) torsoRow(f, y, torsoHW(d, y), SKIN, y <= last);
  for (var s = 0; s < 2; s++) armCells(d, pose, s).cells.forEach(function (c) { f.key(c.x, c.y, SKIN, c.outer ? SHADE : BASE); });
  belly(f, d, SKIN);
  for (var side = 0; side < 2; side++)
    for (y = 26; y <= legBottom(side, pose); y++) legRow(f, y, d, side, SKIN);
  outlineAll(f);
  return f;
}

// ---- clothes: front and back -----------------------------------------------------------------
var TOPS = {
  male: ['tshirt', 'longsleeve', 'shirt_tie', 'polo', 'sweater', 'hoodie', 'jacket', 'coat', 'vest', 'cardigan'],
  female: ['tshirt', 'longsleeve', 'shirt_tie', 'polo', 'sweater', 'hoodie', 'jacket', 'coat', 'vest', 'cardigan',
    'blouse', 'dress']
};
var OVER_TOPS = { coat: true, dress: true }; // drawn above bottoms and shoes
var BOTTOMS = { male: ['trousers', 'shorts'], female: ['trousers', 'shorts', 'skirt', 'long_skirt'] };
var SHOE_STYLES = ['shoes', 'boots', 'sneakers'];
var SHORT_SLEEVES = { tshirt: true, polo: true, blouse: true };
var CREW_NECK = { tshirt: true, longsleeve: true, polo: true, sweater: true, blouse: true, dress: true };

function drawTop(style, g, b, pose, view) {
  var d = DIMS[g][b], f = new Frame(), last = armEnd(pose), body = drawBody(g, b, pose, view);
  var sleeveEnd = style === 'dress' ? 17 : SHORT_SLEEVES[style] ? 19 : last - 3;
  var hem = (style === 'coat' || style === 'dress') ? 28 : d.belt;
  var back = view === 'back';

  torsoRow(f, 15, d.t + d.a - 1, TOP, false);
  torsoRow(f, 16, d.t + d.a - 1, TOP, false);
  for (var y = 17; y <= hem; y++) {
    var hw = torsoHW(d, y);
    if (style === 'coat' && y >= 26) hw += 1;
    if (style === 'dress' && y >= 23) hw += Math.floor((y - 22) / 2);
    torsoRow(f, y, hw, TOP, y <= last && y <= 25);
  }
  var sleeve = style === 'vest' ? TOP2 : TOP; // a vest shows the shirt's sleeves
  var kind = style === 'dress' ? 'dress' : SHORT_SLEEVES[style] ? 'short' : 'long';
  var arms = [armCells(d, pose, 0), armCells(d, pose, 1)];
  arms.forEach(function (arm) {
    var lim = sleeveLimit(arm, kind);
    arm.cells.forEach(function (c) {
      if (c.o <= lim && !(arm.mode === 'chest' && c.hand)) f.key(c.x, c.y, sleeve, c.o === lim ? DARK : (c.outer ? SHADE : BASE));
    });
  });
  if (CREW_NECK[style] && !back) for (var x = 8 - d.neck; x <= 7 + d.neck; x++) f.put(x, 15, EMPTY);
  if (style !== 'dress') belly(f, d, TOP);
  outlineClothes(f, body);

  // Details go on after the outline so they can sit on the edge.
  if (style === 'dress' || style === 'coat') {
    f.recolourRow(28, TOP, DARK); // hem
    if (style === 'dress') { f.recolourRow(21, TOP, DARK); f.key(7, 24, TOP, SHADE); f.key(7, 26, TOP, SHADE); }
  }
  // A hand brought to the chest sits in front of the top: paint the forearm and hand, outlined.
  arms.forEach(function (arm) {
    if (arm.mode !== 'chest') return;
    var lim = sleeveLimit(arm, kind), mine = {};
    arm.cells.forEach(function (c) { mine[c.y * FW + c.x] = true; });
    arm.cells.forEach(function (c) {
      if (c.y < 20) return;
      if (c.hand || c.o > lim) f.key(c.x, c.y, SKIN, c.hand ? BASE : SHADE); else f.key(c.x, c.y, sleeve, DARK);
      [[0, -1], [0, 1], [1, 0], [-1, 0]].forEach(function (o) {
        var nx = c.x + o[0], ny = c.y + o[1];
        if (!mine[ny * FW + nx] && f.filled(nx, ny)) f.put(nx, ny, O);
      });
    });
  });
  if (back) {
    switch (style) {
      case 'polo': case 'shirt_tie': case 'vest':
        for (x = 5; x <= 10; x++) f.key(x, 15, style === 'polo' ? TOP2 : (style === 'vest' ? TOP2 : TOP), LIGHT);
        break;
      case 'sweater':
        for (x = 9 - d.t; x <= 6 + d.t; x++) f.key(x, 21, TOP, x % 2 ? SHADE : DARK);
        break;
      case 'hoodie': // the hood hanging down the back
        for (x = 5; x <= 10; x++) f.key(x, 15, TOP, LIGHT);
        for (y = 16; y <= 17; y++) { f.put(5, y, O); f.put(10, y, O); for (x = 6; x <= 9; x++) f.key(x, y, TOP, BASE); }
        for (x = 6; x <= 9; x++) f.put(x, 18, O);
        break;
      case 'jacket': case 'coat':
        for (y = 16; y <= 22; y++) f.key(7, y, TOP, SHADE); // centre seam
        if (style === 'coat') for (y = 24; y <= 27; y++) { f.key(7, y, TOP, DARK); f.key(8, y, TOP, DARK); } // vent
        break;
    }
    return f;
  }
  switch (style) {
    case 'polo':
      f.key(5, 15, TOP2, LIGHT); f.key(10, 15, TOP2, LIGHT);
      for (x = 6; x <= 9; x++) f.key(x, 16, TOP2, BASE);
      f.key(7, 17, TOP, DARK); f.key(8, 17, TOP, DARK);
      break;
    case 'shirt_tie':
      f.key(6, 15, TOP, LIGHT); f.key(9, 15, TOP, LIGHT);
      f.key(7, 15, ACCENT, DARK); f.key(8, 15, ACCENT, DARK);
      for (y = 16; y <= 21; y++) { f.key(7, y, ACCENT, BASE); f.key(8, y, ACCENT, SHADE); }
      break;
    case 'sweater':
      for (x = 6; x <= 9; x++) f.key(x, 16, TOP, DARK);
      for (x = 9 - d.t; x <= 6 + d.t; x++) f.key(x, 21, TOP, x % 2 ? SHADE : DARK);
      break;
    case 'hoodie':
      for (x = 4; x <= 11; x++) f.key(x, 15, TOP, x < 8 ? LIGHT : BASE);
      for (y = 16; y <= 18; y++) { f.key(6, y, TOP2, BASE); f.key(9, y, TOP2, BASE); }
      for (x = 5; x <= 10; x++) f.key(x, 20, TOP, SHADE);
      break;
    case 'jacket':
    case 'coat':
      for (y = 15; y <= 22; y++)
        for (x = 6; x <= 9; x++) f.key(x, y, TOP2, x === 6 ? LIGHT : BASE);
      for (y = 15; y <= 19; y++) { f.key(5, y, TOP, DARK); f.key(10, y, TOP, DARK); }
      if (style === 'coat') for (y = 23; y <= 28; y++) { f.key(7, y, TOP, DARK); f.key(8, y, TOP, DARK); }
      break;
    case 'vest': // V neck showing the shirt
      for (x = 5; x <= 10; x++) f.key(x, 15, TOP2, x < 8 ? LIGHT : BASE);
      for (x = 6; x <= 9; x++) f.key(x, 16, TOP2, BASE);
      f.key(7, 17, TOP2, BASE); f.key(8, 17, TOP2, BASE);
      break;
    case 'cardigan': // open down the middle, buttons on one side
      for (y = 15; y <= d.belt; y++) { f.key(7, y, TOP2, LIGHT); f.key(8, y, TOP2, BASE); }
      for (y = 17; y <= 21; y += 2) f.key(6, y, TOP, DARK);
      break;
    case 'blouse':
      f.key(7, 16, TOP2, BASE); f.key(8, 16, TOP2, BASE);
      break;
  }
  return f;
}

function drawBottom(style, g, b, pose, view) {
  var d = DIMS[g][b], f = new Frame(), body = drawBody(g, b, pose, view), y, x;
  if (style === 'trousers' || style === 'shorts') {
    for (y = d.belt; y <= 24; y++) torsoRow(f, y, d.hips, BOTTOM, false);
    for (var side = 0; side < 2; side++) {
      var lastRow = style === 'trousers' ? legBottom(side, pose) - 3 : 27;
      for (y = 25; y <= lastRow; y++) legRow(f, y, d, side, BOTTOM, style === 'shorts' && y === 27 ? SHADE : undefined);
    }
    outlineClothes(f, body);
    var x0 = 8 - d.hips + 1, x1 = 7 + d.hips - 1; // belt matches the shoes; buckle at the front
    for (x = x0; x <= x1; x++) f.key(x, d.belt, SHOES, (view !== 'back' && (x === 7 || x === 8)) ? LIGHT : BASE);
  } else { // skirt, long_skirt
    var lastY = style === 'skirt' ? 27 : 30;
    for (y = d.belt; y <= lastY; y++) torsoRow(f, y, d.hips + Math.floor((y - 22) / 2), BOTTOM, false);
    outlineClothes(f, body);
    f.recolourRow(d.belt, BOTTOM, DARK); // waistband
    f.recolourRow(lastY, BOTTOM, DARK);  // hem
    for (y = 24; y < lastY; y += 2) f.key(7, y, BOTTOM, SHADE); // a fold
  }
  return f;
}

function drawShoes(style, g, b, pose, view) {
  var d = DIMS[g][b], f = new Frame(), body = drawBody(g, b, pose, view);
  for (var side = 0; side < 2; side++) {
    var bottom = legBottom(side, pose), top = bottom - (style === 'boots' ? 3 : 2);
    for (var y = top; y <= bottom; y++)
      for (var i = 0; i <= d.leg; i++) { // a pixel wider than the leg; i = 0 is the outer edge
        var x = side === 0 ? 7 - d.leg + i : 8 + d.leg - i;
        if (y === bottom || i === d.leg) f.put(x, y, O); // sole, and the line between the feet
        else if (style === 'sneakers' && y === bottom - 1) f.key(x, y, SHOES, LIGHT);
        else if (style === 'boots' && y === top) f.key(x, y, SHOES, SHADE);
        else f.key(x, y, SHOES, (i === 1 && y === top + (style === 'boots' ? 1 : 0)) ? LIGHT : BASE);
      }
  }
  outlineClothes(f, body);
  return f;
}

// A strap across the chest and a bag on the hip. From behind it's the mirror image.
function drawBag(g, b, pose, view) {
  var d = DIMS[g][b], strap = new Frame(), bag = new Frame();
  var x = 8 - d.t + 1;
  for (var y = 16; y <= 20; y++, x++) strap.key(x, y, ACCENT, DARK);
  var bx0 = Math.min(7 + d.t - 3, 11), bx1 = bx0 + 4;
  for (y = 20; y <= 24; y++)
    for (var bx = bx0; bx <= bx1; bx++)
      bag.key(bx, y, ACCENT, y === 21 ? LIGHT : (bx === bx1 - 1 ? SHADE : BASE));
  outlineAll(bag);
  var f = strap.over(bag);
  return view === 'back' ? mirror(f) : f;
}

// ---- side view (facing left) -------------------------------------------------------------------
// f = front (chest) outline column, k = back outline column, arm/leg = [left, right] outline
// columns of the near arm and of a leg standing straight. chest/belly/butt push the outline
// out on those rows. Male average matches Todd's side view.
var SIDE = {
  male: {
    slim: { f: 4, k: 10, arm: [7, 9], leg: [7, 10] },
    average: { f: 3, k: 11, arm: [7, 10], leg: [6, 10] },
    heavy: { f: 2, k: 11, belly: 1, arm: [7, 11], leg: [5, 10] }
  },
  female: {
    slim: { f: 4, k: 10, chest: 3, butt: 11, arm: [7, 9], leg: [6, 9] },
    average: { f: 4, k: 11, chest: 3, butt: 12, arm: [7, 10], leg: [6, 10] },
    heavy: { f: 3, k: 12, chest: 2, belly: 2, butt: 13, arm: [7, 10], leg: [5, 10] }
  }
};
var STEP_FRONT = [0, -1, -2, -3, -3, -3], STEP_BACK = [0, 1, 2, 3, 3, 3]; // rows 26-31
var SWING = [0, 0, 0, 0, 1, 1, 1, 1, 1]; // rows 16-24: how much of the arm swings

function sideSpan(s, y) {
  if (y === 15) return [s.f + 1, s.k - 1];
  var l = s.f, r = s.k;
  if (s.chest !== undefined && y >= 17 && y <= 19) l = s.chest;
  if (s.belly !== undefined && y >= 19 && y <= 22) l = s.belly;
  if (s.butt !== undefined && y >= 22) r = s.butt;
  return [l, r];
}
function spanRow(f, y, span, role, edgeO) {
  for (var x = span[0]; x <= span[1]; x++) {
    if (edgeO && (x === span[0] || x === span[1])) { f.put(x, y, O); continue; }
    f.key(x, y, role, x === span[0] + 1 ? LIGHT : (x >= span[1] - 1 ? SHADE : BASE));
  }
}
// Legs as [{rows: {y: [l, r]}, far}] drawn far first; a straight leg is one entry.
function sideLegs(s, pose) {
  var legs = [], y;
  if (pose.sit) { // thigh straight out in front, shin down to the floor
    var w = s.leg[1] - s.leg[0], sx = s.leg[0] - 5, sat = { rows: {}, far: false, sit: true };
    sat.rows[26] = [sx, s.leg[1]]; sat.rows[27] = [sx, s.leg[1]];
    for (y = 28; y <= 31; y++) sat.rows[y] = [sx, sx + w];
    return [sat];
  }
  if (!pose.step) {
    var one = { rows: {}, far: false };
    for (y = 26; y <= 31; y++) one.rows[y] = [s.leg[0], s.leg[1]];
    return [one];
  }
  var back = { rows: {}, far: !pose.farFront }, front = { rows: {}, far: !!pose.farFront };
  for (y = 26; y <= 31; y++) {
    back.rows[y] = [s.leg[0] + STEP_BACK[y - 26], s.leg[1] + STEP_BACK[y - 26]];
    front.rows[y] = [s.leg[0] + STEP_FRONT[y - 26], s.leg[1] + STEP_FRONT[y - 26]];
  }
  return front.far ? [front, back] : [back, front]; // far leg first, near leg on top
}
function drawLegsSide(f, s, pose, role, fromY, toY) {
  sideLegs(s, pose).forEach(function (leg) {
    for (var y = fromY; y <= toY; y++) {
      var sp = leg.rows[Math.max(y, 26)];
      for (var x = sp[0]; x <= sp[1]; x++) {
        if (x === sp[0] || x === sp[1] || (leg.sit && y === 26)) f.put(x, y, O);
        else f.key(x, y, role, leg.far ? SHADE : (x === sp[1] - 1 ? SHADE : BASE));
      }
    }
    if (leg.sit && toY >= 28) for (var x2 = leg.rows[28][1] + 1; x2 <= leg.rows[27][1]; x2++) f.put(x2, 28, O); // under the thigh
  });
}
// The near arm, over the body, with its own outline. Returns nothing; `role` for skin or sleeve,
// `fromY`-`toY` limit it (sleeves). Reaching: held straight out in front.
function drawArmSide(f, s, pose, role, toY, cuffLevel) {
  var a = s.arm, y, x, skin = role === SKIN;
  var n = toY - 15; // rows of sleeve when hanging: long 6, short 4, dress 2; skin 9
  if (pose.sideArm === 'up') { // raised up and forward to a shelf
    var rows = skin ? 6 : n >= 6 ? 3 : n >= 4 ? 2 : 1;
    for (var k = 0; k < rows; k++) {
      y = 16 - k; var dx = -Math.floor(k / 3); // up beside the head, a little forward
      for (x = a[0] + dx; x <= a[1] + dx; x++) {
        var last = k === rows - 1;
        if (x === a[0] + dx || x === a[1] + dx || (skin && last)) f.put(x, y, O);
        else f.key(x, y, role, !skin && last && cuffLevel !== undefined ? cuffLevel : BASE);
      }
    }
    return;
  }
  if (pose.sideArm === 'chest') { // elbow bent, hand at the front of the chest
    var vEnd = skin ? 21 : Math.min(toY, 19);
    for (y = 16; y <= Math.min(vEnd, 19); y++)
      for (x = a[0]; x <= a[1]; x++) f.put(x, y, (x === a[0] || x === a[1]) ? O : K(role, x === a[1] - 1 ? SHADE : BASE));
    var front = s.f + 1, sleeveFrom = skin ? front : (n >= 6 ? front + 2 : a[0] + 1);
    for (y = 20; y <= 21; y++)
      for (x = front; x < a[1]; x++) {
        if (skin || x >= sleeveFrom) f.key(x, y, skin || x >= sleeveFrom ? role : SKIN, (!skin && x === sleeveFrom) ? (cuffLevel || BASE) : BASE);
        else f.key(x, y, SKIN, x <= front + 1 ? BASE : SHADE);
      }
    for (x = front - 1; x <= a[1]; x++) { if (x < a[0] || x > a[1]) f.put(x, 19, O); f.put(x, 22, O); }
    f.put(front - 1, 20, O); f.put(front - 1, 21, O); f.put(a[1], 20, O); f.put(a[1], 21, O);
    return;
  }
  if (pose.reach) {
    for (x = a[0]; x <= a[1]; x++) f.put(x, 16, (x === a[0] || x === a[1]) ? O : K(role, BASE));
    var reachFrom = role === SKIN ? 1 : (toY >= 19 ? 3 : a[0] - 1); // long sleeves stop at the wrist
    for (x = reachFrom - 1; x <= a[1]; x++) { f.put(x, 17, O); f.put(x, 19, O); }
    for (x = reachFrom; x < a[1]; x++)
      f.key(x, 18, role, (x === reachFrom && role !== SKIN) ? (cuffLevel || BASE) : BASE);
    f.put(reachFrom - 1, 18, O); f.put(a[1], 18, O);
    for (x = a[0] + 1; x < a[1]; x++) f.key(x, 17, role, BASE);
    return;
  }
  for (y = 16; y <= toY; y++) {
    var dx = (pose.swing || 0) * SWING[y - 16];
    for (x = a[0] + dx; x <= a[1] + dx; x++) {
      if (x === a[0] + dx || x === a[1] + dx || (role === SKIN && y === toY)) f.put(x, y, O);
      else f.key(x, y, role, y === toY && cuffLevel !== undefined ? cuffLevel : (x === a[1] + dx - 1 ? SHADE : BASE));
    }
  }
}

function drawBodySide(g, b, pose) {
  var s = SIDE[g][b], d = DIMS[g][b], f = new Frame();
  f.stamp(HEAD_SIDE[g], 3);
  for (var y = 15; y <= 25; y++) spanRow(f, y, sideSpan(s, y), SKIN, false);
  if (d.belt === 23) for (var x = sideSpan(s, 22)[0]; x <= sideSpan(s, 22)[0] + 3; x++) f.key(x, 22, SKIN, SHADE);
  outlineAll(f);
  drawLegsSide(f, s, pose, SKIN, 26, 31);
  for (x = 0; x < FW; x++) if (f.filled(x, 31)) f.put(x, 31, O); // soles
  drawArmSide(f, s, pose, SKIN, armEnd(pose));
  return f;
}

function drawTopSide(style, g, b, pose) {
  var s = SIDE[g][b], d = DIMS[g][b], f = new Frame(), body = drawBodySide(g, b, pose);
  var hem = (style === 'coat' || style === 'dress') ? 28 : d.belt;
  for (var y = 15; y <= hem; y++) {
    var sp = sideSpan(s, Math.min(y, 25));
    if (style === 'coat' && y >= 23) sp = [s.f, Math.max(s.k, s.butt || 0) + (y >= 26 ? 1 : 0)];
    if (style === 'dress' && y >= 23) { var fl = Math.floor((y - 22) / 2); sp = [sp[0] - fl, sp[1] + fl]; }
    spanRow(f, y, sp, TOP, false);
  }
  if (CREW_NECK[style]) for (var x = 5; x <= 7; x++) f.put(x, 15, EMPTY);
  if (d.belt === 23 && style !== 'dress') for (x = sideSpan(s, 22)[0]; x <= sideSpan(s, 22)[0] + 3; x++) f.key(x, 22, TOP, SHADE);
  outlineClothes(f, body);
  var fx = s.f + 1; // first column inside the front edge
  if (style === 'dress' || style === 'coat') { f.recolourRow(28, TOP, DARK); if (style === 'dress') f.recolourRow(21, TOP, DARK); }
  switch (style) {
    case 'polo': f.key(4, 15, TOP2, LIGHT); f.key(8, 15, TOP2, LIGHT); f.key(fx, 16, TOP, DARK); break;
    case 'shirt_tie':
      for (y = 15; y <= 21; y++) f.key(fx, y, ACCENT, y === 15 ? DARK : BASE);
      f.key(fx + 1, 15, TOP, LIGHT);
      break;
    case 'sweater': for (x = s.f + 1; x < s.k; x++) f.key(x, 21, TOP, x % 2 ? SHADE : DARK); break;
    case 'hoodie':
      for (x = s.k - 4; x <= s.k - 1; x++) f.key(x, 15, TOP, LIGHT); // hood behind the neck
      f.key(fx, 16, TOP2, BASE); f.key(fx, 17, TOP2, BASE);
      for (x = s.f + 1; x <= s.f + 3; x++) f.key(x, 20, TOP, SHADE);
      break;
    case 'jacket': case 'coat': case 'cardigan':
      for (y = 15; y <= Math.min(hem, 22); y++) f.key(fx, y, TOP2, BASE);
      if (style === 'cardigan') for (y = 17; y <= 21; y += 2) f.key(fx + 1, y, TOP, DARK);
      else for (y = 15; y <= 19; y++) f.key(fx + 1, y, TOP, DARK);
      if (style === 'coat') for (y = 23; y <= 28; y++) f.key(fx, y, TOP, DARK);
      break;
    case 'vest': for (y = 15; y <= 17; y++) f.key(fx, y, TOP2, BASE); break;
    case 'blouse': f.key(fx, 16, TOP2, BASE); break;
  }
  // The sleeve over the arm.
  var last = armEnd(pose), sleeve = style === 'vest' ? TOP2 : TOP;
  var sleeveEnd = style === 'dress' ? 17 : SHORT_SLEEVES[style] ? 19 : last - 3;
  drawArmSide(f, s, pose, sleeve, sleeveEnd, DARK);
  return f;
}

function drawBottomSide(style, g, b, pose) {
  var s = SIDE[g][b], d = DIMS[g][b], f = new Frame(), body = drawBodySide(g, b, pose), y, x;
  var hips = [s.f, s.butt || s.k];
  if (style === 'trousers' || style === 'shorts') {
    for (y = d.belt; y <= 24; y++) spanRow(f, y, hips, BOTTOM, false);
    var legs = sideLegs(s, pose), lo = 99, hi = -1;
    legs.forEach(function (leg) { lo = Math.min(lo, leg.rows[26][0]); hi = Math.max(hi, leg.rows[26][1]); });
    spanRow(f, 25, [Math.max(hips[0], lo - 1), Math.min(hips[1], hi + 1)], BOTTOM, false);
    outlineClothes(f, body);
    drawLegsSide(f, s, pose, BOTTOM, 26, style === 'trousers' ? 28 : 27);
    for (x = hips[0] + 1; x < hips[1]; x++) f.key(x, d.belt, SHOES, x === hips[0] + 1 ? LIGHT : BASE);
  } else {
    var lastY = style === 'skirt' ? 27 : 30;
    for (y = d.belt; y <= lastY; y++) {
      var fl = Math.floor((y - 22) / 2);
      spanRow(f, y, [hips[0] - fl, hips[1] + fl], BOTTOM, false);
    }
    outlineClothes(f, body);
    f.recolourRow(d.belt, BOTTOM, DARK);
    f.recolourRow(lastY, BOTTOM, DARK);
  }
  return f;
}

function drawShoesSide(style, g, b, pose) {
  var s = SIDE[g][b], f = new Frame();
  sideLegs(s, pose).forEach(function (leg) {
    var top = style === 'boots' ? 28 : 29;
    for (var y = top; y <= 31; y++) {
      var sp = leg.rows[y], toe = y <= 28 ? 0 : (y === 29 ? 1 : 2);
      for (var x = sp[0] - toe; x <= sp[1]; x++) {
        if (y === 31 || x === sp[0] - toe || x === sp[1]) f.put(x, y, O);
        else if (style === 'sneakers' && y === 30) f.key(x, y, SHOES, LIGHT);
        else if (style === 'boots' && y === top) f.key(x, y, SHOES, SHADE);
        else f.key(x, y, SHOES, leg.far ? SHADE : (x === sp[0] - toe + 1 && y === top ? LIGHT : BASE));
      }
    }
  });
  return f;
}

function drawBagSide(g, b, pose) {
  var s = SIDE[g][b], strap = new Frame(), bag = new Frame();
  for (var y = 15; y <= 19; y++) strap.key(y < 18 ? 8 : 9, y, ACCENT, DARK);
  var bx0 = s.k - 3, bx1 = Math.min(s.k + 1, 15);
  for (y = 20; y <= 24; y++)
    for (var x = bx0; x <= bx1; x++) bag.key(x, y, ACCENT, y === 21 ? LIGHT : (x === bx1 - 1 ? SHADE : BASE));
  outlineAll(bag);
  return strap.over(bag);
}

// ---- head parts ----------------------------------------------------------------------------------
// Front maps are hand drawn (most from character_parts.gd). Back and side hair are built from
// each style's shape below, so every style works in every direction.
var HAIR_STYLES = {
  male: { short: 'short', buzz: 'buzz', side_part: 'side_part', long: 'long_m', curly: 'curly_m', receding: 'receding' },
  female: { long: 'long', bob: 'bob', ponytail: 'ponytail', bun: 'bun', pixie: 'pixie', curly: 'curly_f', braid: 'braid' }
}; // men can also be bald (no file)
var HAIR_MAPS = {
  short: [2, ['....O.OO.O......', '...OhOhhOhOO....', '..OhhjhhhjhhhO..', '..OhHhhHhhHhhO..',
    '..OHh.Hhh..hHO..', '..OH........HO..']],
  buzz: [3, ['....OOOOOOOO....', '...OHhHhHhHhO...', '..OHhHhHhHhHhO..', '..OH........HO..']],
  side_part: [2, ['.....OOOOOO.....', '...OOjjhhhhhOO..', '..OjjhhhhhhhhO..', '..OhhhhHHHhhhO..',
    '..OhhH.....hHO..', '..OH........HO..']],
  long_m: [2, ['.....OOOOOO.....', '...OOhhhhhhOO...', '..OhhjhhhhjhhO..', '..OhhhhhhhhhhO..',
    '.OhhH......HhhO.', '.OhH........HhO.', '.OhO........OhO.', '.OhO........OhO.', '.OhO........OhO.',
    '.OhO........OhO.', '.OHO........OHO.', '..O..........O..']],
  curly_m: [1, ['....OO.OO.OO....', '...OhhOhhOhhO...', '..OhjhhjhhjhhO..', '.OhhHhhHhhHhhhO.',
    '.OhjhhjhhjhhjhO.', '.OHhHH....HHhHO.', '..OH........HO..']],
  receding: [6, ['..OH........HO..', '..OH........HO..', '..OH........HO..', '..OH........HO..']],
  long: [2, ['.....OOOOOO.....', '...OOhhjjhhOO...', '..OhhjjhhhhhhO..', '..OhjhhhhhhhhO..',
    '.OhhhH....HhhhO.', '.OhhH......HhhO.', '.OhH........HhO.', '.OhH........HhO.', '.OhH........HhO.',
    '.OhH........HhO.', '.OhH........HhO.', 'OhhO........OhhO', 'OhhO........OhhO', 'OhhO........OhhO',
    'OHhO........OhHO', 'OHHO........OHHO', '.OO..........OO.']],
  bob: [2, ['.....OOOOOO.....', '...OOhhjjhhOO...', '..OhhjjhhhhhhO..', '..OhjhhhhhhhhO..',
    '.OhhhH....HhhhO.', '.OhhH......HhhO.', '.OhH........HhO.', '.OhH........HhO.', '.OhH........HhO.',
    '.OhH........HhO.', '.OhH........HhO.', '.OHO........OHO.', '..O..........O..']],
  ponytail: [2, ['.....OOOOOO.....', '...OOhhhhhhOO...', '..OhjjhhhhhhhO..', '..OhhhhhhhhhhO..',
    '..OhH......HhO..', '..OH........HO..']],
  bun: [0, ['......OOOO......', '.....OhjhhO.....', '....OOOOOOOO....', '...OhhjhhhhhO...',
    '..OhjhhhhhhhhO..', '..OhhhhhhhhhhO..', '..OhH......HhO..', '..OH........HO..']],
  pixie: [2, ['....OOOOOOO.....', '...OhjhhhhhOO...', '..OhjhhhhhhhhO..', '..OhhhhhHHhhhO..',
    '..OhHH.....hHO..', '..OH........HO..']],
  curly_f: [1, ['...OO.OO.OO.....', '..OhhOhhOhhOO...', '.OhjhhjhhjhhhO..', '.OhhHhhHhhHhhhO.',
    'OhjhhjhhjhhjhhhO', 'OhhHh......hHhhO', 'OhjH........HjhO', 'OhhH........HhhO', 'OHjH........HjHO',
    'OhhH........HhhO', 'OhjO........OjhO', 'OHhO........OhHO', 'OhjO........OjhO', 'OHhO........OhHO',
    '.OO..........OO.']],
  braid: [2, ['.....OOOOOO.....', '...OOhhhhhhOO...', '..OhjjhhhhhhhO..', '..OhhhhhhhhhhO..',
    '..OhH......HhO..', '..OH........HO..', '..OH............', '..OH............', '..OH............',
    '..OH............', '..OhO...........', '..OjO...........', '..OHO...........', '..OjO...........',
    '..OHO...........', '..OjO...........', '..OHO...........', '...O............']]
};
// Shape of each style for the back and side: first row, last row of the fringe at the front
// (-1: none), last row at the back of the head, extra width, rows hanging below the head,
// and extras. Rows are frame rows; the head is rows 3-14.
var HAIR_SHAPES = {
  short: { top: 2, front: 7, back: 12, vol: 0 },
  buzz: { top: 3, front: 6, back: 11, vol: 0 },
  side_part: { top: 2, front: 7, back: 12, vol: 0 },
  long_m: { top: 2, front: 7, back: 14, vol: 1, len: 15 },
  curly_m: { top: 1, front: 6, back: 12, vol: 1, curly: true },
  receding: { top: 6, front: -1, back: 12, vol: 0 },
  long: { top: 2, front: 7, back: 14, vol: 1, len: 18 },
  bob: { top: 2, front: 7, back: 14, vol: 1 },
  ponytail: { top: 2, front: 7, back: 12, vol: 0, tail: 17 },
  bun: { top: 2, front: 7, back: 12, vol: 0, bun: true },
  pixie: { top: 2, front: 7, back: 12, vol: 0 },
  curly_f: { top: 1, front: 6, back: 14, vol: 1, len: 16, curly: true },
  braid: { top: 2, front: 7, back: 12, vol: 0, tail: 19, braid: true }
};

function hairTexture(x, y, l, r, sh) {
  if (sh.curly) return (x + y) % 3 === 0 ? 'H' : ((x + 2 * y) % 3 === 0 ? 'j' : 'h');
  if ((x + 2 * y) % 5 === 0) return 'H';
  if (y <= sh.top + 1 && x < (l + r) / 2 && (x + y) % 2 === 0) return 'j';
  return x >= r - 1 ? 'H' : 'h';
}
function headSpans(map) { // [left, right] of each head row 3-14
  var spans = {};
  for (var i = 0; i < map.length; i++) {
    var row = map[i], l = row.search(/[^.]/), r = row.length - 1;
    while (r > 0 && row.charAt(r) === '.') r--;
    spans[3 + i] = [l, r];
  }
  return spans;
}
// Builds a hair frame from a mask of cells: edges become outline, except where hair ends over
// the face or neck (shaded instead, like the fringes in the front maps).
function hairFromMask(cells, head, sh) {
  var f = new Frame(), y, x;
  var inMask = function (x, y) { return x >= 0 && y >= 0 && x < FW && y < FH && !!cells[y * FW + x]; };
  var l = {}, r = {};
  for (var i in cells) { y = Math.floor(i / FW); x = i % FW; l[y] = Math.min(l[y] === undefined ? 99 : l[y], x); r[y] = Math.max(r[y] === undefined ? -1 : r[y], x); }
  for (i in cells) {
    y = Math.floor(i / FW); x = i % FW;
    var sideEdge = !inMask(x - 1, y) || !inMask(x + 1, y);
    var topEdge = !inMask(x, y - 1), bottomEdge = !inMask(x, y + 1);
    var overHead = head.filled(x, y + 1);
    if (sideEdge || topEdge || (bottomEdge && !overHead)) f.put(x, y, O);
    else if (bottomEdge) f.key(x, y, HAIR, SHADE);
    else f.put(x, y, LETTERS[hairTexture(x, y, l[y], r[y], sh)]);
  }
  return f;
}
function addCells(cells, y, l, r) { for (var x = Math.max(0, l); x <= Math.min(FW - 1, r); x++) cells[y * FW + x] = true; }

function backHair(mapName, g) {
  var sh = HAIR_SHAPES[mapName], spans = headSpans(HEAD_BACK[g]), cells = {}, y;
  var head = new Frame(); head.stamp(HEAD_BACK[g], 3);
  for (y = sh.top; y <= Math.max(sh.back, sh.len || 0); y++) {
    if (y < 3) { var cut = 3 - y; addCells(cells, y, spans[3][0] + cut, spans[3][1] - cut); continue; }
    if (y <= 14 && y <= sh.back) { addCells(cells, y, spans[y][0] - sh.vol, spans[y][1] + sh.vol); continue; }
    if (sh.len && y <= sh.len) addCells(cells, y, 2 - sh.vol, 13 + sh.vol); // hanging down the back
  }
  if (sh.tail) for (y = sh.back; y <= sh.tail; y++) addCells(cells, y, 6, 9);
  if (sh.bun) for (y = 0; y <= 2; y++) addCells(cells, y, 6 - (y === 1 ? 1 : 0), 9 + (y === 1 ? 1 : 0));
  var f = hairFromMask(cells, head, sh);
  if (sh.braid) for (y = sh.back + 1; y < sh.tail; y++) { f.key(7, y, HAIR, y % 2 ? LIGHT : SHADE); f.key(8, y, HAIR, y % 2 ? SHADE : LIGHT); }
  return f;
}

function sideHair(mapName, g) {
  var sh = HAIR_SHAPES[mapName], spans = headSpans(HEAD_SIDE[g]), cells = {}, y;
  var head = new Frame(); head.stamp(HEAD_SIDE[g], 3);
  var behindEar = 11;
  for (y = sh.top; y <= Math.max(sh.back, sh.len || 0); y++) {
    if (y < 3) { var cut = 3 - y; addCells(cells, y, spans[3][0] + cut, spans[3][1] - cut + sh.vol); continue; }
    if (y <= 14) {
      if (y <= sh.front) addCells(cells, y, spans[y][0], spans[y][1] + sh.vol);
      else if (y <= sh.back) addCells(cells, y, Math.max(behindEar, spans[y][0]) - (sh.front < 0 && y < 8 ? 3 : 0), spans[y][1] + sh.vol);
      else if (sh.len && y <= sh.len) addCells(cells, y, behindEar - 1, spans[12][1] + sh.vol);
      continue;
    }
    if (sh.len && y <= sh.len) addCells(cells, y, 9, 12 + sh.vol); // hanging behind the neck
  }
  if (sh.tail && !sh.braid) { addCells(cells, 7, 13, 14); for (y = 8; y <= sh.tail - 1; y++) addCells(cells, y, 13, 14); }
  if (sh.braid) for (y = 12; y <= sh.tail; y++) addCells(cells, y, 11, 13);
  if (sh.bun) { addCells(cells, 1, 10, 12); addCells(cells, 2, 9, 13); addCells(cells, 3, 9, 13); }
  var f = hairFromMask(cells, head, sh);
  if (sh.braid) for (y = 13; y < sh.tail; y++) f.key(12, y, HAIR, y % 2 ? LIGHT : SHADE);
  return f;
}

var BEARDS = {
  full: { front: [11, ['..OH........HO..', '..OHhddddddhHO..', '..OHhhhhhhhhHO..', '...OHhhhhhhHO...']],
    side: [11, ['..........Hh....', '..OdhhhhhhhhO...', '..OHhhhhhhhO....', '...OHhhhhhO.....']] },
  moustache: { front: [12, ['.....dddddd.....']], side: [12, ['...dd...........']] },
  goatee: { front: [12, ['.....dddddd.....', '......dhhd......', '......OhhO......']],
    side: [12, ['...dd...........', '..Ohh...........', '...OO...........']] },
  stubble: { front: [12, ['...H.H....H.H...', '...HH.H..H.HH...', '....HH.HH.HH....']],
    side: [12, ['....H.H.H.......', '...H.H.H........', '....H.H.........']] }
};
var GLASSES = {
  glasses: { front: [10, ['....OEOOOOEO....']], side: [10, ['...OEOOOO.......']] },
  sunglasses: { front: [10, ['...OEEOOOOEEO...']], side: [10, ['..OEEOOOO.......']] }
};
var HATS = {
  cap: {
    front: [2, ['....OOOOOOOO....', '...OaqaaaaaaO...', '..OaqaaaaaaaAO..', '..OzzzzzzzzzzO..', '.OAAAAAAAAAAAAO.']],
    back: [2, ['....OOOOOOOO....', '...OaaaaaaaaO...', '..OaaaaaaaaaAO..', '..OaaaaaaaaaAO..', '..OzzzzzzzzzzO..']],
    side: [2, ['....OOOOOOO.....', '...OaqaaaaaOO...', '..OaqaaaaaaaaO..', '..OaaaaaaaaaaO..', 'OAAAAAzzzzzzzO..',
      'OOOOOO..........']]
  },
  beanie: {
    front: [1, ['.......OO.......', '....OOOaaOOO....', '...OaqaaaaaaO...', '..OaqaaaaaaaAO..', '..OzAzAzAzAzAO..']],
    side: [1, ['......OO........', '....OOaaOOO.....', '...OaqaaaaaO....', '..OaqaaaaaaaaO..', '..OaaaaaaaaaaO..',
      '..OzAzAzAzAzAO..']]
  },
  flat_cap: {
    front: [2, ['....OOOOOOOO....', '...OqaaaaaaaO...', '..OqaaaaaaaaAO..', '..OzzzzzzzzzzO..', '...OAAAAAAAAO...']],
    back: [2, ['....OOOOOOOO....', '...OaaaaaaaaO...', '..OaaaaaaaaaAO..', '..OzzzzzzzzzzO..']],
    side: [2, ['....OOOOOOO.....', '...OqaaaaaaOO...', '..OqaaaaaaaaaO..', '..OzzzzzzzzzzO..', '.OAAAzzzzzzzzO..']]
  },
  // Over-ear headphones: a band over the hair and a big cup on each ear.
  headphones: {
    front: [1, ['....OOOOOOOO....', '...OqaaaaaaAO...', '..OaOOOOOOOOAO..', '..OO........OO..', '.OaO........OAO.',
      '.OaO........OAO.', 'OOOO........OOOO', 'OqaO........OaAO', 'OqaO........OaAO', 'OaaO........OaAO', 'OOOO........OOOO']],
    side: [1, ['......OOOO......', '......OqaO......', '......OaaO......', '......OaaO......', '......OaAO......',
      '......OaAO......', '.....OOOOOO.....', '.....OqaaAO.....', '.....OqaaAO.....', '.....OaaAAO.....', '.....OOOOOO.....']]
  }
};
HATS.beanie.back = HATS.beanie.front;
HATS.headphones.back = HATS.headphones.front;
function mapFrame(m) { var f = new Frame(); if (m) f.stamp(m[1], m[0]); return f; }

// ---- the parts and their eight directions -----------------------------------------------------
// Each part: file path (under OUT), whether it's the body, and fn(view, pose) for the views
// 'front', 'back' and 'side'.
function allParts() {
  var parts = [];
  var add = function (path, isBody, fn) { parts.push({ path: path, body: isBody, fn: fn }); };
  GENDERS.forEach(function (g) {
    BUILDS.forEach(function (b) {
      var gb = g + '_' + b;
      add('body/' + gb + '.png', true, function (v, p) { return v === 'side' ? drawBodySide(g, b, p) : drawBody(g, b, p, v); });
      TOPS[g].forEach(function (s) {
        add('tops/' + s + '_' + gb + '.png', false, function (v, p) { return v === 'side' ? drawTopSide(s, g, b, p) : drawTop(s, g, b, p, v); });
      });
      BOTTOMS[g].forEach(function (s) {
        add('bottoms/' + s + '_' + gb + '.png', false, function (v, p) { return v === 'side' ? drawBottomSide(s, g, b, p) : drawBottom(s, g, b, p, v); });
      });
      SHOE_STYLES.forEach(function (s) {
        add('shoes/' + s + '_' + gb + '.png', false, function (v, p) { return v === 'side' ? drawShoesSide(s, g, b, p) : drawShoes(s, g, b, p, v); });
      });
      add('bags/bag_' + gb + '.png', false, function (v, p) { return v === 'side' ? drawBagSide(g, b, p) : drawBag(g, b, p, v); });
    });
    Object.keys(HAIR_STYLES[g]).forEach(function (s) {
      var m = HAIR_STYLES[g][s];
      add('hair/' + s + '_' + g + '.png', false, function (v) {
        return v === 'front' ? mapFrame(HAIR_MAPS[m]) : v === 'back' ? backHair(m, g) : sideHair(m, g);
      });
    });
    if (g === 'male') Object.keys(BEARDS).forEach(function (s) {
      add('beards/' + s + '_male.png', false, function (v) { return mapFrame(BEARDS[s][v]); });
    });
    Object.keys(GLASSES).forEach(function (s) {
      add('glasses/' + s + '_' + g + '.png', false, function (v) { return mapFrame(GLASSES[s][v]); });
    });
    Object.keys(HATS).forEach(function (s) {
      add('hats/' + s + '_' + g + '.png', false, function (v) { return mapFrame(HATS[s][v]); });
    });
  });
  return parts;
}

// Rows: down, left, right, up, then the diagonals repeat left, right, left, right.
var ROW_VIEWS = ['front', 'side', 'side', 'back', 'side', 'side', 'side', 'side'];
var ROW_MIRRORED = [false, false, true, false, false, true, false, true];
var ROW_POSES = [FRONT_POSES, SIDE_POSES, SIDE_POSES, BACK_POSES, SIDE_POSES, SIDE_POSES, SIDE_POSES, SIDE_POSES];

function partFrame(part, row, col) {
  var pose = ROW_POSES[row][col], f = part.fn(ROW_VIEWS[row], pose);
  if (pose.bob) f = bob(f);
  return ROW_MIRRORED[row] ? mirror(f) : f;
}

// ---- actions sheets -----------------------------------------------------------------------------
// Each part also gets <name>_actions.png: 16x32 frames, rows down, left, right, up (NPCs don't
// use the diagonals), one column per frame below. Held boxes are separate overlays in items/.
var ACTIONS = [
  { name: 'talk_a', front: { chest: [1] }, side: { sideArm: 'chest' } },
  { name: 'talk_b', front: { fwd: [1] }, side: { swing: -1 } },
  { name: 'browse_a', front: { up: [1] }, side: { sideArm: 'up' } },
  { name: 'browse_b', front: { up: [1], eyes: -1 }, side: { sideArm: 'up', bob: true }, back: { up: [0] } },
  { name: 'browse_c', front: { fwd: [1], eyes: 1 }, side: { reach: true } },
  { name: 'pay_a', front: { fwd: [1] }, side: { reach: true } },
  { name: 'pay_b', front: { fwd: [0, 1] }, side: { sideArm: 'chest' } },
  { name: 'fidget_a', front: { eyes: -1 }, side: {} },
  { name: 'fidget_b', front: { eyes: 1, bob: true }, side: { bob: true } },
  { name: 'swap_glance_left', front: { eyes: -1 }, side: {} },
  { name: 'swap_glance_right', front: { eyes: 1 }, side: { bob: true } },
  { name: 'swap_into_coat', front: { chest: [1] }, side: { sideArm: 'chest' } },
  { name: 'swap_box_out', front: { chest: [1] }, side: { sideArm: 'chest' }, box: 'held' },
  { name: 'swap_place', front: { fwd: [1] }, side: { reach: true }, box: 'held' },
  { name: 'swap_tuck', front: { chest: [1] }, side: { sideArm: 'chest' }, box: 'tucked' },
  { name: 'sit', front: { sit: true }, side: { sit: true } },
  { name: 'carry_idle', front: { fwd: [0, 1] }, side: { reach: true }, carry: true },
  { name: 'carry_walk_1', front: { fwd: [0, 1], lift: 1 }, side: { reach: true, step: true }, back: { fwd: [0, 1], lift: 0 }, carry: true },
  { name: 'carry_walk_2', front: { fwd: [0, 1], bob: true }, side: { reach: true, bob: true }, carry: true },
  { name: 'carry_walk_3', front: { fwd: [0, 1], lift: 0 }, side: { reach: true, step: true, farFront: true }, back: { fwd: [0, 1], lift: 1 }, carry: true },
  { name: 'carry_walk_4', front: { fwd: [0, 1], bob: true }, side: { reach: true, bob: true }, carry: true }
];
var ACTION_W = FW * ACTIONS.length, ACTION_H = FH * 4;
var ACTION_VIEWS = ['front', 'side', 'side', 'back'], ACTION_MIRRORED = [false, false, true, false];

function actionPose(a, row) { return ACTION_VIEWS[row] === 'side' ? a.side : (row === 3 && a.back ? a.back : a.front); }
function actionFrame(part, row, col) {
  var a = ACTIONS[col], pose = actionPose(a, row), f = part.fn(ACTION_VIEWS[row], pose);
  if (pose.bob) f = bob(f);
  if (pose.sit && ACTION_VIEWS[row] !== 'side') f = sitFront(f);
  return ACTION_MIRRORED[row] ? mirror(f) : f;
}

// Held items, in real colours (not keys): values 200+ index ITEM_RGB.
var ITEM_RGB = { 200: [180, 82, 82], 201: [237, 225, 158], 202: [242, 240, 229], 203: [211, 160, 104], 204: [229, 206, 180],
  205: [167, 123, 91], 206: [128, 73, 58] };
var CEREAL = ['OOOOOO', 'OyyyyO', 'OrrrrO', 'OrccrO', 'OrrrrO', 'OrrrrO', 'OOOOOO'];
var CARRY = ['OOOOOOOOOO', 'OssswsssO.', 'OtttwtttOO', 'OtttwtttbO', 'OtttttttbO', 'OtttttttbO', 'OOOOOOOOOO'];
var ITEM_KEY = { O: O, r: 200, y: 201, c: 202, t: 203, s: 204, w: 205, b: 206 };
function stampItem(f, rows, x0, y0, cut) {
  for (var y = 0; y < rows.length - (cut || 0); y++)
    for (var x = 0; x < rows[y].length; x++) { var ch = rows[y].charAt(x); if (ch !== '.') f.put(x0 + x, y0 + y, ITEM_KEY[ch]); }
}
// Where the hand is, for a pose seen from a view: [x, top y] of the hand.
function handSpot(g, b, view, pose) {
  if (view === 'side') {
    var sd = SIDE[g][b];
    return pose.sideArm === 'chest' ? [sd.f + 1, 20] : [1, 18];
  }
  var cells = armCells(DIMS[g][b], pose, 1).cells.filter(function (c) { return c.hand; });
  var x = 99, y = 99; cells.forEach(function (c) { x = Math.min(x, c.x); y = Math.min(y, c.y); });
  return [x, y];
}
function itemFrame(item, g, b, row, col) {
  var a = ACTIONS[col], f = new Frame(), view = ACTION_VIEWS[row], pose = actionPose(a, row);
  if (item === 'cereal_box' && a.box) {
    var h = handSpot(g, b, view, pose);
    stampItem(f, CEREAL, h[0] - 2, h[1] - 5, a.box === 'tucked' ? 4 : 0);
  }
  if (item === 'carry_box' && a.carry) {
    if (view === 'side') stampItem(f, CARRY, 0, 13);
    else stampItem(f, CARRY, 3, 16);
  }
  if (pose.bob) f = bob(f);
  return ACTION_MIRRORED[row] ? mirror(f) : f;
}

// ---- writing --------------------------------------------------------------------------------
function rgbOf(v, colours) {
  if (v === O) return OUTLINE_RGB;
  if (v === E) return EYE_RGB;
  if (v >= 200) return ITEM_RGB[v];
  return (colours || KEYS)[(v / 4) | 0][v % 4];
}
// Puts a frame into an RGBA buffer `w` pixels wide at (ox, oy) in frame pixels, scaled.
function blitFrame(data, w, f, ox, oy, scale, colours) {
  scale = scale || 1;
  for (var y = 0; y < FH; y++)
    for (var x = 0; x < FW; x++) {
      var v = f.px[y * FW + x];
      if (v === EMPTY) continue;
      var c = rgbOf(v, colours);
      for (var sy = 0; sy < scale; sy++)
        for (var sx = 0; sx < scale; sx++) {
          var i = (((oy + y) * scale + sy) * w + (ox + x) * scale + sx) * 4;
          data[i] = c[0]; data[i + 1] = c[1]; data[i + 2] = c[2]; data[i + 3] = 255;
        }
    }
}
function writePng(path, w, h, data) {
  app.open(path);
  var spr = app.activeSprite;
  if (!spr || spr.width !== w || spr.height !== h) throw new Error('Blank PNG missing or wrong size: ' + path);
  var img = app.activeImage || spr.layer(0).cel(0).image;
  img.putImageData(data);
  spr.commit();
  spr.save();
  app.activeDocument.close();
}

var PREVIEWS = {
  directions: { cols: 4, rows: 9, scale: 4 },  // Todd + 8 villagers, idle facing down, left, right, up
  walks: { cols: 12, rows: 4, scale: 4 },      // two villagers' walk sheets (down, left, right, up)
  villagers: { cols: 10, rows: 10, scale: 3 }  // 100 different villagers
};
var CELL_W = 18, CELL_H = 34, BACKGROUND = [222, 218, 208];
function previewSize(p) { return [(CELL_W * p.cols + 2) * p.scale, (CELL_H * p.rows + 2) * p.scale]; }

function actionsPath(path) { return path.replace(/\.png$/, '_actions.png'); }
function itemPaths() {
  var list = [];
  ['cereal_box', 'carry_box'].forEach(function (item) { GENDERS.forEach(function (g) { BUILDS.forEach(function (b) {
    list.push({ item: item, g: g, b: b, path: 'items/' + item + '_' + g + '_' + b + '_actions.png' });
  }); }); });
  return list;
}
function matching(parts, match) { return parts.filter(function (p) { return !match || p.path.indexOf(match) >= 0; }); }
function listBlanks(match) {
  var parts = matching(allParts(), match);
  for (var i = 0; i < parts.length; i++) {
    console.log('BLANK ' + SHEET_W + ' ' + SHEET_H + ' ' + OUT + parts[i].path);
    console.log('BLANK ' + ACTION_W + ' ' + ACTION_H + ' ' + OUT + actionsPath(parts[i].path));
  }
  matching(itemPaths(), match).forEach(function (it) { console.log('BLANK ' + ACTION_W + ' ' + ACTION_H + ' ' + OUT + it.path); });
  if (PREVIEW) console.log('BLANK ' + (ACTION_W + 4) * 4 + ' ' + (ACTION_H * 3 + 8) * 4 + ' ' + PREVIEW + 'npc_actions.png');
  if (PREVIEW) for (var name in PREVIEWS) {
    var sz = previewSize(PREVIEWS[name]);
    console.log('BLANK ' + sz[0] + ' ' + sz[1] + ' ' + PREVIEW + 'npc_' + name + '.png');
  }
}

function drawAll(match) {
  var parts = matching(allParts(), match);
  for (var i = 0; i < parts.length; i++) {
    var data = new Uint8Array(SHEET_W * SHEET_H * 4);
    for (var r = 0; r < ROWS; r++)
      for (var c = 0; c < COLS; c++) blitFrame(data, SHEET_W, partFrame(parts[i], r, c), c * FW, r * FH, 1);
    writePng(OUT + parts[i].path, SHEET_W, SHEET_H, data);
    var adata = new Uint8Array(ACTION_W * ACTION_H * 4);
    for (r = 0; r < 4; r++)
      for (c = 0; c < ACTIONS.length; c++) blitFrame(adata, ACTION_W, actionFrame(parts[i], r, c), c * FW, r * FH, 1);
    writePng(OUT + actionsPath(parts[i].path), ACTION_W, ACTION_H, adata);
  }
  matching(itemPaths(), match).forEach(function (it) {
    var idata = new Uint8Array(ACTION_W * ACTION_H * 4);
    for (var r2 = 0; r2 < 4; r2++)
      for (var c2 = 0; c2 < ACTIONS.length; c2++) blitFrame(idata, ACTION_W, itemFrame(it.item, it.g, it.b, r2, c2), c2 * FW, r2 * FH, 1);
    writePng(OUT + it.path, ACTION_W, ACTION_H, idata);
  });
  console.log('wrote ' + parts.length + ' actions sheets and ' + matching(itemPaths(), match).length + ' item overlays');
  console.log('wrote ' + parts.length + ' parts');
  if (PREVIEW) drawPreviews();
}

// ---- villagers: colours, random looks, stacking ------------------------------------------------
function ramp(c) { // light, base, shade, dark from one colour
  var f = function (k, add) { return [0, 1, 2].map(function (i) { return Math.max(0, Math.min(255, Math.round(c[i] * k + add))); }); };
  return [f(0.8, 60), c, f(0.72, 0), f(0.5, 0)];
}
var SKIN_TONES = [[238, 200, 168], [216, 162, 124], [192, 136, 98], [150, 100, 70], [108, 70, 48]];
var HAIR_COLOURS = [[46, 38, 40], [74, 52, 36], [112, 80, 52], [206, 176, 108], [170, 166, 162], [138, 78, 48]];
var TOP_COLOURS = [[67, 67, 106], [86, 123, 121], [123, 114, 67], [128, 73, 58], [160, 150, 130], [100, 100, 106],
  [94, 114, 84], [120, 92, 116], [208, 198, 176], [74, 96, 132], [150, 70, 70]];
var TOP2_COLOURS = [[232, 226, 212], [200, 196, 188], [210, 190, 150], [120, 120, 126]];
var BOTTOM_COLOURS = [[62, 72, 104], [52, 52, 58], [150, 132, 98], [92, 70, 52], [34, 34, 40], [112, 112, 118]];
var SHOE_COLOURS = [[52, 38, 30], [32, 32, 34], [116, 84, 58], [226, 222, 212]];
var ACCENT_COLOURS = [[150, 52, 52], [58, 60, 110], [190, 150, 62], [62, 100, 72], [44, 42, 46]];

function rng(seed) {
  return function () {
    seed |= 0; seed = seed + 0x6D2B79F5 | 0;
    var t = Math.imul(seed ^ seed >>> 15, 1 | seed);
    t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t;
    return ((t ^ t >>> 14) >>> 0) / 4294967296;
  };
}
function lum(c) { return 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]; }

function randomNpc(r) {
  var pick = function (a) { return a[Math.floor(r() * a.length)]; };
  var g = r() < 0.5 ? 'male' : 'female', n = { gender: g, build: pick(BUILDS) };
  n.top = pick(TOPS[g]);
  n.bottom = n.top === 'dress' ? null : pick(BOTTOMS[g]);
  n.shoes = pick(SHOE_STYLES);
  n.hair = g === 'male' ? pick(Object.keys(HAIR_STYLES.male).concat(['bald'])) : pick(Object.keys(HAIR_STYLES.female));
  n.beard = g === 'male' && r() < 0.45 ? pick(Object.keys(BEARDS)) : null;
  n.glasses = r() < 0.3 ? pick(['glasses', 'glasses', 'sunglasses']) : null;
  n.hat = r() < 0.2 ? pick(Object.keys(HATS)) : null;
  n.bag = r() < 0.2;
  var top = pick(TOP_COLOURS), bottom = pick(BOTTOM_COLOURS);
  for (var tries = 0; tries < 10 && Math.abs(lum(top) - lum(bottom)) < 45; tries++) bottom = pick(BOTTOM_COLOURS);
  n.colours = [ramp(pick(SKIN_TONES)), ramp(pick(HAIR_COLOURS)), ramp(top), ramp(pick(TOP2_COLOURS)),
    ramp(bottom), ramp(n.shoes === 'sneakers' ? SHOE_COLOURS[3] : pick(SHOE_COLOURS.slice(0, 3))), ramp(pick(ACCENT_COLOURS))];
  return n;
}
function npcKey(n) {
  return [n.gender, n.build, n.top, n.bottom, n.shoes, n.hair, n.beard, n.glasses, n.hat, n.bag].join('|');
}
// Stacks a villager's parts for one frame, in the game's layer order.
function composeNpc(n, row, col, actions) {
  var g = n.gender, b = n.build, frameOf = actions ? actionFrame : partFrame;
  var p = function (fn) { return frameOf({ body: false, fn: fn }, row, col); };
  var f = frameOf({ body: true, fn: function (v, ps) { return v === 'side' ? drawBodySide(g, b, ps) : drawBody(g, b, ps, v); } }, row, col);
  var top = function (v, ps) { return v === 'side' ? drawTopSide(n.top, g, b, ps) : drawTop(n.top, g, b, ps, v); };
  if (!OVER_TOPS[n.top]) f.over(p(top));
  if (n.bottom) f.over(p(function (v, ps) { return v === 'side' ? drawBottomSide(n.bottom, g, b, ps) : drawBottom(n.bottom, g, b, ps, v); }));
  f.over(p(function (v, ps) { return v === 'side' ? drawShoesSide(n.shoes, g, b, ps) : drawShoes(n.shoes, g, b, ps, v); }));
  if (OVER_TOPS[n.top]) f.over(p(top));
  if (n.beard) f.over(p(function (v) { return mapFrame(BEARDS[n.beard][v]); }));
  if (n.hair !== 'bald') {
    var m = HAIR_STYLES[g][n.hair];
    f.over(p(function (v) { return v === 'front' ? mapFrame(HAIR_MAPS[m]) : v === 'back' ? backHair(m, g) : sideHair(m, g); }));
  }
  if (n.glasses) f.over(p(function (v) { return mapFrame(GLASSES[n.glasses][v]); }));
  if (n.hat) f.over(p(function (v) { return mapFrame(HATS[n.hat][v]); }));
  if (n.bag) f.over(p(function (v, ps) { return v === 'side' ? drawBagSide(g, b, ps) : drawBag(g, b, ps, v); }));
  if (actions) { f.over(itemFrame('cereal_box', g, b, row, col)); f.over(itemFrame('carry_box', g, b, row, col)); }
  return f;
}

function countLooks() {
  var total = 0;
  GENDERS.forEach(function (g) {
    var outfits = 0;
    TOPS[g].forEach(function (t) { outfits += t === 'dress' ? 1 : BOTTOMS[g].length; });
    var heads = (Object.keys(HAIR_STYLES[g]).length + (g === 'male' ? 1 : 0)) * (g === 'male' ? Object.keys(BEARDS).length + 1 : 1);
    var n = BUILDS.length * outfits * SHOE_STYLES.length * heads * (Object.keys(GLASSES).length + 1) * (Object.keys(HATS).length + 1) * 2;
    console.log(g + ': ' + n + ' different shapes before colours');
    total += n;
  });
  console.log('total: ' + total + ' (times ' + SKIN_TONES.length + ' skin tones, ' + HAIR_COLOURS.length + ' hair colours, and clothes colours)');
}

// ---- previews ------------------------------------------------------------------------------------
function readSheet(path) {
  app.open(path);
  var img = app.activeImage || app.activeSprite.layer(0).cel(0).image, col = app.pixelColor, px = [];
  for (var y = 0; y < img.height; y++)
    for (var x = 0; x < img.width; x++) {
      var p = img.getPixel(x, y);
      px.push(col.rgbaA(p) > 127 ? [col.rgbaR(p), col.rgbaG(p), col.rgbaB(p)] : null);
    }
  var w = img.width;
  app.activeDocument.close();
  return { w: w, px: px };
}
function newPreview(p) {
  var sz = previewSize(p), data = new Uint8Array(sz[0] * sz[1] * 4);
  for (var i = 0; i < data.length; i += 4) { data[i] = BACKGROUND[0]; data[i + 1] = BACKGROUND[1]; data[i + 2] = BACKGROUND[2]; data[i + 3] = 255; }
  return { p: p, w: sz[0], h: sz[1], data: data };
}
function putNpc(pv, n, row, col, cx, cy) {
  blitFrame(pv.data, pv.w, composeNpc(n, row, col), 1 + cx * CELL_W + 1, 1 + cy * CELL_H + 1, pv.p.scale, n.colours);
}

function drawPreviews() {
  var r = rng(1947), seen = {}, villagers = [], n;
  while (villagers.length < 100) { n = randomNpc(r); if (!seen[npcKey(n)]) { seen[npcKey(n)] = true; villagers.push(n); } }

  // 100 villagers, front idle.
  var pv = newPreview(PREVIEWS.villagers);
  for (var i = 0; i < 100; i++) putNpc(pv, villagers[i], 0, 0, i % 10, Math.floor(i / 10));
  writePng(PREVIEW + 'npc_villagers.png', pv.w, pv.h, pv.data);

  // Todd and 8 villagers facing down, left, right, up (idle).
  pv = newPreview(PREVIEWS.directions);
  var todd = readSheet(TODD_SHEET), s = pv.p.scale;
  for (var dir = 0; dir < 4; dir++)
    for (var y = 0; y < FH; y++)
      for (var x = 0; x < FW; x++) {
        var c = todd.px[(dir * FH + y) * todd.w + x];
        if (!c) continue;
        for (var sy = 0; sy < s; sy++) for (var sx = 0; sx < s; sx++) {
          var k = (((2 + y) * s + sy) * pv.w + (2 + dir * CELL_W + x) * s + sx) * 4;
          pv.data[k] = c[0]; pv.data[k + 1] = c[1]; pv.data[k + 2] = c[2];
        }
      }
  for (i = 0; i < 8; i++) for (dir = 0; dir < 4; dir++) putNpc(pv, villagers[i * 7 + 3], dir, 0, dir, i + 1);
  writePng(PREVIEW + 'npc_directions.png', pv.w, pv.h, pv.data);

  // Two villagers' sheets: 4 directions x 6 frames each.
  pv = newPreview(PREVIEWS.walks);
  var pair = [villagers[1], villagers[2]];
  pair[0].gender = 'male'; pair[0].build = 'average'; pair[0].top = 'jacket'; pair[0].bottom = 'trousers'; pair[0].hair = 'short';
  pair[1].gender = 'female'; pair[1].build = 'average'; pair[1].top = 'cardigan'; pair[1].bottom = 'skirt'; pair[1].hair = 'ponytail';
  pair[0].beard = 'stubble'; pair[1].beard = null; pair[0].hat = pair[1].hat = null; pair[0].bag = false; pair[1].bag = true;
  for (var v = 0; v < 2; v++) for (dir = 0; dir < 4; dir++) for (var col = 0; col < 6; col++) putNpc(pv, pair[v], dir, col, v * 6 + col, dir);
  writePng(PREVIEW + 'npc_walks.png', pv.w, pv.h, pv.data);

  // Actions: the stranger (coat, cap) doing everything, then two shoppers facing down.
  var S4 = 4, AW = (ACTION_W + 4) * S4, AH = (ACTION_H * 3 + 8) * S4, ad = new Uint8Array(AW * AH * 4);
  for (i = 0; i < ad.length; i += 4) { ad[i] = BACKGROUND[0]; ad[i + 1] = BACKGROUND[1]; ad[i + 2] = BACKGROUND[2]; ad[i + 3] = 255; }
  var stranger = villagers[5];
  stranger.gender = 'male'; stranger.build = 'average'; stranger.top = 'coat'; stranger.bottom = 'trousers'; stranger.hat = 'cap';
  stranger.beard = null; stranger.bag = false; stranger.glasses = null;
  for (dir = 0; dir < 4; dir++) for (col = 0; col < ACTIONS.length; col++)
    blitFrame(ad, AW, composeNpc(stranger, dir, col, true), 2 + col * FW, 2 + dir * FH, S4, stranger.colours);
  [villagers[8], villagers[11]].forEach(function (nv, k) {
    for (col = 0; col < ACTIONS.length; col++) blitFrame(ad, AW, composeNpc(nv, 0, col, true), 2 + col * FW, 2 + (4 + k) * FH + 4, S4, nv.colours);
  });
  writePng(PREVIEW + 'npc_actions.png', AW, AH, ad);
  console.log('wrote previews');
}
