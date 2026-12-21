// Draws Dullsville's street trees in LibreSprite: city trees in pavement pits, roots pushing
// up the concrete. Same palette as the street (assets/palette/dullsville.hex via build_street.py)
// and the same scale as the characters: 16 px per metre, base of the trunk on the bottom row.
//
// Output (assets/environment/trees/):
//   tree_young.png    48x80   a sapling held by two stakes
//   tree_plane.png    96x128  a big London-plane type with mottled bark
//   tree_linden.png   80x112  a tall oval linden
//   tree_guarded.png  56x96   a small tree in an iron guard cage
//   pit_heaved.png    32x32   top-down ground tile (2 x 2 m): soil, roots breaking the slabs
//   pit_grate.png     32x32   top-down ground tile: cast-iron grate, a crack or two
// The tree is an upright sprite; the pit lies flat on the pavement under it (see
// scenes/props/street_tree.tscn).
//
// To run: append `listBlanks();` (feed the output to make_blanks_from_list.py) or `drawAll();`
// and run with libresprite.exe --batch --script, or paste into the libresprite-mcp run_script tool.

var ROOT = 'C:/Users/obiuw/Documents/dullsville/';
var OUT = ROOT + 'assets/environment/trees/';
var PREVIEW = null; // a folder: writes trees_preview.png there

var PAL = {
  black: '212123', slate: '45444f', grey_dark: '646365', grey: '868188', silver: 'b8b5b9', cream: 'f2f0e5',
  moss: '4e584a', teal: '567b79', green: '8ab060', lime: 'c2d368', khaki: 'b2b47e', olive: '7b7243',
  brown: '80493a', wood: 'a77b5b', tan: 'd3a068', sand: 'e5ceb4', plum_deep: '4b4158', mauve: '5f556a',
  butter: 'ede19e'
};
function rgb(name) {
  var h = PAL[name];
  if (!h) throw new Error('No palette colour ' + name);
  return [parseInt(h.substr(0, 2), 16), parseInt(h.substr(2, 2), 16), parseInt(h.substr(4, 2), 16)];
}
var OUTLINE = 'black';

function rng(seed) {
  return function () {
    seed |= 0; seed = seed + 0x6D2B79F5 | 0;
    var t = Math.imul(seed ^ seed >>> 15, 1 | seed);
    t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t;
    return ((t ^ t >>> 14) >>> 0) / 4294967296;
  };
}
var BAYER = [[-0.5, 0.25], [0.5, -0.25]];

function Img(w, h) { this.w = w; this.h = h; this.px = []; for (var i = 0; i < w * h; i++) this.px.push(null); }
Img.prototype.inside = function (x, y) { return x >= 0 && y >= 0 && x < this.w && y < this.h; };
Img.prototype.get = function (x, y) { return this.inside(x, y) ? this.px[y * this.w + x] : null; };
Img.prototype.set = function (x, y, c) { x = Math.round(x); y = Math.round(y); if (this.inside(x, y)) this.px[y * this.w + x] = c; };
Img.prototype.toData = function (scale) {
  scale = scale || 1;
  var W = this.w * scale, data = new Uint8Array(W * this.h * scale * 4);
  for (var y = 0; y < this.h * scale; y++)
    for (var x = 0; x < W; x++) {
      var c = this.px[((y / scale) | 0) * this.w + ((x / scale) | 0)];
      if (!c) continue;
      var v = rgb(c), i = (y * W + x) * 4;
      data[i] = v[0]; data[i + 1] = v[1]; data[i + 2] = v[2]; data[i + 3] = 255;
    }
  return data;
};

