// Draws Todd for Dullsville inside LibreSprite (run through the libresprite-mcp run_script tool).
// Reference: docs/art_reference/todd_reference.png
//
// Output (into assets/characters/todd/):
//   todd_coat.png              Chapter 1 outfit: brown trench coat.
//   todd_uniform.png           Store outfit: red polo with name badge, charcoal trousers.
//                              Both 96x256, 16x32 frames (the layout character_sprite.gd reads).
//                              Columns: idle, walk1-4, interact.
//                              Rows: down, left, right, up, down-left, down-right, up-left, up-right.
//   todd_portrait_<mood>.png   64x64 conversation portraits in the coat: normal, angry, tired, surprised.
//   todd_portrait_uniform_<mood>.png   the same four in the store uniform.
//
// The blank PNGs must already exist (tools/libresprite/make_blank_pngs.py) because scripts
// run through the MCP cannot open dialogs, so they cannot create new sprites themselves.
// To run: paste this file into run_script followed by `drawTodd();`.
// Todd's head is shared; each outfit supplies its own body rows (SHAPES) and colours (OUTFITS).

var ROOT = 'C:/Users/obiuw/Documents/dullsville/';
var OUT = ROOT + 'assets/characters/todd/';
var PREVIEW = null; // set to a folder with blank preview PNGs to also write 4x previews

// ---- palette -------------------------------------------------------------------------
var BASE = {
  'O': [27, 20, 24],    // outline
  'H': [43, 29, 22],    // hair dark
  'h': [68, 48, 31],    // hair
  'j': [99, 70, 48],    // hair highlight
  'S': [216, 162, 124], // skin
  's': [179, 122, 87],  // skin shade
  'n': [142, 90, 62],   // skin deep shade
  'B': [74, 51, 36],    // beard
  'b': [51, 35, 26],    // beard dark / brows
  'E': [20, 15, 18],    // eyes
  'W': [232, 223, 207], // shirt / eye white
  'w': [185, 174, 155], // shirt shade
  'T': [38, 37, 46],    // tie
  't': [58, 57, 68],    // tie highlight
  'C': [116, 84, 58],   // coat
  'c': [84, 60, 41],    // coat shade
  'D': [59, 42, 29],    // coat dark
  'L': [147, 112, 79],  // coat light (lapels)
  'J': [46, 58, 90],    // jeans
  'K': [31, 39, 63],    // jeans shade
  'F': [42, 28, 21],    // shoes / belt
  'G': [75, 52, 38],    // shoe highlight
  'x': [211, 160, 104], 'y': [229, 206, 180], 'z': [167, 123, 91], 'q': [128, 73, 58] // carried box
};
// Colour overrides per outfit. Letters keep their roles: C/c/D/L = top garment,
// W/w = shirt or badge, J/K = legs, F/G = shoes and belt.
var OUTFITS = {
  coat: {},
  uniform: {
    'C': [180, 82, 82], 'c': [140, 58, 62], 'D': [100, 42, 48], 'L': [204, 112, 104],
    'W': [242, 240, 229], 'w': [184, 181, 185],
    'J': [69, 68, 79], 'K': [48, 47, 56], 'F': [33, 33, 35], 'G': [72, 70, 76]
  }
};

// ---- helpers -------------------------------------------------------------------------
function rev(s) { return s.split('').reverse().join(''); }
function M(half) { return half + rev(half); } // mirror a left half into a full row
function pad(s, w) { while (s.length < w) s += '.'; return s.substring(0, w); }

function Canvas(w, h) {
  this.w = w; this.h = h; this.px = [];
  for (var i = 0; i < w * h; i++) this.px.push('.');
}
Canvas.prototype.set = function (x, y, ch) {
  if (ch === '.' || ch === '?' || x < 0 || y < 0 || x >= this.w || y >= this.h) return;
  this.px[y * this.w + x] = ch;
};
Canvas.prototype.get = function (x, y) { return this.px[y * this.w + x]; };
Canvas.prototype.rows = function (rows, ox, oy) {
  for (var y = 0; y < rows.length; y++)
    for (var x = 0; x < rows[y].length; x++) this.set(ox + x, oy + y, rows[y].charAt(x));
};
Canvas.prototype.blit = function (src, ox, oy, flip) {
  for (var y = 0; y < src.h; y++)
    for (var x = 0; x < src.w; x++)
      this.set(ox + x, oy + y, src.get(flip ? src.w - 1 - x : x, y));
};
Canvas.prototype.toData = function (pal, scale) {
  scale = scale || 1;
  var W = this.w * scale, data = new Uint8Array(W * this.h * scale * 4);
  for (var y = 0; y < this.h * scale; y++)
    for (var x = 0; x < W; x++) {
      var ch = this.px[((y / scale) | 0) * this.w + ((x / scale) | 0)];
      var i = (y * W + x) * 4;
      if (ch === '.') { data[i + 3] = 0; continue; }
      var c = pal[ch];
      if (!c) throw new Error('No colour for "' + ch + '"');
      data[i] = c[0]; data[i + 1] = c[1]; data[i + 2] = c[2]; data[i + 3] = 255;
    }
  return data;
};

