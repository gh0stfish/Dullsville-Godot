// Draws printed details for the store and staff room in LibreSprite, at the game's 16 px per
// metre, each sized to the prop it goes on (sizes from store.tscn / staff_room.tscn).
// Product strips hold several variants side by side (tile sizes in assets/environment/store/README.md).
// Run: tools/libresprite/run_pixel_script.sh draw_store_details.js [preview_folder]

var PREVIEW_NAME = 'store_details_preview';
var PREVIEW_BG = 'silver';
var S = 'assets/environment/store/';

function bordered(img, fill, edge) { img.rect(0, 0, img.w, img.h, fill); if (edge) img.frame(0, 0, img.w, img.h, edge); }
function cork(img, x0, y0, w, h, r) {
  for (var y = y0; y < y0 + h; y++) for (var x = x0; x < x0 + w; x++) img.set(x, y, r() < 0.3 ? 'wood' : (r() < 0.15 ? 'brown' : 'tan'));
}
function paper(img, x, y, w, h, c, lines) {
  img.rect(x, y, w, h, c);
  for (var ly = y + 1; ly < y + h - 1; ly += 2) for (var lx = x + 1; lx < x + w - 1; lx++) if (lines && (lx + ly) % 4 !== 0) img.set(lx, ly, 'grey');
}

