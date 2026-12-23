// Draws Todd's extra moves for Dullsville: running, and the mop (picking it up, carrying it,
// mopping the floor). Built from the same head, body and leg rows as draw_todd.js, which must be
// loaded first (it supplies SHAPES, HEAD_*, LEGS_*, Canvas, sideFrame, liftLeg, writePng...).
//
// Output (into assets/characters/todd/): todd_coat_moves.png, todd_uniform_moves.png
//   240x128: 16x32 frames, 15 columns x 4 rows (down, left, right, up; diagonals use left/right,
//   like the actions sheets).
//   Columns: 0-3 run | 4 mop_reach (squat, hand on the handle) | 5 mop_lift (up, mop off the floor)
//            6 mop_hold (standing with it) | 7-10 mop_walk | 11-14 mop (mopping the floor)
//
// Run with tools/libresprite/run_todd_moves.sh [preview_folder]. It doesn't touch Todd's other PNGs.

var MOVE_NAMES = ['run_1', 'run_2', 'run_3', 'run_4', 'mop_reach', 'mop_lift', 'mop_hold',
  'mop_walk_1', 'mop_walk_2', 'mop_walk_3', 'mop_walk_4', 'mop_1', 'mop_2', 'mop_3', 'mop_4'];

// The mop: wooden handle, a blue band, grey strands.
BASE['u'] = [167, 123, 91];   // handle
BASE['v'] = [128, 73, 58];    // handle shade
BASE['e'] = [75, 128, 202];   // band
BASE['g'] = [216, 213, 200];  // strands
BASE['r'] = [150, 146, 140];  // strands shade

// ---- frame helpers ---------------------------------------------------------------------------
function cloneCanvas(c) { var o = new Canvas(c.w, c.h); o.px = c.px.slice(); return o; }
// Lean forward (side view, facing left): everything above the legs one pixel left.
function leanLeft(c) {
  var o = new Canvas(FW, FH);
  for (var y = 0; y < FH; y++)
    for (var x = 0; x < FW; x++) o.set(x, y, y < LEG_TOP ? c.get(x + 1, y) || '.' : c.get(x, y));
  return o;
}
// The whole body up one pixel (both feet off the ground mid-stride).
function liftAll(c) {
  var o = new Canvas(FW, FH);
  for (var y = 0; y < FH - 1; y++) for (var x = 0; x < FW; x++) o.set(x, y, c.get(x, y + 1));
  return o;
}
// Squatting: the body sinks `n` pixels, knees bent (the top leg rows drop out).
function squatRows(rows, n) {
  var out = [];
  for (var y = 0; y < FH; y++) out.push('');
  for (y = 0; y < LEG_TOP; y++) out[y + n] = rows[y];
  for (y = LEG_TOP + n; y < FH; y++) out[y] = rows[y];
  return out;
}
function squatCanvas(c, n) {
  var o = new Canvas(FW, FH);
  for (var y = 0; y < FH; y++)
    for (var x = 0; x < FW; x++) {
      var sy = y < LEG_TOP + n ? y - n : y;
      if (sy >= 0) o.set(x, y, c.get(x, sy));
    }
  return o;
}

var MOP_ABOVE_HANDS = 8;   // pixels of handle above the hands

// Draws the mop on top of a frame: handle from the hands (hx, hy) down to the head's top centre
// (mx, my), the head 5 wide below it. `behind` draws only where the frame is empty (back view).
function withMop(frame, hx, hy, mx, my, behind, hands, above) {
  var m = new Canvas(FW, FH), i, x, y;
  // The handle carries on past the hands, about a metre and a third in all.
  var len = Math.sqrt((mx - hx) * (mx - hx) + (my - hy) * (my - hy)) || 1;
  if (above === undefined) above = MOP_ABOVE_HANDS;
  var tx = hx - (mx - hx) / len * above, ty = hy - (my - hy) / len * above;
  var n = Math.max(Math.abs(mx - tx), Math.abs(my - ty), 1);
  for (i = 0; i <= n; i++) {
    x = Math.round(tx + (mx - tx) * i / n); y = Math.round(ty + (my - ty) * i / n);
    m.set(x, y, i % 4 === 3 ? 'v' : 'u');
  }
  m.rows(['eee', 'ggggg', 'grgrg', 'ggrgg', 'g.g.g'], mx - 2, my + 1);
  m.set(mx - 2, my + 1, '.'); m.set(mx + 2, my + 1, '.');
  m.rows(['eee'], mx - 1, my + 1);
  if (hands !== false) { m.set(hx, hy, 'S'); m.set(hx, hy + 1, 's'); }
  // Outline what's there.
  var o = cloneCanvas(m);
  for (y = 0; y < FH; y++)
    for (x = 0; x < FW; x++) {
      if (m.get(x, y) !== '.') continue;
      var near = [[1, 0], [-1, 0], [0, 1], [0, -1]].some(function (d) {
        var xx = x + d[0], yy = y + d[1];
        return xx >= 0 && yy >= 0 && xx < FW && yy < FH && m.get(xx, yy) !== '.';
      });
      if (near) o.set(x, y, 'O');
    }
  var out = cloneCanvas(frame);
  for (y = 0; y < FH; y++)
    for (x = 0; x < FW; x++) {
      var ch = o.get(x, y);
      if (ch === '.' || (behind && frame.get(x, y) !== '.')) continue;
      out.set(x, y, ch);
    }
  return out;
}

