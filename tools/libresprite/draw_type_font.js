// Draws Dullsville's typewriter font (slab serifs) and its slanted twin, for paper UI:
//   assets/ui/fonts/dullsville_type.png/.fnt         speech, choices, names on paper
//   assets/ui/fonts/dullsville_type_italic.png/.fnt  what Todd is thinking
// Same metrics as dullsville_regular (caps 7 px, x-height 5, descenders 2, line 11), white glyphs
// tinted by font_color. Use at whole multiples of 9. Signs it has no glyph for come from REG.
// Run: tools/libresprite/run_pixel_script.sh draw_type_font.js [preview_folder]

var PREVIEW_NAME = 'type_font_preview';
var PREVIEW_BG = 'black';

// character | rows from the top of the cell ('#' ink)
var TYPE_ROWS = [
  "A|..#..|.#.#.|.#.#.|#...#|#####|#...#|##.##",
  "B|####.|.#..#|.#..#|.###.|.#..#|.#..#|####.",
  "C|.##.#|#..##|#....|#....|#....|#...#|.###.",
  "D|####.|.#..#|.#..#|.#..#|.#..#|.#..#|####.",
  "E|#####|.#..#|.#...|.###.|.#...|.#..#|#####",
  "F|#####|.#..#|.#...|.###.|.#...|.#...|###..",
  "G|.##.#|#..##|#....|#..##|#...#|#...#|.###.",
  "H|##.##|#...#|#...#|#####|#...#|#...#|##.##",
  "I|###|.#.|.#.|.#.|.#.|.#.|###",
  "J|..###|...#.|...#.|...#.|#..#.|#..#.|.##..",
  "K|##.##|.#.#.|.##..|.##..|.#.#.|.#..#|##.##",
  "L|###..|.#...|.#...|.#...|.#...|.#..#|#####",
  "M|##...##|.##.##.|.#.#.#.|.#.#.#.|.#...#.|.#...#.|##...##",
  "N|##..##|.##.#.|.##.#.|.#.##.|.#.##.|.#..#.|##..#.",
  "O|.###.|#...#|#...#|#...#|#...#|#...#|.###.",
  "P|####.|.#..#|.#..#|.###.|.#...|.#...|###..",
  "Q|.###.|#...#|#...#|#...#|#...#|.###.|...##",
  "R|####.|.#..#|.#..#|.###.|.#.#.|.#..#|##..#",
  "S|.##.#|#..##|#....|.###.|....#|##..#|#.##.",
  "T|#####|#.#.#|..#..|..#..|..#..|..#..|.###.",
  "U|##.##|#...#|#...#|#...#|#...#|#...#|.###.",
  "V|##.##|#...#|#...#|#...#|.#.#.|.#.#.|..#..",
  "W|##...##|#.....#|#..#..#|#..#..#|#.#.#.#|.#...#.|.#...#.",
  "X|##.##|#...#|.#.#.|..#..|.#.#.|#...#|##.##",
  "Y|##.##|#...#|.#.#.|..#..|..#..|..#..|.###.",
  "Z|#####|#...#|...#.|..#..|.#...|#...#|#####",
  "a|.....|.....|.##..|...#.|.###.|#..#.|.##.#",
  "b|##...|.#...|.###.|.#..#|.#..#|.#..#|####.",
  "c|....|....|.##.|#..#|#...|#..#|.##.",
  "d|..##.|...#.|.###.|#..#.|#..#.|#..#.|.####",
  "e|....|....|.##.|#..#|####|#...|.###",
  "f|..##|.#..|###.|.#..|.#..|.#..|###.",
  "g|.....|.....|.##.#|#..#.|#..#.|#..#.|.###.|...#.|.##..",
  "h|##...|.#...|.###.|.#..#|.#..#|.#..#|##.##",
  "i|.#.|...|##.|.#.|.#.|.#.|###",
  "j|..#|...|.##|..#|..#|..#|..#|..#|##.",
  "k|##...|.#...|.#.##|.#.#.|.##..|.#.#.|##.##",
  "l|##.|.#.|.#.|.#.|.#.|.#.|###",
  "m|.......|.......|####.#.|.#.#.#.|.#.#.#.|.#.#.#.|##.#.##",
  "n|.....|.....|####.|.#..#|.#..#|.#..#|##.##",
  "o|....|....|.##.|#..#|#..#|#..#|.##.",
  "p|.....|.....|####.|.#..#|.#..#|.#..#|.###.|.#...|###..",
  "q|.....|.....|.####|#..#.|#..#.|#..#.|.###.|...#.|..###",
  "r|....|....|####|.#..|.#..|.#..|###.",
  "s|....|....|.###|#...|.##.|...#|###.",
  "t|.#..|.#..|####|.#..|.#..|.#.#|..#.",
  "u|.....|.....|##.##|.#..#|.#..#|.#..#|..###",
  "v|.....|.....|##.##|#...#|.#.#.|.#.#.|..#..",
  "w|.......|.......|##...##|#..#..#|#..#..#|.#.#.#.|.#...#.",
  "x|.....|.....|##.##|.#.#.|..#..|.#.#.|##.##",
  "y|.....|.....|##.##|#...#|.#.#.|.#.#.|..#..|..#..|##...",
  "z|....|....|####|#.#.|.#..|#..#|####",
  "0|.###.|#...#|#...#|#...#|#...#|#...#|.###.",
  "1|.#.|##.|.#.|.#.|.#.|.#.|###",
  "2|.###.|#...#|....#|..##.|.#...|#...#|#####",
  "3|.###.|#...#|....#|..##.|....#|#...#|.###.",
  "4|...#.|..##.|.#.#.|#..#.|#####|...#.|..###",
  "5|#####|#....|####.|....#|....#|#...#|.###.",
  "6|..##.|.#...|#....|####.|#...#|#...#|.###.",
  "7|#####|#...#|...#.|...#.|..#..|..#..|..#..",
  "8|.###.|#...#|#...#|.###.|#...#|#...#|.###.",
  "9|.###.|#...#|#...#|.####|....#|...#.|.##..",
  "!|#|#|#|#|#|.|#",
  "?|.##.|#..#|...#|..#.|.#..|....|.#..",
  ".|.|.|.|.|.|.|#",
  ",|..|..|..|..|..|..|.#|#.",
  ":|.|.|#|.|.|.|#",
  "'|#|#",
  "\"|#.#|#.#",
  "-|...|...|...|...|###",
  "/|...#|...#|..#.|..#.|.#..|.#..|#...",
  "(|.#|#.|#.|#.|#.|#.|.#",
  ")|#.|.#|.#|.#|.#|.#|#.",
  "+|...|...|.#.|###|.#."
];