// ---- trunks and branches ----------------------------------------------------------------
// bark: [outline-side dark, shade, base, light, (patch colours for mottled bark)]
function drawTrunk(img, t, r) {
  var y0 = img.h - 1;
  for (var y = y0; y >= t.topY; y--) {
    var k = (y0 - y) / (y0 - t.topY);
    var xc = t.baseX + (t.topX - t.baseX) * k + Math.sin(k * 3.1) * (t.bend || 0);
    var w = t.baseW + (t.topW - t.baseW) * k + (y > y0 - 3 ? (y - (y0 - 3)) : 0); // root flare
    var x0 = Math.round(xc - w / 2), x1 = Math.round(xc + w / 2) - 1;
    for (var x = x0; x <= x1; x++) {
      var c;
      if (x === x0 || x === x1) c = OUTLINE;
      else if (x === x0 + 1) c = t.bark[3];
      else if (x >= x1 - 1) c = t.bark[1];
      else c = t.bark[2];
      if (t.mottled && x > x0 && x < x1 && r() < 0.28) c = t.bark[4 + Math.floor(r() * (t.bark.length - 4))];
      else if (!t.mottled && x > x0 + 1 && x < x1 - 1 && (x + Math.floor(y / 3)) % 3 === 0) c = t.bark[1]; // furrows
      img.set(x, y, c);
    }
  }
}
// A branch: a line from (x0,y0) to (x1,y1), `w0` pixels thick at the start, thinning to 1.
function drawBranch(img, b, bark) {
  var n = Math.max(Math.abs(b[2] - b[0]), Math.abs(b[3] - b[1]), 1);
  for (var i = 0; i <= n; i++) {
    var k = i / n, x = b[0] + (b[2] - b[0]) * k, y = b[1] + (b[3] - b[1]) * k;
    var w = Math.max(1, Math.round(b[4] * (1 - k) + 1 * k));
    for (var dx = 0; dx < w; dx++) img.set(x + dx - Math.floor(w / 2), y, dx === w - 1 ? bark[1] : bark[2]);
    img.set(x - Math.floor(w / 2) - 1, y, OUTLINE);
    img.set(x + w - Math.floor(w / 2), y, OUTLINE);
  }
}

// ---- canopies ---------------------------------------------------------------------------
// A canopy is a pile of round leaf clumps. Each pixel takes the nearest (front-most) clump
// covering it; light comes from the upper left, plus a little dithering for a leafy texture.
// ramp: four leaf colours, dark to light.
function drawCanopy(img, c, r) {
  var clumps = [], i;
  for (i = 0; i < c.clumps; i++) {
    var a = r() * Math.PI * 2, d = Math.sqrt(r()), rr = c.rmin + r() * (c.rmax - c.rmin);
    clumps.push({ x: c.cx + Math.cos(a) * d * Math.max(0, c.rx - rr * 0.7), y: c.cy + Math.sin(a) * d * Math.max(0, c.ry - rr * 0.7), r: rr });
  }
  clumps.push({ x: c.cx, y: c.cy, r: c.rmax + 2 });
  var mask = {}, level = {}, holes = {};
  for (i = 0; i < (c.holes || 0); i++) { // gaps low in the canopy where branches show
    var hx = Math.round(c.cx + (r() - 0.5) * c.rx * 1.2), hy = Math.round(c.cy + c.ry * (0.15 + r() * 0.45));
    var hs = 1 + Math.floor(r() * 2);
    for (var yy = -hs; yy <= hs; yy++) for (var xx = -hs; xx <= hs; xx++) if (Math.abs(xx) + Math.abs(yy) <= hs) holes[(hy + yy) * img.w + hx + xx] = true;
  }
  for (var y = 0; y < img.h; y++)
    for (var x = 0; x < img.w; x++) {
      var best = null, bd = 0;
      for (i = 0; i < clumps.length; i++) {
        var cl = clumps[i], dist = Math.sqrt((x - cl.x) * (x - cl.x) + (y - cl.y) * (y - cl.y));
        if (dist <= cl.r && (!best || cl.y > best.y)) { best = cl; bd = dist; }
      }
      if (!best) continue;
      if (holes[y * img.w + x]) { if (!img.get(x, y)) img.set(x, y, c.ramp[0]); continue; } // a shadowy gap, or a branch
      var h = 1 - bd / best.r;
      var v = 0.45 * h + 0.55 * (-(x - best.x) * 0.45 - (y - best.y) * 0.8) / best.r
        - (y - c.cy) / c.ry * 0.3 - (x - c.cx) / c.rx * 0.12 + (r() - 0.5) * 0.1 + BAYER[y % 2][x % 2] * 0.14;
      mask[y * img.w + x] = true;
      level[y * img.w + x] = v > 0.5 ? 3 : v > 0.12 ? 2 : v > -0.3 ? 1 : 0;
    }
  // Ragged edge: a few leaves stick out, a few edge pixels drop away.
  var keys = Object.keys(mask);
  for (i = 0; i < keys.length; i++) {
    var p = +keys[i], px = p % img.w, py = (p - px) / img.w;
    [[1, 0], [-1, 0], [0, 1], [0, -1]].forEach(function (o) {
      var q = (py + o[1]) * img.w + px + o[0];
      if (!mask[q] && img.inside(px + o[0], py + o[1]) && r() < 0.18 && !holes[q]) { mask[q] = 'add'; level[q] = level[p]; }
    });
  }
  for (var key in mask) {
    var p2 = +key, x2 = p2 % img.w, y2 = (p2 - x2) / img.w;
    var edge = !mask[p2 - 1] || !mask[p2 + 1] || !mask[p2 - img.w] || !mask[p2 + img.w] || x2 === 0 || x2 === img.w - 1;
    var nearHole = holes[p2 - 1] || holes[p2 + 1] || holes[p2 - img.w] || holes[p2 + img.w];
    if (edge) img.set(x2, y2, nearHole ? c.ramp[0] : OUTLINE);
    else img.set(x2, y2, c.ramp[level[p2]]);
  }
}

