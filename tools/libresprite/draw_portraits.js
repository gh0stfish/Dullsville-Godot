// Draws the conversation portraits of the people Todd talks to: the rookie and the refund lady.
//
// Output (assets/characters/portraits/), 64x64, see-through behind, in the style of Todd's
// (draw_todd.js): <speaker>_<mood>.png, moods normal, angry, tired, surprised. The name before the
// mood is the speaker's name in the dialogue files; story_director.gd finds them by it.
// They match the little figures in the shop: hair, skin, clothes (store.tscn, Rookie and lady_look).
//
// To run: tools/libresprite/run_pixel_script.sh draw_portraits.js [preview_folder]

var P_DIR = 'assets/characters/portraits/';

// Colours these need on top of the shared palette (hex, like PAL in pixel_common.js).
var FACES = {
  p_line: '1b1418', p_eye: '140f12', p_white: 'e8dfcf',
  // the rookie: Todd's skin, dark brown crop, the shop's red polo with a cream collar
  r_skin: 'd8a27c', r_shade: 'b37a57', r_deep: '8e5a3e', r_lip: '9c5a48', r_mouth: '5a2c2a',
  r_hair: '3a281e', r_dark: '291b15', r_light: '55402f', r_brow: '33231a',
  r_red: 'b45252', r_red_shade: '8c3a3e', r_red_dark: '642a30', r_collar: 'f2f0e5', r_collar_shade: 'b8b5b9',
  // the refund lady: warmer brown skin, brown bob, purple coat over cream, brown bag strap
  l_skin: 'ba805a', l_shade: '955f42', l_deep: '70442f', l_lip: '8e3438', l_mouth: '4a1a1e',
  l_hair: '634229', l_dark: '472c1c', l_light: '86684a', l_brow: '3b2418', l_lid: '7e5560',
  l_coat: '60406e', l_coat_shade: '46305a', l_coat_dark: '2f2142', l_coat_light: '7d5a88',
  l_top: 'e2d6be', l_top_shade: 'b8aa90', l_strap: '70402a', l_strap_dark: '4a2a1c'
};

// Draws on both halves at once.
function Face(img) { this.img = img; }
Face.prototype.dot = function (x, y, c) { this.img.set(x, y, c); this.img.set(63 - x, y, c); };
Face.prototype.run = function (x0, x1, y, c) { for (var x = x0; x <= x1; x++) this.dot(x, y, c); };
// Letters to colours, from x on; '.' leaves what's there.
Face.prototype.row = function (x, y, letters, key) {
  for (var i = 0; i < letters.length; i++) if (letters.charAt(i) !== '.') this.dot(x + i, y, key[letters.charAt(i)]);
};

