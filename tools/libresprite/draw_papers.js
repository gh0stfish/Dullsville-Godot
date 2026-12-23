// Draws the two papers that fall out of the swapped cereal box in Todd's flat (prologue):
//   train_ticket.png  128x64  the one-way ticket: "ONE WAY", "TO DULLSVILLE", 06:10 (the old game's
//                             thought_ticket: "A train ticket. One way... Tomorrow morning, ten past six.")
//   letter.png        80x112  a folded letter in handwriting too small to read, signed "J.R."
//                             (the trainee's initials). PLACEHOLDER: what the letter says isn't
//                             decided; only the signature is.
// Drawn for close-up inspection, so finer than the 16 px/m world art (about 1 px per mm).
// Run: tools/libresprite/run_pixel_script.sh draw_papers.js [preview_folder]

var PREVIEW_NAME = 'papers_preview';
var PREVIEW_BG = 'slate';
var P = 'assets/props/papers/';

function registerOutputs() {
  out(P + 'train_ticket.png', 128, 64, function (img) {
    var r = rng(610);
    // Card stock with a faint security print, a coloured band, the stub on the right
    // past a perforation, a barcode and the magnetic stripe along the bottom.
    img.rect(0, 0, 128, 64, 'cream');
    for (var y = 11; y < 56; y++) for (var x = 1; x < 104; x++) if ((x + y * 2) % 7 === 0) img.set(x, y, 'sand');
    img.frame(0, 0, 128, 64, 'tan');
    img.rect(1, 1, 126, 10, 'red');
    text(img, 4, 2, 'RAIL TICKET', 'cream', 'regular');
    text(img, 76, 4, 'STANDARD', 'blush', 'small');
    // The journey.
    text(img, 4, 14, 'ONE WAY', 'black', 'regular');
    text(img, 66, 15, 'ADULT', 'grey_dark', 'small');
    text(img, 4, 26, 'TO', 'grey_dark', 'small');
    text(img, 14, 25, 'DULLSVILLE', 'black', 'regular');
    // Route: a line of stops from here to there.
    img.line(6, 36, 74, 36, 'grey_dark');
    [6, 24, 42, 60].forEach(function (x) { img.set(x, 35, 'grey_dark'); img.set(x, 37, 'grey_dark'); });
    img.disc(76, 36, 2, 'red');
    text(img, 4, 41, 'DEP', 'grey_dark', 'small');
    img.frame(17, 39, 30, 11, 'black');
    text(img, 20, 41, '06:10', 'black', 'regular');
    text(img, 52, 40, 'VALID ON DAY', 'grey_dark', 'small');
    text(img, 52, 46, 'OF TRAVEL', 'grey_dark', 'small');
    text(img, 4, 52, 'NOT TRANSFERABLE', 'grey_dark', 'small');
    // Barcode.
    for (var bx = 72; bx < 101; bx++) if (r() < 0.55) img.rect(bx, 52, 1, 5, 'black');
    img.rect(1, 58, 126, 4, 'brown');                       // magnetic stripe
    // Perforation and stub.
    for (var py = 11; py < 58; py += 2) img.set(104, py, 'tan');
    text(img, 108, 15, 'STUB', 'grey_dark', 'small');
    text(img, 108, 26, '06:10', 'black', 'small');
    text(img, 108, 33, 'STD', 'grey_dark', 'small');
    text(img, 108, 40, 'NO.', 'grey_dark', 'small');
    text(img, 108, 46, '4127', 'grey_dark', 'small');
    img.disc(116, 53, 2.2, 'slate');                       // the inspector's punch
    img.set(116, 53, 'black');
  });

  out(P + 'letter.png', 80, 112, function (img) {
    var r = rng(1206);
    img.rect(0, 0, 80, 112, 'cream');
    img.frame(0, 0, 80, 112, 'sand');
    // Fold creases (folded in three to fit the box).
    for (var x = 1; x < 79; x++) { img.set(x, 37, 'sand'); img.set(x, 74, 'sand'); }
    // Handwriting: wavy strokes, too small to read, in blue-black ink.
    for (var line = 0; line < 12; line++) {
      var y = 9 + line * 7, x0 = 6 + (line === 0 ? 0 : (r() < 0.2 ? 6 : 0)), x1 = line === 11 ? 38 : 72 - Math.floor(r() * 10);
      var x = x0;
      while (x < x1) {
        var word = 3 + Math.floor(r() * 7);
        for (var i = 0; i < word && x < x1; i++, x++) {
          var dy = Math.round(Math.sin((x + line * 3) * 1.3) * 1.2 + (r() - 0.5));
          img.set(x, y + dy, 'navy');
          if (r() < 0.35) img.set(x, y + dy - 1, 'navy');
          if (r() < 0.12) img.set(x, y + dy - 2, 'navy');   // a tall letter
        }
        x += 2;
      }
    }
    // Signed.
    text(img, 50, 96, 'J.R.', 'navy', 'regular');
    for (var ux = 47; ux < 74; ux++) img.set(ux, 104 + Math.round(Math.sin(ux / 4) * 0.8), 'navy');
  });
}
