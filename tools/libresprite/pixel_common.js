// Shared helpers for Dullsville's LibreSprite drawing scripts (UI, store details, street details).
// Run a drawing script by joining files in this order, then calling an entry point:
//   draw_fonts.js (glyph tables)  +  draw_<thing>.js (defines registerOutputs())  +  pixel_common.js
//   + "listBlanks();"  or  "drawAll();"
// pixel_common.js goes last so its listBlanks/drawAll replace the ones in draw_fonts.js.
// tools/libresprite/run_pixel_script.sh does this for you.
//
// Each drawing script's registerOutputs() calls out(path, w, h, fn) for every PNG; fn(img) draws
// into an Img the right size. PREVIEW (a folder) also writes a 3x contact sheet of everything.

var ROOT = 'C:/Users/obiuw/Documents/dullsville/';
var PREVIEW = typeof PREVIEW === 'undefined' ? null : PREVIEW;

// Dullsville palette (assets/palette/dullsville.hex, as in build_street.py and the store).
var PAL = {
  black: '212123', slate: '45444f', grey_dark: '646365', grey: '868188', silver: 'b8b5b9', cream: 'f2f0e5',
  navy: '3a3858', plum_dark: '352b42', indigo: '43436a', blue: '4b80ca', cyan: '68c2d3', mint: 'a2dcc7',
  butter: 'ede19e', tan: 'd3a068', red: 'b45252', plum: '6a536e', plum_deep: '4b4158', brown: '80493a',
  wood: 'a77b5b', sand: 'e5ceb4', lime: 'c2d368', green: '8ab060', teal: '567b79', moss: '4e584a',
  olive: '7b7243', khaki: 'b2b47e', blush: 'edc8c4', orchid: 'cf8acb', mauve: '5f556a', white: 'ffffff'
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

// ---- images ---------------------------------------------------------------------------------
function Img(w, h) { this.w = w; this.h = h; this.px = []; for (var i = 0; i < w * h; i++) this.px.push(null); }
Img.prototype.inside = function (x, y) { return x >= 0 && y >= 0 && x < this.w && y < this.h; };
Img.prototype.get = function (x, y) { return this.inside(x, y) ? this.px[y * this.w + x] : null; };
Img.prototype.set = function (x, y, c) { x = Math.round(x); y = Math.round(y); if (this.inside(x, y)) this.px[y * this.w + x] = c; };
Img.prototype.rect = function (x0, y0, w, h, c) { for (var y = y0; y < y0 + h; y++) for (var x = x0; x < x0 + w; x++) this.set(x, y, c); };
Img.prototype.frame = function (x0, y0, w, h, c) {
  for (var x = x0; x < x0 + w; x++) { this.set(x, y0, c); this.set(x, y0 + h - 1, c); }
  for (var y = y0; y < y0 + h; y++) { this.set(x0, y, c); this.set(x0 + w - 1, y, c); }
};
Img.prototype.line = function (x0, y0, x1, y1, c) {
  var n = Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0), 1);
  for (var i = 0; i <= n; i++) this.set(x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n, c);
};
Img.prototype.disc = function (cx, cy, r, c) {
  for (var y = Math.floor(cy - r); y <= Math.ceil(cy + r); y++)
    for (var x = Math.floor(cx - r); x <= Math.ceil(cx + r); x++)
      if ((x - cx) * (x - cx) + (y - cy) * (y - cy) <= r * r) this.set(x, y, c);
};
// Hand-drawn rows: each character maps through `key` to a palette name ('.' = leave).
Img.prototype.stamp = function (rows, x0, y0, key) {
  for (var y = 0; y < rows.length; y++)
    for (var x = 0; x < rows[y].length; x++) {
      var ch = rows[y].charAt(x);
      if (ch === '.' || ch === ' ') continue;
      if (!key[ch]) throw new Error('No colour for "' + ch + '"');
      this.set(x0 + x, y0 + y, key[ch]);
    }
};
// Outline: every empty pixel touching a filled one (4 ways) becomes `c`.
Img.prototype.outline = function (c) {
  var src = this.px.slice(), w = this.w, self = this;
  var filled = function (x, y) { return x >= 0 && y >= 0 && x < w && y < self.h && src[y * w + x] !== null; };
  for (var y = 0; y < this.h; y++)
    for (var x = 0; x < w; x++)
      if (!filled(x, y) && (filled(x - 1, y) || filled(x + 1, y) || filled(x, y - 1) || filled(x, y + 1))) this.set(x, y, c);
};
Img.prototype.blit = function (src, ox, oy, flip) {
  for (var y = 0; y < src.h; y++)
    for (var x = 0; x < src.w; x++) {
      var c = src.get(flip ? src.w - 1 - x : x, y);
      if (c) this.set(ox + x, oy + y, c);
    }
};
Img.prototype.toData = function (scale, bg) {
  scale = scale || 1;
  var W = this.w * scale, data = new Uint8Array(W * this.h * scale * 4), b = bg ? rgb(bg) : null;
  for (var y = 0; y < this.h * scale; y++)
    for (var x = 0; x < W; x++) {
      var c = this.px[((y / scale) | 0) * this.w + ((x / scale) | 0)], i = (y * W + x) * 4;
      var v = c ? rgb(c) : b;
      if (!v) continue;
      data[i] = v[0]; data[i + 1] = v[1]; data[i + 2] = v[2]; data[i + 3] = 255;
    }
  return data;
};