// ---- walking sprite: 16x32 frames, feet on the bottom row, ~29 px tall (6'0" at 16 px/m) --
var FW = 16, FH = 32, COLS = 6, LEG_TOP = 26;

// Heads, rows 0-14, shared by every outfit.
var HAIR_TOP = ['', '', '', '....O.OO.O......', '...OhOhhOhOO....', '..OhhjhhhjhhhO..'];
var HEAD_FRONT = HAIR_TOP.concat([
  '..OhHhhHhhHhhO..', '..OHhSHhhSShHO..',
  M('..OHSSSS'), M('..OSSbbS'), M('.OsSSESS'), M('.OsSSSSs'), M('..OBBbbb'), M('..OBBBBs'), M('...OBBBB')
]);
var HEAD_BACK = HAIR_TOP.concat([
  M('..OhhHhh'), M('..OhHhjh'), M('..OHhhhH'), M('..OhHhhh'), M('.OsHhhHh'), M('.OsHhHhh'),
  M('..OHhhHh'), M('..OHHhHH'), M('...OHHHH')
]);
var HEAD_SIDE = ['', '', '', // faces left
  '.....O.OO.O.....', '....OhOhhOhOO...', '...OhhjhhhjhhO..', '...OhHhhHhhhHhO.', '...OHSHhhHhhhhO.',
  '..OSSSSSHhhHhO..', '..OSbbSSShhhhO..', '..OSESSSsnHhhO..', '.OSSSSSSsnHhO...', '..ObbbBBBBHhO...',
  '...OsBBBBBBO....', '...ObBBBBBO.....'];
var HEAD_DL = HAIR_TOP.concat([ // three-quarter front, facing down-left
  '..OhHhhHhhHhhO..', '..OHSHhSSHhhHO..', '..OHSSSSSSHhHO..', '..OSbbSSbbSHhO..', '..OSESSSESsnHO..',
  '.OSSSsSSSSsnHO..', '..OBbbbbbBBBHO..', '..OBBBsBBBBBO...', '...OBBBBBBBO....'
]);
var HEAD_UL = HAIR_TOP.concat([ // three-quarter back, facing up-left
  '..OhhHhhhHhhhO..', '..OhHhhjhhHhhO..', '..OHhhhHhhhhHO..', '..OSHhhhhHhhhO..', '..OSsnHhhhHhhO..',
  '..OBsHhhHhhhHO..', '..OBHHhHhhHHO...', '...OHHHHHHHO....', '....OsSSSSO.....'
]);

// Legs, rows 26-31.
var LEGS_F = [M('...OJJKO'), M('...OJJKO'), M('...OJJKO'), M('..OFGFFO'), M('..OFFFFO'), M('..OOOOO.')];
var LEGS_DIAG = ['...OJJKOJJKO....', '...OJJKOJJKO....', '...OJJKOJJKO....',
  '..OFGFFOFGFFO...', '..OFFFFOFFFFO...', '..OOOOO.OOOOO...'];
var SIDE_LEGS_IDLE = ['......OJJKO.....', '......OJJKO.....', '......OJJKO.....',
  '.....OFFFGO.....', '....OFFFFFO.....', '....OOOOOOO.....'];
// Mid-stride, both legs the same thickness with the same shoe (the far one in shade).
// STEP: near leg in front. STEP_FAR: the other half of the walk, far leg in front.
var SIDE_LEGS_STEP = ['.....OJJJKKO....', '....OJJKOKKKO...', '...OJJKOOKKKO...',
  '..OFFFGO.OFFFGO.', '.OFFFFFOOFFFFFO.', '.OOOOOOOOOOOOOO.'];
var SIDE_LEGS_STEP_FAR = ['.....OKKJJKO....', '....OKKKOJJKO...', '...OKKKOOJJKO...',
  '..OFFFGO.OFFFGO.', '.OFFFFFOOFFFFFO.', '.OOOOOOOOOOOOOO.'];