// ---- the rookie ----------------------------------------------------------------------------
function drawRookie(img, mood) {
  var f = new Face(img), x, y;
  var K = { O: 'p_line', E: 'p_eye', W: 'p_white', S: 'r_skin', s: 'r_shade', n: 'r_deep', l: 'r_lip', m: 'r_mouth', b: 'r_brow' };
  // Neck and polo.
  for (y = 43; y < 53; y++) { f.dot(23, y, 'p_line'); f.run(24, 31, y, y < 46 ? 'r_shade' : 'r_skin'); f.dot(24, y, 'r_shade'); }
  var edge = [15, 13, 11, 10, 8, 7, 6, 5, 4, 3, 3, 2, 2, 2, 2, 2];
  for (y = 48; y < 64; y++) {
    var e = edge[y - 48], v = 25 + (y - 48);           // v: the open neck
    f.dot(e, y, 'p_line'); f.dot(e + 1, y, 'r_red_shade');
    for (x = e + 2; x < 32; x++) if (x < Math.min(v, 30) || y > 53) f.dot(x, y, 'r_red');
    if (y > 56) f.dot(9, y, 'r_red_dark');             // the sleeve
    if (y < 53) {                                      // the collar
      f.run(v - 6, v - 1, y, 'r_collar'); f.dot(v - 1, y, 'r_collar_shade');
      f.dot(v - 7, y, 'p_line'); f.dot(v, y, 'p_line');
    } else if (y === 53) f.run(24, 29, y, 'p_line');
    if (y > 53) { f.dot(30, y, 'r_red_shade'); f.dot(31, y, y % 4 === 0 ? 'r_collar_shade' : 'r_red_dark'); }
  }
  for (x = 24; x < 32; x++) if (x > 24) f.dot(x, 53, x > 29 ? 'r_shade' : 'p_line');
  // The name badge, on one side.
  img.rect(40, 56, 8, 3, 'p_line');
  for (x = 41; x < 47; x++) img.set(x, 57, x % 2 ? 'r_collar' : 'r_collar_shade');
  // Head.
  var side = function (yy) {
    var jaw = { 34: 18, 35: 18, 36: 19, 37: 19, 38: 20, 39: 21, 40: 22, 41: 23, 42: 25, 43: 27 };
    return jaw[yy] || 17;
  };
  for (y = 12; y <= 43; y++) {
    var s0 = side(y);
    f.dot(s0 - 1, y, 'p_line'); f.run(s0, 31, y, 'r_skin'); f.dot(s0, y, 'r_shade');
    if (y > 33) f.dot(s0 + 1, y, 'r_shade');
  }
  f.run(28, 31, 44, 'p_line'); f.dot(27, 44, 'p_line'); f.run(25, 26, 43, 'p_line');
  // Ears.
  f.row(13, 23, '.OO', K);
  ['OssO', 'OsnS', 'OsnS', 'OsnS', 'OssS', 'OssO'].forEach(function (r, i) { f.row(13, 24 + i, r, K); });
  f.row(14, 30, 'OO', K);
  // Hair: short and flat, with a bit that won't lie down.
  var crown = { 4: 23, 5: 19, 6: 17, 7: 16, 8: 15, 9: 14, 10: 14, 11: 14, 12: 14, 13: 14, 14: 14, 15: 14 };
  f.run(23, 31, 3, 'p_line');
  for (y = 4; y <= 15; y++) {
    f.dot(crown[y], y, 'p_line');
    for (x = crown[y] + 1; x < 32; x++) f.dot(x, y, 'r_hair');
  }
  for (y = 4; y <= 15; y++) for (x = crown[y] + 1; x <= 63 - crown[y] - 1; x++) {
    if ((x + y * 2) % 6 === 0) img.set(x, y, 'r_dark');
    else if (y < 9 && (x + y * 2) % 6 === 3 && x > 20 && x < 38) img.set(x, y, 'r_light');
  }
  f.run(20, 22, 4, 'p_line'); f.run(17, 18, 5, 'p_line');
  for (y = 16; y <= 23; y++) { f.dot(14, y, 'p_line'); f.row(15, y, y < 21 ? 'hhd' : 'hd', { h: 'r_hair', d: 'r_dark' }); }
  [[18, 3], [19, 1], [22, 1], [25, 2], [26, 1], [29, 1], [31, 1]].forEach(function (d) { for (var i = 0; i < d[1]; i++) f.dot(d[0], 16 + i, 'r_dark'); });
  img.stamp(['..OOO.', '.OhhO.', 'OhhdO.', 'hhdhO.'], 34, 1, { O: 'p_line', h: 'r_hair', d: 'r_dark' });
  // Nose.
  f.dot(29, 26, 'r_shade'); f.dot(29, 27, 'r_shade'); f.dot(28, 30, 'r_shade');
  f.row(28, 31, 'nsss', K); f.dot(29, 32, 'r_shade');
  // Eyes, brows and mouth.
  var M_ = {
    normal: [[21, 20, '..bbbbb'], [21, 21, 'bbb....'], [21, 24, '.OOOOO.'], [21, 25, 'OWEEEWO'], [21, 26, '.WEEEW.'], [21, 27, '.sssss.'],
             [27, 36, 'mmmmm'], [26, 35, 'l'], [29, 38, 'lll']],
    tired: [[21, 20, '...bbbb'], [21, 21, 'bbbb...'], [21, 24, '.sssss.'], [21, 25, 'OOOOOOO'], [21, 26, '.WEEEW.'], [21, 27, '.nnnnn.'], [21, 28, '..sss..'],
            [27, 36, 'mmmmm'], [26, 37, 'l'], [29, 38, 'lll']],
    angry: [[21, 20, 'bbb....'], [21, 21, '..bbbbb'], [21, 24, '.OOOOO.'], [21, 25, 'OWEEEWO'], [21, 26, '.sEEEs.'],
            [27, 36, 'mmmmm'], [26, 37, 'm'], [29, 38, 'lll'], [30, 21, 's']],
    surprised: [[21, 19, '..bbbb.'], [21, 20, 'bb.....'], [21, 23, '.OOOOO.'], [21, 24, 'OWWWWWO'], [21, 25, 'OWEEEWO'], [21, 26, 'OWEEEWO'], [21, 27, '.OOOOO.'],
                [28, 35, '.mmm'], [28, 36, 'mmmm'], [28, 37, 'mlll'], [28, 38, '.mmm']]
  }[mood];
  M_.forEach(function (r) { f.row(r[0], r[1], r[2], K); });
}

