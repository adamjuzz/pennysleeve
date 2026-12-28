/* Card scanner: reads the name and collector number from a photo of a trading card.
 * Runs entirely in the browser. Needs the files in /vendor/ (loaded on the first scan).
 * window.CardScanner.identify(fileOrBlob, onProgress)
 *   -> Promise<{name, number, total, confidence, rawText, near, sure, stamp, stampViews, slab}>
 * slab is null for a raw card, or { grader, grade, score }; a part of the label that can't be read is null.
 */
(function () {
  'use strict';

  var VENDOR = new URL('vendor/', document.baseURI).href;
  var HARD_LIMIT_MS = 25000;   // identify() always settles within about this long
  var SOFT_LIMIT_MS = 14000;   // no new reading attempts are started after this
  var MAX_SIDE = 2600;         // longest side kept from the photo
  var CARD_W = 1500, CARD_H = 2095; // size of the straightened card (63 x 88 mm)

  // ---------- errors and time ----------

  function fail(code, message) {
    var e = new Error(message);
    e.code = code;
    return e;
  }

  function now() { return Date.now(); }
  function pause() { return new Promise(function (r) { setTimeout(r, 0); }); }

  // ---------- text reader (lazy) ----------

  var enginePromise = null;
  var engineReady = false;
  var loadTimeouts = 0;
  var noText = false; // the reader didn't load once, so don't wait for it again
  var loadListener = null;

  // Smallest module that uses a SIMD instruction; true on nearly all phones since 2021-2023.
  function hasSimd() {
    try {
      return WebAssembly.validate(new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0, 1, 5, 1, 96, 0, 1,
        123, 3, 2, 1, 0, 10, 10, 1, 8, 0, 65, 0, 253, 15, 253, 98, 11]));
    } catch (e) { return false; }
  }

  function loadScript(src) {
    return new Promise(function (resolve, reject) {
      if (window.Tesseract) { resolve(); return; }
      var s = document.createElement('script');
      s.src = src;
      s.onload = function () { resolve(); };
      s.onerror = function () { s.remove(); reject(new Error('could not load ' + src)); };
      document.head.appendChild(s);
    });
  }

  function getEngine() {
    if (enginePromise) return enginePromise;
    if (typeof WebAssembly !== 'object' || typeof Worker !== 'function') {
      return Promise.reject(fail('UNSUPPORTED', 'This browser is too old to read photos. Please search by name instead.'));
    }
    var mine = loadScript(VENDOR + 'tesseract.min.js').then(function () {
      return window.Tesseract.createWorker('eng', 1, {
        workerPath: VENDOR + 'worker.min.js',
        workerBlobURL: false,
        corePath: VENDOR + (hasSimd() ? 'tesseract-core-simd-lstm.js' : 'tesseract-core-lstm.js'),
        // the phone version keeps the letter file unpacked under a plain name; the reader adds its own ending after the ?
        langPath: window.CardData ? VENDOR + 'eng.bin?' : VENDOR.replace(/\/$/, ''),
        gzip: !window.CardData,
        cacheMethod: window.CardData ? 'none' : 'write',
        logger: function (m) { if (loadListener && !engineReady) loadListener(m); },
        errorHandler: function () { /* the matching promise rejects as well */ }
      });
    }).then(function (worker) {
      if (enginePromise !== mine) { worker.terminate(); throw new Error('replaced'); }
      engineReady = true;
      loadTimeouts = 0;
      return worker;
    }).catch(function (e) {
      if (enginePromise === mine) enginePromise = null;
      throw fail('LOAD', 'The photo reader could not be loaded. Check the connection to the app and try again.');
    });
    enginePromise = mine;
    return mine;
  }

  function dropEngine() {
    var old = enginePromise;
    enginePromise = null;
    engineReady = false;
    if (old) old.then(function (w) { return w.terminate(); }).catch(function () {});
  }

  // ---------- photo loading ----------

  function makeCanvas(w, h) {
    var c = document.createElement('canvas');
    c.width = Math.max(1, Math.round(w));
    c.height = Math.max(1, Math.round(h));
    return c;
  }

  function loadPhoto(blob) {
    // The live camera hands over its picture as it is. For a file, an <img> applies the phone's rotation tag (EXIF) by itself.
    return blob.canvas ? open(Promise.resolve({ src: blob.canvas, w: blob.canvas.width, h: blob.canvas.height, done: function () {} })) : open(new Promise(function (resolve, reject) {
      var url = URL.createObjectURL(blob);
      var img = new Image();
      img.onload = function () { resolve({ src: img, w: img.naturalWidth, h: img.naturalHeight, done: function () { URL.revokeObjectURL(url); } }); };
      img.onerror = function () { URL.revokeObjectURL(url); reject(new Error('decode')); };
      img.src = url;
    }).catch(function () {
      if (typeof createImageBitmap !== 'function') throw new Error('decode');
      return createImageBitmap(blob, { imageOrientation: 'from-image' }).then(function (b) {
        return { src: b, w: b.width, h: b.height, done: function () { if (b.close) b.close(); } };
      });
    }));
  }
  function open(source) {
    return source.then(function (p) {
      if (!p.w || !p.h) { p.done(); throw new Error('empty'); }
      var k = Math.min(1, MAX_SIDE / Math.max(p.w, p.h));
      var c = makeCanvas(p.w * k, p.h * k);
      var g = c.getContext('2d', { willReadFrequently: true });
      g.fillStyle = '#fff';
      g.fillRect(0, 0, c.width, c.height);
      g.imageSmoothingQuality = 'high';
      g.drawImage(p.src, 0, 0, c.width, c.height);
      p.done();
      return { canvas: c, w: c.width, h: c.height, data: g.getImageData(0, 0, c.width, c.height).data };
    }).catch(function () {
      throw fail('BAD_IMAGE', 'That file could not be opened as a photo. Try a JPG or PNG picture.');
    });
  }

  // ---------- finding the card ----------

  function cross(l1, l2) { // lines as x*c + y*s = r
    var d = l1.c * l2.s - l2.c * l1.s;
    if (Math.abs(d) < 1e-6) return null;
    return { x: (l1.r * l2.s - l2.r * l1.s) / d, y: (l1.c * l2.r - l2.c * l1.r) / d };
  }

  function dist(a, b) { return Math.sqrt((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y)); }

  // Returns up to eight likely outlines [{q:[tl,tr,br,bl], score}] in photo pixels, best first.
  // hard: a slower, closer look for faint edges and small cards
  function findCards(photo, hard) {
    var k = 360 / Math.max(photo.w, photo.h);
    var w = Math.max(8, Math.round(photo.w * k)), h = Math.max(8, Math.round(photo.h * k));
    // shrink in halves so fine texture is averaged away
    var src = photo.canvas, cw = photo.w, ch = photo.h;
    while (cw / 2 > w * 1.2) {
      var half = makeCanvas(cw / 2, ch / 2);
      half.getContext('2d').drawImage(src, 0, 0, half.width, half.height);
      src = half; cw = half.width; ch = half.height;
    }
    var small = makeCanvas(w, h), sg = small.getContext('2d', { willReadFrequently: true });
    sg.drawImage(src, 0, 0, w, h);
    var px = sg.getImageData(0, 0, w, h).data;
    var n = w * h, i, x, y, t;

    // strongest colour-channel gradient at each pixel, after a 3x3 blur
    var mag = new Float32Array(n), dirT = new Uint8Array(n), chan = new Float32Array(n), b = new Float32Array(n);
    for (var cI = 0; cI < 3; cI++) {
      for (i = 0; i < n; i++) chan[i] = px[i * 4 + cI];
      for (y = 1; y < h - 1; y++) for (x = 1; x < w - 1; x++) {
        i = y * w + x;
        b[i] = (chan[i - w - 1] + chan[i - w + 1] + chan[i + w - 1] + chan[i + w + 1] +
          2 * (chan[i - 1] + chan[i + 1] + chan[i - w] + chan[i + w]) + 4 * chan[i]) / 16;
      }
      for (y = 2; y < h - 2; y++) for (x = 2; x < w - 2; x++) {
        i = y * w + x;
        var gx = b[i + 1 - w] + 2 * b[i + 1] + b[i + 1 + w] - b[i - 1 - w] - 2 * b[i - 1] - b[i - 1 + w];
        var gy = b[i + w - 1] + 2 * b[i + w] + b[i + w + 1] - b[i - w - 1] - 2 * b[i - w] - b[i - w + 1];
        var m = Math.sqrt(gx * gx + gy * gy);
        if (m > mag[i]) {
          mag[i] = m;
          var a = Math.atan2(gy, gx) * 180 / Math.PI;
          dirT[i] = ((Math.round(a) % 180) + 180) % 180;
        }
      }
    }
    // keep the strongest ~12% of pixels, thinned across the edge
    var hist = new Uint32Array(1024), seen = 0;
    for (i = 0; i < n; i++) hist[Math.min(1023, mag[i] | 0)]++;
    for (t = 1023; t > 0 && seen < n * 0.12; t--) seen += hist[t];
    var limit = Math.max(24, Math.min(t, hard ? 70 : 160));
    var edge = new Uint8Array(n), cos = [], sin = [];
    for (t = 0; t < 180; t++) { cos.push(Math.cos(t * Math.PI / 180)); sin.push(Math.sin(t * Math.PI / 180)); }
    var R = Math.ceil(Math.sqrt(w * w + h * h)), RW = 2 * R + 1, acc = new Float32Array(180 * RW);
    for (y = 2; y < h - 2; y++) for (x = 2; x < w - 2; x++) {
      i = y * w + x;
      if (mag[i] < limit) continue;
      t = dirT[i];
      var ox = Math.round(cos[t]), oy = Math.round(sin[t]), o = oy * w + ox;
      if (mag[i] < mag[i + o] || mag[i] < mag[i - o]) continue;
      edge[i] = 1;
      for (var dt = -4; dt <= 4; dt++) {
        var tt = t + dt;
        if (tt < 0) tt += 180; else if (tt >= 180) tt -= 180;
        acc[tt * RW + Math.round(x * cos[tt] + y * sin[tt]) + R] += 1;
      }
    }
    // strongest straight lines
    var lines = [], minVotes = Math.min(w, h) * (hard ? 0.08 : 0.16);
    while (lines.length < (hard ? 50 : 34)) {
      var best = minVotes, bi = -1;
      for (i = 0; i < acc.length; i++) if (acc[i] > best) { best = acc[i]; bi = i; }
      if (bi < 0) break;
      var bt = Math.floor(bi / RW), br = bi % RW - R;
      lines.push({ t: bt, r: br, c: cos[bt], s: sin[bt], v: best });
      for (dt = -4; dt <= 4; dt++) {
        var t2 = bt + dt, sign = 1;
        if (t2 < 0) { t2 += 180; sign = -1; } else if (t2 >= 180) { t2 -= 180; sign = -1; }
        for (var dr = -3; dr <= 3; dr++) {
          var ri = sign * br + dr + R;
          if (ri >= 0 && ri < RW) acc[t2 * RW + ri] = 0;
        }
      }
    }

    // edge support along one side, looking 1 px either way
    function support(p, q, line) {
      var len = dist(p, q), steps = Math.max(8, Math.round(len / 3)), hit = 0;
      for (var s = 0; s <= steps; s++) {
        var f = 0.05 + 0.9 * s / steps, X = p.x + (q.x - p.x) * f, Y = p.y + (q.y - p.y) * f, ok = 0;
        for (var d = -1; d <= 1 && !ok; d++) {
          var xx = Math.round(X + d * line.c), yy = Math.round(Y + d * line.s);
          if (xx >= 0 && yy >= 0 && xx < w && yy < h && edge[yy * w + xx]) ok = 1;
        }
        hit += ok;
      }
      return hit / (steps + 1);
    }
    function angle(a, b2) { var d = Math.abs(a.t - b2.t); return Math.min(d, 180 - d); }

    var pairs = [], found = [];
    for (i = 0; i < lines.length; i++) for (var j = i + 1; j < lines.length; j++) {
      if (angle(lines[i], lines[j]) <= 14) pairs.push([lines[i], lines[j]]);
    }
    for (i = 0; i < pairs.length; i++) for (j = i + 1; j < pairs.length; j++) {
      var A = pairs[i], B = pairs[j];
      if (angle(A[0], B[0]) < 74 || angle(A[1], B[1]) < 74) continue;
      var p0 = cross(A[0], B[0]), p1 = cross(A[0], B[1]), p2 = cross(A[1], B[1]), p3 = cross(A[1], B[0]);
      if (!p0 || !p1 || !p2 || !p3) continue;
      var P = [p0, p1, p2, p3], out = false;
      for (t = 0; t < 4; t++) if (P[t].x < -w * 0.04 || P[t].y < -h * 0.04 || P[t].x > w * 1.04 || P[t].y > h * 1.04) out = true;
      if (out) continue;
      var s1 = dist(p0, p1), s2 = dist(p1, p2), s3 = dist(p2, p3), s4 = dist(p3, p0);
      var u = (s1 + s3) / 2, v = (s2 + s4) / 2, ratio = Math.min(u, v) / Math.max(u, v);
      if (ratio < 0.58 || ratio > 0.86) continue;
      if (Math.min(s1, s3) / Math.max(s1, s3) < 0.72 || Math.min(s2, s4) / Math.max(s2, s4) < 0.72) continue;
      var area = Math.abs((p2.x - p0.x) * (p3.y - p1.y) - (p3.x - p1.x) * (p2.y - p0.y)) / 2 / n;
      if (area < 0.03) continue;
      var e1 = support(p0, p1, A[0]), e2 = support(p1, p2, B[1]), e3 = support(p2, p3, A[1]), e4 = support(p3, p0, B[0]);
      var low = Math.min(e1, e2, e3, e4), mean = (e1 + e2 + e3 + e4) / 4;
      if (low < 0.2 || mean < 0.42) continue; // loose, because comparing pictures weeds out wrong ones
      found.push({ P: P, score: mean + 0.3 * low + 0.5 * Math.sqrt(area) - 2.2 * Math.abs(ratio - 0.716)  });
    }
    found.sort(function (a, b2) { return b2.score - a.score; });
    var keep = [];
    for (i = 0; i < found.length && keep.length < 10; i++) {
      var q = orderCorners(found[i].P), fresh = true;
      for (j = 0; j < keep.length; j++) {
        var move = 0;
        for (t = 0; t < 4; t++) move = Math.max(move, dist(q[t], keep[j].small[t]));
        if (move < 9) fresh = false;
      }
      if (fresh) keep.push({ small: q, score: found[i].score, q: q.map(function (p) { return { x: (p.x + 0.5) * photo.w / w, y: (p.y + 0.5) * photo.h / h }; }) });
    }
    return keep;
  }

  // Order as top-left, top-right, bottom-right, bottom-left with the short side on top.
  function orderCorners(P) {
    var cx = 0, cy = 0;
    P.forEach(function (p) { cx += p.x / 4; cy += p.y / 4; });
    var q = P.slice().sort(function (a, b) { return Math.atan2(a.y - cy, a.x - cx) - Math.atan2(b.y - cy, b.x - cx); });
    if (dist(q[0], q[1]) + dist(q[2], q[3]) > dist(q[1], q[2]) + dist(q[3], q[0])) q.push(q.shift());
    // two choices left (half a turn apart): the one whose top edge is higher in the photo
    if (q[0].y + q[1].y > q[2].y + q[3].y) q = [q[2], q[3], q[0], q[1]];
    return q;
  }

  function wholePhoto(photo) {
    var w = photo.w, h = photo.h, tall = h >= w;
    var cw = tall ? Math.min(w, h * 0.716) : Math.min(h, w * 0.716), ch = cw / 0.716;
    var hw = (tall ? cw : ch) / 2, hh = (tall ? ch : cw) / 2;
    return orderCorners([{ x: w / 2 - hw, y: h / 2 - hh }, { x: w / 2 + hw, y: h / 2 - hh }, { x: w / 2 + hw, y: h / 2 + hh }, { x: w / 2 - hw, y: h / 2 + hh }]);
  }

  // ---------- recognising the picture ----------

  var ALONE = 0.05; // no other card this close: no reprint to tell apart, so the text isn't needed (tested: 0.03 is enough)
  var CLEAR = 0.88; // well lined up on the right card; below this it's worth looking further
  var LIKELY = 0.8; // pictures this alike are the same art; a table with no card on it can reach about 0.75

  function smaller(photo) {
    var k = Math.min(1, 700 / Math.max(photo.w, photo.h)), src = photo.canvas, w = photo.w, h = photo.h;
    while (w * 0.5 > photo.w * k * 1.1) { var half = makeCanvas(w / 2, h / 2); half.getContext('2d').drawImage(src, 0, 0, half.width, half.height); src = half; w = half.width; h = half.height; }
    var c = makeCanvas(photo.w * k, photo.h * k), g = c.getContext('2d', { willReadFrequently: true });
    g.drawImage(src, 0, 0, c.width, c.height);
    return { data: g.getImageData(0, 0, c.width, c.height).data, w: c.width, h: c.height };
  }
  function printAt(photo, small, q) {
    var m = unitToQuad(q), get = window.CardPrint.fromPixels(small.data, small.w, small.h);
    return window.CardPrint.print(function (u, v, c) {
      var z = m[6] * u + m[7] * v + 1;
      get((m[0] * u + m[1] * v + m[2]) / z / photo.w, (m[3] * u + m[4] * v + m[5]) / z / photo.h, c);
    }, true);
  }
  function encode(prints) {
    var s = '';
    prints.forEach(function (p) { var b = window.CardPrint.pack(p); for (var i = 0; i < b.length; i++) s += String.fromCharCode(b[i] & 255); });
    return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
  }
  function decodePrint(t) {
    var s = atob(t.replace(/-/g, '+').replace(/_/g, '/')), out = new Float32Array(s.length);
    for (var i = 0; i < s.length; i++) out[i] = (s.charCodeAt(i) << 24 >> 24) / window.CardPrint.SCALE;
    return out;
  }
  async function look(prints) {
    if (window.CardData) return window.CardData.look(prints); // phone version: the cards are on the phone
    var ctl = new AbortController(), t = setTimeout(function () { ctl.abort(); }, 6000);
    try {
      var r = await fetch('/api/look?f=' + encode(prints), { signal: ctl.signal });
      if (!r.ok) throw new Error('look');
      return (await r.json()).looks;
    } finally { clearTimeout(t); }
  }
  // Nudges the corners until the photo lines up with a card's picture as well as it can.
  function lineUp(photo, small, q, ref) {
    var alike = window.CardPrint.alike, size = Math.sqrt(dist(q[0], q[1]) * dist(q[1], q[2])), best = alike(printAt(photo, small, q), ref);
    var moves = [];
    [[1, 1, 1, 1, 0, 0, 0, 0], [0, 0, 0, 0, 1, 1, 1, 1], [-1, 1, 1, -1, -1.4, -1.4, 1.4, 1.4], [-1, 1, 1, -1, 0, 0, 0, 0], [0, 0, 0, 0, -1, -1, 1, 1], [1.4, 1.4, -1.4, -1.4, -1, 1, 1, -1],
      [1, 0, 0, 0, 0, 0, 0, 0], [0, 1, 0, 0, 0, 0, 0, 0], [0, 0, 1, 0, 0, 0, 0, 0], [0, 0, 0, 1, 0, 0, 0, 0], [0, 0, 0, 0, 1, 0, 0, 0], [0, 0, 0, 0, 0, 1, 0, 0], [0, 0, 0, 0, 0, 0, 1, 0], [0, 0, 0, 0, 0, 0, 0, 1]
    ].forEach(function (m) { moves.push(m, m.map(function (v) { return -v; })); });
    for (var step = size * 0.045; step > size * 0.004; step /= 2) for (var round = 0, better = true; better && round < 6; round++) {
      better = false;
      moves.forEach(function (m) {
        var t = q.map(function (p, i) { return { x: p.x + m[i] * step, y: p.y + m[i + 4] * step }; }), s = alike(printAt(photo, small, t), ref);
        if (s > best + 1e-4) { best = s; q = t; better = true; }
      });
    }
    return { q: q, score: best };
  }
  var HOLDER = 3.25 / 5.375; // graded holders, wide by tall
  function inHolder(q) {
    var m = unitToQuad(q);
    return [[0.115, 0.26], [0.885, 0.26], [0.885, 0.912], [0.115, 0.912]].map(function (p) {
      var z = m[6] * p[0] + m[7] * p[1] + 1;
      return { x: (m[0] * p[0] + m[1] * p[1] + m[2]) / z, y: (m[3] * p[0] + m[4] * p[1] + m[5]) / z };
    });
  }
  // -> { q, near: [{ id, score }] best first } or null when no card picture comes close
  // sure: outlines that were already found some other way, tried on their own first
  async function recognise(photo, small, outlines, sure) {
    if (!window.CardPrint) return null;
    var whole = wholePhoto(photo), cx = photo.w / 2, cy = photo.h / 2, best = null, seen = [], more;
    var first = (sure || []).concat(outlines), rest = [];
    // a graded card sits inside a longer holder, below the label
    outlines.slice(0, 6).forEach(function (q) { if (slim(q)) (rest.length < 3 ? first : rest).push(inHolder(q)); });
    first = first.slice(0, 10);
    centred(photo).forEach(function (q) { rest.push(inHolder(q)); });
    [1, 0.84, 0.7].forEach(function (k) { rest.push(whole.map(function (p) { return { x: cx + (p.x - cx) * k, y: cy + (p.y - cy) * k }; })); });
    // the same, for a card lying across the photo
    var most = Math.min(photo.w, photo.h) / 2;
    [0.97, 0.86, 0.75].forEach(function (k) {
      var a = most * k, b = a * 0.716, wide = photo.h >= photo.w, x = wide ? a : b, y = wide ? b : a;
      rest.push(orderCorners([{ x: cx - x, y: cy - y }, { x: cx + x, y: cy - y }, { x: cx + x, y: cy + y }, { x: cx - x, y: cy + y }]));
    });
    function score(o) { return o.l.near.length ? o.l.near[0].score : -1; }
    // The likeliest outlines first; the rest only when those don't settle it.
    for (var stage = 0; stage < 2; stage++) {
      var starts = first, tries = [];
      if (stage) { more = findCards(photo, true).map(function (c) { return c.q; }); outlines.push.apply(outlines, more); starts = more.concat(more.slice(0, 4).filter(slim).map(inHolder), rest); }
      if (!starts.length) continue;
      starts.forEach(function (q) { tries.push(q, [q[2], q[3], q[0], q[1]]); });
      var looks = await look(tries.map(function (q) { return printAt(photo, small, q); }));
      seen = seen.concat(looks.map(function (l, i) { return { q: tries[i], l: l, n: 0 }; }).filter(function (o) { return o.l.near.length; }));
      // Line up the most promising one, then the next, until one is clear.
      for (var turn = 0; turn < [3, 6][stage]; turn++) {
        var o = seen.filter(function (x) { return x.n < 2; }).sort(function (a, b) { return score(b) - b.n * 0.08 - score(a) + a.n * 0.08; })[0];
        if (!o) break;
        await pause();
        var q = lineUp(photo, small, o.q, decodePrint(o.l.print)).q, l = (await look([printAt(photo, small, q)]))[0], n = o.n + 1;
        o.n = 2;
        var now = { q: q, l: l, n: n };
        seen.push(now);
        if (l.near.length && (!best || score(now) > best.near[0].score)) best = { q: q, near: l.near, print: l.print };
        if (best && best.near[0].score > CLEAR) return best;
      }
    }
    return best;
  }
  function slim(q) { return (dist(q[0], q[1]) + dist(q[2], q[3])) / (dist(q[1], q[2]) + dist(q[3], q[0])) < 0.67; }
  // The card's exact edges, for reading its small print: the found outline when there is one, else the picture lined up once more
  function exact(photo, small, seen, cards) {
    var size = dist(seen.q[0], seen.q[1]), best = null, off = size * 0.13;
    cards.forEach(function (c) { [c, [c[2], c[3], c[0], c[1]]].forEach(function (q) {
      var d = Math.max.apply(null, q.map(function (p, i) { return dist(p, seen.q[i]); }));
      if (d < off) { off = d; best = q; }
    }); });
    return best || (seen.print ? lineUp(photo, small, seen.q, decodePrint(seen.print)).q : seen.q);
  }
  // Holders filling most of the photo
  function centred(photo) {
    return [0.97, 0.84, 0.72].map(function (k) {
      var y = Math.min(photo.h, photo.w / HOLDER) / 2 * k, x = y * HOLDER, cx = photo.w / 2, cy = photo.h / 2;
      return [{ x: cx - x, y: cy - y }, { x: cx + x, y: cy - y }, { x: cx + x, y: cy + y }, { x: cx - x, y: cy + y }];
    });
  }

  // ---------- straightening ----------

  // Mapping from the unit square to the four corners.
  function unitToQuad(q) {
    var dx1 = q[1].x - q[2].x, dx2 = q[3].x - q[2].x, sx = q[0].x - q[1].x + q[2].x - q[3].x;
    var dy1 = q[1].y - q[2].y, dy2 = q[3].y - q[2].y, sy = q[0].y - q[1].y + q[2].y - q[3].y;
    var d = dx1 * dy2 - dx2 * dy1 || 1e-9;
    var g = (sx * dy2 - dx2 * sy) / d, h = (dx1 * sy - sx * dy1) / d;
    return [q[1].x - q[0].x + g * q[1].x, q[3].x - q[0].x + h * q[3].x, q[0].x,
      q[1].y - q[0].y + g * q[1].y, q[3].y - q[0].y + h * q[3].y, q[0].y, g, h];
  }

  // Grey, straightened piece of the card. Box is in card fractions.
  function cutStrip(photo, q, box, scale) {
    var cw = CARD_W * (scale || 1), ch = CARD_H * (scale || 1);
    var m = unitToQuad(q), W = Math.round((box.x1 - box.x0) * cw), H = Math.round((box.y1 - box.y0) * ch);
    var out = new Float32Array(W * H), D = photo.data, pw = photo.w, ph = photo.h;
    for (var y = 0; y < H; y++) for (var x = 0; x < W; x++) {
      var u = box.x0 + (x + 0.5) / cw, v = box.y0 + (y + 0.5) / ch, z = m[6] * u + m[7] * v + 1;
      var X = (m[0] * u + m[1] * v + m[2]) / z - 0.5, Y = (m[3] * u + m[4] * v + m[5]) / z - 0.5;
      X = X < 0 ? 0 : X > pw - 1.001 ? pw - 1.001 : X;
      Y = Y < 0 ? 0 : Y > ph - 1.001 ? ph - 1.001 : Y;
      var xi = X | 0, yi = Y | 0, fx = X - xi, fy = Y - yi, i = (yi * pw + xi) * 4, j = i + pw * 4;
      var a = D[i] * 0.3 + D[i + 1] * 0.59 + D[i + 2] * 0.11, b = D[i + 4] * 0.3 + D[i + 5] * 0.59 + D[i + 6] * 0.11;
      var c = D[j] * 0.3 + D[j + 1] * 0.59 + D[j + 2] * 0.11, d = D[j + 4] * 0.3 + D[j + 5] * 0.59 + D[j + 6] * 0.11;
      out[y * W + x] = (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy;
    }
    return { g: out, w: W, h: H };
  }

  // Straightened colour close-ups of where a 1st Edition stamp is printed, for the person to look at.
  var STAMP_BOXES = [{ x0: 0.02, x1: 0.34, y0: 0.5, y1: 0.64 }, { x0: 0.02, x1: 0.34, y0: 0.84, y1: 0.98 }];
  function stampViews(photo, q) {
    var m = unitToQuad(q), D = photo.data, pw = photo.w, ph = photo.h;
    return STAMP_BOXES.map(function (box) {
      var W = 480, H = Math.round(W * (box.y1 - box.y0) / (box.x1 - box.x0) * 1.396), c = makeCanvas(W, H), g = c.getContext('2d'), im = g.createImageData(W, H), o = im.data;
      for (var y = 0; y < H; y++) for (var x = 0; x < W; x++) {
        var u = box.x0 + (box.x1 - box.x0) * (x + 0.5) / W, v = box.y0 + (box.y1 - box.y0) * (y + 0.5) / H, z = m[6] * u + m[7] * v + 1;
        var X = Math.max(0, Math.min(pw - 1.001, (m[0] * u + m[1] * v + m[2]) / z - 0.5)), Y = Math.max(0, Math.min(ph - 1.001, (m[3] * u + m[4] * v + m[5]) / z - 0.5));
        var xi = X | 0, yi = Y | 0, fx = X - xi, fy = Y - yi, i = (yi * pw + xi) * 4, j = i + pw * 4, k = (y * W + x) * 4;
        for (var n = 0; n < 3; n++) o[k + n] = (D[i + n] * (1 - fx) + D[i + 4 + n] * fx) * (1 - fy) + (D[j + n] * (1 - fx) + D[j + 4 + n] * fx) * fy;
        o[k + 3] = 255;
      }
      g.putImageData(im, 0, 0);
      return c;
    });
  }

  // The 1st Edition stamp looks the same on every card. This is its average shape, 46 x 36 on a card 600 wide.
  var STAMP_W = 46, STAMP_H = 36, STAMP = 'HBsaGhsbGxoZGRkYGBAHBwYEAgQQFBMREQ8ODAoJBwUDAf/9/Pr6+Pj29vT09BwbGxsbHBsaGBQVGRb+4t3g39vlCRYRAwUMDw0MCggHBQICAP78+/v5+ff49vYcHBscGxwbFgT1ABcX/eHW0tPb6wwYBOTj/A0PDQsJCAYFAwIBAP79+/v8+fr4HBwcHBwcGxDr1egOGhEF8NbZ+A0XFvfU1fgPDw4NCwkIBwYEAwMBAP/+/f38/BscHBscGxsU9dbb/xkcF/zW2gQaGQ7q0+EEEREQEA4LCwgIBwYFBAICAQD//v4cHR0dHRweHQji1e4RHBj81tkBGBcE3dPuDhUTDwsJCw0MCgoIBwcFBQMCAQEAHh0XDwwQGSAW8tXeBBob/tnY/hgV9dXY/BQTCPnr6PMDDQwLCwoJCAcGBAQDAx0Q+efh6f0THAXe1fMVHQDZ1v0YDufR4wkVA+jXz9DV6gYODQ0MCgoJCQgGBQUQ8trV1tTb9BMT7dPfCRwB2db9GALa0vERCujR0eHl1Nj6EBAODg0NDQwKCAgI9dnW7fvo1dn8FwDY1foZCezqBRb619kBE/bW0+0J/tvU9hETERAPDw4NDAsLC/HX1OoICOvV5hAQ7ej+DwX39f8H/O70Dw7m0uYLD/HU2f8UFBMSEhIQEA4NDQ0J79nX7Af93N4LHQv98+rh3dvc4Ofv/hIN49LqA/LY0+wMFhQUExITEhIRDw8PGg3z29Xn7dniDRP75djS0M/Oz8/T2OP4Bu/U1dvU0uUEFRcWFhUUFBQUExIRER0cEPbc09TW8wfz3NPQz8/Q2N/X0dDS2+315tfT2u0GGBoYFxQVFxYWFhQUExIeHx0Q+d7V6v/x2dDR0dfh7v8A5NLQ0NDX6//9+wIPFxUNCAD6BRYYFxYVFhUUGhkcGhH78AH43NHR0NfvBBMbEOnR0NDQ0dr6FBEJA/vx6uPb2vQUGRgXFxcWFgT8DBEFAgoF5dLQ0dDX6voUHxHo0dDR0dHR5AgB49rX1dTS0dj4FhoZGBgYFxfu4P8E5O4N+djR0dHR09flDB8T6NHQ0NDQ0Nf2+tvW2dXS0drwCRkbGhkZGRgX4tv8+tjpCezT0NDQ0NHR4AsfE+nR0NDQ0NDS6AT99ejW0dTh8PgLGxsaGhkYF9fX6ubW8QXi0dDQ0NHR0uEMHxHq0tDQ0NDR0N8JDvTf0dHS1tfa+xocGxoZGRjT09XT1PgC3NDQ0NDQ0dLhCx4Q6dLQ0M/P0NDaAgDb0NDS1dre5gMaHBsaGhkZ7ejg297/AdvR0NHQ0NLS4AseEejR0NDQ0NDR2f/829zm7fX9BAsVHBwbGxsaGg4KBP79DgTd0tDR0NDR0uAMHhHo0dDQ0NHS09sDDv4DCxAVGBkcHBwcHBwcGxoaGBcWFhoJ4tLR0tDR0dLgCx4R6NHQ0NDR09PhCxsZGx0dHh4dHRwcHB0cHBwaGRkaGhscD+zU0dLQ0dLS4AsfEOjR0NHR0tPU6hMfHx8eHR0dHR0cHBwdHRwcGhgZGhoaGxb52tHS0tLS0uAKHxHp0dHS0dPS2PgaHx4eHR0dHR0dHBwcHB0cHBsZGRobGhoaCOjU0tPS09vuESAV9dzT0dPT0+YKHh8dHh4dHR0eHR0cHRwcHBwcGRoaGxoaGxX94NLS0tjtAhMXFAXw2tLT0978GR8eHh4eHR4eHR0dHR0dHB0cGxoaGhoaGhsbD/Xd09HW5/P29fXz6trS09v1EyAfHh8eHh4eHh0dHR0cHRwcHBsaGhoaGxsaGxoM9eDU0dXZ2djZ2NfT1N/0Dh4fHh8fHx4eHh4dHR0cHB0dHBsaGhoaGxsbGxocGg/86NvV0tHR0dHU2eb8ER0fHh4fHh4eHh4eHh0dHBwdHRwbGxsbGxwcHBwbHB0bFQf57ubh3uDk7fkHFx8fHh4eHh4eHh4eHh4dHBwcHBwcGxscHBwdHR0dHRwcHB0aFQ8IAgADBw4VGx8fHh0eHh4eHh0eHh4dHBwcHBwcHBsbHBwcHR4eHR0cHBwcHR4eHBoYGhscHh4dHR0eHh4eHh4eHh4eHRwcHBwcHBwbGhsbHB0eHRwcHBwcGx0eHx8eHh4eHh4dHR0dHh4dHR0eHh4eHRwcHB0dHRwcGxkaGxwcHBwbGxwcHBwcHR4eHh4eHh4dHR0dHh4eHR0dHh4eHh0cHB0dHR0cGxoZ';
  // Where it is printed: under the picture on Pokemon, bottom left on Trainers, top right on Energy. Card 600 x 838.
  var STAMP_AT = [[12, 432, 100, 500], [90, 730, 168, 802], [488, 38, 568, 108]];
  var STAMP_YES = 0.76, STAMP_NO = 0.68; // tested: cards with the stamp score 0.86 and up, cards without it 0.66 and down
  // -> { found: true, false or null when it can't tell, score }
  function findStamp(photo, q) {
    var raw = atob(STAMP), n = STAMP_W * STAMP_H, t = new Float32Array(n), m = unitToQuad(q), get = window.CardPrint.fromPixels(photo.data, photo.w, photo.h), best = -1, glare = 0, c = [0, 0, 0], i, x, y;
    for (i = 0; i < n; i++) t[i] = raw.charCodeAt(i) << 24 >> 24;
    var mean = t.reduce(function (a, v) { return a + v; }, 0) / n, len = 0;
    for (i = 0; i < n; i++) { t[i] -= mean; len += t[i] * t[i]; }
    len = Math.sqrt(len);
    STAMP_AT.forEach(function (box, where) {
      [0.95, 1, 1.05].forEach(function (k) {
        var w = Math.round((box[2] - box[0]) / k), h = Math.round((box[3] - box[1]) / k), g = new Float32Array(w * h), white = 0;
        for (y = 0; y < h; y++) for (x = 0; x < w; x++) {
          var u = (box[0] + (x + 0.5) * k) / 600, v = (box[1] + (y + 0.5) * k) / 838, z = m[6] * u + m[7] * v + 1;
          get((m[0] * u + m[1] * v + m[2]) / z / photo.w, (m[3] * u + m[4] * v + m[5]) / z / photo.h, c);
          g[y * w + x] = c[0] * 0.3 + c[1] * 0.59 + c[2] * 0.11;
          if (g[y * w + x] > 250) white++;
        }
        if (!where) glare = Math.max(glare, white / (w * h));
        for (var oy = 0; oy + STAMP_H <= h; oy++) for (var ox = 0; ox + STAMP_W <= w; ox++) {
          var a = 0, aa = 0, at = 0;
          for (y = 0, i = 0; y < STAMP_H; y++) for (x = 0; x < STAMP_W; x++, i++) { var p = g[(oy + y) * w + ox + x]; a += p; aa += p * p; at += p * t[i]; }
          var s = at / (Math.sqrt(Math.max(1e-3, aa - a * a / n)) * len);
          if (s > best) best = s;
        }
      });
    });
    return { found: best >= STAMP_YES ? true : best < STAMP_NO && glare < 0.25 ? false : null, score: Math.round(best * 100) / 100 };
  }

  // Evens out the lighting and stretches contrast. Guesses whether the text is dark or pale;
  // flip=true uses the other choice. clean=true also removes solid boxes such as set-code badges.
  function stripCanvas(strip, flip, radius, clean) {
    var w = strip.w, h = strip.h, g = strip.g, W = w + 1, x, y, i;
    var sum = new Float64Array(W * (h + 1));
    for (y = 0; y < h; y++) {
      var row = 0;
      for (x = 0; x < w; x++) { row += g[y * w + x]; sum[(y + 1) * W + x + 1] = sum[y * W + x + 1] + row; }
    }
    var diff = new Float32Array(w * h), hist = new Uint32Array(512);
    for (y = 0; y < h; y++) {
      var y0 = Math.max(0, y - radius), y1 = Math.min(h, y + radius + 1);
      for (x = 0; x < w; x++) {
        var x0 = Math.max(0, x - radius), x1 = Math.min(w, x + radius + 1);
        var mean = (sum[y1 * W + x1] - sum[y0 * W + x1] - sum[y1 * W + x0] + sum[y0 * W + x0]) / ((y1 - y0) * (x1 - x0));
        var d = g[y * w + x] - mean;
        diff[y * w + x] = d;
        hist[Math.max(0, Math.min(511, Math.round(d) + 256))]++;
      }
    }
    var seen = 0, lo = 0, top = 511;
    while (lo < 511 && seen < w * h * 0.012) seen += hist[lo++];
    for (seen = 0; top > 0 && seen < w * h * 0.012;) seen += hist[top--];
    var light = (top - 256 > 256 - lo) !== !!flip;
    if (light) {
      lo = 512 - top;
      for (i = 0; i < diff.length; i++) diff[i] = -diff[i];
    }
    lo = Math.min(lo - 256, -14); // never blow plain noise up into "text"
    var hi = Math.max(2, -lo * 0.12);
    if (clean) dropBoxes(diff, w, h, lo * 0.5);
    var pad = 14, c = makeCanvas(w + pad * 2, h + pad * 2), ctx = c.getContext('2d');
    var im = ctx.createImageData(c.width, c.height), o = im.data;
    o.fill(255);
    for (y = 0; y < h; y++) for (x = 0; x < w; x++) {
      var v = (diff[y * w + x] - lo) / (hi - lo) * 255;
      i = ((y + pad) * c.width + x + pad) * 4;
      o[i] = o[i + 1] = o[i + 2] = v < 0 ? 0 : v > 255 ? 255 : v;
    }
    ctx.putImageData(im, 0, 0);
    return c;
  }

  // Blanks dark blobs that cannot be a printed digit or letter in the number line.
  function dropBoxes(diff, w, h, cut) {
    var seen = new Uint8Array(w * h), stack = [];
    for (var s = 0; s < diff.length; s++) {
      if (seen[s] || diff[s] > cut) continue;
      var blob = [], x0 = w, x1 = 0, y0 = h, y1 = 0;
      seen[s] = 1; stack.push(s);
      while (stack.length) {
        var i = stack.pop(), x = i % w, y = (i - x) / w;
        blob.push(i);
        if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y;
        if (x > 0 && !seen[i - 1] && diff[i - 1] <= cut) { seen[i - 1] = 1; stack.push(i - 1); }
        if (x < w - 1 && !seen[i + 1] && diff[i + 1] <= cut) { seen[i + 1] = 1; stack.push(i + 1); }
        if (y > 0 && !seen[i - w] && diff[i - w] <= cut) { seen[i - w] = 1; stack.push(i - w); }
        if (y < h - 1 && !seen[i + w] && diff[i + w] <= cut) { seen[i + w] = 1; stack.push(i + w); }
      }
      var bw = x1 - x0 + 1, bh = y1 - y0 + 1;
      // a badge has solid top and bottom edges; digits smeared together by blur do not
      var solid = false;
      if (bw > 44 && bh > 24) {
        var band = Math.round(bh * 0.12), rim = 0;
        for (i = 0; i < blob.length; i++) { var by = (blob[i] / w | 0) - y0; if (by < band || by >= bh - band) rim++; }
        solid = rim > band * 2 * bw * 0.78;
      }
      if (bh > 62 || bw > 200 || solid) {
        for (var yy = Math.max(0, y0 - 2); yy <= Math.min(h - 1, y1 + 2); yy++) {
          // only clear the whole box for solid badges; long thin lines lose just their own pixels
          if (solid) for (var xx = Math.max(0, x0 - 2); xx <= Math.min(w - 1, x1 + 2); xx++) diff[yy * w + xx] = 0;
        }
        for (i = 0; i < blob.length; i++) diff[blob[i]] = 0;
      }
    }
  }

  // ---------- reading ----------

  function read(worker, canvas, mode, whitelist) {
    return worker.setParameters({
      tessedit_pageseg_mode: String(mode),
      tessedit_char_whitelist: whitelist || '',
      user_defined_dpi: '300'
    }).then(function () {
      return worker.recognize(canvas, {}, { text: true, blocks: true });
    }).then(function (r) {
      var lines = [];
      (r.data.blocks || []).forEach(function (b) {
        (b.paragraphs || []).forEach(function (p) { (p.lines || []).forEach(function (l) { lines.push(l); }); });
      });
      return { text: r.data.text || '', lines: lines };
    });
  }

  var LETTERS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';
  var NAME_CHARS = LETTERS + "0123456789 '’-.&é";
  var NUMBER_CHARS = '0123456789/ABGHLMNOPRSTVWXY';
  var JUNK = /^(basic|asic|stage|s?t?age|evolves?|from|pok[eé]mon|trainer|supporter|item|stadium|tool|energy|hp|lv|level|put|onto|the|card|restored|mega evolution)$/i;
  var SUFFIX = { YMAX: 'VMAX', YSTAR: 'VSTAR', ex: 'ex', EX: 'EX', eX: 'ex', Ex: 'ex', gx: 'GX', GX: 'GX', Gx: 'GX', V: 'V', v: 'V', VMAX: 'VMAX', Vmax: 'VMAX', vmax: 'VMAX', VSTAR: 'VSTAR', Vstar: 'VSTAR', BREAK: 'BREAK', 'VUNION': 'VUNION' };

  // Picks the name out of the words found in the top strip.
  function pickName(res) {
    var best = null;
    res.lines.forEach(function (line) {
      var words = (line.words || []).map(function (w) {
        return { t: w.text.replace(/’/g, "'").replace(/^[^A-Za-z0-9]+|[^A-Za-z0-9.']+$/g, '').replace(/^l(?=[A-Z][a-z])/, ''), c: w.confidence, h: w.bbox.y1 - w.bbox.y0, x0: w.bbox.x0, x1: w.bbox.x1 };
      }).filter(function (w) { return w.t; }).reduce(function (all, w) {
        // glue back a word the reader split in two ("Rayq uaza")
        var p = all[all.length - 1];
        if (p && /^[a-z]/.test(w.t) && !SUFFIX[w.t] && /^[A-Z][a-z]+$/.test(p.t) && w.x0 - p.x1 < p.h * 0.22) {
          p.c = Math.min(p.c, Math.max(w.c, 50)); p.t += w.t; p.x1 = w.x1;
        } else all.push(w);
        return all;
      }, []);
      if (words.some(function (w) { return /^(evolves?|from|put|onto)$/i.test(w.t); })) return;
      var out = [];
      for (var i = 0; i < words.length; i++) {
        var w = words[i];
        if (/^h[pP]?\d+$|^HP|^\d{2,3}(HP)?$/i.test(w.t) && out.length) break;     // hit points: name is over
        if (/^(LV|Lv)\.?\d*$/.test(w.t) && out.length) break;
        if (JUNK.test(w.t) || /^(HP|BASIC|STAGE)/.test(w.t)) { if (out.length && /^hp$/i.test(w.t)) break; if (/^stage$/i.test(w.t) && words[i + 1] && /^[12lI]$/.test(words[i + 1].t)) i++; continue; }
        if (/^\d+$/.test(w.t)) { if (out.length) break; continue; }
        if (SUFFIX[w.t] && out.length) { if (w.c >= 35) { w.t = SUFFIX[w.t]; out.push(w); } break; }
        if (w.c < 30 || !out.length && /^[a-z]/.test(w.t)) { if (out.length) break; continue; }                          // symbols misread as words
        var glued = /^([A-Z][a-z]{3,})(ex|EX|GX|VMAX|VSTAR|V)$/.exec(w.t);
        if (glued && glued[2] !== 'ex') w.t = glued[1] + ' ' + glued[2];
        if (w.t.replace(/[^A-Za-z]/g, '').length < 2) { if (out.length) break; continue; }
        if (/[a-z][A-Z]{2}|[bcdfghjklmnpqrstvwxz]{6}/.test(w.t) && !glued) continue;
        if (out.length && w.x0 - out[out.length - 1].x1 > w.h * 2.2) break;
        out.push(w);
        if (glued) break;
      }
      // a leading scrap far smaller than the main word belongs to the stage label
      var tall = Math.max.apply(null, out.map(function (w) { return w.h; }).concat([0]));
      while (out.length > 1 && (out[0].h < tall * 0.6 || out[0].t.length < 3 && !/^(Mr|Dr|Ho|Mt|Lt|N)\.?$/.test(out[0].t))) out.shift();
      var name = out.map(function (w) { return w.t; }).join(' ').replace(/[.']+$/, '');
      var main = out.filter(function (w) { return !SUFFIX[w.t]; });
      if (!main.length || name.replace(/[^A-Za-z]/g, '').length < 3 || !/^[A-Z]/.test(name) || !/[aeiouyé]/i.test(name)) return;
      if (tall < 30) return; // too small to be the name (stage label, rule text)
      var conf = 0, len = 0;
      main.forEach(function (w) { conf += w.c * w.t.length; len += w.t.length; });
      conf /= len;
      if (conf < 35 || (len <= 3 && conf < 88)) return;
      var score = conf + Math.min(tall, 90) * 0.5;
      if (!best || score > best.score) best = { name: name, conf: conf / 100, score: score };
    });
    return best;
  }

  // Finds a collector number. Strict on purpose: no slash or known prefix means no answer.
  function pickNumber(res) {
    var best = null;
    res.lines.forEach(function (line) {
      var words = line.words || [], text = '', confAt = [];
      words.forEach(function (w) {
        if (text) { text += ' '; confAt.push(100); }
        for (var i = 0; i < w.text.length; i++) confAt.push(w.confidence);
        text += w.text;
      });
      function offer(m, number, total, bonus) {
        var c = 100;
        for (var i = m.index; i < m.index + m[0].length; i++) if (confAt[i] < c) c = confAt[i];
        if ((!best || c + bonus > best.rank)) best = { number: number, total: total, conf: c / 100, rank: c + bonus };
      }
      var m, re = /(^|[^0-9\/])(\d{1,3}) ?\/ ?(\d{2,3})(?![0-9\/])/g;
      while ((m = re.exec(text))) {
        var num = parseInt(m[2], 10), tot = parseInt(m[3], 10);
        // secret rares run past the total, but never to several times it
        if (num >= 1 && tot >= 9 && num <= tot * 2.2 + 30) offer(m, m[2], m[3], 0);
      }
      re = /(TG|GG|RC|SV|SH|H) ?(\d{1,3}) ?\/ ?(TG|GG|RC|SV|SH|H) ?(\d{2,3})(?![0-9])/g;
      while ((m = re.exec(text))) if (m[1] === m[3] && +m[2] >= 1 && +m[2] <= +m[4]) offer(m, m[1] + m[2], m[3] + m[4], 10);
      re = /(^|[^A-Z])(SWSH|SM|XY|BW|HGSS|DP) ?(\d{2,3})(?![0-9\/])/g;
      while ((m = re.exec(text))) if ((m[2] === 'SWSH') === (m[3].length === 3) || m[2] === 'SM' || m[2] === 'XY') offer(m, m[2] + m[3], null, 5);
    });
    return best;
  }

  var NAME_BOX = { x0: 0.03, x1: 0.97, y0: 0.022, y1: 0.118 };
  // The line under the card's text: the number is on the left on newer cards and on the right on older ones
  var FOOT_BOXES = [{ x0: 0.06, x1: 0.44, y0: 0.93, y1: 0.978 }, { x0: 0.62, x1: 0.97, y0: 0.925, y1: 0.98 }];
  var FOOT_CHARS = '0123456789/';
  var LEFT_BOX = { x0: 0.02, x1: 0.52, y0: 0.905, y1: 0.99 };
  var RIGHT_BOX = { x0: 0.5, x1: 0.98, y0: 0.905, y1: 0.99 };

  // ---------- graded holders ----------

  // Where a holder's label is, measured from the card inside it.
  var LABEL_BOX = { x0: -0.1, x1: 1.1, y0: -0.37, y1: -0.045 };
  var GRADE_BOX = { x0: 0.62, x1: 1.09, y0: -0.36, y1: -0.05 };
  var LABEL_CHARS = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 #.-+/';
  var PSA_WORD = { 'GEM MT': '10', MINT: '9', 'NM-MT': '8', NM: '7', 'EX-MT': '6', EX: '5', 'VG-EX': '4', VG: '3', GOOD: '2', PR: '1' };
  // Grades that go with a word on the other companies' labels
  var ANY_WORD = { PRISTINE: ['10'], 'GEM MT': ['10', '9.5'], MINT: ['9', '9.5'], 'NM-MT': ['8', '8.5'], NM: ['7', '7.5'], 'EX-MT': ['6', '6.5'], EX: ['5', '5.5'], 'VG-EX': ['4', '4.5'], VG: ['3', '3.5'], GOOD: ['2', '2.5'], PR: ['1', '1.5'] };

  // A quick look before any reading: is there something label-like above the card?
  // -> null, or { red } where red means PSA's red frame
  function labelAhead(photo, q) {
    var m = unitToQuad(q), get = window.CardPrint.fromPixels(photo.data, photo.w, photo.h), c = [0, 0, 0], W = 120, H = 66, x, y;
    var g = new Float32Array(W * H), red = new Uint8Array(W * H), inside = 0;
    for (y = 0; y < H; y++) for (x = 0; x < W; x++) {
      var u = LABEL_BOX.x0 + (LABEL_BOX.x1 - LABEL_BOX.x0) * (x + 0.5) / W, v = LABEL_BOX.y0 + (LABEL_BOX.y1 - LABEL_BOX.y0) * (y + 0.5) / H, z = m[6] * u + m[7] * v + 1;
      var X = (m[0] * u + m[1] * v + m[2]) / z / photo.w, Y = (m[3] * u + m[4] * v + m[5]) / z / photo.h;
      if (X < 0 || Y < 0 || X > 1 || Y > 1) { g[y * W + x] = -1; continue; }
      inside++;
      get(X, Y, c);
      g[y * W + x] = c[0] * 0.3 + c[1] * 0.59 + c[2] * 0.11;
      red[y * W + x] = c[0] > 32 && c[0] > c[1] * 1.7 && c[0] > c[2] * 1.45 ? 1 : 0;
    }
    if (inside < W * H * 0.7) return null; // the photo ends at the card
    // PSA: two red lines right across, with a pale label between them
    var rows = [], frame = false;
    for (y = 0; y < H; y++) {
      var n = 0;
      for (x = 14; x < W - 14; x++) n += red[y * W + x] || y && red[(y - 1) * W + x] || y < H - 1 && red[(y + 1) * W + x] ? 1 : 0;
      rows.push(n / (W - 28));
    }
    for (y = 0; y < H && !frame; y++) for (var y2 = y + 24; rows[y] > 0.6 && y2 < H; y2++) {
      if (rows[y2] < 0.6) continue;
      var mid = 0;
      for (var k = y + 6; k < y2 - 5; k++) mid += rows[k];
      if (mid / Math.max(1, y2 - y - 11) < 0.35) { frame = true; break; }
    }
    // Lettering: many sharp light-dark changes from side to side, in the grade's corner and on the left.
    function busy(x0, x1) {
      var hit = 0, all = 0;
      for (var yy = 6; yy < H - 6; yy++) for (var xx = x0; xx < x1; xx++) {
        var a = g[yy * W + xx], b = g[yy * W + xx + 1];
        if (a < 0 || b < 0) continue;
        all++;
        if (Math.abs(a - b) > 6 + 0.09 * Math.max(a, b)) hit++;
      }
      return all ? hit / all : 0;
    }
    return frame || busy(6, 60) > 0.05 && busy(76, W - 6) > 0.03 ? { red: frame } : null;
  }

  function isRed(D, i) { return D[i] > 32 && D[i] > D[i + 1] * 1.7 && D[i] > D[i + 2] * 1.45; }
  // PSA's label is a pale strip in a red frame, so it can be found without knowing the card.
  // -> { card, label } (the card's place, and the same measured so that LABEL_BOX fits the label) or null
  function redLabel(photo, small) {
    var w = small.w, h = small.h, D = small.data, m = new Uint8Array(w * h), i, x, y, found = [];
    for (y = 1; y < h - 1; y++) for (x = 1; x < w - 1; x++) if (isRed(D, (y * w + x) * 4)) { i = y * w + x; m[i] = m[i - 1] = m[i + 1] = m[i - w] = m[i + w] = 1; }
    var stack = new Int32Array(w * h);
    for (var from = 0; from < w * h; from++) {
      if (m[from] !== 1) continue;
      var top = 1, n = 0, e = [1e9, -1e9, -1e9, 1e9], c = [];
      stack[0] = from; m[from] = 2;
      while (top) {
        i = stack[--top]; n++; x = i % w; y = i / w | 0;
        if (x + y < e[0]) { e[0] = x + y; c[0] = { x: x, y: y }; }
        if (x - y > e[1]) { e[1] = x - y; c[1] = { x: x, y: y }; }
        if (x + y > e[2]) { e[2] = x + y; c[2] = { x: x, y: y }; }
        if (x - y < e[3]) { e[3] = x - y; c[3] = { x: x, y: y }; }
        if (x > 0 && m[i - 1] === 1) { m[i - 1] = 2; stack[top++] = i - 1; }
        if (x < w - 1 && m[i + 1] === 1) { m[i + 1] = 2; stack[top++] = i + 1; }
        if (y > 0 && m[i - w] === 1) { m[i - w] = 2; stack[top++] = i - w; }
        if (y < h - 1 && m[i + w] === 1) { m[i + w] = 2; stack[top++] = i + w; }
      }
      if (n < w * 0.5) continue;
      var wide = (dist(c[0], c[1]) + dist(c[3], c[2])) / 2, tall = (dist(c[0], c[3]) + dist(c[1], c[2])) / 2;
      if (wide > Math.min(w, h) * 0.3 && wide / tall > 2.4 && wide / tall < 5) found.push({ c: c, wide: wide });
    }
    found.sort(function (a, b) { return b.wide - a.wide; });
    for (var k = 0; k < found.length && k < 3; k++) {
      var f = found[k].c.map(function (p) { return { x: (p.x + 0.5) * photo.w / w, y: (p.y + 0.5) * photo.h / h }; });
      var M = unitToQuad(f), L = { x0: -0.052, x1: 1.052, y0: -0.332, y1: -0.103 }; // the frame, measured in cards
      var label = [[0, -0.33], [1, -0.33], [1, -0.105], [0, -0.105]].map(function (p) {
        var u = (p[0] - L.x0) / (L.x1 - L.x0), v = (p[1] - L.y0) / (L.y1 - L.y0), z = M[6] * u + M[7] * v + 1;
        return { x: (M[0] * u + M[1] * v + M[2]) / z, y: (M[3] * u + M[4] * v + M[5]) / z };
      });
      // the card hangs straight below; its own picture then settles the exact place
      var ax = (f[1].x - f[0].x + f[2].x - f[3].x) / 2 / 1.104, ay = (f[1].y - f[0].y + f[2].y - f[3].y) / 2 / 1.104, bx = -ay * 1.397, by = ax * 1.397;
      var mx = (f[2].x + f[3].x) / 2 + bx * 0.103, my = (f[2].y + f[3].y) / 2 + by * 0.103;
      var card = [{ x: mx - ax / 2, y: my - ay / 2 }, { x: mx + ax / 2, y: my + ay / 2 }, { x: mx + ax / 2 + bx, y: my + ay / 2 + by }, { x: mx - ax / 2 + bx, y: my - ay / 2 + by }];
      // LABEL_BOX is measured from a card, so stretch the label's own corners to a card's size
      var N = unitToQuad(label), place = [[0, 0], [1, 0], [1, 1], [0, 1]].map(function (p) {
        var v = (p[1] + 0.33) / 0.225, z = N[6] * p[0] + N[7] * v + 1;
        return z > 0.2 ? { x: (N[0] * p[0] + N[1] * v + N[2]) / z, y: (N[3] * p[0] + N[4] * v + N[5]) / z } : null;
      });
      if (place.indexOf(null) >= 0) place = card;
      var ahead = labelAhead(photo, place);
      if (ahead && ahead.red) return { card: card, label: place };
    }
    return null;
  }

  // words: [{ t, c, x, y, h }] in label fractions. Adds up the clues; a slab needs several that agree.
  function parseLabel(words, red, only) {
    var out = { grader: red ? 'PSA' : null, words: {}, numbers: {}, faint: {}, plus: {}, clues: red ? 2 : 0, cert: false }, rows = [];
    // a logo read letter by letter: "S G C"
    var letters = words.filter(function (w) { return /^[ACGPS]{1,2}$/.test(w.t) && w.c > 45; });
    letters.forEach(function (w) {
      var near = letters.filter(function (o) { return Math.abs(o.y - w.y) < 0.1 && o.x >= w.x && o.x - w.x < 0.2; }).sort(function (a, b) { return a.x - b.x; });
      if (near.length > 1 && /^(PSA|CGC|SGC)$/.test(near.map(function (o) { return o.t; }).join(''))) words = words.concat({ t: near.map(function (o) { return o.t; }).join(''), c: 60, x: w.x, y: w.y, h: w.h });
    });
    words.forEach(function (w) {
      var no = /^#([A-Z]{0,4}\d{1,3})$/.exec(w.t.toUpperCase());
      if (no && w.c > 60) out.number = no[1];
      var t = w.t.toUpperCase().replace(/^[^A-Z0-9#]+|[^A-Z0-9+]+$/g, ''), co = { PSA: 'PSA', BECKETT: 'BGS', BGS: 'BGS', CGC: 'CGC', SGC: 'SGC', TAG: 'TAG', ACE: 'ACE' }[t];
      if (!t || w.c < 25) return;
      // "9 . 5" read as separate pieces
      if (/^[1-9]$/.test(t) && words.some(function (o) { return /^\.? ?5?$/.test(o.t) && o.t !== '5' && o.x > w.x && o.x - w.x < 0.09 && Math.abs(o.y - w.y) < 0.12; })) t += '.5';
      if (/^(CENTERING|CORNERS|EDGES|SURFACE)$/.test(t) && w.c > 45) out.sub = (out.sub || 0) + 1;
      if (co && w.c > 45 && !out.grader) { out.grader = co; out.weak = co === 'TAG' || co === 'ACE'; }
      if (co && w.c > 45 && co === out.grader) out.named = true;
      if (/^\d{7,10}$/.test(t) && w.c > 40) { out.cert = true; if (t.length === 8 || t.length === 9) out.psaCert = true; }
      if (/^P[O0]K[EÉ]M[O0]N$/.test(t)) out.pokemon = true;
      if (!only && w.x < 0.6) return; // grades are on the right
      var row = rows.find(function (r) { return Math.abs(r.y - w.y) < Math.max(r.h, w.h) * 0.5; });
      if (!row) rows.push(row = { y: w.y, h: w.h, t: [] });
      row.t.push({ x: w.x, t: t, c: w.c, h: w.h });
    });
    if (out.sub > 1 && !out.grader) out.grader = 'BGS'; // only Beckett prints these four
    rows.sort(function (a, b) { return a.y - b.y; });
    rows.forEach(function (r) {
      r.t.sort(function (a, b) { return a.x - b.x; });
      var conf = Math.min.apply(null, r.t.map(function (w) { return w.c; })), text = r.t.map(function (w) { return w.t; }).join(' ');
      var plain = text.replace(/#\S*/g, ' ').replace(/\bM1NT\b|\bMLNT\b|\bMIINT\b/g, 'MINT').replace(/\bGEN\b/, 'GEM'), word = null;
      [[/PRISTINE|PERFECT/, 'PRISTINE'], [/\bGEM ?-?(MT|MINT)|^GEM$/, 'GEM MT'], [/\bNM ?[-\/.]? ?(MT|MINT)/, 'NM-MT'], [/\bEX(CELLENT)? ?[-\/.]? ?(MT|MINT)/, 'EX-MT'], [/\bVG ?[-\/.]? ?EX/, 'VG-EX'],
        [/NEAR ?MINT ?[-\/.]? ?MINT/, 'NM-MT'], [/NEAR ?MINT|^NM\b/, 'NM'], [/\bMINT\b/, 'MINT'], [/^(EX|EXCELLENT)\b/, 'EX'], [/^(VG|VERY GOOD)\b/, 'VG'], [/^GOOD\b/, 'GOOD'], [/^(PR|POOR)\b/, 'PR']
      ].some(function (o) { if (o[0].test(plain)) word = o[1]; return !!word; });
      // A long name can run right up to a short grade: "FELT HAT NM"
      if (!word) {
        var end = r.t.filter(function (w) { return w.x > (only ? 0.6 : 0.8); }).map(function (w) { return w.t; }).join(' ');
        [[/^NM$/, 'NM'], [/^EX$/, 'EX'], [/^VG$/, 'VG'], [/^GOOD$/, 'GOOD'], [/^PR$/, 'PR']].some(function (o) { if (o[0].test(end)) word = o[1]; return !!word; });
      }
      if (word && /(MINT|MT|NM|EX|VG) ?\+/.test(plain)) out.plus[word] = true;
      if (word && conf >= 30) out.words[word] = Math.max(out.words[word] || 0, conf + (word.length < 3 ? -20 : 0));
      r.t.forEach(function (w) {
        var t = w.t.replace(/^[IL1][O0Q]$/, '10').replace(/^([1-9])[,-]?5$/, '$1.5');
        if (/^(10|[1-9](\.5)?)$/.test(t) && w.c >= 5) out.faint[t] = true;
        if (/^(10|[1-9](\.5)?)$/.test(t) && w.c >= 35) out.numbers[t] = Math.max(out.numbers[t] || 0, w.c + w.h * 100);
      });
    });
    return out;
  }
  function judge(a) {
    var words = Object.keys(a.words).sort(function (x, y) { return a.words[y] - a.words[x]; }), nums = Object.keys(a.numbers).sort(function (x, y) { return a.numbers[y] - a.numbers[x]; });
    var word = words[0], grade = null, agree = false, table = a.grader === 'PSA' ? null : ANY_WORD;
    words.some(function (w) {
      var fits = table ? table[w] : [PSA_WORD[w], w === 'GEM MT' || w === 'MINT' ? '' : PSA_WORD[w] + '.5'];
      if (a.plus[w]) fits = fits.filter(function (f) { return /5$/.test(f); });
      var hit = nums.find(function (n) { return fits.indexOf(n) >= 0; });
      if (hit) { grade = hit; agree = true; word = w; }
      else if (a.grader === 'PSA' && a.words[w] >= 25 && fits.some(function (f) { return a.faint[f]; })) { grade = fits.find(function (f) { return a.faint[f]; }); agree = true; word = w; } // a faint number next to the word that goes with it
      else if (a.plus[w] && fits.length === 1 && nums.indexOf(fits[0].charAt(0)) >= 0) { grade = fits[0]; agree = true; word = w; } // the point of 8.5 was lost, the + wasn't
      return agree;
    });
    if (!agree && word && (a.grader === 'PSA' || a.grader === 'BGS' && word !== 'GEM MT') && PSA_WORD[word] && !/^(NM|EX|VG)$/.test(word) && !a.plus[word] && a.words[word] >= 60 && words.length === 1) grade = PSA_WORD[word]; // these words belong to one grade only
    else if (!agree && !word && nums.length === 1 && a.twice && a.twice[nums[0]] && nums[0].length > 1) grade = nums[0]; // a single digit with no word next to it is too easy to misread
    var clues = (a.clues || 0) + (a.named ? a.weak ? 1 : 2 : 0) + (a.cert ? 2 : 0) + (a.sub > 1 ? 2 : 0) + (agree ? 2 : word ? 1 : 0) + (a.pokemon ? 1 : 0);
    return { grader: a.grader, grade: grade, agree: agree, clues: clues };
  }
  // more: the card isn't known yet, so its number is wanted from the label too
  async function readSlab(worker, photo, q, red, raw, more) {
    var sum = null, best = null, cuts = {}, text = [], enough = false;
    var plan = [[LABEL_BOX, 0.62, 11, false], [GRADE_BOX, 0.7, 6, false], [GRADE_BOX, 0.7, 11, false], [LABEL_BOX, 0.62, 6, false], [GRADE_BOX, 0.45, 6, false], [GRADE_BOX, 0.7, 6, true]];
    for (var i = 0; i < plan.length; i++) {
      if (enough && i !== 3) continue;
      var p = plan[i], key = p[1] + '|' + p[0].x0, strip = cuts[key] = cuts[key] || cutStrip(photo, q, p[0], p[1]);
      var res = await read(worker, stripCanvas(strip, p[3], Math.round(80 * p[1])), p[2], LABEL_CHARS), words = [];
      raw.push('[label] ' + res.text.trim());
      if (p[0] === LABEL_BOX) text.push(res.text.trim());
      res.lines.forEach(function (l) { (l.words || []).forEach(function (w) {
        words.push({ t: w.text, c: w.confidence, x: (w.bbox.x0 + w.bbox.x1) / 2 / strip.w, y: (w.bbox.y0 + w.bbox.y1) / 2 / strip.h, h: (w.bbox.y1 - w.bbox.y0) / strip.h });
      }); });
      var a = parseLabel(words, red, p[0] === GRADE_BOX);
      if (!sum) sum = a;
      else {
        if (!sum.grader || sum.weak && a.named && !a.weak) { sum.grader = a.grader || sum.grader; sum.weak = a.weak; }
        ['named', 'cert', 'psaCert', 'pokemon', 'sub', 'number'].forEach(function (k) { sum[k] = sum[k] || a[k]; });
        Object.keys(a.plus).forEach(function (k) { sum.plus[k] = true; });
        Object.keys(a.faint).forEach(function (k) { sum.faint[k] = true; });
        sum.twice = sum.twice || {};
        Object.keys(a.numbers).forEach(function (t) { if (sum.numbers[t]) sum.twice[t] = true; });
        ['words', 'numbers'].forEach(function (k) { Object.keys(a[k]).forEach(function (t) { sum[k][t] = (sum[k][t] ? 15 : 0) + Math.max(sum[k][t] || 0, a[k][t]); }); });
      }
      best = judge(sum);
      if (best.agree && best.grader && best.clues >= 5) enough = true;
      if (enough && (i >= 3 || !more || sum.number)) break;
      if (i === 1 && best.clues < 2) return null; // nothing that belongs on a label
    }
    // Glare can hide PSA's red frame and logo. Its 8 or 9 digit number, under a grade with the word PSA uses for it, is just as telling.
    if (!sum.grader && sum.psaCert && (sum.number || sum.pokemon)) {
      sum.grader = 'PSA';
      var again = judge(sum);
      if (again.agree) { best = again; best.clues += 2; } else sum.grader = null;
    }
    if (best.clues < 5 && !(red && best.clues >= 3)) return null;
    return { grader: best.grader, grade: best.grade, number: sum.number || null, text: text.join('\n').slice(0, 600), score: Math.min(1, Math.round(best.clues / 9 * 100) / 100) };
  }

  // ---------- main ----------

  // quick: only the picture and a graded label, for when another photo can be taken right away
  function identifyNow(blob, onProgress, quick) {
    var started = now(), stopped = false, timer = null;
    var state = { name: null, number: null, raw: [], reading: false, photo: null, quad: null, near: [], slab: null, label: null, text: '', stamp: { found: null, score: 0 } }, nameSeen = {};

    function report(stage, pct) {
      if (stopped || typeof onProgress !== 'function') return;
      try { onProgress({ stage: stage, pct: Math.max(0, Math.min(1, pct)) }); } catch (e) { /* caller's problem */ }
    }
    function timeLeft() { return !stopped && now() - started < (blob.canvas ? 3500 : SOFT_LIMIT_MS); }
    function result() {
      var n = state.name, u = state.number, c = 0;
      if (state.near.length && state.near[0].score >= LIKELY) c = 0.9;
      else if (n && u) c = 0.45 * n.conf + 0.55 * u.conf;
      else if (n) c = 0.5 * n.conf;
      else if (u) c = 0.5 * u.conf;
      return {
        name: n ? n.name : null, number: u ? u.number : null, total: u ? u.total : null,
        near: state.near, sure: !!state.near.length && state.near[0].score >= LIKELY, stamp: state.stamp, slab: state.slab, label: state.label, text: state.text,
        stampViews: state.quad ? stampViews(state.photo, state.quad) : [],
        confidence: Math.round(c * 100) / 100, rawText: state.raw.join('\n').trim().slice(0, 4000)
      };
    }

    // A number is kept when two separately prepared readings agree, or one is very sure.
    async function readNumber(worker, photo, q, votes) {
      var boxes = [LEFT_BOX, RIGHT_BOX], strips = [];
      for (var pass = 0; pass < 4; pass++) {
        if (pass === 3 && !Object.keys(votes).length) return; // tie-break only
        for (var i = 0; i < 2 && !state.number; i++) {
          if (!timeLeft()) return;
          strips[i] = strips[i] || cutStrip(photo, q, boxes[i]);
          var res = await read(worker, stripCanvas(strips[i], pass === 2, [24, 60, 24, 38][pass], true), pass === 1 ? 11 : 6, NUMBER_CHARS);
          state.raw.push('[number] ' + res.text.trim());
          var hit = pickNumber(res);
          if (!hit) continue;
          var key = hit.number + '/' + hit.total, v = votes[key] = votes[key] || { hit: hit, n: 0 };
          v.n++;
          if (hit.conf > v.hit.conf) v.hit = hit;
        }
        var rank = Object.keys(votes).map(function (k) { return votes[k]; }).sort(function (a, b) { return b.n - a.n; });
        if (!rank.length) continue;
        var lead = rank[0].n - (rank[1] ? rank[1].n : 0);
        if (lead >= 2 || rank.length === 1 && rank[0].hit.conf >= 0.85) {
          state.number = rank[0].hit;
          state.number.conf = Math.max(state.number.conf, 0.7);
          return;
        }
      }
    }

    // What is printed along the bottom, to tell reprints and languages with the same picture apart.
    async function readFoot(worker, photo, q) {
      for (var pass = 0; pass < 3; pass++) for (var i = 0; i < 2; i++) {
        if (!timeLeft()) return;
        var res = await read(worker, stripCanvas(cutStrip(photo, q, FOOT_BOXES[i], 0.9), pass === 2, pass ? 40 : 24, true), pass === 1 ? 11 : 6, FOOT_CHARS);
        state.text += res.text.trim() + '\n';
        state.raw.push('[foot] ' + res.text.trim());
        var hit = pickNumber(res);
        if (hit && (!state.number || hit.conf > state.number.conf)) state.number = hit;
        if (state.number && state.number.conf > 0.6) return;
      }
    }

    async function readName(worker, photo, q) {
      var some = false;
      var strip = cutStrip(photo, q, NAME_BOX);
      for (var pass = 0; pass < 3; pass++) {
        if (!timeLeft()) return;
        if (pass === 2 && some) return; // the other text shade is only worth trying when nothing showed up
        var res = await read(worker, stripCanvas(strip, pass === 2, 70), pass === 1 ? 6 : 11, NAME_CHARS);
        state.raw.push('[name] ' + res.text.trim());
        var hit = pickName(res);
        if (!hit) continue;
        some = true;
        // one confident reading, or the same shaky reading twice
        var before = nameSeen[hit.name];
        nameSeen[hit.name] = Math.max(before || 0, hit.conf);
        if (hit.conf < 0.72 && !before) continue;
        if (before) hit.conf = Math.max(hit.conf, before, 0.7);
        if (!state.name || hit.conf > state.name.conf + 0.03) state.name = hit;
        if (before || state.name.conf >= 0.85) return;
      }
    }

    async function run() {
      report('Opening photo', 0.02);
      var enginePending = getEngine();
      enginePending.catch(function () {}); // reported below, after photo errors
      loadListener = function (m) { report('Loading the text reader (first scan only)', 0.1 + 0.25 * (m.progress || 0)); };
      var photo = await loadPhoto(blob);
      if (stopped) return null;
      state.photo = photo;
      report('Finding the card', 0.08);
      await pause();
      var small = smaller(photo), psa = redLabel(photo, small), cards = [], seen = null;
      report('Matching the picture', 0.2);
      if (psa) try { seen = await recognise(photo, small, [], [psa.card]); } catch (e) { /* the label is enough */ }
      if (!seen || seen.near[0].score < (psa ? 0.6 : LIKELY)) {
        cards = findCards(photo).map(function (c) { return c.q; });
        try { var again = await recognise(photo, small, cards); if (again && (!seen || again.near[0].score > seen.near[0].score)) seen = again; } catch (e) { /* no picture list: the text still works */ }
      }
      if (stopped) return null;
      if (seen && seen.near[0].score >= 0.6) state.near = seen.near;
      var known = !!seen && seen.near[0].score >= LIKELY;
      if (known) { state.quad = seen.q; state.stamp = findStamp(photo, seen.q); }
      // Places a holder's label could be
      var spots = [], add = function (q) { var a = spots.length < 2 && labelAhead(photo, q); if (a) spots.push({ q: q, red: a.red }); };
      if (psa) spots.push({ q: psa.label, red: true });
      else if (seen && seen.near[0].score >= 0.6) add(seen.q);
      if (!known && !psa) { cards.slice(0, 4).filter(slim).map(inHolder).concat(centred(photo).map(inHolder)).forEach(add); }
      cards = cards.slice(0, 3);
      var alone = known && !(seen.near[1] && seen.near[0].score - seen.near[1].score < ALONE);
      if ((alone || quick && !known) && !spots.length) { report('Done', 1); return result(); }
      var worker;
      // A clear picture match doesn't need the text, so a reader that won't load is no reason to stop.
      try { worker = await (known ? Promise.race([enginePending, new Promise(function (r, no) { setTimeout(no, noText ? 0 : 9000); })]) : enginePending); }
      catch (e) { if (known) { noText = true; return result(); } throw e; }
      if (stopped) return null;
      state.reading = true;

      for (var at = 0; at < spots.length && !state.slab; at++) {
        report('Reading the label', 0.36);
        var slab = await readSlab(worker, photo, spots[at].q, spots[at].red, state.raw, !alone);
        if (stopped) return null;
        if (!slab) continue;
        // On a graded card the label says which card it is.
        state.slab = { grader: slab.grader, grade: slab.grade, score: slab.score };
        state.label = slab.text;
        if (/\b1st\b|\b1st ?ed/i.test(slab.text)) state.stamp = { found: true, score: 1 };
        report('Done', 1);
        return result();
      }
      if (known) { report('Reading the number', 0.5); 
        var edges = exact(photo, small, seen, cards);
        await readFoot(worker, photo, edges);
        // No number to go by: an English name at the top at least tells the language
        if (!state.number && timeLeft()) {
          var top = await read(worker, stripCanvas(cutStrip(photo, edges, NAME_BOX, 0.7), false, 50), 11, NAME_CHARS);
          state.raw.push('[name] ' + top.text.trim());
          state.text += 'name=' + top.text.replace(/\s+/g, ' ').trim() + '\n';
        }
        report('Done', 1); return result(); }
      if (alone || quick) { report('Done', 1); return result(); }

      // Best outline, the same upside down, the whole photo as the card, then the other outlines.
      var flip = function (q) { return [q[2], q[3], q[0], q[1]]; }, whole = { q: wholePhoto(photo), blind: true }, tries = [];
      var best = cards[0];
      if (best) {
        tries.push({ q: best }, { q: flip(best), blind: true });
        var size = dist(best[0], best[1]) * dist(best[1], best[2]) / (photo.w * photo.h);
        // a smallish outline lying across the photo is often just the picture window of a card that fills the frame
        var across = Math.abs(best[0].x - best[1].x) > Math.abs(best[0].y - best[1].y) !== photo.h >= photo.w;
        tries.splice(across && size < 0.4 ? 1 : 2, 0, whole);
      } else tries.push(whole, { q: flip(whole.q), blind: true });
      cards.slice(1).forEach(function (q) { tries.push({ q: q }); });
      if (known) tries = [{ q: seen.q }];
      var votes = {};
      for (var i = 0; i < tries.length && timeLeft(); i++) {
        var had = !!(state.name || state.number);
        if (had && tries[i].blind) continue; // right outline already, so no need to guess
        if (!state.number) { report('Reading the number', 0.4 + 0.5 * i / tries.length); await readNumber(worker, photo, tries[i].q, votes); }
        if (!state.name) { report('Reading the name', 0.48 + 0.5 * i / tries.length); await readName(worker, photo, tries[i].q); }
        if (!state.quad && (state.name || state.number)) state.quad = tries[i].q;
        if (state.name && state.number) break;
      }
      if (stopped) return null;
      // An unsure picture shouldn't outweigh a name that was clearly read.
      if (!known && state.name && state.name.conf >= 0.7) state.near = state.near.map(function (n) { return { id: n.id, score: Math.round(n.score * 3500) / 1e4 }; });
      report('Done', 1);
      return result();
    }

    return new Promise(function (resolve, reject) {
      timer = setTimeout(function () {
        var some = state.name || state.number || state.near.length;
        stopped = true;
        if (state.reading) dropEngine();            // stuck mid-read: start clean next time
        else if (!engineReady && ++loadTimeouts > 1) dropEngine(); // else let a slow download finish for the next try
        if (some) resolve(result());
        else reject(fail('TIMEOUT', state.reading
          ? 'Reading the photo took too long. Try a closer, sharper photo, or search by name.'
          : 'The photo reader is still loading. Wait a moment and try again.'));
      }, blob.canvas && engineReady ? 9000 : HARD_LIMIT_MS);
      run().then(function (r) { if (!stopped) resolve(r); }, function (e) {
        if (stopped) return;
        if (e && e.code) reject(e);
        else {
          dropEngine();
          reject(fail('FAILED', 'Something went wrong while reading the photo. Please try again, or search by name.'));
        }
      });
    }).finally(function () { stopped = true; clearTimeout(timer); loadListener = null; });
  }

  var queue = Promise.resolve();

  function identify(fileOrBlob, onProgress, quick) {
    if (!(fileOrBlob instanceof Blob) || !fileOrBlob.size) {
      return Promise.reject(fail('BAD_IMAGE', 'No photo was given.'));
    }
    var job = queue.then(function () { return identifyNow(fileOrBlob, onProgress, quick); });
    queue = job.catch(function () {});
    return job;
  }

  // Loads everything a scan needs, so the first one is as quick as the rest.
  function warm() {
    getEngine().catch(function () { /* tried again by the scan */ });
    if (window.CardData) window.CardData.look([]).catch(function () { /* the same */ });
  }

  window.CardScanner = { identify: identify, warm: warm };
})();