// Bodies, rows 15-25, per outfit. `reach` lifts the hands for the interact frame
// (columns 0-2, mirrored); `arm`/`armReach` are the near arm in the side view.
var SHAPES = {
  coat: {
    front: [M('.OcCObbB'), M('.OcCCLWT'), M('OcCDCLWT'), M('OcCDCLWT'), M('OcCDCcWT'), M('OcCDCcwT'),
      M('OcCDCcWW'), M('OcCDCcFF'), M('OSSDCcJJ'), M('.OODCcJJ'), M('..ODDDJO')],
    back: [M('.OcCOsSS'), M('.OcCCCCC'), M('OcCDCCCC'), M('OcCDCCCC'), M('OcCDCCCC'), M('OcCDCCCC'),
      M('OcCDCCCC'), M('OcCDDDDD'), M('OSSDCCCC'), M('.OODCCCD'), M('..ODDDDO')],
    side: ['....OWTCCCcO....', '...OLWTCCCCcO...', '...OLWTCCCCcO...', '...OLWTCCCCcO...', '...OLwTCCCCcO...',
      '...OLWtCCCCcO...', '...OLWWCCCCcO...', '...OLFFCCCCcO...', '...OLJJCCCCcO...', '...OCJCCCCCcO...',
      '...ODDDDDDDDO...'],
    dl: ['.OcCObbbBOCCcO..', '.OcCLWTWLCCCcO..', 'OcCDLWTWLCDCCcO.', 'OcCDLWTWLCDCCcO.', 'OcCDcWTWcCDCCcO.',
      'OcCDcwTwcCDCCcO.', 'OcCDcWWWcCDCCcO.', 'OcCDcFFFcCDCCcO.', 'OSSDcJJJcCDCSSO.', '.OODcJJJcCDCOO..',
      '..ODDJOJDDDDO...'],
    ul: ['.OcCCCCCCCCCcO..', 'OcCLCCCCCCCDCcO.', 'OcCDCCCCCCCDCcO.', 'OcCDCCCCCCCDCcO.', 'OcCDCCCCCCCDCcO.',
      'OcCDCCCCCCCDCcO.', 'OcCDCCCCCCCDCcO.', 'OcCDDDDDDDDDCcO.', 'OSSDCCCCCCCDSSO.', '.OODCCCCDCCDOO..',
      '..ODDDDODDDDO...'],
    reach: { 20: 'ODD', 21: 'OSS', 22: '.OO', 23: '..O', 24: '..O' },
    arm: ['OCcO', 'OCcO', 'OCcO', 'OCcO', 'OCcO', 'ODDO', 'OSsO', '.OO.'],
    armReach: ['.......OCcO', '.OOOOOOOCcO', 'OSsDCCCCCcO', '.OOOOOOOOOO']
  },
  uniform: {
    front: [M('.OcCObbB'), M('.OcCCLOS'), M('OcCDCCCD'), 'OcCDWWCDDCCCDCcO', M('ODDDCCCC'), M('OSsDCCCC'),
      M('OSsDCCCC'), M('OSsDFFFG'), M('OSSOJJJJ'), M('.OOOJJJK'), M('...OJJJO')],
    back: [M('.OcCOsSS'), M('.OcCCLLL'), M('OcCDCCCC'), M('OcCDCCCC'), M('ODDDCCCC'), M('OSsDCCCC'),
      M('OSsDCCCC'), M('OSsDFFFF'), M('OSSOJJJJ'), M('.OOOJJJK'), M('...OJJJO')],
    side: ['....OLCCCcO.....', '...OCCCCCCcO....', '...OCCCCCCcO....', '...OCCCCCCcO....', '...OCCCCCCcO....',
      '...OCCCCCCcO....', '...OCCCCCCcO....', '...OFFFFGFFO....', '...OJJJJJJKO....', '....OJJJJKO.....',
      '.....OJJJKO.....'],
    dl: ['.OcCObbbBOCCcO..', '.OcCLOSOLCCCcO..', 'OcCDCCDCCCDCCcO.', 'OcCDWWDCCCDCCcO.', 'ODDDCCCCCCDDDDO.',
      'OSsDCCCCCCDSsSO.', 'OSsDCCCCCCDSsSO.', 'OSsDFFFGFFDSsSO.', 'OSSOJJJJJJOSSO..', '.OOOJJJJJKOOO...',
      '...OJJJJJJKO....'],
    ul: ['.OcCCCCCCCCCcO..', 'OcCLLLLLLCCDCcO.', 'OcCDCCCCCCCDCcO.', 'OcCDCCCCCCCDCcO.', 'ODDDCCCCCCCDDDO.',
      'OSsDCCCCCCCDSsO.', 'OSsDCCCCCCCDSsO.', 'OSsDFFFFFFFDSsO.', 'OSSOJJJJJJJOSSO.', '.OOOJJJJJJKOOO..',
      '...OJJJJJJKO....'],
    reach: { 20: 'OSS', 21: '.OO', 22: '..O', 23: '...', 24: '...' },
    arm: ['OCcO', 'OCcO', 'ODDO', 'OSsO', 'OSsO', 'OSsO', 'OSsO', '.OO.'],
    armReach: ['.......OCcO', '.OOOOOOODDO', 'OSsSSSSsSsO', '.OOOOOOOOOO']
  }
};