// ---- the trees ------------------------------------------------------------------------------
var BARK_PLANE = ['slate', 'grey_dark', 'grey', 'silver', 'sand', 'khaki', 'silver'];
var BARK_BROWN = ['plum_deep', 'plum_deep', 'brown', 'wood'];
var BARK_YOUNG = ['plum_deep', 'brown', 'wood', 'tan'];
var LEAVES_GREEN = ['moss', 'teal', 'green', 'lime'];
var LEAVES_OLIVE = ['moss', 'olive', 'khaki', 'lime'];
var LEAVES_DEEP = ['moss', 'teal', 'green', 'khaki'];

var TREES = {
  young: {
    w: 48, h: 80, seed: 11,
    trunk: { baseX: 24, topX: 24, topY: 34, baseW: 4, topW: 3, bark: BARK_YOUNG },
    branches: [[24, 42, 17, 30, 2], [24, 38, 31, 28, 2], [24, 36, 24, 22, 2]],
    canopy: { cx: 24, cy: 30, rx: 15, ry: 15, clumps: 12, rmin: 5, rmax: 7, holes: 3, ramp: LEAVES_GREEN },
    extra: function (img) { // two stakes and their ties
      [17, 31].forEach(function (sx) {
        for (var y = img.h - 1; y >= img.h - 28; y--) { img.set(sx - 1, y, OUTLINE); img.set(sx, y, y === img.h - 28 ? OUTLINE : 'wood'); img.set(sx + 1, y, OUTLINE); }
        for (var x = Math.min(sx + 2, 24); x <= Math.max(sx - 2, 24); x++) img.set(x, img.h - 22, 'slate');
      });
    }
  },
  plane: {
    w: 96, h: 128, seed: 23,
    trunk: { baseX: 48, topX: 47, topY: 58, baseW: 8, topW: 6, bend: 1.5, bark: BARK_PLANE, mottled: true },
    branches: [[47, 66, 30, 50, 4], [48, 64, 66, 48, 4], [47, 60, 40, 34, 3], [48, 60, 58, 32, 3], [47, 62, 22, 60, 3], [48, 62, 74, 60, 3]],
    canopy: { cx: 48, cy: 46, rx: 44, ry: 36, clumps: 30, rmin: 8, rmax: 12, holes: 6, ramp: LEAVES_GREEN }
  },
  linden: {
    w: 80, h: 112, seed: 37,
    trunk: { baseX: 40, topX: 40, topY: 52, baseW: 6, topW: 5, bark: BARK_BROWN },
    branches: [[40, 60, 28, 44, 3], [40, 58, 52, 42, 3], [40, 54, 40, 30, 3]],
    canopy: { cx: 40, cy: 44, rx: 30, ry: 38, clumps: 30, rmin: 9, rmax: 13, holes: 5, ramp: LEAVES_OLIVE }
  },
  guarded: {
    w: 56, h: 96, seed: 51,
    trunk: { baseX: 28, topX: 28, topY: 40, baseW: 5, topW: 4, bark: BARK_BROWN },
    branches: [[28, 46, 18, 34, 2], [28, 44, 38, 32, 2]],
    canopy: { cx: 28, cy: 30, rx: 23, ry: 24, clumps: 15, rmin: 6, rmax: 9, holes: 4, ramp: LEAVES_DEEP },
    extra: function (img) { // an iron guard cage round the trunk
      var top = img.h - 22, bottom = img.h - 2;
      for (var x = 21; x <= 35; x += 2)
        for (var y = top; y <= bottom; y++) img.set(x, y, x < 28 ? 'grey' : 'slate');
      for (x = 20; x <= 36; x++) { img.set(x, top - 1, OUTLINE); img.set(x, top, x < 28 ? 'grey' : 'slate'); img.set(x, top + 1, OUTLINE); img.set(x, bottom, 'slate'); img.set(x, bottom + 1, OUTLINE); }
      for (y = top - 1; y <= bottom + 1; y++) { img.set(20, y, OUTLINE); img.set(36, y, OUTLINE); }
    }
  }
};