function registerOutputs() {
  var r = rng(404);
  // --- shop floor ---
  // Signs people have to read: one pixel here is one pixel on screen. The camera sees a wall
  // from the side, so that's 0.0884 m across and 0.0722 m up, not 1/16 m each way.
  // Slanted like that thin letters break up, so these have strokes two pixels wide.
  out(S + 'price_board.png', 58, 22, function (img) { // 5.13 x 1.59 m, over the counter
    bordered(img, 'black', 'sand');
    text(img, 6, 3, "TODAY'S", 'cream', 'regular');
    img.stamp([
      '#####..######..####..##.....#####',
      '##..##.##.....##..##.##....##....',
      '##..##.##.....##..##.##....##....',
      '##..##.#####..######.##.....####.',
      '##..##.##.....##..##.##........##',
      '##..##.##.....##..##.##........##',
      '#####..######.##..##.#####.#####.'], 6, 12, { '#': 'butter' });
    // A red price tag.
    img.rect(44, 12, 10, 7, 'red'); img.rect(43, 13, 1, 5, 'red'); img.set(45, 15, 'black');
    img.rect(48, 14, 4, 1, 'cream'); img.rect(48, 16, 4, 1, 'cream');
  });
  out(S + 'sale_poster.png', 10, 14, function (img) { // 0.65 x 0.9 m
    bordered(img, 'red', 'black');
    textCentered(img, 5, 2, '50', 'butter', 'small');
    textCentered(img, 5, 8, '%', 'cream', 'small');
  });
  out(S + 'lotto_poster.png', 10, 14, function (img) {
    bordered(img, 'indigo', 'black');
    [['butter', 3, 4], ['red', 6, 4], ['cyan', 4.5, 7]].forEach(function (b) { img.disc(b[1], b[2], 1.5, b[0]); img.set(Math.round(b[1]) - 1, Math.round(b[2]) - 1, 'cream'); });
    img.stamp(['..#..', '#####', '.###.', '.#.#.'], 3, 9, { '#': 'butter' });
  });
  out(S + 'drinks_offer.png', 19, 6, function (img) { // 1.2 x 0.4 m shelf banner
    bordered(img, 'butter', null);
    text(img, 0, 1, '2-4-1', 'red', 'small');
    img.rect(0, 0, 19, 1, 'red');
  });
  [1, 2, 3].forEach(function (n) {
    out(S + 'aisle' + n + '_sign.png', 22, 10, function (img) { // 1.4 x 0.6 m hanging sign
      bordered(img, 'navy', 'black');
      img.rect(1, 1, 20, 1, 'mint');
      textCentered(img, 11, 2, String(n), 'cream', 'regular');
    });
  });
  out(S + 'coffee_sign.png', 26, 7, function (img) { // 1.6 x 0.45 m
    bordered(img, 'brown', 'black');
    textCentered(img, 13, 1, 'COFFEE', 'sand', 'small');
  });
  out(S + 'staff_sign.png', 22, 5, function (img) { // 1.4 x 0.3 m
    bordered(img, 'cream', null);
    textCentered(img, 11, 0, 'STAFF', 'red', 'small');
  });
  out(S + 'notice_board.png', 19, 13, function (img) { // 1.2 x 0.8 m, cork
    bordered(img, 'wood', 'brown'); cork(img, 1, 1, 17, 11, r);
    paper(img, 2, 2, 5, 6, 'cream', true); paper(img, 8, 3, 4, 4, 'butter', false); paper(img, 13, 2, 4, 7, 'blush', true);
    paper(img, 8, 8, 5, 3, 'mint', false);
    [[4, 2, 'red'], [10, 3, 'blue'], [15, 2, 'red'], [10, 8, 'butter']].forEach(function (p) { img.set(p[0], p[1], p[2]); });
  });
  out(S + 'staff_rota_paper.png', 5, 6, function (img) { // 0.3 x 0.4 m, on the back wall
    bordered(img, 'cream', null);
    for (var y = 1; y < 6; y += 2) for (var x = 0; x < 5; x++) img.set(x, y, x % 2 ? 'grey' : 'silver');
    img.rect(0, 0, 5, 1, 'blue');
  });
  out(S + 'wet_floor_sign.png', 9, 13, function (img) { // 0.8 x 0.88 m, one face (screen pixels, as above)
    img.rect(0, 0, 9, 13, 'butter');
    img.stamp([
      '.........',
      '.........',
      '...###...',
      '...###...',
      '...###...',
      '...###...',
      '.........',
      '.........',
      '...###...',
      '...###...',
      '.........',
      '#########',
      '#########'], 0, 0, { '#': 'black' });
  });
  out(S + 'register_screen.png', 6, 4, function (img) {
    bordered(img, 'black', null);
    img.rect(1, 1, 3, 1, 'mint'); img.rect(1, 2, 4, 1, 'teal');
  });
  out(S + 'window_poster.png', 18, 16, function (img) { // a window poster, 1.1 x 1 m
    bordered(img, 'cream', 'black');
    img.rect(1, 1, 16, 7, 'cyan'); img.disc(8.5, 4, 2, 'butter');
    textCentered(img, 9, 9, 'OPEN', 'red', 'small');
  });

  // --- products (strips of variants) ---
  out(S + 'crisps.png', 16, 5, function (img) { // 4 tiles, 4x5: a packet with a window
    ['red', 'blue', 'green', 'butter'].forEach(function (c, i) {
      var x = i * 4; img.rect(x, 0, 4, 5, c); img.rect(x, 0, 4, 1, 'cream'); img.rect(x + 1, 2, 2, 2, 'tan'); img.set(x + 3, 4, 'black');
    });
  });
  out(S + 'cans.png', 12, 4, function (img) { // 4 tiles, 3x4
    ['red', 'silver', 'lime', 'blue'].forEach(function (c, i) {
      var x = i * 3; img.rect(x, 0, 3, 4, c); img.rect(x, 0, 3, 1, 'grey'); img.rect(x, 2, 3, 1, 'cream');
    });
  });
  out(S + 'bottles.png', 8, 6, function (img) { // 4 tiles, 2x6
    ['cyan', 'mint', 'orchid', 'brown'].forEach(function (c, i) {
      var x = i * 2; img.set(x, 0, 'slate'); img.set(x + 1, 0, 'slate'); img.rect(x, 1, 2, 5, c); img.rect(x, 3, 2, 1, 'cream'); img.set(x + 1, 1, null);
    });
  });
  out(S + 'magazines.png', 20, 7, function (img) { // 4 tiles, 5x7: covers
    [['red', 'cream'], ['butter', 'black'], ['cyan', 'plum'], ['orchid', 'cream']].forEach(function (c, i) {
      var x = i * 5; img.rect(x, 0, 5, 7, c[0]); img.rect(x, 0, 5, 2, c[1]); img.rect(x + 1, 3, 3, 3, 'blush'); img.set(x + 2, 4, 'brown');
    });
  });
  out(S + 'scratch_cards.png', 12, 3, function (img) { // 6 tiles, 2x3
    ['butter', 'red', 'cyan', 'lime', 'orchid', 'tan'].forEach(function (c, i) {
      var x = i * 2; img.rect(x, 0, 2, 3, c); img.set(x, 1, 'silver'); img.set(x + 1, 1, 'grey');
    });
  });
  out(S + 'sweets.png', 8, 2, function (img) { // 4 tiles, 2x2
    ['red', 'butter', 'orchid', 'lime'].forEach(function (c, i) { img.rect(i * 2, 0, 2, 2, c); img.set(i * 2, 0, 'cream'); });
  });

  // --- staff room ---
  out(S + 'staff_rota_board.png', 16, 11, function (img) { // 1 x 0.7 m cork board with papers
    bordered(img, 'wood', 'brown'); cork(img, 1, 1, 14, 9, r);
    paper(img, 2, 2, 5, 6, 'cream', true); paper(img, 8, 2, 4, 5, 'cream', true); paper(img, 12, 6, 3, 3, 'butter', false);
    for (var x = 2; x < 7; x++) img.set(x, 2, 'blue');
    img.set(4, 2, 'red'); img.set(10, 2, 'red');
  });
  out(S + 'calendar.png', 6, 9, function (img) { // 0.4 x 0.55 m
    bordered(img, 'cream', null);
    img.rect(0, 0, 6, 2, 'red'); img.set(2, 0, 'black'); img.set(3, 0, 'black');
    for (var y = 3; y < 9; y += 2) for (var x = 0; x < 6; x += 2) img.set(x + 1, y, 'grey');
    img.set(3, 5, 'red'); // a date ringed
  });
  out(S + 'monitor_screen.png', 11, 8, function (img) { // CCTV monitor, 0.7 x 0.5 m
    bordered(img, 'moss', 'black');
    img.rect(1, 5, 9, 2, 'teal'); img.rect(2, 2, 3, 3, 'mint'); img.rect(6, 3, 3, 2, 'teal');
    img.set(9, 1, 'red'); for (var x = 1; x < 10; x++) if (x % 2) img.set(x, 4, 'moss');
  });
}