var ARM_X = 7, ARM_Y = 16;
var ARM_NONE = [0, 0, 0, 0, 0, 0, 0, 0];
var ARM_FWD = [0, 0, 0, -1, -1, -1, -1, -1];
var ARM_BACK = [0, 0, 0, 1, 1, 1, 1, 1];

// Raise one foot a pixel: side 0 = columns left of `split`, 1 = the rest.
function liftLeg(rows, side, split) {
  split = split || 8;
  var out = rows.slice(0, LEG_TOP);
  var legs = rows.slice(LEG_TOP), lifted = legs.slice(0, 1).concat(legs.slice(2)).concat(['']);
  for (var i = 0; i < legs.length; i++) {
    var a = pad(legs[i], FW), b = pad(lifted[i], FW);
    out.push(side === 0 ? b.substring(0, split) + a.substring(split) : a.substring(0, split) + b.substring(split));
  }
  return out;
}
// Both hands come up in front (using a till, a shelf, a door...).
function reachFrontBack(rows, fix) {
  var out = rows.slice();
  for (var y in fix) {
    var r = pad(out[y], FW).split(''), f = fix[y];
    for (var i = 0; i < 3; i++) { r[i] = f.charAt(i); r[FW - 1 - i] = f.charAt(i); }
    out[y] = r.join('');
  }
  return out;
}
function frameFromRows(rows) {
  if (rows.length !== FH) throw new Error('frame has ' + rows.length + ' rows');
  var c = new Canvas(FW, FH);
  c.rows(rows.map(function (r) { return pad(r, FW); }), 0, 0);
  return c;
}
function sideFrame(o, legs, armDx, reach) {
  var c = new Canvas(FW, FH);
  c.rows(HEAD_SIDE.concat(o.side).map(function (r) { return pad(r, FW); }), 0, 0);
  c.rows(legs, 0, LEG_TOP);
  if (reach) c.rows(o.armReach, 0, ARM_Y);
  else for (var y = 0; y < o.arm.length; y++) c.rows([o.arm[y]], ARM_X + armDx[y], ARM_Y + y);
  return c;
}
function walkRow(rows, fix, split) {
  return [rows, liftLeg(rows, 1, split), rows, liftLeg(rows, 0, split), rows,
    fix ? reachFrontBack(rows, fix) : rows].map(frameFromRows);
}

function buildSheet(outfit) {
  var o = SHAPES[outfit];
  var down = walkRow(HEAD_FRONT.concat(o.front, LEGS_F), o.reach);
  var up = walkRow(HEAD_BACK.concat(o.back, LEGS_F), o.reach);
  var dl = walkRow(HEAD_DL.concat(o.dl, LEGS_DIAG), null, 7);
  var ul = walkRow(HEAD_UL.concat(o.ul, LEGS_DIAG), null, 7);
  var left = [
    sideFrame(o, SIDE_LEGS_IDLE, ARM_NONE), sideFrame(o, SIDE_LEGS_STEP_FAR, ARM_FWD), sideFrame(o, SIDE_LEGS_IDLE, ARM_NONE),
    sideFrame(o, SIDE_LEGS_STEP, ARM_BACK), sideFrame(o, SIDE_LEGS_IDLE, ARM_NONE), sideFrame(o, SIDE_LEGS_IDLE, ARM_NONE, true)
  ];
  // [frames, mirrored] per sheet row: down, left, right, up, down-left, down-right, up-left, up-right
  var rows = [[down, false], [left, false], [left, true], [up, false], [dl, false], [dl, true], [ul, false], [ul, true]];
  var sheet = new Canvas(FW * COLS, FH * rows.length);
  for (var r = 0; r < rows.length; r++)
    for (var f = 0; f < COLS; f++) sheet.blit(rows[r][0][f], f * FW, r * FH, rows[r][1]);
  return sheet;
}

// ---- actions sheet (todd_<outfit>_actions.png) ----------------------------------------------
// The same 21-column layout as the NPC parts' actions sheets (draw_npc_parts.js ACTIONS), rows
// down, left, right, up. Todd uses talk, browse (arranging a shelf), pay, fidget, sit and carry;
// the swap columns (9-14) just repeat his idle frame.
var ACTION_NAMES = ['talk_a', 'talk_b', 'browse_a', 'browse_b', 'browse_c', 'pay_a', 'pay_b', 'fidget_a', 'fidget_b',
  'swap_glance_left', 'swap_glance_right', 'swap_into_coat', 'swap_box_out', 'swap_place', 'swap_tuck', 'sit',
  'carry_idle', 'carry_walk_1', 'carry_walk_2', 'carry_walk_3', 'carry_walk_4'];
