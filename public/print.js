/* Picture fingerprints: a card's picture boiled down to 288 small numbers, so a photo can be compared
 * with every card at once. Used by the browser (photos) and by the server (card pictures), so both agree.
 */
(function (root, make) {
  if (typeof module === 'object' && module.exports) module.exports = make(); else root.CardPrint = make();
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  var W = 12, H = 16, CW = 6, CH = 8, FINE = 4, SIZE = W * H + 2 * CW * CH;
  var COLOUR = 0.6; // how much colour counts next to light and dark

  // Average colour of each cell. at(u, v, out) gives the colour at a spot on the card, 0 to 1 each way.
  function cells(at, hot) {
    var out = new Float32Array(W * H * 3), c = [0, 0, 0], n = FINE * FINE;
    for (var y = 0; y < H * FINE; y++) for (var x = 0; x < W * FINE; x++) {
      at((x + 0.5) / (W * FINE), (y + 0.5) / (H * FINE), c);
      var i = ((y / FINE | 0) * W + (x / FINE | 0)) * 3;
      if (hot && c[0] > 246 && c[1] > 246 && c[2] > 246) hot[i / 3] += 1 / n;
      out[i] += c[0] / n; out[i + 1] += c[1] / n; out[i + 2] += c[2] / n;
    }
    return out;
  }
  // Takes away the average and any light falling off to one side, caps glare, and evens out the strength.
  function level(a, w, h, weight, out, from) {
    var n = w * h, m = 0, sx = 0, sy = 0, xx = 0, yy = 0, x, y, i;
    for (i = 0; i < n; i++) m += a[i] / n;
    for (y = 0; y < h; y++) for (x = 0; x < w; x++) {
      var dx = x - (w - 1) / 2, dy = y - (h - 1) / 2, d = a[y * w + x] - m;
      sx += d * dx; sy += d * dy; xx += dx * dx; yy += dy * dy;
    }
    sx /= xx; sy /= yy;
    var sd = 0;
    for (y = 0; y < h; y++) for (x = 0; x < w; x++) {
      i = y * w + x;
      a[i] -= m + sx * (x - (w - 1) / 2) + sy * (y - (h - 1) / 2);
      sd += a[i] * a[i] / n;
    }
    sd = Math.sqrt(sd) || 1;
    var len = 0;
    for (i = 0; i < n; i++) { a[i] = Math.max(-2.2, Math.min(2.2, a[i] / sd)); len += a[i] * a[i]; }
    len = Math.sqrt(len) || 1;
    for (i = 0; i < n; i++) out[from + i] = a[i] / len * weight;
  }
  // photo: true for a photo, where burnt-out white spots are glare and are left out of the comparison
  function print(at, photo) {
    var hot = new Float32Array(W * H), c = cells(at, hot), out = new Float32Array(SIZE), light = new Float32Array(W * H), a = new Float32Array(CW * CH), b = new Float32Array(CW * CH);
    var mean = [0, 0, 0], i, k = (W / CW) * (H / CH), n = 0, bad = [];
    for (i = 0; i < W * H; i++) if (hot[i] > 0.12) bad.push(i);
    if (!photo || bad.length > W * H * 0.4) bad = [];
    for (i = 0; i < W * H; i++) if (bad.indexOf(i) < 0) { n++; mean[0] += c[i * 3]; mean[1] += c[i * 3 + 1]; mean[2] += c[i * 3 + 2]; }
    mean = mean.map(function (m) { return m / n; });
    bad.forEach(function (b) { c[b * 3] = mean[0]; c[b * 3 + 1] = mean[1]; c[b * 3 + 2] = mean[2]; });
    for (i = 0; i < W * H; i++) {
      // even out the lamp's colour first
      var r = c[i * 3] / (mean[0] + 4), g = c[i * 3 + 1] / (mean[1] + 4), bl = c[i * 3 + 2] / (mean[2] + 4), l = 0.35 * r + 0.45 * g + 0.2 * bl;
      light[i] = Math.sqrt(l);
      var j = ((i / W | 0) / (H / CH) | 0) * CW + ((i % W) / (W / CW) | 0);
      a[j] += (r - g) / (l + 0.25) / k; b[j] += (bl - (r + g) / 2) / (l + 0.25) / k;
    }
    var wl = Math.sqrt(1 / (1 + 2 * COLOUR * COLOUR));
    level(light, W, H, wl, out, 0);
    level(a, CW, CH, wl * COLOUR, out, W * H);
    level(b, CW, CH, wl * COLOUR, out, W * H + CW * CH);
    if (bad.length) {
      bad.forEach(function (b) { out[b] = 0; var j = ((b / W | 0) / (H / CH) | 0) * CW + ((b % W) / (W / CW) | 0); out[W * H + j] = out[W * H + CW * CH + j] = 0; });
      var len = Math.sqrt(out.reduce(function (t, v) { return t + v * v; }, 0)) || 1;
      for (i = 0; i < SIZE; i++) out[i] /= len;
    }
    return out; // length 1, so multiplying two of them gives 1 for the same picture and about 0 for unrelated ones
  }
  // Colour at a spot in an RGBA picture
  function fromPixels(data, w, h) {
    return function (u, v, c) {
      var X = Math.max(0, Math.min(w - 1.001, u * w - 0.5)), Y = Math.max(0, Math.min(h - 1.001, v * h - 0.5));
      var x = X | 0, y = Y | 0, fx = X - x, fy = Y - y, i = (y * w + x) * 4, j = i + (y + 1 < h ? w * 4 : 0), s = x + 1 < w ? 4 : 0;
      for (var n = 0; n < 3; n++) c[n] = (data[i + n] * (1 - fx) + data[i + s + n] * fx) * (1 - fy) + (data[j + n] * (1 - fx) + data[j + s + n] * fx) * fy;
    };
  }
  var SCALE = 400; // the largest numbers are about 0.2, so this fits a signed byte
  function pack(p) { var b = new Int8Array(SIZE); for (var i = 0; i < SIZE; i++) b[i] = Math.max(-127, Math.min(127, Math.round(p[i] * SCALE))); return b; }
  function alike(a, b) { var t = 0; for (var i = 0; i < SIZE; i++) t += a[i] * b[i]; return t; }
  return { SIZE: SIZE, SCALE: SCALE, print: print, pack: pack, fromPixels: fromPixels, alike: alike };
});