function drawTree(spec) {
  var img = new Img(spec.w, spec.h), r = rng(spec.seed);
  drawTrunk(img, spec.trunk, r);
  spec.branches.forEach(function (b) { drawBranch(img, b, spec.trunk.bark); });
  drawCanopy(img, spec.canopy, r);
  if (spec.extra) spec.extra(img);
  return img;
}

// ---- pit tiles (top-down, 32 x 32 = 2 x 2 m) ------------------------------------------------
function soil(img, x0, y0, x1, y1, r) {
  for (var y = y0; y <= y1; y++)
    for (var x = x0; x <= x1; x++) {
      var v = r() + BAYER[y % 2][x % 2] * 0.3;
      img.set(x, y, v > 0.85 ? 'brown' : v < 0.12 ? 'black' : 'plum_deep');
    }
}
function crack(img, x, y, dx, dy, len, r) {
  for (var i = 0; i < len; i++) {
    img.set(x, y, 'grey_dark');
    if (r() < 0.35) { if (Math.abs(dx) > Math.abs(dy)) y += r() < 0.5 ? 1 : -1; else x += r() < 0.5 ? 1 : -1; }
    else { x += dx; y += dy; }
  }
}
// A broken piece of slab pushed up by a root: lit top-left edge, shadow bottom-right.
function heavedSlab(img, pts) {
  var minX = 99, maxX = -1, minY = 99, maxY = -1, i;
  for (i = 0; i < pts.length; i++) { minX = Math.min(minX, pts[i][0]); maxX = Math.max(maxX, pts[i][0]); minY = Math.min(minY, pts[i][1]); maxY = Math.max(maxY, pts[i][1]); }
  var inPoly = function (x, y) {
    var c = false;
    for (var a = 0, b = pts.length - 1; a < pts.length; b = a++)
      if ((pts[a][1] > y) !== (pts[b][1] > y) && x < (pts[b][0] - pts[a][0]) * (y - pts[a][1]) / (pts[b][1] - pts[a][1]) + pts[a][0]) c = !c;
    return c;
  };
  for (var y = minY; y <= maxY; y++)
    for (var x = minX; x <= maxX; x++) {
      if (!inPoly(x + 0.5, y + 0.5)) continue;
      var up = inPoly(x + 0.5, y - 0.5), left = inPoly(x - 0.5, y + 0.5), down = inPoly(x + 0.5, y + 1.5), right = inPoly(x + 1.5, y + 0.5);
      img.set(x, y, (!down || !right) ? 'grey_dark' : (!up || !left) ? 'cream' : 'silver');
    }
  for (y = minY; y <= maxY + 1; y++) // its shadow on the pavement below-right
    for (x = minX; x <= maxX + 1; x++)
      if (!inPoly(x + 0.5, y + 0.5) && inPoly(x - 0.5, y - 0.5) && !img.get(x, y)) img.set(x, y, 'grey_dark');
}
function root(img, pts, r) {
  for (var s = 0; s + 1 < pts.length; s++) {
    var a = pts[s], b = pts[s + 1], n = Math.max(Math.abs(b[0] - a[0]), Math.abs(b[1] - a[1]), 1);
    for (var i = 0; i <= n; i++) {
      var k = i / n, x = Math.round(a[0] + (b[0] - a[0]) * k), y = Math.round(a[1] + (b[1] - a[1]) * k);
      var thick = s < 2;
      img.set(x, y, 'tan'); img.set(x + 1, y + 1, 'brown');
      if (thick) { img.set(x + 1, y, 'wood'); img.set(x, y + 1, 'wood'); img.set(x - 1, y, 'brown'); }
    }
  }
}