// Patch columns 0.. of one side (0 = screen left; side 1 is mirrored). '?' keeps the pixel.
function patchSide(rows, side, fix) {
  var out = rows.slice();
  for (var y in fix) {
    var r = pad(out[y], FW).split(''), f = fix[y];
    for (var i = 0; i < f.length; i++) if (f.charAt(i) !== '?') r[side === 0 ? i : FW - 1 - i] = f.charAt(i);
    out[y] = r.join('');
  }
  return out;
}
function oneHandForward(rows, o, side) { return patchSide(rows, side, o.reach); }
// The arm raised to a shelf (beside the head), the hanging arm taken away.
var RAISED = {
  coat: { 8: 'OOO', 9: 'OSO', 10: 'OSO', 11: 'ODO', 12: 'OCO', 13: 'OCO', 14: 'OCO' },
  uniform: { 8: 'OOO', 9: 'OSO', 10: 'OSO', 11: 'OSO', 12: 'OSO', 13: 'ODO', 14: 'OCO' }
};
function armRaised(rows, outfit, side) {
  var fix = {}, y;
  for (y in RAISED[outfit]) fix[y] = RAISED[outfit][y];
  for (y = 17; y <= 24; y++) fix[y] = '...O';
  return patchSide(rows, side, fix);
}
function shiftEyesRows(rows, n) {
  var out = rows.slice(), r = pad(out[10], FW).split(''), src = r.slice();
  for (var x = 3; x <= 12; x++) { var k = x - n; r[x] = (k >= 3 && k <= 12) ? src[k] : 'S'; }
  out[10] = r.join('');
  return out;
}
function bobRows(rows) { var out = rows.slice(); for (var y = 0; y <= 24; y++) out[y] = rows[y + 1]; return out; }
function sitRows(rows) {
  var out = [];
  for (var y = 0; y < FH; y++) out.push('');
  for (y = 0; y <= 25; y++) out[y + 3] = rows[y];
  for (y = 29; y <= 31; y++) out[y] = rows[y];
  return out;
}
var CARRY_BOX = ['OOOOOOOOOO', 'OyyyzyyyO.', 'OxxxzxxxOO', 'OxxxzxxxqO', 'OxxxxxxxqO', 'OxxxxxxxqO', 'OOOOOOOOOO'];
function withBox(canvas, x, y) { canvas.rows(CARRY_BOX, x, y); return canvas; }
var SIDE_LEGS_SIT = ['.OOOOOOOOOO.....', '.OJJJJJJJJO.....', '.OJJKOOOOOO.....', '.OJJKO..........',
  'OFFFFO..........', 'OOOOOO..........'];
// The near arm raised up and forward (side view), sleeve then hand.
var ARM_UP = {
  coat: [[7, 'OCcO'], [7, 'OCcO'], [7, 'OCcO'], [7, 'ODDO'], [6, 'OSsO'], [6, 'OSsO'], [6, 'OOOO']],
  uniform: [[7, 'OCcO'], [7, 'ODDO'], [7, 'OSsO'], [7, 'OSsO'], [6, 'OSsO'], [6, 'OSsO'], [6, 'OOOO']]
};
function sideUpFrame(o, outfit, legs) {
  var c = new Canvas(FW, FH);
  c.rows(HEAD_SIDE.concat(o.side).map(function (r) { return pad(r, FW); }), 0, 0);
  c.rows(legs, 0, LEG_TOP);
  ARM_UP[outfit].forEach(function (a, i) { c.rows([a[1]], a[0], 16 - i); });
  return c;
}
function bobCanvas(cv) { var c = new Canvas(FW, FH); for (var y = 0; y < FH; y++) for (var x = 0; x < FW; x++) c.set(x, y <= 24 ? y : y, cv.get(x, y <= 24 ? y + 1 : y)); return c; }

