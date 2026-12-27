// Finer building blocks for everything that is not a zombie or a floor. tools/export-models.js swaps them into the web
// game's shapes (game/models.js stays as it is) and picks, for each model, the finest detail that fits its budget.
module.exports = (T, solid, Q, box0) => {
  const TAU = Math.PI * 2, steps = r => r < 0.03 ? 6 : r < 0.05 ? 8 : r < 0.09 ? 10 : r < 0.14 ? 13 : r < 0.22 ? 17 : r < 0.35 ? 22 : r < 0.6 ? 25 : r < 1.2 ? 28 : 36;
  const n_ = (r, least = 5) => Math.max(least, Math.round(steps(r) * Math.pow(Q, r > 0.6 ? 0.45 : r > 0.25 ? 0.7 : 1.1))); // big outlines keep their detail longest
  // A box whose edges are really round: k steps around every edge
  const box = (w, h, d, r) => {
    const m = Math.min(w, h, d); if (r === undefined) r = Math.min(m * 0.26, 0.09); r = Math.min(r, m * 0.49);
    if (Math.max(w, h, d) < 0.09) return new T.BoxGeometry(w, h, d);
    if (r * Q < 0.05) return box0(w, h, d, r); // one soft step is enough
    const k = r * Q > 0.12 ? 2 : 1, H = [w / 2, h / 2, d / 2], pos = [], nor = [], tri = [];
    // each of the six sides is a grid: k + 1 lines around one edge, the flat middle, k + 1 lines around the other
    const line = Array.from({ length: k + 1 }, (_, i) => i / k * Math.PI / 4), at = [...line.map(a => [-1, Math.PI / 4 - a]), ...line.map(a => [1, a])];
    for (let a = 0; a < 3; a++) for (const s of [-1, 1]) {
      const u = (a + 1) % 3, v = (a + 2) % 3, o = pos.length / 3, c = at.length;
      for (const [gu, au] of at) for (const [gv, av] of at) { const q = [0, 0, 0]; q[a] = s; q[u] = gu * Math.tan(au); q[v] = gv * Math.tan(av); const l = Math.hypot(...q), nn = q.map(e => e / l), p = [0, 0, 0]; p[a] = s * (H[a] - r); p[u] = gu * (H[u] - r); p[v] = gv * (H[v] - r); for (let e = 0; e < 3; e++) pos.push(p[e] + nn[e] * r); nor.push(...nn); }
      for (let i = 0; i < c - 1; i++) for (let j = 0; j < c - 1; j++) { const p = o + i * c + j; tri.push([p, p + 1, p + c], [p + 1, p + c + 1, p + c]); }
    }
    return solid(pos, nor, tri);
  };
  const ball = (r, a = 0) => { const n = n_(r, a && a < 6 ? a : 6); return new T.SphereGeometry(r, n, Math.max(4, Math.round(n * 0.6))); };
  const cap = (r, l) => new T.CapsuleGeometry(r, l, Math.max(2, Math.round(n_(r) / 4)), n_(r, 6));
  const torus = (r, t, a = 0, b = 0, arc = TAU) => new T.TorusGeometry(r, t, Math.max(6, n_(t * 1.3)), Math.max(8, Math.round(Math.max(n_(r) * (r > 2 ? 1.8 : 1.4), 14 * Q) * arc / TAU)), arc);
  const tor = (r, t) => torus(r, t);
  // Turned on a lathe. Where the outline bends sharply the edge is cut and rounded, so rims catch the light; flat parts stay flat
  const turn = (pts, n, soft = 0.07) => {
    pts = pts.filter((p, i) => !i || Math.hypot(p[0] - pts[i - 1][0], p[1] - pts[i - 1][1]) > 1e-5);
    const side = pts.slice(1).map((p, i) => { const x = p[1] - pts[i][1], y = pts[i][0] - p[0], l = Math.hypot(x, y); return [x / l, y / l, l]; }), out = [];
    pts.forEach((p, i) => {
      const a = side[i - 1], b = side[i]; if (!a || !b) return out.push([...p, (a || b)[0], (a || b)[1]]);
      const bend = Math.acos(Math.max(-1, Math.min(1, a[0] * b[0] + a[1] * b[1]))), mix = t => { const x = a[0] * (1 - t) + b[0] * t, y = a[1] * (1 - t) + b[1] * t, l = Math.hypot(x, y) || 1; return [x / l, y / l]; };
      if (bend < 0.3 || p[0] < 1e-6) return out.push([...p, ...mix(0.5)]);
      const sharp = bend > 0.8, c = Math.min(sharp ? soft : 9, a[2] * 0.42, b[2] * 0.42), A = pts[i - 1], B = pts[i + 1], k = c * Q > (sharp ? 0.035 : 0.06) ? 2 : 1;
      for (let j = 0; j <= k; j++) { const t = j / k, s = 1 - t, e = q => s * s * (p[q] + (A[q] - p[q]) / a[2] * c) + 2 * s * t * p[q] + t * t * (p[q] + (B[q] - p[q]) / b[2] * c); out.push([e(0), e(1), ...mix(sharp ? t : 0.25 + t * 0.5)]); }
    });
    const pos = [], nor = [], tri = [];
    out.forEach(([r, y, nr, ny], i) => { for (let j = 0; j < n; j++) { const t = j / n * TAU, s = Math.sin(t), c = Math.cos(t); pos.push(s * r, y, c * r); nor.push(s * nr, ny, c * nr); if (i) { const a = (i - 1) * n + j, b = (i - 1) * n + (j + 1) % n; if (out[i - 1][0] > 1e-6) tri.push([a, b, a + n]); if (r > 1e-6) tri.push([b, b + n, a + n]); } } });
    return solid(pos, nor, tri);
  };
  const lathe = (pts, n = 14) => turn(pts, Math.max(n < 7 ? n : 7, n_(Math.max(...pts.map(p => p[0])))));
  const cyl = (a, b, h, n = 0) => {
    const R = Math.max(a, b), y = h / 2, m = n > 0 && n < 6 ? R < 0.03 ? 6 : Math.round(n * 1.6) : n_(R, 6);
    if (R < 0.028) return new T.CylinderGeometry(a, b, h, m);
    return turn([[0, -y], ...(b ? [[b, -y]] : []), ...(a ? [[a, y]] : []), [0, y]], m, Math.min(h * 0.3, R * 0.22, 0.05));
  };
  const cone = (r, h, n) => cyl(0, r, h, n);
  // A five-pointed star like a cushion: round tips and a soft rim
  const pip5 = (r, d) => {
    const n = Q > 0.6 ? 40 : 30, at = t => { const a = t * TAU, f = Math.abs((a * 5 / TAU + 0.5) % 1 - 0.5) * TAU / 5, v = 0.5, e = TAU / 10; return r * Math.min(0.94, v * Math.sin(e) / (Math.sin(e - f) * v + Math.sin(f))); }, pos = [], nor = [], tri = [], b = Math.min(d * 0.45, r * 0.16);
    const rings = [[0, d + b * 0.5, 0], [0.55, d + b * 0.35, 0.25], [1 - b / r, d, 0.75], [1, d - b, 2.5], [1, b, -2.5], [1 - b / r, 0, -0.75], [0.55, -b * 0.35, -0.25], [0, -b * 0.5, 0]];
    rings.forEach(([k, z, s], i) => { for (let j = 0; j < n; j++) { const t = j / n, a = t * TAU, q = at(t) * k, e = (at(t + 0.004) - at(t - 0.004)) / (0.008 * TAU), nx = Math.sin(a) * at(t) - Math.cos(a) * e, ny = Math.cos(a) * at(t) + Math.sin(a) * e, l = Math.hypot(nx, ny), o = Math.min(1, Math.abs(s)) * (Math.abs(s) > 1 ? 1.5 : 1), up = i < 3 ? 1 : i > 4 ? -1 : 0.5 * Math.sign(s); pos.push(Math.sin(a) * q, Math.cos(a) * q, z); nor.push(nx / l * o, ny / l * o, up); if (i) { const A = (i - 1) * n + j, B = (i - 1) * n + (j + 1) % n; if (rings[i - 1][0]) tri.push([A, B, A + n]); if (k) tri.push([B, B + n, A + n]); } } });
    const g = solid(pos, nor, tri); g.normalizeNormals(); return g;
  };
  // Part of a turned shape, such as one gore of a parachute: the outline becomes a curve
  const gore = (pts, n, from, arc) => {
    if (from === undefined) return new T.LatheGeometry(pts, Math.max(n, 10));
    const c = new T.CatmullRomCurve3(pts.map(p => new T.Vector3(p.x, p.y, 0))), line = Q > 0.6 && pts.length > 2 ? c.getPoints((pts.length - 1) * 2).map(p => new T.Vector2(p.x, p.y)) : pts;
    return new T.LatheGeometry(line, Math.max(n, Q > 0.6 ? 6 : 4), from, arc);
  };
  return { cone, pip5, gore, box, ball, cap, tor, torus, cyl, lathe, more: (n, r) => Math.max(Math.round(n * 0.7), n_(r)), k: Q > 0.75 ? 5 : 4 };
};
