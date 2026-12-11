// Draws Todd for Dullsville inside LibreSprite (run through the libresprite-mcp run_script tool).
// Reference: docs/art_reference/todd_reference.png
//
// Output (into assets/characters/todd/):
//   todd_coat.png              96x128 sheet, 16x32 frames (the layout character_sprite.gd reads).
//                              Columns: idle, walk1-4, interact. Rows: down, left, right, up.
//   todd_portrait_<mood>.png   64x64 conversation portraits: normal, angry, tired, surprised.
//
// The blank PNGs must already exist (tools/libresprite/make_blank_pngs.py) because scripts
// run through the MCP cannot open dialogs, so they cannot create new sprites themselves.
// For another outfit (the store uniform), copy OUTFITS.coat, change the clothing colours or
// letters, and add it to the list at the bottom.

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
  'G': [75, 52, 38]     // shoe highlight
};
var OUTFITS = { coat: {} }; // per-outfit colour overrides, e.g. { 'C': [r,g,b] }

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
// Same layout as character_sprite.gd: columns idle | walk1-4 | interact; rows down | left | right | up.
var FW = 16, FH = 32, COLS = 6;

var HAIR_TOP = [
  '', '', '',
  '....O.OO.O......',
  '...OhOhhOhOO....',
  '..OhhjhhhjhhhO..'
];
var LEGS_F = [M('..ODDDJO'), M('...OJJKO'), M('...OJJKO'), M('...OJJKO'), M('..OFGFFO'), M('..OFFFFO'), M('..OOOOO.')];

var FRONT = HAIR_TOP.concat([
  '..OhHhhHhhHhhO..',
  '..OHhSHhhSShHO..',
  M('..OHSSSS'), M('..OSSbbS'), M('.OsSSESS'), M('.OsSSSSs'), M('..OBBbbb'), M('..OBBBBs'),
  M('...OBBBB'), M('.OcCObbB'), M('.OcCCLWT'), M('OcCDCLWT'), M('OcCDCLWT'), M('OcCDCcWT'),
  M('OcCDCcwT'), M('OcCDCcWW'), M('OcCDCcFF'), M('OSSDCcJJ'), M('.OODCcJJ')
]).concat(LEGS_F);

var BACK = HAIR_TOP.concat([
  M('..OhhHhh'), M('..OhHhjh'), M('..OHhhhH'), M('..OhHhhh'), M('.OsHhhHh'), M('.OsHhHhh'),
  M('..OHhhHh'), M('..OHHhHH'), M('...OHHHH'), M('.OcCOsSS'), M('.OcCCCCC'), M('OcCDCCCC'),
  M('OcCDCCCC'), M('OcCDCCCC'), M('OcCDCCCC'), M('OcCDCCCC'), M('OcCDDDDD'), M('OSSDCCCC'),
  M('.OODCCCD'), M('..ODDDDO')
]).concat(LEGS_F.slice(1));

var SIDE_BODY = [
  '', '', '',
  '.....O.OO.O.....',
  '....OhOhhOhOO...',
  '...OhhjhhhjhhO..',
  '...OhHhhHhhhHhO.',
  '...OHSHhhHhhhhO.',
  '..OSSSSSHhhHhO..',
  '..OSbbSSShhhhO..',
  '..OSESSSsnHhhO..',
  '.OSSSSSSsnHhO...',
  '..ObbbBBBBHhO...',
  '...OsBBBBBBO....',
  '...ObBBBBBO.....',
  '....OWTCCCcO....',
  '...OLWTCCCCcO...',
  '...OLWTCCCCcO...',
  '...OLWTCCCCcO...',
  '...OLwTCCCCcO...',
  '...OLWtCCCCcO...',
  '...OLWWCCCCcO...',
  '...OLFFCCCCcO...',
  '...OLJJCCCCcO...',
  '...OCJCCCCCcO...',
  '...ODDDDDDDDO...'
];
var SIDE_LEGS_IDLE = [
  '......OJJKO.....', '......OJJKO.....', '......OJJKO.....',
  '.....OFFFGO.....', '....OFFFFFO.....', '....OOOOOOO.....'
];
var SIDE_LEGS_STEP = [
  '.....OJJJKO.....',
  '....OJJKOKKO....',
  '...OJJKO.OKKO...',
  '..OFFFGO..OKKO..',
  '.OFFFFFO..OFFFO.',
  '.OOOOOOO..OOOOO.'
];
var ARM = ['OCcO', 'OCcO', 'OCcO', 'OCcO', 'OCcO', 'ODDO', 'OSsO', '.OO.'];
var ARM_X = 7, ARM_Y = 16;
var ARM_NONE = [0, 0, 0, 0, 0, 0, 0, 0];
var ARM_FWD = [0, 0, 0, -1, -1, -1, -1, -1];
var ARM_BACK = [0, 0, 0, 1, 1, 1, 1, 1];
var ARM_REACH = ['.......OCcO', '.OOOOOOOCcO', 'OSsDCCCCCcO', '.OOOOOOOOOO']; // arm held out, drawn at x=0

