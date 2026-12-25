// Every model is code: small parts with a colour, merged into one geometry.
// `sw` makes a part swing like a limb: [amount, pivot height, pivot depth].
const T3 = THREE;
const box = (w, h, d) => new T3.BoxGeometry(w, h, d);
const ball = (r, a = 9, b = 7) => new T3.SphereGeometry(r, a, b);
const cap = (r, l) => new T3.CapsuleGeometry(r, l, 2, 7);
const cyl = (a, b, h, n = 10) => new T3.CylinderGeometry(a, b, h, n);
const tor = (r, t, n = 14) => new T3.TorusGeometry(r, t, 6, n);

function P(geo, color, x = 0, y = 0, z = 0, o = {}) {
  geo = geo.index ? geo.toNonIndexed() : geo;
  const m = new T3.Matrix4().compose(new T3.Vector3(x, y, z),
    new T3.Quaternion().setFromEuler(new T3.Euler(o.rx || 0, o.ry || 0, o.rz || 0)),
    new T3.Vector3(o.sx || 1, o.sy || 1, o.sz || 1));
  geo.applyMatrix4(m);
  return { geo, color: new T3.Color(color), sw: o.sw || [0, 0, 0] };
}

function merge(parts, shade = true) {
  const n = parts.reduce((s, p) => s + p.geo.attributes.position.count, 0);
  const pos = new Float32Array(n * 3), nor = new Float32Array(n * 3), col = new Float32Array(n * 3), sw = new Float32Array(n * 3);
  let i = 0, top = 0.01;
  for (const p of parts) { p.geo.computeBoundingBox(); top = Math.max(top, p.geo.boundingBox.max.y); }
  for (const p of parts) {
    const a = p.geo.attributes, c = a.position.count;
    pos.set(a.position.array, i * 3); nor.set(a.normal.array, i * 3);
    for (let k = 0; k < c; k++) {
      const f = shade ? 0.68 + 0.32 * Math.min(1, Math.max(0, a.position.getY(k) / top) * 1.5) : 1; // darker near the ground
      col.set([p.color.r * f, p.color.g * f, p.color.b * f], (i + k) * 3);
      sw.set(p.sw, (i + k) * 3);
    }
    i += c;
  }
  const g = new T3.BufferGeometry();
  g.setAttribute('position', new T3.BufferAttribute(pos, 3));
  g.setAttribute('normal', new T3.BufferAttribute(nor, 3));
  g.setAttribute('color', new T3.BufferAttribute(col, 3));
  g.setAttribute('aSwing', new T3.BufferAttribute(sw, 3));
  return g;
}

function zombie({ skin, shirt, pants, hair, fat = 1, horn }) {
  const h = Math.PI / 2, L = [0.75, 0.55, 0], R = [-0.75, 0.55, 0], w = 0.3 * fat;
  const a = [
    P(cap(0.13, 0.28), pants, -0.16 * fat, 0.3, 0, { sw: L }), P(cap(0.13, 0.28), pants, 0.16 * fat, 0.3, 0, { sw: R }),
    P(box(0.24, 0.14, 0.36), '#3a2a3f', -0.16 * fat, 0.07, 0.06, { sw: L }), P(box(0.24, 0.14, 0.36), '#3a2a3f', 0.16 * fat, 0.07, 0.06, { sw: R }),
    P(cap(w, 0.28), shirt, 0, 0.86, 0, { rx: 0.16, sz: 0.85 }),
    P(ball(0.35), skin, 0, 1.5, 0.12, { sy: 0.95 }),
    P(cap(0.1, 0.42), skin, -w - 0.08, 1.06, 0.36, { rx: h, sw: [0.22, 1.06, 0] }), P(cap(0.1, 0.42), skin, w + 0.08, 1.12, 0.36, { rx: h, sw: [-0.22, 1.1, 0] }),
    P(cap(0.14, 0.1), shirt, -w - 0.04, 1.08, 0.08, { rx: h }), P(cap(0.14, 0.1), shirt, w + 0.04, 1.12, 0.08, { rx: h }),
    P(ball(0.1, 6, 5), '#fff6d8', -0.13, 1.56, 0.4), P(ball(0.08, 6, 5), '#fff6d8', 0.14, 1.55, 0.41),
    P(box(0.05, 0.06, 0.05), '#a01f2c', -0.13, 1.56, 0.49), P(box(0.05, 0.06, 0.05), '#a01f2c', 0.14, 1.55, 0.48),
    P(box(0.22, 0.07, 0.05), '#33202b', 0.01, 1.35, 0.43),
  ];
  if (hair) a.push(P(ball(0.36), hair, 0, 1.6, 0.04, { sy: 0.8 }));
  if (horn) a.push(P(cyl(0, 0.09, 0.3, 6), '#fff0cf', -0.22, 1.86, 0.1, { rz: 0.35 }), P(cyl(0, 0.09, 0.3, 6), '#fff0cf', 0.22, 1.86, 0.1, { rz: -0.35 }));
  return a;
}