// ---- the refund lady -------------------------------------------------------------------------
function drawLady(img, mood) {
  var f = new Face(img), x, y;
  var K = { O: 'p_line', E: 'p_eye', W: 'p_white', S: 'l_skin', s: 'l_shade', n: 'l_deep', l: 'l_lip', m: 'l_mouth', b: 'l_brow', v: 'l_lid' };
  var hair = function (xx, yy) {
    // Strands follow the bob: straight down the sides, over the top from the parting.
    var bend = yy < 18 ? Math.round((18 - yy) * (18 - yy) / 14) : 0;
    var k = (Math.abs(xx - 27) + (xx < 27 ? bend : bend)) % 5;
    if (k === 0) return 'l_dark';
    if (yy > 6 && yy < 12 && k > 1 && xx > 15 && xx < 38) return 'l_light';
    return 'l_hair';
  };
  // The bob, behind everything.
  var out_ = function (yy) {
    var o = { 3: 22, 4: 20, 5: 18, 6: 16, 7: 15, 8: 14, 9: 13, 10: 12, 11: 12, 40: 11, 41: 12, 42: 14 };
    return o[yy] || 11;
  };
  f.run(24, 31, 2, 'p_line');
  for (y = 3; y <= 42; y++) {
    f.dot(out_(y), y, 'p_line');
    if (y < 7) for (x = out_(y); x < out_(y - 1 < 3 ? 3 : y - 1); x++) f.dot(x, y, 'p_line');
    for (x = out_(y) + 1; x <= 62 - out_(y); x++) img.set(x, y, hair(x, y));
  }
  f.run(14, 21, 43, 'p_line'); f.run(12, 13, 42, 'p_line');
  // Neck.
  for (y = 40; y < 52; y++) { f.dot(24, y, 'p_line'); f.run(25, 31, y, y < 46 ? 'l_shade' : 'l_skin'); f.dot(25, y, 'l_shade'); }
  // Coat, open over a cream top.
  var edge = [15, 13, 11, 10, 8, 7, 6, 5, 4, 3, 3, 2, 2, 2, 2, 2];
  for (y = 48; y < 64; y++) {
    var e = edge[y - 48], inn = 23 + Math.floor((y - 48) * 0.35);   // the lapel's inside edge
    f.dot(e, y, 'p_line'); f.dot(e + 1, y, 'l_coat_shade'); f.run(e + 2, inn, y, 'l_coat');
    f.run(inn - 3, inn - 1, y, 'l_coat_light'); f.dot(inn - 4, y, 'l_coat_dark'); f.dot(inn, y, 'p_line');
    if (y > 50) { f.run(inn + 1, 31, y, 'l_top'); f.dot(inn + 1, y, 'l_top_shade'); }
    if (y > 56) f.dot(9, y, 'l_coat_dark');
  }
  f.run(28, 31, 51, 'l_top_shade'); f.run(24, 27, 49, 'l_top'); f.run(24, 28, 50, 'l_top'); f.dot(24, 48, 'l_top'); f.dot(25, 48, 'l_top');
  f.dot(26, 48, 'p_line'); f.dot(28, 49, 'p_line'); f.run(29, 31, 50, 'p_line'); f.dot(27, 49, 'l_top_shade'); f.dot(28, 50, 'l_top_shade');
  // The notch in the lapels.
  f.row(18, 54, 'dddd', { d: 'l_coat_dark' });
  // Her bag's strap, over one shoulder and across.
  for (y = 48; y < 64; y++) {
    x = 18 + Math.round((y - 48) * 1.3);
    img.set(x - 1, y, 'l_strap_dark'); img.set(x, y, 'l_strap'); img.set(x + 1, y, 'l_strap'); img.set(x + 2, y, 'l_strap_dark');
  }
  // Face, framed by the hair: the parting is a little to one side.
  var side = function (yy) {
    var a = { 13: 27, 14: 24, 15: 22, 16: 21, 17: 20, 36: 20, 37: 21, 38: 21, 39: 22, 40: 23, 41: 25, 42: 27 };
    return a[yy] || 19;
  };
  for (y = 13; y <= 42; y++) {
    var s0 = side(y);
    f.dot(s0 - 1, y, y < 36 ? 'l_dark' : 'p_line'); f.run(s0, 31, y, 'l_skin'); f.dot(s0, y, 'l_shade');
    if (y > 32) f.dot(s0 + 1, y, 'l_shade');
  }
  f.run(27, 31, 12, 'l_dark'); f.run(24, 26, 13, 'l_dark');
  f.run(28, 31, 43, 'p_line'); f.run(25, 27, 43, 'p_line'); f.run(23, 24, 42, 'p_line');
  // Swept across from the parting.
  [[22, 14, 4], [27, 13, 2], [34, 13, 5], [38, 14, 4], [41, 15, 3]].forEach(function (r) { for (var i = 0; i < r[2]; i++) img.set(r[0] + i, r[1], 'l_hair'); });
  // Cheekbones, the lines beside her mouth, nose.
  f.row(20, 31, 'ss', K); f.dot(26, 33, 'l_shade'); f.dot(25, 34, 'l_shade'); f.dot(25, 35, 'l_shade');
  f.dot(29, 25, 'l_shade'); f.dot(29, 26, 'l_shade'); f.dot(29, 27, 'l_shade'); f.dot(28, 30, 'l_shade');
  f.row(28, 31, 'nsss', K);
  var M_ = {
    normal: [[21, 19, '.bbbb..'], [21, 20, 'b...bbb'], [21, 23, '.vvvvv.'], [20, 24, 'OOOOOOOO'], [21, 25, 'OWEEEW.'], [21, 26, '.sEEEs.'],
             [28, 36, 'llll'], [27, 37, 'mmmmm'], [28, 38, 'llll'], [26, 38, 's']],
    tired: [[21, 20, '..bbbb.'], [21, 21, 'bb....b'], [21, 23, '.vvvvv.'], [21, 24, '.vvvvv.'], [20, 25, 'OOOOOOOO'], [21, 26, '.WEEEW.'], [21, 27, '.nnnnn.'],
            [28, 36, 'llll'], [27, 37, 'mmmmm'], [28, 38, 'llll'], [26, 38, 'n']],
    angry: [[21, 19, 'bbb....'], [21, 20, '.bbbb..'], [21, 21, '....bbb'], [21, 23, '.vvvvv.'], [20, 24, 'OOOOOOOO'], [21, 25, 'OWEEEWO'], [21, 26, '.sssss.'],
            [30, 20, 's'], [30, 21, 'n'], [28, 35, 'llll'], [27, 36, 'lmmmm'], [27, 37, 'lWWWW'], [27, 38, 'lmmmm'], [28, 39, 'llll'], [26, 39, 's']],
    surprised: [[21, 17, '.bbbb..'], [21, 18, 'b....bb'], [21, 22, '.vvvvv.'], [20, 23, 'OOOOOOOO'], [21, 24, 'OWWWWWO'], [21, 25, 'OWEEEWO'], [21, 26, 'OWEEEWO'], [21, 27, '.OOOOO.'],
                [29, 35, 'lll'], [28, 36, 'lmmm'], [28, 37, 'lmmm'], [28, 38, 'lmmm'], [29, 39, 'lll']]
  }[mood];
  M_.forEach(function (r) { f.row(r[0], r[1], r[2], K); });
}

function registerOutputs() {
  for (var name in FACES) PAL[name] = FACES[name];
  ['normal', 'angry', 'tired', 'surprised'].forEach(function (mood) {
    out(P_DIR + 'rookie_' + mood + '.png', 64, 64, function (img) { drawRookie(img, mood); });
    out(P_DIR + 'lady_' + mood + '.png', 64, 64, function (img) { drawLady(img, mood); });
  });
}