function buildActions(outfit) {
  var o = SHAPES[outfit];
  var F = HEAD_FRONT.concat(o.front, LEGS_F), Bk = HEAD_BACK.concat(o.back, LEGS_F);
  var both = function (rows) { return reachFrontBack(rows, o.reach); };
  var fr = function (rows) { return frameFromRows(rows); };
  var front = function (R, isBack) {
    var lift = function (side) { return liftLeg(both(R), side); };
    // From behind, his back hides the box completely.
    var boxed = function (rows, y) { return isBack ? fr(rows) : withBox(fr(rows), 3, y); };
    return [
      fr(oneHandForward(R, o, 1)), fr(oneHandForward(R, o, 0)),
      fr(armRaised(R, outfit, 1)), fr(isBack ? armRaised(R, outfit, 0) : shiftEyesRows(armRaised(R, outfit, 1), -1)),
      fr(isBack ? oneHandForward(R, o, 1) : shiftEyesRows(oneHandForward(R, o, 1), 1)),
      fr(oneHandForward(R, o, 1)), fr(both(R)),
      fr(isBack ? R : shiftEyesRows(R, -1)), fr(bobRows(isBack ? R : shiftEyesRows(R, 1))),
      fr(R), fr(R), fr(R), fr(R), fr(R), fr(R),
      fr(sitRows(R)),
      boxed(both(R), 16), boxed(lift(1), 16), boxed(bobRows(both(R)), 15),
      boxed(lift(0), 16), boxed(bobRows(both(R)), 15)
    ];
  };
  var idle = sideFrame(o, SIDE_LEGS_IDLE, ARM_NONE);
  var reachS = function (legs) { return sideFrame(o, legs, ARM_NONE, true); };
  var side = [
    sideFrame(o, SIDE_LEGS_IDLE, ARM_FWD), idle,
    sideUpFrame(o, outfit, SIDE_LEGS_IDLE), bobCanvas(sideUpFrame(o, outfit, SIDE_LEGS_IDLE)), reachS(SIDE_LEGS_IDLE),
    reachS(SIDE_LEGS_IDLE), reachS(SIDE_LEGS_IDLE),
    idle, bobCanvas(idle),
    idle, idle, idle, idle, idle, idle,
    sideFrame(o, SIDE_LEGS_SIT, ARM_NONE),
    withBox(reachS(SIDE_LEGS_IDLE), 0, 13), withBox(reachS(SIDE_LEGS_STEP), 0, 13), withBox(bobCanvas(reachS(SIDE_LEGS_IDLE)), 0, 12),
    withBox(reachS(SIDE_LEGS_STEP_FAR), 0, 13), withBox(bobCanvas(reachS(SIDE_LEGS_IDLE)), 0, 12)
  ];
  var rows = [[front(F, false), false], [side, false], [side, true], [front(Bk, true), false]];
  var sheet = new Canvas(FW * ACTION_NAMES.length, FH * 4);
  for (var r = 0; r < 4; r++)
    for (var f = 0; f < ACTION_NAMES.length; f++) sheet.blit(rows[r][0][f], f * FW, r * FH, rows[r][1]);
  return sheet;
}

// ---- portrait (64x64, mirrored halves; hair crown is generated) ------------------------
var P_HALF = {
  16: '...........OhhHhhjhHhhhhHhhhHhhh',
  17: '...........OhHhhhjHhSHhhSSHhSSHh',
  18: '...........OHhhhhHhSSSHSSSSSHSSS',
  19: '............OHhhhHSSSSSSSSSSSSSS',
  20: '............OHhhHSSSSSSSSSSSSSSS',
  21: '............OhHhHSSSSbbbbbbSSSSS',
  22: '............OhHhHSSSSSSSbbbbbbSS',
  23: '............OOsHhSSSSSssssssSSSS',
  24: '...........OssnHhSSSSOOOOOOOSSsS',
  25: '...........OsnnHhSSSSOWEEEWOSSsS',
  26: '...........OsnsHhSSSSsOEEEOsSSsS',
  27: '...........OsnsHhSSSSSsssssSSSsS',
  28: '...........OssnHBSSSSSSSSSSSSsSS',
  29: '............OssBBBSSSSSSSSSSSsSS',
  30: '............OOsBBBBSSSSSSSSSsSSS',
  31: '..............OOBBBBBSSSSSSSSnSS',
  32: '..............OBBBBBBSSSSSSSnnss',
  33: '..............ObBBBBBBSSSSSSSSSS',
  34: '..............ObBBBBBBBBSSSBBBBB',
  35: '..............ObbBBBBBBBBBbbbbbb',
  36: '...............ObBBBBBBBBBBbbbbb',
  37: '...............ObbBBBBBBBBBBOOOO',
  38: '................ObBBBBBBBBBBsSSS',
  39: '.................ObBBBBBBBBBbBBB',
  40: '..................ObBBBBBBBBBBBB',
  41: '...................ObbBBBBBBBBBB',
  42: '...................OsObbBBBBBBBB',
  43: '...................OssObbBBBBBBB',
  44: '...................OsssObbbBBBBB',
  45: '...................OssssOObbbbbb',
  46: '...................OsssssssOOOOO',
  47: '...................Ossssssssssss'
};