function drawPitHeaved() {
  var img = new Img(32, 32), r = rng(77);
  // Edging stones round the pit, some knocked out of line.
  for (var i = 5; i <= 26; i++) [[i, 5], [i, 26], [5, i], [26, i]].forEach(function (p) { img.set(p[0], p[1], OUTLINE); });
  for (i = 6; i <= 25; i++) [[i, 6], [i, 25], [6, i], [25, i]].forEach(function (p) { img.set(p[0], p[1], (p[0] + p[1]) % 4 === 0 ? 'slate' : 'grey_dark'); });
  soil(img, 7, 7, 24, 24, r);
  img.set(6, 15, 'grey'); img.set(6, 16, OUTLINE); img.set(25, 10, 'grey'); // a stone knocked loose
  // Roots out of the trunk base, over the edging and under the slabs.
  root(img, [[15, 15], [11, 12], [6, 9], [2, 6]], r);
  root(img, [[17, 16], [22, 19], [27, 22], [30, 27]], r);
  root(img, [[16, 17], [14, 22], [13, 27]], r);
  root(img, [[17, 14], [21, 10], [24, 5]], r);
  // Slabs lifted and cracked where the roots run.
  heavedSlab(img, [[0, 2], [6, 0], [8, 5], [3, 8]]);
  heavedSlab(img, [[26, 20], [31, 21], [31, 29], [27, 26]]);
  heavedSlab(img, [[10, 27], [16, 26], [17, 31], [9, 31]]);
  crack(img, 25, 4, 1, -1, 6, r); crack(img, 4, 26, -1, 1, 6, r); crack(img, 26, 12, 1, 0, 6, r); crack(img, 12, 4, 0, -1, 4, r);
  // A few fallen leaves on the soil.
  [[10, 19, 'khaki'], [20, 11, 'green'], [12, 10, 'olive'], [21, 21, 'khaki']].forEach(function (l) { img.set(l[0], l[1], l[2]); });
  return img;
}

function drawPitGrate() {
  var img = new Img(32, 32), r = rng(91), x, y;
  for (y = 4; y <= 27; y++)
    for (x = 4; x <= 27; x++) {
      var ring = Math.max(Math.abs(x - 15.5), Math.abs(y - 15.5)); // square rings out from the centre
      var c = 'slate';
      if (ring > 11) c = OUTLINE;
      else if (ring > 10) c = 'grey';
      else if (ring < 4) c = null;
      else if (Math.floor(ring) % 2 === 0 && (x + y) % 5 !== 0) c = OUTLINE; // the slots, with ribs across
      else if (x + y < 30) c = 'grey_dark';
      img.set(x, y, c);
    }
  soil(img, 12, 12, 19, 19, r);
  img.set(13, 13, 'khaki'); img.set(18, 17, 'green');
  // The roots have still lifted one corner and cracked the slabs.
  heavedSlab(img, [[26, 0], [31, 0], [31, 5], [28, 4]]);
  crack(img, 28, 26, 1, 1, 5, r); crack(img, 3, 10, -1, 0, 4, r); crack(img, 18, 28, 0, 1, 4, r);
  return img;
}