// Side-view legs for running: a long stride, both legs and shoes the same size.
// RUN_STRIDE: near leg in front. RUN_STRIDE_FAR: far leg (in shade) in front.
var RUN_STRIDE = ['.....OJJJKKO....', '....OJJKOKKKO...', '..OJJJKO.OKKKO..', '.OFFFGO...OFFFGO',
  'OFFFFFO..OFFFFFO', 'OOOOOOO..OOOOOOO'];
var RUN_STRIDE_FAR = ['.....OKKJJKO....', '....OKKKOJJKO...', '..OKKKKO.OJJJKO.', '.OFFFGO...OFFFGO',
  'OFFFFFO..OFFFFFO', 'OOOOOOO..OOOOOOO'];
var ARM_FWD2 = [0, 0, -1, -2, -2, -2, -2, -2];
var ARM_BACK2 = [0, 0, 1, 2, 2, 2, 2, 2];

function buildMoves(outfit) {
  var o = SHAPES[outfit];
  var F = HEAD_FRONT.concat(o.front, LEGS_F), Bk = HEAD_BACK.concat(o.back, LEGS_F);
  var fr = function (rows) { return frameFromRows(rows); };
  var lift2 = function (R, side) { return liftLeg(liftLeg(R, side), side); };

  // Front and back: knees high, arms swinging, the body bobbing; mop held at the side.
  var frontish = function (R, back) {
    var hold = function (c) { return withMop(c, 1, 18, 2, 26, back); };
    var walk = [fr(R), fr(liftLeg(R, 1)), fr(R), fr(liftLeg(R, 0))];
    var squat = fr(squatRows(oneHandForward(R, o, 0), 2));
    return [
      liftAll(fr(oneHandForward(lift2(R, 1), o, 0))), fr(R),
      liftAll(fr(oneHandForward(lift2(R, 0), o, 1))), fr(R),
      withMop(squat, 2, 20, 2, 26, back),
      withMop(fr(oneHandForward(R, o, 0)), 2, 17, 2, 24, back),
      hold(fr(R)),
      hold(walk[0]), hold(walk[1]), hold(walk[2]), hold(walk[3]),
      // Mopping: both hands on the handle, the head swept left, centre, right, centre.
      withMop(fr(reachFrontBack(R, o.reach)), 7, 19, 3, 26, back, true, 4),
      withMop(fr(reachFrontBack(R, o.reach)), 7, 19, 7, 26, back, true, 4),
      withMop(fr(reachFrontBack(R, o.reach)), 8, 19, 12, 26, back, true, 4),
      withMop(fr(reachFrontBack(R, o.reach)), 8, 19, 8, 26, back, true, 4)
    ];
  };

  // Side (facing left): leaning into the run; the mop held out in front.
  var reachS = function (legs) { return sideFrame(o, legs, ARM_NONE, true); };
  var sideHold = function (c) { return withMop(c, 2, 18, 4, 26, false, false); };
  var side = [
    leanLeft(sideFrame(o, RUN_STRIDE_FAR, ARM_FWD2)), liftAll(sideFrame(o, SIDE_LEGS_IDLE, ARM_NONE)),
    leanLeft(sideFrame(o, RUN_STRIDE, ARM_BACK2)), liftAll(sideFrame(o, SIDE_LEGS_IDLE, ARM_NONE)),
    withMop(squatCanvas(reachS(SIDE_LEGS_IDLE), 2), 2, 20, 4, 26, false, false),
    withMop(reachS(SIDE_LEGS_IDLE), 2, 17, 4, 24, false, false),
    sideHold(reachS(SIDE_LEGS_IDLE)),
    sideHold(reachS(SIDE_LEGS_IDLE)), sideHold(reachS(SIDE_LEGS_STEP)),
    sideHold(reachS(SIDE_LEGS_IDLE)), sideHold(reachS(SIDE_LEGS_STEP_FAR)),
    // Mopping: pushed out in front, drawn back under him, out again.
    withMop(reachS(SIDE_LEGS_IDLE), 2, 18, 0, 26, false, false, 3),
    withMop(reachS(SIDE_LEGS_STEP), 2, 18, 5, 26, false, false, 3),
    withMop(reachS(SIDE_LEGS_IDLE), 2, 18, 0, 26, false, false, 3),
    withMop(reachS(SIDE_LEGS_IDLE), 2, 18, 3, 26, false, false, 3)
  ];
  var rows = [[frontish(F, false), false], [side, false], [side, true], [frontish(Bk, true), false]];
  var sheet = new Canvas(FW * MOVE_NAMES.length, FH * 4);
  for (var r = 0; r < 4; r++)
    for (var f = 0; f < MOVE_NAMES.length; f++) sheet.blit(rows[r][0][f], f * FW, r * FH, rows[r][1]);
  return sheet;
}

function listMoveBlanks() {
  ['coat', 'uniform'].forEach(function (outfit) {
    console.log('BLANK ' + FW * MOVE_NAMES.length + ' ' + FH * 4 + ' ' + OUT + 'todd_' + outfit + '_moves.png');
    if (PREVIEW) console.log('BLANK ' + FW * MOVE_NAMES.length * 4 + ' ' + FH * 4 * 4 + ' ' + PREVIEW + 'todd_' + outfit + '_moves_x4.png');
  });
}

function drawToddMoves() {
  ['coat', 'uniform'].forEach(function (outfit) {
    var pal = outfitPalette(outfit), sheet = buildMoves(outfit);
    writePng(OUT + 'todd_' + outfit + '_moves.png', sheet, pal, 1);
    if (PREVIEW) writePng(PREVIEW + 'todd_' + outfit + '_moves_x4.png', sheet, pal, 4);
  });
}