// Clothing rows 48-63 of the portrait (mirrored halves), per outfit. `badge` is drawn after
// mirroring, on one side only: [x, y, rows].
var P_BODY = {
  coat: {
    48: '............OCCCCDLLcOWWWWWWOTTT',
    49: '...........OCCCCCDLLcOWWWWWwOtTT',
    50: '.........OcCCCCCCDLLcOWWWWwwOTTT',
    51: '........OcCCCCCCCDLLcOWWWWWWwOTT',
    52: '......OcCCCCCCCCCCDLLcOWWWWWwOTT',
    53: '....OcCCCCCCCCCCCCDLLcOWWWWwOtTT',
    54: '...OcCCCCCCCCCCCCCDLLcOWWWWwOtTT',
    55: '..OcCCCCCCCCCCCCCCCDLLcOWWWwOtTT',
    56: '.OcCCCCCCCCCCCCCCCCDLLcOWWWwOtTT',
    57: 'OcCCCCCDCCCCCCCCCCCDLLcOWWWwOtTT',
    58: 'OcCCCCCDCCCCCCCCCCCCDLLcOWWwOtTT',
    59: 'OcCCCCCDCCCCCCCCCCCCDLLcOWWwOtTT',
    60: 'OcCCCCCDCCCCCCCCCCCCCDLLcOWwOtTT',
    61: 'OcCCCCCDCCCCCCCCCCCCCDLLcOWwOtTT',
    62: 'OcCCCCCDCCCCCCCCCCCCCCDLLcOwOtTT',
    63: 'OcCCCCCDCCCCCCCCCCCCCCDLLcOwOtTT'
  },
  uniform: {
    48: '............OcCCCCOLLLLLOsSSSSSS', 49: '...........OcCCCCCOLLLLLLOsSSSSS',
    50: '.........OcCCCCCCCCOLLLLLLOsSSSS', 51: '........OcCCCCCCCCCCOLLLLLLOsSSS',
    52: '......OcCCCCCCCCCCCCCCCCCCCCOsss', 53: '....OcCCCCCCCCCCCCCCCCCCCCCCCOss',
    54: '...OcCCCCCCCCCCCCCCCCCCCCCCCCCcD', 55: '..OcCCCCCCCCCCCCCCCCCCCCCCCCCCcD',
    56: '.OcCCCCCCCCCCCCCCCCCCCCCCCCCCCcw', 57: 'OcCCCCCDCCCCCCCCCCCCCCCCCCCCCCcD',
    58: 'OcCCCCCDCCCCCCCCCCCCCCCCCCCCCCcD', 59: 'OcCCCCCDCCCCCCCCCCCCCCCCCCCCCCcD',
    60: 'OcCCCCCDCCCCCCCCCCCCCCCCCCCCCCcw', 61: 'OcCCCCCDCCCCCCCCCCCCCCCCCCCCCCcD',
    62: 'OcCCCCCDCCCCCCCCCCCCCCCCCCCCCCcD', 63: 'OcCCCCCDCCCCCCCCCCCCCCCCCCCCCCcD'
  }
};
var P_BADGE = { uniform: [40, 55, ['OOOOOOO', 'OWwWwWO', 'OOOOOOO']] };

// Expression patches: 15 characters over columns 17..31 of a half row ('?' keeps the pixel).
var MOODS = {
  normal: {},
  angry: {
    21: 'SSSSbbSSSSSSSSS',
    22: 'SSSSSbbbbbbSSSS',
    23: 'SSSSSSSSbbbbbbS',
    37: 'bBBBBBBBBBOOOOO'
  },
  tired: {
    21: 'SSSSSSSSSbbbbSS',
    22: 'SSSbbbbbSSSSSSS',
    25: 'SSSSOsssssOSSsS',
    27: 'SSSSsnnnnnsSSsS',
    28: 'SSSSSsssssSSsSS',
    37: 'bBBBBBBBBBBBOOO'
  },
  surprised: {
    20: 'SSSSSbbbbbbSSSS',
    21: 'SSSSbSSSSSSbSSS',
    22: 'SSSSSSSSSSSSSSS',
    23: 'SSSSSOOOOOSSSSS',
    24: 'SSSSOWWWWWOSSsS',
    25: 'SSSSOWEEEWOSSsS',
    26: 'SSSSOWWWWWOSSsS',
    27: 'SSSSSOOOOOSSSsS',
    36: 'BBBBBBBBBBbbbbb',
    37: 'bBBBBBBBBBBBOOO',
    38: 'bBBBBBBBBBBOnnn',
    39: 'OBBBBBBBBBBOnnn',
    40: '????????????OOO'
  }
};

