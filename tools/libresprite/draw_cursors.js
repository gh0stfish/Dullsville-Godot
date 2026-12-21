// Draws Dullsville's mouse cursors in LibreSprite: a detective set (pointer, magnifying glass,
// white gloves, speech bubble). Each is 16x16 at 1x, also saved pre-scaled at 2x and 3x because
// hardware cursors are drawn by the OS and don't scale with the game window.
// Hotspots (at 1x; multiply by the scale) are in docs/art_manifest.md and HOTSPOTS below.
// Run: tools/libresprite/run_pixel_script.sh draw_cursors.js [preview_folder]

var PREVIEW_NAME = 'cursors_preview';
var PREVIEW_BG = 'teal';
var CUR = 'assets/ui/cursors/';
var HOTSPOTS = { pointer: [0, 0], inspect: [6, 6], inspect_active: [6, 6], inspect_blocked: [6, 6],
  hand_open: [8, 7], hand_grab: [8, 8], talk: [3, 3] };

// s = fill, shaded automatically: cells next to the outline on the right/bottom get the shade,
// on the left/top the highlight.
function shadedMap(img, rows, fill, shade, light) {
  img.stamp(rows, 0, 0, { O: OUTLINE, s: fill });
  var src = img.px.slice(), w = img.w;
  var at = function (x, y) { return (x < 0 || y < 0 || x >= w || y >= img.h) ? null : src[y * w + x]; };
  for (var y = 0; y < img.h; y++)
    for (var x = 0; x < w; x++) {
      if (at(x, y) !== fill) continue;
      if (at(x + 1, y) === OUTLINE || at(x, y + 1) === OUTLINE) img.set(x, y, shade);
      else if (at(x - 1, y) === OUTLINE || at(x, y - 1) === OUTLINE) img.set(x, y, light);
    }
}

var POINTER = [
  'O...............', 'OO..............', 'OsO.............', 'OssO............', 'OsssO...........',
  'OssssO..........', 'OsssssO.........', 'OssssssO........', 'OsssssssO.......', 'OssssssssO......',
  'OsssssOOOOO.....', 'OssOsssO........', 'OsO.OsssO.......', 'OO...OsssO......', 'O.....OssO......',
  '.......OO.......'
];
var HAND_OPEN = [
  '....OO.OO.OO....', '...OssOssOssO...', '...OssOssOssO...', '...OssOssOssOOO.', '...OssOssOssOssO',
  '.OOOssOssOssOssO', 'OssOsssssssssssO', 'OsssssssssssssO.', '.OssssssssssssO.', '.OssssssssssssO.',
  '..OsssssssssssO.', '..OssssssssssO..', '...OsssssssssO..', '...OsssssssssO..', '....OOOOOOOOO...',
  '................'
];
var HAND_GRAB = [
  '................', '................', '................', '....OOOOOOOOO...', '...OssOssOssOO..',
  '..OssOssOssOssO.', '.OsssssssssssssO', 'OssssssssssssssO', 'OssssssssssssssO', '.OsssssssssssO..',
  '..OssssssssssO..', '...OsssssssssO..', '...OsssssssssO..', '....OOOOOOOOO...', '................',
  '................'
];

// The magnifying glass: brass rim, glass, glint, wooden handle to the lower right.
function magnifier(img, glass, shade, mark) {
  for (var i = 0; i < 5; i++) { // handle, 2 px thick, then outlined
    img.set(10 + i, 11 + i, 'brown'); img.set(11 + i, 11 + i, 'wood'); img.set(10 + i, 10 + i, 'wood');
  }
  img.disc(6, 6, 6.2, OUTLINE);
  img.disc(6, 6, 5.2, 'tan');
  img.disc(6, 6, 4.2, glass);
  for (var y = 0; y < 16; y++) for (var x = 0; x < 16; x++)
    if (img.get(x, y) === glass && (x - 6) + (y - 6) > 3) img.set(x, y, shade);
  img.set(3, 4, 'cream'); img.set(4, 3, 'cream'); img.set(4, 4, 'cream'); img.set(3, 5, 'cream');
  img.set(5, 1, 'butter'); img.set(1, 5, 'butter');
  if (mark === 'plus') { for (var k = -2; k <= 2; k++) { img.set(6 + k, 6, 'cream'); img.set(6, 6 + k, 'cream'); } }
  if (mark === 'slash') { for (k = -3; k <= 3; k++) { img.set(6 + k, 6 - k, 'red'); img.set(7 + k, 6 - k, 'red'); } }
  img.outline(OUTLINE);
}
function talk(img) {
  img.rect(1, 1, 14, 9, 'cream'); img.rect(1, 8, 14, 2, 'sand');
  [[3, 10], [3, 11], [4, 10], [2, 12]].forEach(function (p) { img.set(p[0], p[1], 'sand'); });
  img.set(1, 1, null); img.set(14, 1, null); img.set(1, 9, null); img.set(14, 9, null);
  [4, 7, 10].forEach(function (x) { img.rect(x, 4, 2, 2, 'slate'); });
  img.outline(OUTLINE);
}

var CURSORS = {
  pointer: function (img) { shadedMap(img, POINTER, 'sand', 'wood', 'cream'); },
  inspect: function (img) { magnifier(img, 'mint', 'teal'); },
  inspect_active: function (img) { magnifier(img, 'butter', 'tan', 'plus'); },
  inspect_blocked: function (img) { magnifier(img, 'silver', 'grey'); var f = img; for (var k = -3; k <= 3; k++) { f.set(6 + k, 6 - k, 'red'); f.set(7 + k, 6 - k, 'red'); } },
  hand_open: function (img) { shadedMap(img, HAND_OPEN, 'cream', 'silver', 'white'); },
  hand_grab: function (img) { shadedMap(img, HAND_GRAB, 'cream', 'silver', 'white'); },
  talk: talk
};

function scaled(fn, s) {
  return function (img) {
    var src = new Img(16, 16); fn(src);
    for (var y = 0; y < 16 * s; y++) for (var x = 0; x < 16 * s; x++) img.set(x, y, src.get(Math.floor(x / s), Math.floor(y / s)));
  };
}

function registerOutputs() {
  Object.keys(CURSORS).forEach(function (name) {
    out(CUR + name + '.png', 16, 16, CURSORS[name]);
    out(CUR + name + '_2x.png', 32, 32, scaled(CURSORS[name], 2));
    out(CUR + name + '_3x.png', 48, 48, scaled(CURSORS[name], 3));
  });
}