// ---- writing --------------------------------------------------------------------------------
function outputs() {
  var list = [];
  for (var name in TREES) list.push({ path: OUT + 'tree_' + name + '.png', make: (function (n) { return function () { return drawTree(TREES[n]); }; })(name), w: TREES[name].w, h: TREES[name].h });
  list.push({ path: OUT + 'pit_heaved.png', make: drawPitHeaved, w: 32, h: 32 });
  list.push({ path: OUT + 'pit_grate.png', make: drawPitGrate, w: 32, h: 32 });
  return list;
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
var PV_W = 300, PV_H = 200, PV_SCALE = 3;
function listBlanks() {
  outputs().forEach(function (o) { console.log('BLANK ' + o.w + ' ' + o.h + ' ' + o.path); });
  if (PREVIEW) console.log('BLANK ' + PV_W * PV_SCALE + ' ' + PV_H * PV_SCALE + ' ' + PREVIEW + 'trees_preview.png');
}
function drawAll() {
  var made = {};
  outputs().forEach(function (o) { var img = o.make(); made[o.path] = img; writePng(o.path, o.w, o.h, img.toData(1)); });
  console.log('wrote ' + Object.keys(made).length + ' images');
  if (PREVIEW) drawPreview(made);
}

// ---- preview: the trees on a pavement, seen from the game camera ------------------------------
// Ground (u along the street, v across, metres) -> screen pixels for the iso camera: yaw 45°,
// looking down 30°, 16 px/m.
function drawPreview(made) {
  var S = PV_SCALE, pv = new Img(PV_W, PV_H), PX = 16, c45 = Math.SQRT1_2;
  var groundY = 150;
  var toScreen = function (u, v, ox) { return [ox + (u - v) * c45 * PX, groundY + (u + v) * c45 * 0.5 * PX]; };
  // Pavement slabs (1.25 x 1 m, 1 px grout) under the whole strip.
  for (var y = 0; y < PV_H; y++)
    for (var x = 0; x < PV_W; x++) {
      // invert the projection around ox = 150
      var a = (x - 150) / (c45 * PX), b = (y - groundY) / (c45 * 0.5 * PX);
      var u = (a + b) / 2, v = (b - a) / 2;
      var su = ((u % 1.25) + 1.25) % 1.25, sv = ((v % 1) + 1) % 1;
      pv.set(x, y, (su < 0.0625 || sv < 0.0625) ? 'grey' : ((Math.floor(u / 1.25) * 3 + Math.floor(v)) % 7 === 0 ? 'cream' : 'silver'));
    }
  var trees = ['young', 'plane', 'linden', 'guarded'], pits = ['pit_heaved', 'pit_grate', 'pit_heaved', 'pit_grate'];
  var spots = [[-7, 0], [-2.5, 0], [2, 0], [6.5, 0]]; // a row along the kerb, 4.5 m apart
  spots.forEach(function (sp, i) {
    var tile = made[OUT + pits[i] + '.png'];
    // the pit, projected onto the ground at this spot
    for (var ty = 0; ty < 32; ty++)
      for (var tx = 0; tx < 32; tx++) {
        var c = tile.get(tx, ty);
        if (!c) continue;
        for (var sy = 0; sy < 2; sy++) for (var sx = 0; sx < 2; sx++) {
          var p = toScreen(sp[0] + (tx + sx * 0.5 - 16) / PX, sp[1] + (ty + sy * 0.5 - 16) / PX, 150);
          pv.set(p[0], p[1], c);
        }
      }
  });
  // trees, back to front, trunk base on the spot
  spots.map(function (sp, i) { return { sp: sp, i: i }; }).sort(function (p, q) { return (p.sp[0] + p.sp[1]) - (q.sp[0] + q.sp[1]); })
    .forEach(function (o) {
      var t = made[OUT + 'tree_' + trees[o.i] + '.png'], base = toScreen(o.sp[0], o.sp[1], 150);
      for (var ty = 0; ty < t.h; ty++)
        for (var tx = 0; tx < t.w; tx++) {
          var c = t.get(tx, ty);
          if (c) pv.set(base[0] - t.w / 2 + tx, base[1] - t.h + 1 + ty, c);
        }
    });
  writePng(PREVIEW + 'trees_preview.png', PV_W * S, PV_H * S, pv.toData(S));
  console.log('wrote preview');
}