// Swept strands: dark lines running diagonally, highlights beside them near the top.
function hairPixel(x, y) {
  var k = (x + Math.floor(y * 1.5)) % 5;
  if (k === 0) return 'H';
  if (y < 11 && k === 2 && (x + y) % 3 !== 0) return 'j';
  return 'h';
}

function buildPortrait(mood, outfit) {
  var c = new Canvas(64, 64);
  // crown: tufts on rows 1-2, then a rounded mass down to row 15
  var tufts = [23, 28, 33, 38, 42];
  for (var t = 0; t < tufts.length; t++) {
    c.set(tufts[t], 1, 'O');
    c.set(tufts[t] - 1, 2, 'O'); c.set(tufts[t], 2, 'h'); c.set(tufts[t] + 1, 2, 'O');
  }
  var ext = { 3: [21, 43], 4: [18, 46], 5: [16, 48], 6: [14, 49], 7: [13, 50], 8: [12, 51], 9: [11, 52],
              10: [11, 52], 11: [10, 53], 12: [10, 53], 13: [10, 53], 14: [11, 52], 15: [11, 52] };
  var jag = { 5: [1, 0], 7: [0, 1], 9: [1, 0], 12: [0, 1] }; // small notches so the mass isn't smooth
  for (var y = 3; y <= 15; y++) {
    var l = ext[y][0], r = ext[y][1];
    if (jag[y]) { l += jag[y][0]; r -= jag[y][1]; }
    for (var x = l; x <= r; x++) {
      var ch = (x === l || x === r) ? 'O' : (x === l + 1 || x === r - 1) ? 'H' : hairPixel(x, y);
      if (y === 3 && x > l && x < r) ch = (x % 3 === 0) ? 'j' : 'h';
      c.set(x, y, ch);
    }
  }
  var patch = MOODS[mood];
  for (y = 16; y <= 63; y++) {
    var half = y < 48 ? P_HALF[y] : P_BODY[outfit || 'coat'][y];
    if (patch[y]) {
      var p = patch[y], h = half.split('');
      for (var i = 0; i < 15; i++) if (p.charAt(i) !== '?') h[17 + i] = p.charAt(i);
      half = h.join('');
    }
    c.rows([M(half)], 0, y);
  }
  var badge = P_BADGE[outfit];
  if (badge) c.rows(badge[2], badge[0], badge[1]);
  return c;
}

// ---- write into LibreSprite ------------------------------------------------------------
function writePng(path, canvas, pal, scale) {
  app.open(path);
  var spr = app.activeSprite;
  if (!spr || spr.width !== canvas.w * (scale || 1) || spr.height !== canvas.h * (scale || 1))
    throw new Error('Blank PNG missing or wrong size: ' + path);
  var img = app.activeImage || spr.layer(0).cel(0).image;
  img.putImageData(canvas.toData(pal, scale));
  spr.commit();
  spr.save();
  app.activeDocument.close();
  console.log('wrote ' + path);
}

function outfitPalette(name) {
  var pal = {}, k;
  for (k in BASE) pal[k] = BASE[k];
  for (k in OUTFITS[name]) pal[k] = OUTFITS[name][k];
  return pal;
}

// Todd's walk and actions sheets only (no portraits).
function drawToddSheets() {
  var outfits = ['coat', 'uniform'];
  for (var i = 0; i < outfits.length; i++) {
    var pal = outfitPalette(outfits[i]), sheet = buildSheet(outfits[i]);
    writePng(OUT + 'todd_' + outfits[i] + '.png', sheet, pal, 1);
    if (PREVIEW) writePng(PREVIEW + 'todd_' + outfits[i] + '_x4.png', sheet, pal, 4);
    var actions = buildActions(outfits[i]);
    writePng(OUT + 'todd_' + outfits[i] + '_actions.png', actions, pal, 1);
    if (PREVIEW) writePng(PREVIEW + 'todd_' + outfits[i] + '_actions_x4.png', actions, pal, 4);
  }
}

function drawTodd() {
  drawToddSheets();
  var moods = ['normal', 'angry', 'tired', 'surprised'];
  for (var m = 0; m < moods.length; m++) {
    writePng(OUT + 'todd_portrait_' + moods[m] + '.png', buildPortrait(moods[m], 'coat'), outfitPalette('coat'), 1);
    writePng(OUT + 'todd_portrait_uniform_' + moods[m] + '.png', buildPortrait(moods[m], 'uniform'),
      outfitPalette('uniform'), 1);
    if (PREVIEW) writePng(PREVIEW + 'todd_portrait_uniform_' + moods[m] + '_x4.png',
      buildPortrait(moods[m], 'uniform'), outfitPalette('uniform'), 4);
  }
}
