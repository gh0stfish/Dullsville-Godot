// Draws extras for Dullsville's street in LibreSprite, at 16 px per metre:
//   wall/   posters, a TO LET board, graffiti, an OPEN neon (front-on textures for wall planes)
//   signs/  upright pole signs (base of the pole on the bottom row) and a street-name plate
//   ground/ top-down decals: litter, cigarette ends, gum, leaves, puddles, cracks
//   props/  upright sprites: bin bags, cardboard boxes, pigeons (animated strips)
// Run: tools/libresprite/run_pixel_script.sh draw_street_details.js [preview_folder]

var PREVIEW_NAME = 'street_details_preview';
var PREVIEW_BG = 'silver';
var D = 'assets/environment/street_details/';

function pole(img, x, top) { for (var y = top; y < img.h; y++) { img.set(x, y, 'grey'); img.set(x + 1, y, 'slate'); } img.set(x - 1, img.h - 1, 'slate'); img.set(x + 2, img.h - 1, 'slate'); }
function roundSign(img, cx, cy, r, ring, fill) { img.disc(cx, cy, r + 1, OUTLINE); img.disc(cx, cy, r, ring); img.disc(cx, cy, r - 1.5, fill); }
function puddle(img, r, seed) {
  var rr = rng(seed), cx = img.w / 2 - 0.5, cy = img.h / 2 - 0.5;
  for (var y = 0; y < img.h; y++)
    for (var x = 0; x < img.w; x++) {
      var dx = (x - cx) / (img.w / 2), dy = (y - cy) / (img.h / 2), d = dx * dx + dy * dy + (rr() - 0.5) * 0.15;
      if (d < 0.95) img.set(x, y, d < 0.5 && (x + y) % 5 === 0 ? 'mint' : (d > 0.75 ? 'grey' : 'teal'));
    }
  for (var i = 0; i < 3; i++) img.set(Math.round(cx - 2 + i * 2), Math.round(cy - 1), 'cream'); // a glint
}

