// Draws the paper dialogue UI: the index card people speak on, the torn scrap Todd thinks on, the
// photo mount for portraits, and the small marks; the to-do list, the evidence tag and the prompt
// labels; the case folder of the pause menu; the slip that says where the story goes next; the stick
// for touch screens (the other touch buttons are notes: objective/list.png); the opening screen's desk,
// folder and big lettering. All 1x, like the rest of
// the UI. The ruled lines, the lamplight and the light on the picked answer are
// drawn by assets/materials/ui_paper.gdshader.
// Run: tools/libresprite/run_pixel_script.sh draw_paper_ui.js [preview_folder]

var PREVIEW_NAME = 'paper_ui_preview';
var PREVIEW_BG = 'black';

// Paper shades, mixed from the palette.
function mixed(name, a, b, t) {
  var p = rgb(a), q = rgb(b), hex = '';
  for (var i = 0; i < 3; i++) hex += ('0' + Math.round(p[i] * (1 - t) + q[i] * t).toString(16)).slice(-2);
  PAL[name] = hex;
}
function mixPaper() {
  PAL.night = '0c0c10';
  mixed('page', 'cream', 'silver', 0.08);
  mixed('scrap_base', 'cream', 'silver', 0.5); mixed('scrap', 'scrap_base', 'navy', 0.05);
  ['page', 'scrap'].forEach(function (p) {
    mixed(p + '_lit', p, 'grey', 0.22); mixed(p + '_torn', p, 'grey', 0.45);
    mixed(p + '_fibre', p, 'grey', 0.06); mixed(p + '_fibre_dark', p, 'night', 0.05);
  });
  mixed('fold', 'page', 'grey', 0.3); mixed('fold_edge', 'page', 'night', 0.5);
  mixed('dusk_a', 'navy', 'black', 0.55); mixed('dusk_b', 'navy', 'plum_dark', 0.4); mixed('dusk_c', 'plum_deep', 'plum', 0.25);
  mixed('dusk_d', 'plum', 'red', 0.28); mixed('dusk_e', 'wood', 'red', 0.35);
  mixed('tag', 'tan', 'brown', 0.28); mixed('tag_pale', 'tag', 'sand', 0.3); mixed('tag_dark', 'tag', 'brown', 0.4);
  mixed('tag_lit', 'tag', 'sand', 0.5); mixed('eyelet', 'red', 'brown', 0.4);
  mixed('folder', 'brown', 'black', 0.5); mixed('folder_lit', 'folder', 'tan', 0.35);
  mixed('wood_a', 'brown', 'plum_deep', 0.5); mixed('wood_b', 'brown', 'night', 0.36); mixed('wood_grain', 'brown', 'night', 0.5);
  mixed('wood_gap', 'brown', 'night', 0.86); mixed('folder_dark', 'folder', 'black', 0.3);
  mixed('rubber', 'blush', 'red', 0.4); mixed('rubber_dark', 'red', 'black', 0.3);
  mixed('pencil_lit', 'butter', 'tan', 0.55); mixed('pencil_mid', 'tan', 'brown', 0.2); mixed('pencil_dark', 'brown', 'tan', 0.3);
  mixed('page_shade', 'page', 'night', 0.1); mixed('mark', 'red', 'black', 0.2);
  mixed('mount', 'black', 'night', 0.35); mixed('mount_lit', 'black', 'grey', 0.3);
}
var BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]];