// Raise one foot a pixel (side 0 = left half, 1 = right half) for the front/back walk.
function liftLeg(rows, side) {
  var top = rows.length - LEGS_F.length + 1; // first leg row below the hem
  var out = rows.slice(0, top);
  var legs = rows.slice(top), lifted = legs.slice(0, 1).concat(legs.slice(2)).concat(['']);
  for (var i = 0; i < legs.length; i++) {
    var a = pad(legs[i], FW), b = pad(lifted[i], FW);
    out.push(side === 0 ? b.substring(0, 8) + a.substring(8) : a.substring(0, 8) + b.substring(8));
  }
  return out;
}
// Both hands come up in front (using a till, a shelf, a door...).
function reachFrontBack(rows) {
  var out = rows.slice(), fix = { 20: 'ODD', 21: 'OSS', 22: '.OO', 23: '..O', 24: '..O' };
  for (var y in fix) {
    var r = pad(out[y], FW).split(''), f = fix[y];
    for (var i = 0; i < 3; i++) { r[i] = f.charAt(i); r[FW - 1 - i] = f.charAt(i); }
    out[y] = r.join('');
  }
  return out;
}
function frameFromRows(rows) {
  var c = new Canvas(FW, FH);
  c.rows(rows.map(function (r) { return pad(r, FW); }), 0, 0);
  return c;
}
function sideFrame(legs, armDx, reach) {
  var c = new Canvas(FW, FH);
  c.rows(SIDE_BODY.map(function (r) { return pad(r, FW); }), 0, 0);
  c.rows(legs, 0, SIDE_BODY.length);
  if (reach) c.rows(ARM_REACH, 0, ARM_Y);
  else for (var y = 0; y < ARM.length; y++) c.rows([ARM[y]], ARM_X + armDx[y], ARM_Y + y);
  return c;
}

function buildSheet() {
  var down = [FRONT, liftLeg(FRONT, 1), FRONT, liftLeg(FRONT, 0), FRONT, reachFrontBack(FRONT)];
  var up = [BACK, liftLeg(BACK, 0), BACK, liftLeg(BACK, 1), BACK, reachFrontBack(BACK)];
  var left = [
    sideFrame(SIDE_LEGS_IDLE, ARM_NONE), sideFrame(SIDE_LEGS_STEP, ARM_FWD), sideFrame(SIDE_LEGS_IDLE, ARM_NONE),
    sideFrame(SIDE_LEGS_STEP, ARM_BACK), sideFrame(SIDE_LEGS_IDLE, ARM_NONE), sideFrame(SIDE_LEGS_IDLE, ARM_NONE, true)
  ];
  var sheet = new Canvas(FW * COLS, FH * 4);
  for (var f = 0; f < COLS; f++) {
    sheet.blit(frameFromRows(down[f]), f * FW, 0, false);
    sheet.blit(left[f], f * FW, FH, false);
    sheet.blit(left[f], f * FW, FH * 2, true);
    sheet.blit(frameFromRows(up[f]), f * FW, FH * 3, false);
  }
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
  47: '...................Ossssssssssss',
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
};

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

function buildPortrait(mood) {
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
    var half = P_HALF[y];
    if (patch[y]) {
      var p = patch[y], h = half.split('');
      for (var i = 0; i < 15; i++) if (p.charAt(i) !== '?') h[17 + i] = p.charAt(i);
      half = h.join('');
    }
    c.rows([M(half)], 0, y);
  }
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

function drawTodd() {
  var pal = outfitPalette('coat');
  var sheet = buildSheet();
  writePng(OUT + 'todd_coat.png', sheet, pal, 1);
  if (PREVIEW) writePng(PREVIEW + 'todd_coat_x4.png', sheet, pal, 4);
  var moods = ['normal', 'angry', 'tired', 'surprised'];
  for (var m = 0; m < moods.length; m++) {
    var p = buildPortrait(moods[m]);
    writePng(OUT + 'todd_portrait_' + moods[m] + '.png', p, pal, 1);
    if (PREVIEW) writePng(PREVIEW + 'todd_portrait_' + moods[m] + '_x4.png', p, pal, 4);
  }
}