// ---- text with the Dullsville fonts (draw_fonts.js glyph tables) ------------------------------
function textWidth(str, font) {
  var g = font === 'regular' ? REG : SMALL, w = 0;
  for (var i = 0; i < str.length; i++) { var gl = g[str.charAt(i)] || g['?']; var gw = 0; gl.forEach(function (r) { gw = Math.max(gw, r.length); }); w += gw + 1; }
  return Math.max(0, w - 1);
}
function text(img, x, y, str, c, font) {
  var g = font === 'regular' ? REG : SMALL;
  for (var i = 0; i < str.length; i++) {
    var gl = g[str.charAt(i)] || g['?'], gw = 0;
    gl.forEach(function (r) { gw = Math.max(gw, r.length); });
    for (var ry = 0; ry < gl.length; ry++)
      for (var rx = 0; rx < gl[ry].length; rx++) if (gl[ry].charAt(rx) === '#') img.set(x + rx, y + ry, c);
    x += gw + 1;
  }
  return x;
}
function textCentered(img, cx, y, str, c, font) { return text(img, Math.round(cx - textWidth(str, font) / 2), y, str, c, font); }

// ---- outputs ----------------------------------------------------------------------------------
var OUTPUTS = [];
function out(path, w, h, fn) { OUTPUTS.push({ path: ROOT + path, w: w, h: h, fn: fn }); }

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

// Contact sheet: everything side by side on a neutral background, 3x.
var SHEET_W = 300;
function sheetLayout() {
  var x = 4, y = 4, rowH = 0, places = [];
  OUTPUTS.forEach(function (o) {
    if (x + o.w + 4 > SHEET_W) { x = 4; y += rowH + 6; rowH = 0; }
    places.push([x, y]); x += o.w + 6; rowH = Math.max(rowH, o.h);
  });
  return { places: places, h: y + rowH + 4 };
}
function listBlanks() {
  OUTPUTS = []; registerOutputs();
  OUTPUTS.forEach(function (o) { console.log('BLANK ' + o.w + ' ' + o.h + ' ' + o.path); });
  if (PREVIEW) console.log('BLANK ' + SHEET_W * 3 + ' ' + sheetLayout().h * 3 + ' ' + PREVIEW + PREVIEW_NAME + '.png');
}
function drawAll() {
  OUTPUTS = []; registerOutputs();
  var made = [];
  OUTPUTS.forEach(function (o) {
    var img = new Img(o.w, o.h);
    o.fn(img);
    writePng(o.path, o.w, o.h, img.toData(1));
    made.push(img);
  });
  console.log('wrote ' + made.length + ' images');
  if (PREVIEW) {
    var L = sheetLayout(), sheet = new Img(SHEET_W, L.h);
    sheet.rect(0, 0, SHEET_W, L.h, PREVIEW_BG);
    made.forEach(function (img, i) { sheet.blit(img, L.places[i][0], L.places[i][1]); });
    writePng(PREVIEW + PREVIEW_NAME + '.png', SHEET_W * 3, L.h * 3, sheet.toData(3));
    console.log('wrote preview');
  }
}
var PREVIEW_NAME = typeof PREVIEW_NAME === 'undefined' ? 'preview' : PREVIEW_NAME;
var PREVIEW_BG = typeof PREVIEW_BG === 'undefined' ? 'grey' : PREVIEW_BG;