// A sheet of paper with a dark outline. The middle (between the nine-slice margins) repeats, so the
// fibres stay inside it.
function sheetOfPaper(img, paper, seed, m) {
  var r = rng(seed), w = img.w, h = img.h;
  img.rect(1, 1, w - 2, h - 2, paper);
  img.frame(0, 0, w, h, 'night');
  [[0, 0], [w - 1, 0], [0, h - 1], [w - 1, h - 1]].forEach(function (c) { img.set(c[0], c[1], null); });
  var iw = w - m.left - m.right, ih = h - m.top - m.bottom;
  for (var q = 0; q < iw * ih / 420; q++) {
    var n = 2 + Math.floor(r() * 4), x = m.left + Math.floor(r() * (iw - n)), y = m.top + Math.floor(r() * (ih - 1));
    var c = r() < 0.6 ? paper + '_fibre' : paper + '_fibre_dark';
    for (var z = 0; z < n; z++) img.set(x + z, y + (z > 2 && q % 3 === 0 ? 1 : 0), c);
  }
}

// ---- the big lettering: a slab serif, worked out for any height so it's never scaled. Has the
// letters of CASEFILES and DULLSVILLE. glyph() gives rows of 0 and 1.
function glyph(ch, h) {
  var T = Math.round(h * 0.2), B = Math.round(h * 0.155), s = Math.max(1, Math.round(h * 0.075));   // stem, bar, serif
  var q = Math.max(2, Math.round(h * 0.12)), cut = Math.round(h * 0.17), ic = Math.round(h * 0.09);
  var w = Math.round({ D: 0.74, U: 0.8, L: 0.66, S: 0.64, V: 0.84, I: 0.2 + s * 2 / h, E: 0.68, C: 0.7, A: 0.86, F: 0.66 }[ch] * h);
  var g = [], x, y;
  for (y = 0; y < h; y++) { g.push([]); for (x = 0; x < w; x++) g[y].push(0); }
  function R(x0, y0, a, b, v) {
    for (var j = Math.max(0, y0); j < Math.min(h, y0 + b); j++)
      for (var i = Math.max(0, x0); i < Math.min(w, x0 + a); i++) g[j][i] = v === undefined ? 1 : v;
  }
  // Inside a box (left, top, right, bottom) with some corners cut: a b above, c d below.
  function ins(x, y, b, corners, k) {
    var l = x - b[0], r = b[2] - 1 - x, t = y - b[1], d = b[3] - 1 - y;
    if (l < 0 || r < 0 || t < 0 || d < 0) return false;
    return [['a', l + t], ['b', r + t], ['c', l + d], ['d', r + d]].every(function (c) { return corners.indexOf(c[0]) < 0 || c[1] >= k; });
  }
  function ring(o, n, corners) {
    for (var y = 0; y < h; y++) for (var x = 0; x < w; x++) if (ins(x, y, o, corners, cut) && !ins(x, y, n, corners, ic)) g[y][x] = 1;
  }
  function foot(x, y) { R(x, y, T + s * 2, q); }
  var end = Math.max(2, Math.round(T * 0.62)), arm = Math.round(h * 0.3), m;
  if (ch === 'I') { R(s, 0, T, h); foot(0, 0); foot(0, h - q); }
  if (ch === 'L') { R(s, 0, T, h); foot(0, 0); R(0, h - B, w, B); R(w - end, h - arm, end, arm); }
  if (ch === 'E' || ch === 'F') {
    R(s, 0, T, h); R(0, 0, w, B); R(w - end, 0, end, arm);
    m = Math.round(h * 0.5 - B * 0.45); var b9 = Math.round(B * 0.9), mw = Math.round(w * 0.72), up = Math.round(h * 0.07);
    R(s, m, mw - s, b9); R(mw - end + 1, m - up, end - 1, b9 + up * 2);
    if (ch === 'E') { R(0, h - B, w, B); R(w - end, h - arm, end, arm); } else foot(0, h - q);
  }
  if (ch === 'D') { ring([s, 0, w, h], [s + T, B, w - T, h - B], 'bd'); R(0, 0, s + T, q); R(0, h - q, s + T, q); }
  if (ch === 'U') { ring([s, -9, w - s, h], [s + T, -9, w - s - T, h - B], 'cd'); foot(0, 0); foot(w - T - s * 2, 0); }
  if (ch === 'C') { ring([0, 0, w, h], [T, B, w - T, h - B], 'abcd'); R(T, Math.round(h * 0.36), w, Math.round(h * 0.3), 0); }
  if (ch === 'S') {
    m = h >> 1; var b = B >> 1, t = Math.round(T * 0.95), tip = B + Math.max(1, Math.round(h * 0.07));
    for (y = 0; y < h; y++)
      for (x = 0; x < w; x++) {
        if (ins(x, y, [0, 0, w, m + B - b], 'abc', cut) && !ins(x, y, [t, B, w - t, m - b], 'abc', ic) && !(x >= t && y >= tip && y < m - b)) g[y][x] = 1;
        if (ins(x, y, [0, m - b, w, h], 'bcd', cut) && !ins(x, y, [t, m + B - b, w - t, h - B], 'bcd', ic) && !(x < w - t && y < h - tip && y >= m + B - b)) g[y][x] = 1;
      }
  }
  if (ch === 'V' || ch === 'A') {
    var k = Math.round(T * 1.12), slope = function (v) { return Math.round(s + (v / (h - 1)) * (w / 2 - T * 0.56 - s)); };
    for (y = 0; y < h; y++) { x = slope(ch === 'V' ? y : h - 1 - y); R(x, y, k, 1); R(w - x - k, y, k, 1); }
    foot(0, ch === 'V' ? 0 : h - q); foot(w - T - s * 2, ch === 'V' ? 0 : h - q);
    if (ch === 'A') for (y = Math.round(h * 0.58), m = y + Math.round(B * 0.8); y < m; y++) { x = slope(h - 1 - y); R(x, y, w - x * 2, 1); }
  }
  return g;
}
function letterGap(h) { return Math.max(1, Math.round(h * 0.065)); }
function lettersWidth(word, h) {
  var w = -letterGap(h);
  for (var i = 0; i < word.length; i++) w += glyph(word.charAt(i), h)[0].length + letterGap(h);
  return w;
}
// plot(x, y) is called for every pixel of the word.
function letters(word, h, plot) {
  for (var n = 0, x = 0; n < word.length; n++) {
    var g = glyph(word.charAt(n), h);
    for (var j = 0; j < h; j++) for (var i = 0; i < g[j].length; i++) if (g[j][i]) plot(x + i, j);
    x += g[0].length + letterGap(h);
  }
}
// Smooth blotches, 0 to 1.
function blotches(seed, cell) {
  var r = rng(seed), seen = {};
  function at(i, j) { var k = i + ',' + j; if (seen[k] === undefined) seen[k] = r(); return seen[k]; }
  return function (x, y) {
    var a = Math.floor(x / cell), b = Math.floor(y / cell), u = x / cell - a, v = y / cell - b;
    return (at(a, b) * (1 - u) + at(a + 1, b) * u) * (1 - v) + (at(a, b + 1) * (1 - u) + at(a + 1, b + 1) * u) * v;
  };
}