function registerOutputs() {
  // --- wall ---
  out(D + 'wall/poster_gig.png', 10, 14, function (img) {
    img.rect(0, 0, 10, 14, 'plum'); img.frame(0, 0, 10, 14, 'black');
    img.disc(4.5, 5, 3, 'orchid'); img.disc(4.5, 5, 1.5, 'butter');
    img.rect(2, 10, 6, 1, 'cream'); img.rect(3, 12, 4, 1, 'blush');
  });
  out(D + 'wall/poster_torn.png', 14, 14, function (img) { // layers of old posters, torn
    img.rect(0, 1, 9, 12, 'sand'); img.rect(1, 2, 7, 3, 'red');
    img.rect(5, 0, 9, 11, 'cyan'); img.rect(6, 2, 7, 2, 'navy'); img.rect(7, 6, 5, 3, 'cream');
    [[5, 11], [6, 10], [9, 11], [12, 10], [13, 9], [0, 12], [3, 13]].forEach(function (p) { img.set(p[0], p[1], null); });
    img.set(13, 0, 'grey'); img.set(12, 1, 'cream');
  });
  out(D + 'wall/to_let_board.png', 26, 11, function (img) {
    img.rect(0, 0, 26, 9, 'cream'); img.frame(0, 0, 26, 9, 'black'); img.rect(1, 1, 24, 1, 'red');
    textCentered(img, 13, 3, 'TO LET', 'red', 'small');
    img.rect(4, 9, 1, 2, 'slate'); img.rect(21, 9, 1, 2, 'slate');
  });
  [['graffiti_a', ['cyan', 'navy'], 31], ['graffiti_b', ['orchid', 'plum_deep'], 32], ['graffiti_c', ['lime', 'moss'], 33]].forEach(function (g) {
    out(D + 'wall/' + g[0] + '.png', 24, 10, function (img) { // scribbled tags, no words
      var rr = rng(g[2]), x = 2, y = 5;
      for (var i = 0; i < 40; i++) {
        img.set(x, y, g[1][0]); img.set(x, y + 1, g[1][0]);
        x += rr() < 0.7 ? 1 : 0; y += Math.round((rr() - 0.5) * 3); y = Math.max(1, Math.min(7, y));
        if (x > 21) break;
      }
      img.outline(g[1][1]);
      if (g[2] === 31) { img.disc(19, 3, 1.5, g[1][0]); img.set(19, 3, 'cream'); }
    });
  });
  out(D + 'wall/neon_open.png', 40, 9, function (img) { // 2 frames, 20x9: lit, then flickered off
    [0, 1].forEach(function (f) {
      var x0 = f * 20, lit = f === 0;
      img.rect(x0, 0, 20, 9, 'plum_dark'); img.frame(x0, 0, 20, 9, 'black');
      textCentered(img, x0 + 10, 2, 'OPEN', lit ? 'blush' : 'plum', 'small');
      if (lit) for (var x = x0 + 2; x < x0 + 18; x++) { if (img.get(x, 1) === 'plum_dark' && img.get(x, 2) === 'blush') img.set(x, 1, 'orchid'); }
    });
  });

  // --- signs (upright; base on the bottom row) ---
  out(D + 'signs/bus_stop.png', 14, 44, function (img) {
    pole(img, 6, 8);
    img.rect(0, 0, 14, 11, 'cream'); img.frame(0, 0, 14, 11, 'black'); img.rect(1, 1, 12, 2, 'red');
    textCentered(img, 7, 4, 'BUS', 'black', 'small');
  });
  out(D + 'signs/no_parking.png', 10, 40, function (img) {
    pole(img, 4, 8); roundSign(img, 4.5, 4.5, 3.5, 'red', 'blue'); img.line(2, 2, 7, 7, 'red');
  });
  out(D + 'signs/speed_limit.png', 14, 42, function (img) {
    pole(img, 6, 10); roundSign(img, 6.5, 6, 5, 'red', 'cream'); text(img, 3, 4, '30', 'black', 'small');
  });
  out(D + 'signs/one_way.png', 14, 38, function (img) {
    pole(img, 6, 6); img.rect(0, 0, 14, 7, 'blue'); img.frame(0, 0, 14, 7, 'black');
    img.stamp(['.......#.', '########.', '#########', '########.', '.......#.'].map(function (r) { return r.replace(/#/g, 'c'); }), 2, 1, { c: 'cream' });
  });
  out(D + 'signs/street_name_plate.png', 28, 7, function (img) { // blank: add the name with a Label3D (small font)
    img.rect(0, 0, 28, 7, 'cream'); img.frame(0, 0, 28, 7, 'black'); img.frame(1, 1, 26, 5, 'slate');
  });

  // --- ground (top-down) ---
  out(D + 'ground/litter.png', 24, 4, function (img) { // 6 tiles, 4x4: cup, can, crisp packet, paper, receipt, bottle cap
    img.stamp(['.cc.', 'crrc', 'crrc', '.cc.'], 0, 0, { c: 'cream', r: 'red' });
    img.stamp(['....', 'ssgs', 'ssss', '....'], 4, 0, { s: 'silver', g: 'grey' });
    img.stamp(['.bb.', 'bccb', 'bbbb', '.b..'], 8, 0, { b: 'blue', c: 'cream' });
    img.stamp(['cc..', 'cgc.', '.ccc', '..cg'], 12, 0, { c: 'cream', g: 'grey' });
    img.stamp(['.c..', '.cc.', '..c.', '..c.'], 16, 0, { c: 'cream' });
    img.stamp(['....', '.rr.', '.rr.', '....'], 20, 0, { r: 'red' });
  });
  out(D + 'ground/cig_ends.png', 8, 4, function (img) {
    [[0, 0], [3, 2], [5, 0], [1, 3]].forEach(function (p) { img.set(p[0], p[1], 'cream'); img.set(p[0] + 1, p[1], 'tan'); });
  });
  out(D + 'ground/gum.png', 8, 6, function (img) { [[1, 1], [5, 0], [3, 4], [6, 4]].forEach(function (p) { img.set(p[0], p[1], 'grey_dark'); }); });
  out(D + 'ground/leaves.png', 14, 9, function (img) {
    var rr = rng(51);
    for (var i = 0; i < 26; i++) { var x = Math.round(7 + (rr() - 0.5) * 12), y = Math.round(4 + (rr() - 0.5) * 7); img.set(x, y, ['tan', 'olive', 'khaki', 'brown', 'wood'][Math.floor(rr() * 5)]); }
  });
  out(D + 'ground/puddle_a.png', 18, 10, function (img) { puddle(img, null, 61); });
  out(D + 'ground/puddle_b.png', 12, 8, function (img) { puddle(img, null, 62); });
  out(D + 'ground/puddle_c.png', 24, 12, function (img) { puddle(img, null, 63); });
  out(D + 'ground/cracks.png', 16, 16, function (img) {
    var rr = rng(71);
    [[8, 8, 1, 0], [8, 8, -1, 1], [8, 8, 0, -1]].forEach(function (c) {
      var x = c[0], y = c[1];
      for (var i = 0; i < 9; i++) { img.set(x, y, 'grey_dark'); if (rr() < 0.4) y += rr() < 0.5 ? 1 : -1; else { x += c[2]; y += c[3]; } }
    });
  });

  // --- upright props (base on the bottom row) ---
  out(D + 'props/bin_bags.png', 18, 14, function (img) {
    img.disc(5, 9, 4.5, 'black'); img.disc(5, 8.5, 3.8, 'slate'); img.set(3, 6, 'grey');
    img.disc(12, 10, 4, 'black'); img.disc(12, 9.5, 3.3, 'navy'); img.set(11, 7, 'indigo');
    img.disc(8.5, 4.5, 3, 'black'); img.disc(8.5, 4, 2.3, 'slate'); img.rect(8, 0, 2, 2, 'black'); img.set(8, 1, 'grey');
    for (var x = 0; x < 18; x++) img.set(x, 13, img.get(x, 13) ? 'black' : null);
  });
  out(D + 'props/cardboard_boxes.png', 16, 14, function (img) {
    img.rect(1, 5, 9, 9, 'tan'); img.rect(1, 5, 9, 2, 'sand'); img.rect(5, 5, 1, 2, 'wood'); img.frame(1, 5, 9, 9, 'brown');
    img.rect(8, 8, 7, 6, 'wood'); img.rect(8, 8, 7, 1, 'tan'); img.frame(8, 8, 7, 6, 'brown');
    img.rect(3, 1, 6, 4, 'sand'); img.frame(3, 1, 6, 4, 'brown'); img.rect(5, 2, 2, 1, 'tan');
    img.outline(OUTLINE);
  });
  // Pigeons: 10x9 frames facing left (mirror for right): idle, idle (head bob), peck, peck, walk, walk.
  // d slate head, t teal neck, g grey body, s silver wing, k dark wing bars, b blush feet.
  var PK = { o: OUTLINE, d: 'slate', t: 'teal', g: 'grey', s: 'silver', k: 'grey_dark', b: 'blush', y: 'butter' };
  var STAND = ['....ooooo.', '...ogsskko', '...oggsddo', '....ooooo.'];
  out(D + 'props/pigeon.png', 60, 9, function (img) {
    var head = ['.oo.......', 'oydo......', '.odto.....', '..otgo....'];
    var bob = ['..........', '.oo.......', 'oydo......', '.odtoo....'];
    var frames = [
      head.concat(STAND).concat(['.....b.b..']),
      bob.concat(STAND).concat(['.....b.b..']),
      ['..........', '..........', '..........', '....ooooo.', '..oogsskko', '.ootggsddo', 'oydooooooo', '.o...b.b..', '..........'],
      ['..........', '..........', '..........', '....ooooo.', '..oogsskko', '.ootggsddo', 'oydooooooo', 'o....b.b..', '..........'],
      head.concat(STAND).concat(['....b...b.']),
      head.concat(STAND).concat(['......bb..'])
    ];
    frames.forEach(function (f, i) { img.stamp(f, i * 10, 0, PK); });
  });
  out(D + 'props/pigeon_flying.png', 28, 9, function (img) { // 2 frames, 14x9: wings up, wings down
    img.stamp(['..ooo....ooo..', '..osso..osso..', '...osgooogso..', '.oo.oggggo....', 'oydtgggggooo..', '.oooooooooddo.', '...........oo.', '..............', '..............'], 0, 0, PK);
    img.stamp(['..............', '..............', '..............', '.oo..ooooo....', 'oydtgggggooo..', '.oooggggooddo.', '...osgo.ogso..', '..osso...osso.', '..ooo.....ooo.'], 14, 0, PK);
  });
}