function typeGlyphs(slanted) {
  var g = {};
  Object.keys(REG).forEach(function (ch) { g[ch] = REG[ch]; });
  g[' '] = ['....'];
  TYPE_ROWS.forEach(function (line) { g[line.charAt(0)] = line.substr(2).split('|'); });
  var list = Object.keys(g).sort(function (a, b) { return a.charCodeAt(0) - b.charCodeAt(0); });
  return list.map(function (ch) {
    var w = 0;
    g[ch].forEach(function (r) { w = Math.max(w, r.length); });
    // Slanted: the top two rows lean 2 px right, the next three 1 px.
    var rows = g[ch].map(function (r, y) { return (slanted ? (y < 2 ? '..' : y < 5 ? '.' : '') : '') + r; });
    return { ch: ch, rows: rows, w: w, cw: w + (slanted && ch !== ' ' ? 2 : 0) };
  });
}

function placeGlyphs(list) {
  var x = 1, y = 1, W = 128, CELL = 9;
  list.forEach(function (g) {
    if (x + g.cw + 1 > W) { x = 1; y += CELL + 1; }
    g.x = x; g.y = y; x += g.cw + 1;
  });
  var h = 8;
  while (h < y + CELL + 1) h *= 2;
  return { w: W, h: h };
}

function registerOutputs() {
  [['dullsville_type', false], ['dullsville_type_italic', true]].forEach(function (f) {
    var name = f[0], list = typeGlyphs(f[1]), size = placeGlyphs(list), path = 'assets/ui/fonts/' + name;
    out(path + '.png', size.w, size.h, function (img) {
      console.log('FILE ' + ROOT + path + '.fnt');
      console.log('info face="' + name + '" size=9 bold=0 italic=' + (f[1] ? 1 : 0) + ' charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=1,1 outline=0');
      console.log('common lineHeight=11 base=7 scaleW=' + size.w + ' scaleH=' + size.h + ' pages=1 packed=0 alphaChnl=0 redChnl=0 greenChnl=0 blueChnl=0');
      console.log('page id=0 file="' + name + '.png"');
      console.log('chars count=' + list.length);
      list.forEach(function (g) {
        g.rows.forEach(function (row, ry) {
          for (var rx = 0; rx < row.length; rx++) if (row.charAt(rx) === '#') img.set(g.x + rx, g.y + ry, 'white');
        });
        console.log('char id=' + g.ch.charCodeAt(0) + ' x=' + g.x + ' y=' + g.y + ' width=' + g.cw + ' height=9 xoffset=0 yoffset=0 xadvance=' + (g.w + 1) + ' page=0 chnl=15');
      });
      console.log('ENDFILE');
    });
  });
}