const GEO = {};
{
  const L = [0.9, 0.52, 0], R = [-0.9, 0.52, 0], Y = '#ffc31f', Yd = '#eda50f';
  GEO.hero = merge([
    P(cap(0.12, 0.24), '#2f4a78', -0.15, 0.32, 0, { sw: L }), P(cap(0.12, 0.24), '#2f4a78', 0.15, 0.32, 0, { sw: R }),
    P(cap(0.15, 0.1), '#e8432f', -0.15, 0.16, 0.02, { sw: L }), P(cap(0.15, 0.1), '#e8432f', 0.15, 0.16, 0.02, { sw: R }),
    P(box(0.27, 0.12, 0.4), '#e8432f', -0.15, 0.06, 0.07, { sw: L }), P(box(0.27, 0.12, 0.4), '#e8432f', 0.15, 0.06, 0.07, { sw: R }),
    P(cyl(0.24, 0.44, 0.68, 12), Y, 0, 0.8, 0), P(cyl(0.45, 0.46, 0.07, 12), Yd, 0, 0.47, 0),
    P(ball(0.41, 12, 9), Y, 0, 1.48, -0.05), P(cyl(0, 0.16, 0.26, 8), Y, 0, 1.86, -0.2, { rx: -0.7 }),
    P(ball(0.33, 11, 8), '#f6c39a', 0, 1.46, 0.12), P(ball(0.31, 10, 7), '#5a3122', 0, 1.6, 0.1, { sy: 0.72 }),
    P(ball(0.05, 6, 5), '#2c1a33', -0.12, 1.45, 0.43), P(ball(0.05, 6, 5), '#2c1a33', 0.12, 1.45, 0.43),
    P(box(0.44, 0.48, 0.24), '#1f8f8a', 0, 0.92, -0.35), P(box(0.3, 0.2, 0.08), '#166b67', 0, 0.84, -0.5),
    P(cap(0.11, 0.3), Y, 0.36, 0.95, 0.2, { rx: 1.35 }), P(cap(0.11, 0.3), Y, -0.38, 0.86, 0, { rz: -0.35, sw: [-0.6, 1.05, 0] }),
    P(ball(0.11, 6, 5), '#f6c39a', 0.36, 0.92, 0.46), P(box(0.13, 0.17, 0.5), '#e8432f', 0.36, 1.02, 0.66), P(box(0.1, 0.24, 0.12), '#2c1a33', 0.36, 0.88, 0.56),
  ]);
  GEO.walker = merge(zombie({ skin: '#8ecb58', shirt: '#4f78b8', pants: '#54466b', hair: '#3e5a36' }));
  GEO.runner = merge(zombie({ skin: '#a8d86a', shirt: '#e35b7b', pants: '#3f4d6e', fat: 0.78 }));
  GEO.brute = merge(zombie({ skin: '#6fae58', shirt: '#8a4fa3', pants: '#46395a', fat: 1.55, horn: 1 }));
  GEO.spitter = merge([...zombie({ skin: '#c6d64a', shirt: '#d98232', pants: '#5b4450', fat: 1.15 }), P(ball(0.24), '#e8f07a', 0, 1.22, 0.36), P(ball(0.2), '#dcea5e', -0.2, 1.1, -0.3), P(ball(0.24), '#dcea5e', 0.12, 1.2, -0.34)]);
  const f = [0.9, 0.42, 0.34], b = [-0.9, 0.42, -0.34], fur = '#7d9a52';
  GEO.hound = merge([
    P(cap(0.23, 0.55), fur, 0, 0.58, 0, { rx: 1.57 }), P(ball(0.26), '#94b862', 0, 0.78, 0.55), P(box(0.2, 0.16, 0.28), '#94b862', 0, 0.7, 0.8), P(box(0.18, 0.04, 0.24), '#b32637', 0, 0.6, 0.76),
    P(cyl(0, 0.09, 0.22, 5), fur, -0.15, 1.05, 0.48), P(cyl(0, 0.09, 0.22, 5), fur, 0.15, 1.05, 0.48),
    P(ball(0.06, 6, 5), '#fff6d8', -0.12, 0.86, 0.76), P(ball(0.06, 6, 5), '#fff6d8', 0.12, 0.86, 0.76),
    P(cap(0.07, 0.3), fur, -0.15, 0.24, 0.34, { sw: f }), P(cap(0.07, 0.3), fur, 0.15, 0.24, 0.34, { sw: [-0.9, 0.42, 0.34] }),
    P(cap(0.07, 0.3), fur, -0.15, 0.24, -0.34, { sw: b }), P(cap(0.07, 0.3), fur, 0.15, 0.24, -0.34, { sw: [0.9, 0.42, -0.34] }),
    P(cap(0.05, 0.3), fur, 0, 0.8, -0.58, { rx: -0.8 }), P(box(0.36, 0.1, 0.12), '#e35b7b', 0, 0.7, 0.36),
  ]);
  const boss = (skin, shirt, extra) => merge([...zombie({ skin, shirt, pants: '#3c2f4c', fat: 1.7 }),
    P(ball(0.3), skin, -0.78, 1.02, 0.72), P(ball(0.3), skin, 0.78, 1.08, 0.72), P(box(0.5, 0.08, 0.1), '#33202b', 0, 1.7, 0.4, { rz: 0.05 }), ...extra]);
  GEO.bossA = boss('#78b25a', '#d8493a', [P(cyl(0.4, 0.42, 0.24), '#ffc31f', 0, 1.82, 0.08), P(cyl(0.52, 0.52, 0.05, 14), '#ffc31f', 0, 1.7, 0.14)]);
  GEO.bossB = boss('#9fc95c', '#2c7f94', [P(tor(0.46, 0.15), '#33283c', 0, 1.15, 0, { rx: 1.4 }), P(cyl(0, 0.12, 0.4, 6), '#fff0cf', -0.25, 1.95, 0.1, { rz: 0.4 }), P(cyl(0, 0.12, 0.4, 6), '#fff0cf', 0.25, 1.95, 0.1, { rz: -0.4 })]);
  GEO.bossC = boss('#86bd62', '#2e2338', [P(cyl(0.3, 0.32, 0.5), '#2e2338', 0, 2.05, 0.06), P(cyl(0.52, 0.52, 0.05, 14), '#2e2338', 0, 1.82, 0.08), P(cyl(0.33, 0.33, 0.1), '#d8493a', 0, 1.9, 0.06), P(box(0.5, 0.75, 0.05), '#fff6e6', 0, 0.95, 0.44, { rx: 0.16, sx: 0.5 }), P(box(0.12, 0.45, 0.06), '#d8493a', 0, 0.95, 0.48, { rx: 0.16 })]);

  // Street furniture
  const wheel = (x, z) => P(cyl(0.36, 0.36, 0.26, 12), '#2c2433', x, 0.36, z, { rz: 1.57 });
  GEO.car = merge([P(box(1.8, 0.62, 3.9), '#ffffff', 0, 0.72, 0), P(box(1.55, 0.6, 1.9), '#3d5468', 0, 1.28, -0.15), P(box(1.6, 0.1, 1.7), '#ffffff', 0, 1.6, -0.15), P(box(1.84, 0.16, 3.96), '#554b5c', 0, 0.46, 0),
    P(box(0.4, 0.16, 0.06), '#fff2b0', -0.6, 0.8, 1.96), P(box(0.4, 0.16, 0.06), '#fff2b0', 0.6, 0.8, 1.96), P(box(0.4, 0.14, 0.06), '#d8372f', -0.6, 0.8, -1.96), P(box(0.4, 0.14, 0.06), '#d8372f', 0.6, 0.8, -1.96),
    wheel(-0.84, 1.2), wheel(0.84, 1.2), wheel(-0.84, -1.2), wheel(0.84, -1.2)]);
  GEO.tree = merge([P(cyl(0.13, 0.2, 1.3, 7), '#7a4b3a', 0, 0.65, 0), P(ball(0.95, 9, 7), '#ffffff', 0, 1.9, 0, { sy: 0.9 }), P(ball(0.65, 8, 6), '#f2f2f2', 0.5, 2.4, 0.15), P(ball(0.6, 8, 6), '#e6e6e6', -0.5, 2.25, -0.2)]);
  GEO.lamp = merge([P(cyl(0.07, 0.1, 3.4, 7), '#4b3b57', 0, 1.7, 0), P(cyl(0.2, 0.24, 0.2, 8), '#4b3b57', 0, 0.1, 0), P(cap(0.05, 0.7), '#4b3b57', 0.4, 3.4, 0, { rz: 1.57 }), P(box(0.5, 0.12, 0.26), '#ffe9a3', 0.8, 3.34, 0)]);
  GEO.bench = merge([P(box(1.7, 0.1, 0.5), '#b86a42', 0, 0.46, 0), P(box(1.7, 0.4, 0.08), '#b86a42', 0, 0.8, -0.24, { rx: -0.15 }), P(box(0.1, 0.46, 0.46), '#4b3b57', -0.7, 0.23, 0), P(box(0.1, 0.46, 0.46), '#4b3b57', 0.7, 0.23, 0)]);
  GEO.hydrant = merge([P(cyl(0.18, 0.2, 0.6, 9), '#e8432f', 0, 0.3, 0), P(ball(0.19), '#e8432f', 0, 0.62, 0), P(cyl(0.08, 0.08, 0.5, 7), '#ffc31f', 0, 0.45, 0, { rz: 1.57 }), P(cyl(0.25, 0.25, 0.08, 9), '#b5301f', 0, 0.04, 0)]);
  GEO.planter = merge([P(box(2.4, 0.55, 1), '#c9776a', 0, 0.28, 0), P(ball(0.5), '#ffffff', -0.65, 0.75, 0, { sy: 0.8 }), P(ball(0.56), '#f0f0f0', 0.1, 0.8, 0, { sy: 0.8 }), P(ball(0.46), '#ffffff', 0.75, 0.72, 0, { sy: 0.8 })]);
  GEO.barrier = merge([P(box(1.9, 0.42, 0.14), '#fff6e6', 0, 0.8, 0), ...[-0.7, -0.05, 0.6].map(x => P(box(0.3, 0.43, 0.15), '#f0553d', x, 0.8, 0)), P(box(0.12, 0.9, 0.5), '#4b3b57', -0.75, 0.45, 0), P(box(0.12, 0.9, 0.5), '#4b3b57', 0.75, 0.45, 0), P(ball(0.13), '#ffc31f', -0.75, 1.1, 0), P(ball(0.13), '#ffc31f', 0.75, 1.1, 0)]);
  const wins = [];
  for (let y = 1; y < 9; y++) for (let x = -1; x < 2; x++) if ((x * 7 + y * 5) % 4) wins.push(P(box(0.55, 0.6, 0.06), '#ffdf8f', x * 1.1, y * 1.15, 2.02));
  GEO.tower = merge([P(box(4, 10.6, 4), '#ffffff', 0, 5.3, 0), P(box(4.3, 0.35, 4.3), '#e8d6dc', 0, 10.7, 0), P(box(1.2, 1, 1.2), '#dccad4', 0.7, 11.3, 0), ...wins], false);

  // Pickups and shots
  GEO.gem = merge([P(new T3.OctahedronGeometry(0.24), '#ffffff', 0, 0.36, 0, { sy: 1.4 })], false);
  GEO.coin = merge([P(cyl(0.24, 0.24, 0.08, 14), '#ffc31f', 0, 0.36, 0, { rx: 1.57 }), P(cyl(0.15, 0.15, 0.1, 10), '#e89a10', 0, 0.36, 0, { rx: 1.57 })], false);
  GEO.crate = merge([P(box(0.9, 0.8, 0.9), '#c98848', 0, 0.42, 0), ...[-1, 1].flatMap(s => [P(box(0.98, 0.14, 0.98), '#8f5a33', 0, 0.42 + s * 0.35, 0)]), P(box(0.3, 0.3, 0.94), '#fff6e6', 0, 0.42, 0), P(box(0.94, 0.3, 0.3), '#fff6e6', 0, 0.42, 0)]);
  GEO.chest = merge([P(box(1.1, 0.5, 0.75), '#d8493a', 0, 0.27, 0), P(cyl(0.37, 0.37, 1.1, 12), '#d8493a', 0, 0.52, 0, { rz: 1.57 }), P(box(0.14, 0.56, 0.8), '#ffc31f', -0.4, 0.28, 0), P(box(0.14, 0.56, 0.8), '#ffc31f', 0.4, 0.28, 0), P(cyl(0.4, 0.4, 0.14, 12), '#ffc31f', -0.4, 0.52, 0, { rz: 1.57 }), P(cyl(0.4, 0.4, 0.14, 12), '#ffc31f', 0.4, 0.52, 0, { rz: 1.57 }), P(box(0.26, 0.28, 0.1), '#ffe58a', 0, 0.5, 0.4)]);
  GEO.meat = merge([P(ball(0.3), '#c9583e', 0, 0.45, 0, { sx: 1.25 }), P(cyl(0.07, 0.07, 0.5, 7), '#fff0dc', 0.5, 0.45, 0, { rz: 1.57 }), P(ball(0.11), '#fff0dc', 0.76, 0.52, 0), P(ball(0.11), '#fff0dc', 0.76, 0.39, 0)]);
  const mag = o => [P(new T3.TorusGeometry(0.3, 0.12, 7, 12, Math.PI), '#e8432f', 0, o + 0.25, 0, { rz: Math.PI }), P(cyl(0.12, 0.12, 0.25, 8), '#e8432f', -0.3, o + 0.35, 0), P(cyl(0.12, 0.12, 0.25, 8), '#e8432f', 0.3, o + 0.35, 0), P(cyl(0.125, 0.125, 0.16, 8), '#f3f0f5', -0.3, o + 0.54, 0), P(cyl(0.125, 0.125, 0.16, 8), '#f3f0f5', 0.3, o + 0.54, 0)];
  GEO.magnet = merge(mag(0.25));
  const bomb = [P(ball(0.36, 12, 9), '#3a2b44', 0, 0.42, 0), P(cyl(0.12, 0.12, 0.14, 8), '#6b5877', 0, 0.8, 0), P(cap(0.03, 0.16), '#fff0dc', 0.06, 0.95, 0, { rz: -0.5 }), P(ball(0.08, 6, 5), '#ffb020', 0.13, 1.06, 0)];
  GEO.bomb = merge(bomb);
  GEO.nail = merge([P(cyl(0.045, 0.045, 0.7, 6), '#fff6e6', 0, 0, 0, { rx: 1.57 }), P(cyl(0.11, 0.11, 0.06, 8), '#f0553d', 0, 0, -0.35, { rx: 1.57 })], false);
  const teeth = Array.from({ length: 10 }, (_, i) => P(box(0.16, 0.06, 0.16), '#f4f1f6', Math.cos(i * 0.628) * 0.5, 0, Math.sin(i * 0.628) * 0.5, { ry: -i * 0.628 + 0.785 }));
  const saw = [P(cyl(0.5, 0.5, 0.07, 18), '#d5d3dd', 0, 0, 0), P(cyl(0.2, 0.2, 0.12, 10), '#f0553d', 0, 0, 0), ...teeth];
  GEO.saw = merge(saw, false);
  const bottle = [P(cyl(0.16, 0.16, 0.4, 9), '#3f9b6d', 0, 0, 0), P(cyl(0.06, 0.13, 0.18, 8), '#3f9b6d', 0, 0.28, 0), P(cyl(0.07, 0.07, 0.16, 7), '#fff0dc', 0, 0.42, 0), P(ball(0.11), '#ff9820', 0, 0.54, 0, { sy: 1.4 }), P(cyl(0.165, 0.165, 0.18, 9), '#fff0dc', 0, 0, 0)];
  GEO.bottle = merge(bottle, false);
  const rocket = [P(cyl(0.14, 0.14, 0.6, 9), '#fff6e6', 0, 0, 0, { rx: 1.57 }), P(cyl(0, 0.14, 0.26, 9), '#e8432f', 0, 0, 0.43, { rx: 1.57 }), P(box(0.5, 0.04, 0.2), '#e8432f', 0, 0, -0.24), P(box(0.04, 0.5, 0.2), '#e8432f', 0, 0, -0.24), P(cyl(0.12, 0.02, 0.26, 7), '#ffb020', 0, 0, -0.42, { rx: 1.57 })];
  GEO.rocket = merge(rocket, false);
  const bowl = [P(ball(0.5, 16, 12), '#5a49c2'), P(ball(0.07, 6, 5), '#20183f', -0.1, 0.44, 0.14), P(ball(0.07, 6, 5), '#20183f', 0.1, 0.44, 0.14), P(ball(0.07, 6, 5), '#20183f', 0, 0.36, 0.32), P(tor(0.49, 0.03, 20), '#9c8df0', 0, 0, 0, { ry: 0.6 })];
  GEO.bowl = merge(bowl, false);
  const drone = [P(cap(0.2, 0.2), '#1f8f8a', 0, 0, 0, { rx: 1.57 }), P(ball(0.13), '#ffdf8f', 0, 0, 0.27), ...[-1, 1].flatMap(s => [-1, 1].flatMap(t => [P(cap(0.04, 0.4), '#3a2b44', s * 0.25, 0.05, t * 0.22, { rz: 1.57, ry: s * t * -0.7 }), P(cyl(0.24, 0.24, 0.03, 12), '#cfe9e6', s * 0.44, 0.12, t * 0.38)])), P(cyl(0.05, 0.05, 0.3, 6), '#3a2b44', 0, -0.17, 0.2, { rx: 1.57 })];
  GEO.drone = merge(drone, false);
  GEO.glob = merge([P(ball(0.3), '#d7ef3d'), P(ball(0.17), '#b4d522', 0.1, 0.06, -0.26)], false);
  GEO.bit = merge([P(box(0.2, 0.2, 0.2), '#ffffff')], false);

  // Icon-only models
  const boom = [P(box(1.3, 0.72, 0.36), '#f0553d', 0, 0.45, 0), P(cyl(0.25, 0.25, 0.08, 14), '#33283c', -0.38, 0.42, 0.18, { rx: 1.57 }), P(cyl(0.25, 0.25, 0.08, 14), '#33283c', 0.38, 0.42, 0.18, { rx: 1.57 }), P(ball(0.11), '#ffc31f', -0.38, 0.42, 0.22), P(ball(0.11), '#ffc31f', 0.38, 0.42, 0.22), P(box(0.34, 0.14, 0.06), '#fff0cf', 0, 0.62, 0.18), P(box(1.1, 0.07, 0.07), '#33283c', 0, 1.05, 0), P(box(0.07, 0.3, 0.07), '#33283c', -0.52, 0.92, 0), P(box(0.07, 0.3, 0.07), '#33283c', 0.52, 0.92, 0)];
  const tesla = [P(cyl(0.3, 0.38, 0.2, 12), '#4b3b57', 0, 0.1, 0), P(cyl(0.14, 0.18, 0.7, 10), '#d98232', 0, 0.55, 0), ...[0.32, 0.47, 0.62, 0.77].map(y => P(tor(0.18, 0.035), '#ffd79a', 0, y, 0, { rx: 1.57 })), P(tor(0.27, 0.1), '#cfe3ee', 0, 1, 0, { rx: 1.57 }), P(ball(0.17), '#7be3f5', 0, 1.02, 0)];
  const gun = [P(box(0.26, 0.34, 0.95), '#f0553d', 0, 0.75, 0.05), P(box(0.2, 0.5, 0.26), '#33283c', 0, 0.4, -0.25, { rx: 0.2 }), P(box(0.14, 0.45, 0.2), '#cfcbd8', 0, 0.45, 0.32), P(box(0.12, 0.14, 0.25), '#33283c', 0, 0.75, 0.6), P(cyl(0.03, 0.03, 0.3, 6), '#fff6e6', 0, 0.75, 0.8, { rx: 1.57 })];
  GEO.icons = {
    nail: gun, saw: saw.map(p => (p.geo.rotateX(1.2), p)), fire: bottle, bolt: tesla, rocket: rocket, bowl, boom, drone,
    coffee: [P(cyl(0.32, 0.24, 0.8, 12), '#fff6e6', 0, 0.4, 0), P(cyl(0.325, 0.28, 0.34, 12), '#b8663a', 0, 0.42, 0), P(cyl(0.36, 0.36, 0.1, 12), '#33283c', 0, 0.84, 0)],
    battery: [P(cyl(0.28, 0.28, 0.8, 12), '#33283c', 0, 0.42, 0), P(cyl(0.285, 0.285, 0.3, 12), '#8ecb3f', 0, 0.68, 0), P(cyl(0.1, 0.1, 0.12, 8), '#d5d3dd', 0, 0.9, 0)],
    fuel: [P(box(0.8, 0.85, 0.36), '#e8432f', 0, 0.43, 0), P(box(0.5, 0.1, 0.1), '#e8432f', -0.1, 1.02, 0), P(cyl(0.09, 0.09, 0.24, 8), '#ffc31f', 0.3, 0.95, 0, { rz: -0.5 }), P(box(0.5, 0.08, 0.38), '#fff6e6', 0, 0.45, 0, { rz: 0.7 }), P(box(0.5, 0.08, 0.38), '#fff6e6', 0, 0.45, 0, { rz: -0.7 })],
    magnet: mag(0), powder: bomb,
    shoes: [P(box(0.42, 0.3, 0.55), '#38b6c9', 0, 0.42, -0.25), P(cap(0.21, 0.6), '#38b6c9', 0, 0.28, 0.1, { rx: 1.57 }), P(box(0.46, 0.14, 1.15), '#fff6e6', 0, 0.07, 0.08), P(box(0.44, 0.06, 0.12), '#fff6e6', 0, 0.46, 0.2), P(box(0.44, 0.06, 0.12), '#fff6e6', 0, 0.42, 0.36)],
    vest: [P(box(0.8, 0.85, 0.36), '#2f4a78', 0, 0.45, 0), P(box(0.24, 0.3, 0.3), '#2f4a78', -0.3, 0.95, 0), P(box(0.24, 0.3, 0.3), '#2f4a78', 0.3, 0.95, 0), P(box(0.82, 0.1, 0.38), '#ffc31f', 0, 0.55, 0), P(box(0.26, 0.24, 0.1), '#5575ab', -0.2, 0.22, 0.2), P(box(0.26, 0.24, 0.1), '#5575ab', 0.2, 0.22, 0.2)],
    kit: [P(box(1, 0.7, 0.4), '#fff6e6', 0, 0.38, 0), P(box(0.16, 0.44, 0.42), '#e8432f', 0, 0.38, 0), P(box(0.44, 0.16, 0.42), '#e8432f', 0, 0.38, 0), P(box(0.4, 0.08, 0.1), '#33283c', 0, 0.82, 0)],
    meat: null, coin: null,
  };
}