function registerOutputs() {
  mixPaper();
  // Speech: an index card with its corner turned down. Nine-slice: left 4, right 16, top 16, bottom 4.
  out('assets/ui/dialogue/card.png', 116, 84, function (img) {
    var r = rng(3), w = img.w;
    sheetOfPaper(img, 'page', 3, { left: 4, right: 16, top: 16, bottom: 4 });
    for (var x = 2; x < w - 2; x++) if (r() < 0.8) img.set(x, 1, 'page_lit');
    var ear = 13;
    for (var j = 0; j <= ear; j++)
      for (var i = 0; i <= ear; i++) {
        var edge = i === 0 || j === ear;
        img.set(w - 1 - ear + i, j, i > j ? null : i === j ? 'night' : edge ? 'fold_edge' : 'fold');
      }
  });
  // Thoughts: a scrap torn along the top. Nine-slice: left 4, right 4, top 8, bottom 4.
  out('assets/ui/dialogue/scrap.png', 104, 76, function (img) {
    var r = rng(11), depth = [0, 1, 1, 2, 1, 0, 1, 2, 3, 2, 1, 1];
    sheetOfPaper(img, 'scrap', 11, { left: 4, right: 4, top: 8, bottom: 4 });
    for (var x = 0; x < img.w; x++) {
      var d = 1 + depth[(x + Math.floor(r() * 3)) % 12];
      for (var y = 0; y < d; y++) img.set(x, y, null);
      img.set(x, d - 1, 'night');
      if (x > 0 && x < img.w - 1) { img.set(x, d, 'scrap_torn'); if (r() < 0.5) img.set(x, d + 1, 'scrap_lit'); }
    }
  });
  // A photo print with a dusk sky in it; the 64x64 portrait goes over the sky at (4, 4).
  out('assets/ui/dialogue/photo.png', 72, 78, function (img) {
    var sky = ['dusk_a', 'dusk_b', 'dusk_c', 'dusk_d', 'dusk_e'];
    img.rect(0, 0, 72, 78, 'white'); img.frame(0, 0, 72, 78, 'night');
    img.rect(1, 76, 70, 1, 'silver'); img.rect(70, 1, 1, 76, 'silver');
    for (var y = 0; y < 64; y++)
      for (var x = 0; x < 64; x++) {
        var v = Math.pow(y / 63, 1.25) * 4, k = Math.min(3, Math.floor(v));
        img.set(4 + x, 4 + y, (v - k) * 16 > BAYER[y & 3][x & 3] + 0.5 ? sky[k + 1] : sky[k]);
      }
  });
  // The album corners that hold it, drawn over the portrait: put at (-2, -2) from the photo.
  out('assets/ui/dialogue/photo_corners.png', 76, 82, function (img) {
    for (var k = 0; k < 11; k++) {
      img.rect(0, k, 11 - k, 1, 'mount'); img.rect(65 + k, k, 11 - k, 1, 'mount');
      img.rect(0, 81 - k, 11 - k, 1, 'mount'); img.rect(65 + k, 81 - k, 11 - k, 1, 'mount');
      img.set(10 - k, k, 'mount_lit'); img.set(65 + k, k, 'mount_lit');
      img.set(10 - k, 81 - k, 'mount_lit'); img.set(65 + k, 81 - k, 'mount_lit');
    }
  });
  // White shapes, tinted in the game: the ring a cup left, "press to continue", the choice pointer.
  out('assets/ui/dialogue/cup_ring.png', 35, 35, function (img) {
    var r = rng(7);
    for (var y = -17; y <= 17; y++)
      for (var x = -17; x <= 17; x++) {
        var d = Math.sqrt(x * x + y * y);
        if (d <= 17 && d > 15.1 && Math.abs(Math.atan2(y, x) + 1.9) > 0.55 && r() < 0.88) img.set(x + 17, y + 17, 'white');
      }
  });
  out('assets/ui/dialogue/next_mark.png', 7, 4, function (img) { img.stamp(['#######', '.#####.', '..###..', '...#...'], 0, 0, { '#': 'white' }); });
  out('assets/ui/dialogue/pick_mark.png', 4, 7, function (img) { img.stamp(['#...', '##..', '###.', '####', '###.', '##..', '#...'], 0, 0, { '#': 'white' }); });
  // The to-do list: a page torn off along the bottom. Nine-slice: left 4, top 4, right 4, bottom 8.
  out('assets/ui/objective/list.png', 104, 60, function (img) {
    var r = rng(5), depth = [0, 1, 2, 1, 1, 2, 3, 2, 1, 0, 1, 1], h = img.h;
    sheetOfPaper(img, 'page', 5, { left: 4, right: 4, top: 4, bottom: 8 });
    for (var x = 0; x < img.w; x++) {
      if (x > 1 && x < img.w - 2 && r() < 0.8) img.set(x, 1, 'page_lit');
      var d = depth[(x + Math.floor(r() * 3)) % 12];
      for (var y = 0; y < d; y++) img.set(x, h - 1 - y, null);
      img.set(x, h - 1 - d, 'night');
      if (x > 0 && x < img.w - 1) img.set(x, h - 2 - d, 'page_torn');
    }
  });
  // Its tick boxes and ticks: white, tinted in the game. The tick goes at (1, -1) from its box.
  out('assets/ui/objective/tick_box.png', 8, 8, function (img) { img.frame(0, 0, 8, 8, 'white'); });
  out('assets/ui/objective/tick.png', 8, 8, function (img) {
    img.stamp(['.......#', '......#.', '......#.', '.....#..', '....#...', '#...#...', '.#.#....', '..#.....'], 0, 0, { '#': 'white' });
  });
  // The evidence tag: brown card with its corners cut and a string through the eyelet. The tag itself
  // starts at x 17, after the string. Nine-slice: left 37, right 4 (always 24 tall).
  out('assets/ui/objective/evidence_tag.png', 89, 24, function (img) {
    var r = rng(9), x0 = 17, h = 24, w = img.w - x0;
    for (var y = 0; y < h; y++) {
      var cut = Math.max(0, 6 - y, 6 - (h - 1 - y));
      for (var x = cut; x < w; x++) {
        var n = r(), edge = y === 0 || y === h - 1 || x === w - 1 || x === cut;
        img.set(x0 + x, y, edge ? 'night' : n < 0.03 ? 'tag_pale' : n > 0.98 ? 'tag_dark' : y === 1 ? 'tag_lit' : 'tag');
      }
    }
    img.stamp(['..###..', '.#####.', '##ooo##', '##ooo##', '##ooo##', '.#####.', '..###..'], x0 + 9, 8, { '#': 'eyelet', 'o': 'night' });
    img.stamp(['.........###..................', '......###...####..............', '...###..........####..........', '###.................####......', '........................####..', '............................##'], 0, 4, { '#': 'cream' });
  });
  // Prompts: a small label, and the dark key cap on it. Nine-slices: margins 3 and 2.
  out('assets/ui/prompts/label.png', 16, 17, function (img) {
    img.rect(1, 1, 14, 15, 'page'); img.frame(0, 0, 16, 17, 'night'); img.rect(1, 1, 14, 1, 'page_torn');
    [[0, 0], [15, 0], [0, 16], [15, 16]].forEach(function (c) { img.set(c[0], c[1], null); });
  });
  out('assets/ui/prompts/key_cap.png', 9, 11, function (img) {
    img.rect(0, 0, 9, 11, 'black');
    [[0, 0], [8, 0], [0, 10], [8, 10]].forEach(function (c) { img.set(c[0], c[1], null); });
  });
  // The pause menu's case folder, with its tab. The tab is 13 tall, at x 10 to 94.
  // Nine-slice: left 98, top 18, right 6, bottom 6.
  out('assets/ui/pause/folder.png', 120, 40, function (img) {
    var w = img.w, h = img.h, tab = 13;
    img.rect(10, 0, 84, 16, 'folder'); img.frame(10, 0, 84, 16, 'night'); img.rect(11, 1, 82, 1, 'folder_lit');
    img.rect(0, tab, w, h - tab, 'folder'); img.frame(0, tab, w, h - tab, 'night');
    img.rect(1, tab + 1, w - 2, 1, 'folder_lit');
    img.rect(11, tab, 82, 2, 'folder');   // the tab and the folder are one piece
  });
  // Between scenes: a slip torn along the top and bottom. Nine-slice: left 4, top 8, right 4, bottom 8.
  out('assets/ui/story/slip.png', 104, 34, function (img) {
    var r = rng(31), h = img.h;
    var top = [0, 1, 1, 2, 1, 0, 1, 2, 3, 2, 1, 1], bottom = [0, 1, 2, 1, 1, 2, 3, 2, 1, 0, 1, 1];
    sheetOfPaper(img, 'page', 31, { left: 4, right: 4, top: 8, bottom: 8 });
    for (var x = 0; x < img.w; x++) {
      var a = 1 + top[(x + Math.floor(r() * 3)) % 12], b = bottom[(x + Math.floor(r() * 3)) % 12];
      for (var y = 0; y < a; y++) img.set(x, y, null);
      for (var z = 0; z < b; z++) img.set(x, h - 1 - z, null);
      img.set(x, a - 1, 'night'); img.set(x, h - 1 - b, 'night');
      if (x > 0 && x < img.w - 1) {
        img.set(x, a, 'page_torn'); img.set(x, h - 2 - b, 'page_torn');
        if (r() < 0.5) img.set(x, a + 1, 'page_lit');
      }
    }
  });
  // The stick on touch screens: the ring a cup left and the dark inside it (both white, tinted in the
  // game), with a disc of paper cut out by hand for the knob.
  out('assets/ui/touch/stick_ring.png', 60, 60, function (img) {
    var r = rng(7);
    for (var y = 0; y < 60; y++)
      for (var x = 0; x < 60; x++) {
        var d = Math.sqrt((x - 29.5) * (x - 29.5) + (y - 29.5) * (y - 29.5));
        if (d <= 29.7 && d > 27.6 && r() < 0.94) img.set(x, y, 'white');
        else if (d <= 26.6 && d > 25.6 && r() < 0.3) img.set(x, y, 'white');
      }
  });
  out('assets/ui/touch/stick_well.png', 60, 60, function (img) { img.disc(29.5, 29.5, 28, 'white'); });
  out('assets/ui/touch/stick_knob.png', 28, 28, function (img) {
    var r = rng(21), cut = [], c = 13.5;
    for (var i = 0; i < 24; i++) cut.push(r() * 1.3);
    for (var y = 0; y < 28; y++)
      for (var x = 0; x < 28; x++) {
        var a = (Math.atan2(y - c, x - c) / Math.PI / 2 + 1) * 24, k = Math.floor(a), t = a - k;
        var edge = 14 - (cut[k % 24] * (1 - t) + cut[(k + 1) % 24] * t), d = Math.sqrt((x - c) * (x - c) + (y - c) * (y - c));
        if (d > edge) continue;
        var shade = ((x - c) * 0.5 + (y - c) * 0.85) / 14, n = r();
        img.set(x, y, d > edge - 1 ? 'night' : d > edge - 2 && y < c ? 'page_torn'
          : (shade - 0.25) * 1.5 > BAYER[y & 3][x & 3] / 16 ? 'page_shade' : n < 0.04 ? 'page_fibre' : 'page');
      }
    img.rect(12, 12, 4, 4, 'mark'); [[12, 12], [15, 12], [12, 15], [15, 15]].forEach(function (p) { img.set(p[0], p[1], 'page'); });
  });
  // Rewind on the CCTV's notes: white, tinted; flipped for fast-forward.
  out('assets/ui/touch/rewind.png', 8, 7, function (img) {
    img.stamp(['...#...#', '..##..##', '.###.###', '########', '.###.###', '..##..##', '...#...#'], 0, 0, { '#': 'white' });
  });
  // ---- the opening screen (scripts/ui/title_screen.gd) ----
  // The desk: three planks that repeat both ways. ui_lamplight.gdshader puts it in the dark.
  out('assets/ui/title/desk.png', 384, 174, function (img) {
    var turn = Math.PI * 2 / img.w;
    for (var y = 0; y < img.h; y++)
      for (var x = 0; x < img.w; x++) {
        var p = Math.floor(y / 58), sway = Math.sin(turn * x * (p === 1 ? 1 : 2) + p * 5) * 3 + Math.sin(turn * x * 3 + y * 0.12 + p) * 1.6;
        var grain = Math.sin(y * 1.15 + sway) > 0.55;
        img.set(x, y, y % 58 === 0 ? 'wood_gap' : grain ? 'wood_grain' : p === 1 ? 'wood_a' : 'wood_b');
      }
  });
  // The front of the folder. Nine-slice margins 4.
  out('assets/ui/title/cover.png', 104, 72, function (img) {
    var r = rng(2), w = img.w, h = img.h;
    img.rect(0, 0, w, h, 'folder');
    for (var y = 4; y < h - 4; y++) for (var x = 4; x < w - 4; x++) if (r() < 0.03) img.set(x, y, 'folder_dark');
    img.rect(1, 1, w - 2, 1, 'folder_lit'); img.rect(1, 1, 1, h - 2, 'folder_lit'); img.frame(0, 0, w, h, 'night');
  });
  // The name, white, tinted in the game: big for the label on the folder, small and large for the page.
  [['casefiles', 'CASEFILES', 30], ['casefiles_page', 'CASEFILES', 20], ['dullsville_page', 'DULLSVILLE', 26]].forEach(function (t) {
    out('assets/ui/title/' + t[0] + '.png', lettersWidth(t[1], t[2]), t[2], function (img) {
      letters(t[1], t[2], function (x, y) { img.set(x, y, 'white'); });
    });
  });
  // DULLSVILLE as a rubber stamp, put down a little crooked. White, tinted.
  (function () {
    var h = 26, w = lettersWidth('DULLSVILLE', h), tilt = 26, rise = Math.floor((w + 20) / tilt);
    out('assets/ui/title/dullsville_stamp.png', w + 20, h + 18 + rise, function (img) {
      var worn = blotches(31, 5), r = rng(32);
      function ink(x, y) {
        var v = worn(x, y);
        if (v > 0.9 || r() < 0.04 + Math.max(0, v - 0.6) * 0.5) return;
        img.set(x, y + rise - Math.floor(x / tilt), 'white');
      }
      letters('DULLSVILLE', h, function (x, y) { ink(x + 10, y + 9); });
      for (var x = 0; x < w + 20; x++) [0, 1, h + 16, h + 17].forEach(function (y) { ink(x, y); });
      for (var y = 2; y < h + 16; y++) [0, 1, w + 18, w + 19].forEach(function (x) { ink(x, y); });
    });
  })();
  // A paper clip, and a pencil lying on the desk.
  out('assets/ui/title/clip.png', 10, 19, function (img) {
    var wire = ['..#####..', '.#.....#.', '#..###..#', '#.#...#.#', '#.#...#.#', '#.#...#.#', '#.#...#.#', '#.#...#.#', '#.#...#.#', '#.#...#.#',
      '#.#...#.#', '#.#...#..', '#.#...#..', '#..#.#...', '#...#....', '.#.......', '..##.....'];
    img.stamp(wire, 1, 2, { '#': 'night' }); img.stamp(wire, 0, 0, { '#': 'silver' });
  });
  out('assets/ui/title/pencil.png', 84, 18, function (img) {
    var end = ['night', 'rubber', 'red', 'rubber_dark', 'night'], band = ['night', 'silver', 'grey', 'grey_dark', 'night'];
    var body = ['night', 'pencil_lit', 'pencil_mid', 'pencil_dark', 'night'];
    for (var x = 0; x < 84; x++) {
      var y = Math.floor(x / 6.5), side = x < 8 ? end : x < 12 ? band : x < 75 ? body : null, t = Math.floor((x - 75) / 3.2);
      for (var j = 0; j < 5; j++)
        if (side) img.set(x, y + j, side[j]);
        else if (j >= t && j < 5 - t) img.set(x, y + j, x > 81 || j === t || j === 4 - t ? 'night' : 'sand');
    }
  });
}
