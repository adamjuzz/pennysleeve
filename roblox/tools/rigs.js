// The jointed models: zombies, bosses, birds and machines, made only for the Roblox game.
// Every part belongs to a joint. A rig is { joint: [parent or null, [pivot x, y, z]] }, parents first, in metres. Models face +Z.
const RIGS = {};
(() => {
  const H = Math.PI / 2, INK = '#2c1a33', BONE = '#fff3d6';
  const maker = joints => { const names = Object.keys(joints), list = [], p = (j, geo, col, x = 0, y = 0, z = 0, o = {}) => { const i = names.indexOf(j); if (i < 0) throw Error('no joint ' + j); list.push(P(geo, col, x, y, z, { ...o, sw: [i, 0, 0] })); }; return { p, done: (name, shade = true) => { RIGS[name] = { geo: merge(list, shade), joints }; } }; };
  // Cloth with a torn lower edge
  const torn = (top, low, h, n = 9, bite = 0.09, sz = 1, seed = 1) => {
    const pos = [], nor = [], tri = [];
    for (let i = 0; i < n * 2; i++) { const a = i / (n * 2) * Math.PI * 2, s = Math.sin(a), c = Math.cos(a), cut = i % 2 ? bite * (0.55 + 0.45 * Math.sin(i * 2.7 + seed)) : 0; pos.push(s * top, h, c * top * sz, s * low, cut, c * low * sz); nor.push(s, 0.15, c, s, 0.15, c); }
    for (let i = 0; i < n * 2; i++) { const a = i * 2, b = (i * 2 + 2) % (n * 4); tri.push([a, a + 1, b], [b, a + 1, b + 1]); }
    return solid(pos, nor, tri);
  };

  // One body with elbows and knees. The numbers make each zombie its own shape
  const human = (name, o) => {
    const { skin, shirt, pants, shoes = '#4a3550', hip = 0.56, w = 0.28, belly = w, d = 0.8, chest = 1.1, sh = w + 0.06, al = 0.27, fl = 0.27, at = 0.095, ft = 0.085, lt = 0.13, head = 0.38, hz = 0.08, hy = chest + 0.1 + head * 0.82, hand = 0.12, sleeve = 1, cuff = 0.1, jaw = false, eyes = 1, bareShin = 0 } = o;
    const low = dim(skin, 0.74), hem = dim(shirt, 0.72), knee = hip * 0.52, joints = { body: [null, [0, hip, 0]], head: ['body', [0, chest + 0.06, hz * 0.5]] };
    for (const [k, g] of [['L', 1], ['R', -1]]) { joints['arm' + k] = ['body', [g * sh, chest - 0.04, 0.02]]; joints['fore' + k] = ['arm' + k, [g * (sh + 0.02), chest - 0.04 - al, 0.02]]; joints['leg' + k] = [null, [g * w * 0.52, hip, 0]]; joints['shin' + k] = ['leg' + k, [g * w * 0.54, knee, 0]]; }
    if (jaw) joints.jaw = ['head', [0, hy - head * 0.36, hz + head * 0.1]];
    const heavy = o.jaw && name !== 'spitter', M = maker(joints), { p } = M, J = jaw ? 'jaw' : 'head';
    // body: hips, belly, chest and shoulders in one turned shape, with a torn shirt over it
    p('body', lathe([[0, hip - 0.12], [w * 0.8, hip - 0.1], [w * 0.92, hip + 0.02], [belly * 0.98, hip + (chest - hip) * 0.3], [(belly + w) * 0.5, hip + (chest - hip) * 0.62], [w * 0.98, chest - 0.08], [w * 0.7, chest + 0.03], [0, chest + 0.06]], 15), shirt, 0, 0, 0, { sz: d });
    p('body', lathe([[0, hip - 0.13], [w * 0.83, hip - 0.1], [w * 0.95, hip + 0.04]], 13), pants, 0, 0, 0, { sz: d });
    if (!o.noHem) p('body', torn(Math.max(w, belly) * 0.97, Math.max(w, belly) * 1.1, 0.16, 8, 0.1, d, o.seed || 1), hem, 0, hip - 0.04, 0);
    p('body', cyl(0.11 + head * 0.08, 0.15 + head * 0.08, 0.16, 9), low, 0, chest + 0.07, hz * 0.5, { rx: 0.2 });
    p('body', tor(0.15 + head * 0.1, 0.035, 13), hem, 0, chest + 0.02, hz * 0.4, { rx: H + 0.15 });
    // head: skull, jaw, ears, mismatched eyes under a heavy brow, a stub of a nose
    p('head', ball(head, 14, 10), skin, 0, hy, hz, { sy: 0.95, sx: 0.98 });
    p(J, ball(head * 0.7, 12, 8), jaw ? low : skin, 0, hy - head * 0.5, hz + head * 0.34, { sy: 0.55, sx: 1.12 });
    for (const g of [-1, 1]) { p('head', ball(head * 0.25, 8, 6), low, g * head * 0.98, hy - 0.02, hz - 0.02, { sx: 0.4, sy: 1.25, rz: g * -0.25 }); p('head', ball(head * 0.17, 7, 5), dim(skin, 0.88), g * head * 0.55, hy - head * 0.18, hz + head * 0.74, { sy: 0.7 }); }
    if (eyes) for (const [g, r] of [[-1, 0.36], [1, 0.29]]) {
      if (heavy) p('head', ball(head * (r + 0.05), 9, 7), low, g * head * 0.4, hy + head * 0.13, hz + head * 0.68, { sz: 0.75 });
      p('head', ball(head * r, 9, 7), '#fff9d9', g * head * 0.4, hy + head * 0.13, hz + head * 0.77, { sz: 0.85 });
      p('head', ball(head * 0.13, 8, 6), o.pupil || '#c3202f', g * head * 0.36, hy + head * 0.11, hz + head * (0.77 + r * 0.8), { sz: 0.5 });
      p('head', ball(head * 0.065, 6, 4), INK, g * head * 0.36, hy + head * 0.11, hz + head * (0.83 + r * 0.8), { sz: 0.5 });
      p('head', cap(head * 0.1, head * 0.42), o.brow || low, g * head * 0.41, hy + head * (g < 0 ? 0.47 : 0.41), hz + head * 0.86, { rz: H + g * 0.34 });
    }
    p('head', ball(head * 0.13, 7, 5), low, 0.01, hy - head * 0.14, hz + head * 1.0);
    if (o.mouth !== false) { p(jaw ? 'head' : J, ball(head * 0.36, 11, 6), '#4a1228', 0, hy - head * 0.46, hz + head * 0.83, { sx: 1.35, sy: 0.55, sz: 0.55 }); for (const [x, y, r, s, m] of [[-0.3, -0.36, 0.09, -1, 0], [0.12, -0.35, 0.08, -1, 0], [0.32, -0.38, 0.07, -1, 0], [-0.14, -0.62, 0.09, 1, 1], [0.22, -0.61, 0.07, 1, 1]]) p(m ? J : 'head', cyl(s > 0 ? 0 : head * r, s > 0 ? head * r : 0, head * 0.2, 5), BONE, x * head, hy + y * head, hz + head * 1.02); }
    // arms
    for (const [k, g] of [['L', 1], ['R', -1]]) {
      const x = g * sh, y = chest - 0.04, ex = g * (sh + 0.02), ey = y - al, hx = ex, hy2 = ey - fl;
      p('arm' + k, ball(at * 1.4, 10, 8), sleeve ? shirt : skin, x, y - 0.01, 0.02);
      p('arm' + k, cyl(at * 1.05, at * 0.92, al, 9), sleeve >= 1 ? shirt : skin, x + g * 0.01, y - al / 2, 0.02);
      if (sleeve) p('arm' + k, torn(at * 1.3, at * 1.55, 0.13, 6, 0.07, 1, g), hem, x + g * 0.01, sleeve >= 1 ? ey - 0.01 : y - al * 0.55, 0.02);
      p('fore' + k, ball(ft * 1.12, 9, 7), skin, ex, ey, 0.02);
      p('fore' + k, cyl(ft, ft * (o.wrist || 0.85), fl, 9), skin, ex, ey - fl / 2, 0.02);
      p('fore' + k, ball(hand, 10, 8), skin, hx, hy2 - hand * 0.3, 0.02, { sx: 0.72, sy: 1.05 });
      for (const f of [-1, 0, 1]) { p('fore' + k, heavy ? cap(hand * 0.24, hand * 0.62) : ball(hand * 0.3, 6, 5).scale(0.9, 2, 0.9), skin, hx - g * 0.01, hy2 - hand * 1.4, 0.02 + f * hand * 0.56, { rx: f * -0.25, rz: g * -0.2 }); if (heavy) p('fore' + k, cyl(hand * 0.2, 0, hand * 0.42, 5), low, hx - g * hand * 0.28, hy2 - hand * 2.0, 0.02 + f * hand * 0.72, { rx: f * -0.3 }); }
      p('fore' + k, cap(hand * 0.25, hand * 0.5), skin, hx - g * hand * 0.45, hy2 - hand * 0.45, 0.02 + hand * 0.9, { rx: -0.7 });
      // legs
      const lx = g * w * 0.52, kx = g * w * 0.54, bare = bareShin === 2 || bareShin === 1 && g > 0;
      p('leg' + k, cyl(lt * 1.12, lt * 0.95, hip - knee + 0.06, 10), pants, lx, (hip + knee) / 2 + 0.01, 0);
      p('shin' + k, ball(lt * 0.96, 9, 7), pants, kx, knee, 0);
      if (bare) { p('shin' + k, torn(lt, lt * 1.2, 0.1, 6, 0.06, 1, g), dim(pants, 0.8), kx, knee - 0.09, 0); p('shin' + k, cyl(lt * 0.7, lt * 0.55, knee - 0.06, 8), skin, kx, knee / 2 + 0.03, 0); } else { p('shin' + k, cyl(lt * 0.92, lt * 0.98, knee - 0.12, 10), pants, kx, knee / 2 + 0.07, 0); p('shin' + k, torn(lt, lt * 1.2, 0.1, 7, 0.06, 1, g + 1), dim(pants, 0.76), kx, 0.1, 0); }
      const s = o.foot || 1; p('shin' + k, ball(0.15 * s, 11, 8), shoes, kx, 0.1 * s, 0.07 * s, { sy: 0.72, sz: 1.45 }); p('shin' + k, box(0.25 * s, 0.05, 0.42 * s), o.sole || dim(shoes, 0.55), kx, 0.027, 0.075 * s); if (heavy) p('shin' + k, cap(0.016, 0.1 * s), BONE, kx, 0.175 * s, 0.14 * s, { rz: H });
    }
    if (o.more) o.more(p, { hip, chest, hy, hz, head, w, belly, d, sh, al, fl, knee, low, hem });
    M.done(name);
  };
  const tuft = (p, c, hy, hz, r, list) => { for (const [x, y, z, rx, rz, s] of list) p('head', cyl(0, 0.1 * s, 0.26 * s, 5), c, x * r, hy + y * r, hz + z * r, { rx, rz }); };

  // The neighbour: office shirt, loose tie, one trouser leg gone, a bandage and a bald patch
  human('walker', { skin: '#8fd158', shirt: '#4c86cf', pants: '#4b4468', bareShin: 1, seed: 2, more(p, q) {
    p('head', ball(q.head * 1.03, 14, 9), '#3b3150', 0, q.hy + 0.06, q.hz - 0.075, { sy: 0.88 });
    tuft(p, '#3b3150', q.hy, q.hz, q.head, [[-0.62, 0.86, 0.12, 0.3, 0.75, 1.1], [-0.2, 1.06, 0.2, 0.5, 0.3, 1.15], [0.3, 1.05, 0, 0, -0.4, 1.2], [0.68, 0.72, -0.1, 0, -0.95, 1], [0, 0.98, -0.45, -0.7, 0.1, 1.2], [-0.45, 0.78, -0.62, -0.9, 0.6, 1], [0.45, 0.75, -0.65, -1, -0.5, 1]]);
    p('body', box(0.085, 0.09, 0.06), '#e8432f', 0.01, 1.07, 0.235); p('body', box(0.1, 0.36, 0.035), '#e8432f', 0.03, 0.87, 0.255, { rz: 0.14, rx: -0.06 }); p('body', cyl(0.07, 0, 0.09, 4), '#e8432f', 0.055, 0.655, 0.262, { rz: 0.14 });
    for (const g of [-1, 1]) p('body', box(0.14, 0.09, 0.05), '#dcebff', g * 0.085, 1.085, 0.2, { rz: g * 0.5, rx: -0.3 });
    p('body', box(0.13, 0.12, 0.03), '#3a6cab', -0.15, 0.93, 0.215, { ry: -0.35 }); p('body', cap(0.014, 0.08), '#ffc31f', -0.17, 1.01, 0.225);
    p('foreR', cyl(0.1, 0.095, 0.13, 9), '#fff6e6', -0.36, 0.67, 0.02); p('foreR', cyl(0.101, 0.098, 0.03, 9), '#d9cbb4', -0.36, 0.67, 0.02);
  } });
  // The jogger: long and thin, vest and shorts, headband, wild red ponytail
  human('runner', { skin: '#b4e069', shirt: '#ff5d7e', pants: '#2f4a8c', shoes: '#ffffff', sole: '#ff8a1f', hip: 0.66, chest: 1.14, w: 0.215, sh: 0.27, d: 0.82, al: 0.31, fl: 0.31, at: 0.066, ft: 0.06, lt: 0.095, head: 0.33, hz: 0.14, hand: 0.11, sleeve: 0, bareShin: 2, pupil: '#e0561f', seed: 4, more(p, q) {
    p('head', ball(q.head * 1.05, 14, 9), '#e2502c', 0, q.hy + 0.07, q.hz - 0.06, { sy: 0.8 }); p('head', tor(q.head * 1.0, 0.045, 18), '#fff6e6', 0, q.hy + 0.1, q.hz, { rx: H - 0.12 });
    p('head', ball(0.07, 8, 6), '#4bd5f0', 0, q.hy + 0.22, q.hz - 0.33); [[0.13, -0.46, 0.16], [0.02, -0.58, 0.14], [-0.12, -0.65, 0.1]].forEach(([y, z, r]) => p('head', ball(r, 9, 7), '#e2502c', 0, q.hy + 0.1 + y, q.hz + z, { sy: 1.1 }));
    tuft(p, '#e2502c', q.hy, q.hz, q.head, [[-0.3, 1.0, 0.45, 0.8, 0.3, 0.9], [0.2, 1.05, 0.4, 0.8, -0.2, 0.9]]);
    p('body', box(0.25, 0.23, 0.03), '#fffdf4', 0, 0.9, 0.185); p('body', box(0.05, 0.15, 0.02), INK, -0.04, 0.9, 0.205); p('body', box(0.05, 0.15, 0.02), INK, 0.05, 0.9, 0.205); for (const g of [-1, 1]) { p('body', box(0.035, 0.34, 0.2), '#fff6e6', g * 0.2, 0.9, 0); p('shin' + (g > 0 ? 'L' : 'R'), cyl(0.074, 0.07, 0.09, 9), '#fff6e6', g * 0.116, 0.2, 0); p('shin' + (g > 0 ? 'L' : 'R'), cyl(0.076, 0.074, 0.025, 9), '#ff5d7e', g * 0.116, 0.21, 0); p('leg' + (g > 0 ? 'L' : 'R'), cyl(0.115, 0.135, 0.17, 10), '#2f4a8c', g * 0.112, 0.58, 0); }
    p('foreL', cyl(0.074, 0.074, 0.08, 9), '#4bd5f0', 0.29, 0.58, 0.02);
  } });
  // The mover: a wall of a body, dungarees, a small sunken head and hands like shovels
  human('brute', { skin: '#5fae6a', shirt: '#f0a33a', pants: '#5a4a8a', shoes: '#3a2f46', hip: 0.5, chest: 1.2, w: 0.48, belly: 0.54, sh: 0.56, d: 0.76, al: 0.32, fl: 0.33, at: 0.155, ft: 0.17, wrist: 1.12, lt: 0.18, head: 0.31, hz: 0.2, hy: 1.4, hand: 0.22, sleeve: 0.5, foot: 1.35, jaw: true, noHem: true, more(p, q) {
    p('body', lathe([[0.4, 0.4], [0.5, 0.46], [0.565, 0.66], [0.55, 0.8]], 15), '#5a4a8a', 0, 0, 0, { sz: 0.77 }); p('body', box(0.52, 0.34, 0.1), '#5a4a8a', 0, 0.92, 0.36, { rx: -0.16 }); p('body', box(0.3, 0.17, 0.05), '#463a70', 0, 0.9, 0.425, { rx: -0.16 });
    for (const g of [-1, 1]) { p('body', box(0.11, 0.5, 0.06), '#5a4a8a', g * 0.23, 1.17, 0.21, { rx: -0.95 }); p('body', cyl(0.055, 0.055, 0.04, 10), '#ffc31f', g * 0.22, 1.04, 0.385, { rx: H - 0.2 }); p('body', ball(0.21, 11, 8), '#f0a33a', g * 0.42, 1.17, -0.02); p('fore' + (g > 0 ? 'L' : 'R'), cyl(0.2, 0.2, 0.11, 12), INK, g * 0.58, 0.58, 0.02); for (let i = 0; i < 6; i++) p('fore' + (g > 0 ? 'L' : 'R'), cyl(0, 0.035, 0.09, 5), '#e8edf5', g * 0.58 + Math.sin(i * 1.047) * 0.22, 0.58, 0.02 + Math.cos(i * 1.047) * 0.22, { rx: Math.cos(i * 1.047) * H, rz: -Math.sin(i * 1.047) * H }); }
    p('body', blob(0.2, 3, 0.05, 9), '#5fae6a', 0, 1.2, -0.26, { sx: 1.5 });
    tuft(p, INK, q.hy, q.hz, q.head, [[-0.12, 1.05, 0, 0, 0.35, 0.9], [0.12, 1.08, 0, 0, -0.25, 1.05], [0, 1.02, -0.3, -0.5, 0, 0.9]]);
    for (const g of [-1, 1]) p('jaw', cyl(0, 0.045, 0.17, 6), BONE, g * 0.13, q.hy - 0.08, q.hz + 0.33, { rz: g * -0.15 });
    p('head', box(0.17, 0.055, 0.03), '#ffd9b0', 0.17, q.hy + 0.21, q.hz + 0.2, { rz: -0.6, rx: -0.7 });
  } });
  // The spitter: raincoat, swollen glowing throat, boils, and slime running down the front
  human('spitter', { skin: '#d3a3e8', shirt: '#2fa58c', pants: '#5b3f78', shoes: '#ffc31f', w: 0.27, belly: 0.34, chest: 1.04, head: 0.4, hz: 0.17, hy: 1.36, sh: 0.33, mouth: false, jaw: true, pupil: '#5b2a86', brow: '#9a63b8', noHem: true, more(p, q) {
    p('body', torn(0.33, 0.46, 0.3, 10, 0.06, 0.86, 3), '#279079', 0, 0.4, 0); p('body', box(0.05, 0.56, 0.05), '#bff06a', 0, 0.76, 0.27, { rx: -0.06 });
    p('jaw', ball(0.29, 13, 10), '#c8f25a', 0, q.hy - 0.3, q.hz + 0.19, { sx: 1.18, sy: 0.92 }); p('jaw', ball(0.1, 8, 6), '#eaff9c', 0.1, q.hy - 0.22, q.hz + 0.42, { sz: 0.5 }); p('head', tor(0.105, 0.05, 14), '#9a63b8', 0, q.hy - 0.11, q.hz + 0.41); p('head', ball(0.1, 9, 6), '#557a14', 0, q.hy - 0.11, q.hz + 0.4, { sz: 0.45 });
    for (const [x, y, z, r] of [[-0.05, -0.23, 0.46, 0.05], [0.06, -0.31, 0.47, 0.035]]) p('jaw', ball(r, 7, 6), '#a6e022', x, q.hy + y, q.hz + z, { sy: 1.9 });
    for (const [x, y, z, r] of [[-0.2, 0.33, 0.02, 0.13], [0.1, 0.38, -0.05, 0.16], [0.28, 0.2, -0.12, 0.1], [-0.05, 0.3, -0.24, 0.12], [-0.3, 0.1, -0.16, 0.09]]) { p('head', ball(r, 9, 7), '#c8f25a', x, q.hy + y, q.hz + z); p('head', ball(r * 0.42, 6, 5), '#f4ffc4', x, q.hy + y + r * 0.72, q.hz + z + r * 0.4); }
    p('body', ball(0.17, 10, 7), '#279079', 0, 1.1, -0.19, { sx: 1.7, sy: 0.8 }); for (const [x, y] of [[-0.16, 0.72], [0.15, 0.62], [0.09, 0.84]]) p('body', ball(0.05, 7, 5), '#a6e022', x, y, 0.29, { sy: 1.6, sz: 0.4 });
  } });
  // The bomber: a round body wrapped in fireworks, flying goggles and a fuse on a cooking pot
  human('bomber', { skin: '#ffb25c', shirt: '#d8372f', pants: '#46395a', hip: 0.46, chest: 1.0, w: 0.33, belly: 0.41, sh: 0.4, al: 0.23, fl: 0.23, head: 0.35, hy: 1.36, eyes: 0, noHem: true, more(p, q) {
    for (let i = 0; i < 9; i++) { const a = i / 9 * 6.283 + 0.35, s = Math.sin(a), c = Math.cos(a), col = ['#ffc31f', '#4bd5f0', '#fff6e6'][i % 3]; p('body', cyl(0.085, 0.085, 0.36, 10), col, s * 0.44, 0.72, c * 0.37); p('body', cyl(0.088, 0.088, 0.07, 10), '#e8432f', s * 0.44, 0.78, c * 0.37); p('body', cyl(0, 0.1, 0.13, 9), '#e8432f', s * 0.44, 0.96, c * 0.37); }
    p('body', tor(0.47, 0.03, 20), INK, 0, 0.66, 0, { rx: H, sy: 0.87 });
    for (const g of [-1, 1]) { p('head', cyl(0.15, 0.15, 0.13, 14), '#8a5a3a', g * 0.155, q.hy + 0.04, q.hz + 0.29, { rx: H }); p('head', cyl(0.115, 0.115, 0.04, 14), '#fff2a0', g * 0.155, q.hy + 0.04, q.hz + 0.36, { rx: H }); p('head', ball(0.045, 7, 5), INK, g * 0.135, q.hy + 0.03, q.hz + 0.385, { sz: 0.4 }); }
    p('head', tor(q.head * 1.0, 0.035, 18), '#5a3a2a', 0, q.hy + 0.04, q.hz, { rx: H });
    p('head', lathe([[0.4, 0.1], [0.42, 0.13], [0.39, 0.17], [0.38, 0.4], [0.33, 0.45], [0, 0.46]], 16), '#4d5a70', 0, q.hy, q.hz); for (const g of [-1, 1]) p('head', tor(0.07, 0.022, 10), '#33283c', g * 0.44, q.hy + 0.28, q.hz, { rx: H });
    p('head', cap(0.022, 0.16), '#fff6e6', 0.02, q.hy + 0.55, q.hz, { rz: -0.25 }); p('head', cap(0.022, 0.1), '#fff6e6', 0.075, q.hy + 0.68, q.hz, { rz: -0.7 }); p('head', ball(0.085, 9, 7), '#ffdf4a', 0.13, q.hy + 0.74, q.hz); for (let i = 0; i < 6; i++) p('head', cyl(0, 0.03, 0.13, 4), '#ff8a1f', 0.13 + Math.sin(i * 1.047) * 0.11, q.hy + 0.74 + Math.cos(i * 1.047) * 0.11, q.hz, { rz: -i * 1.047 });
  } });

  // Boss: the foreman. Hard hat with a lamp, bright vest, tool belt, a moustache, and a wrench as long as his arm
  human('foreman', { skin: '#79b85c', shirt: '#4c86cf', pants: '#6b5440', shoes: '#c98a4b', hip: 0.54, chest: 1.3, w: 0.45, belly: 0.5, sh: 0.54, d: 0.76, al: 0.32, fl: 0.32, at: 0.14, ft: 0.145, wrist: 1.05, lt: 0.17, head: 0.4, hz: 0.18, hy: 1.62, hand: 0.19, sleeve: 0.5, foot: 1.3, jaw: true, noHem: true, more(p, q) {
    p('body', lathe([[0.51, 0.62], [0.53, 0.8], [0.51, 1.0], [0.47, 1.22], [0.36, 1.35]], 18), '#ff8a1f', 0, 0, 0, { sz: 0.8 }); p('body', lathe([[0.535, 0.74], [0.54, 0.82]], 18), '#eaff70', 0, 0, 0, { sz: 0.8 }); for (const g of [-1, 1]) p('body', box(0.09, 0.62, 0.05), '#eaff70', g * 0.24, 1.02, 0.385, { rx: -0.1 }); p('body', box(0.11, 0.66, 0.05), '#4c86cf', 0, 0.99, 0.395, { rx: -0.07 });
    p('body', cyl(0.5, 0.5, 0.12, 18), '#7a4a34', 0, 0.55, 0, { sz: 0.82 }); p('body', box(0.2, 0.16, 0.08), '#ffc31f', 0, 0.55, 0.41); for (const g of [-1, 1]) { p('body', box(0.2, 0.24, 0.14), '#a0663f', g * 0.36, 0.46, 0.29, { ry: g * 0.7 }); p('body', cyl(0.025, 0.025, 0.24, 7), g > 0 ? '#e8432f' : '#4bd5f0', g * 0.38, 0.6, 0.31, { rz: g * -0.2 }); }
    p('head', lathe([[0.55, 0.14], [0.54, 0.19], [0.44, 0.22], [0.42, 0.36], [0.3, 0.52], [0, 0.6]], 20), '#ffc62e', 0, q.hy, q.hz); p('head', box(0.1, 0.09, 0.72), '#f0971a', 0, q.hy + 0.53, q.hz); p('head', cyl(0.11, 0.13, 0.1, 13), INK, 0, q.hy + 0.36, q.hz + 0.4, { rx: H - 0.25 }); p('head', cyl(0.085, 0.085, 0.04, 13), '#fffbd0', 0, q.hy + 0.375, q.hz + 0.46, { rx: H - 0.25 });
    for (const g of [-1, 1]) { p('head', cap(0.065, 0.16), '#7a3f22', g * 0.115, q.hy - 0.11, q.hz + 0.43, { rz: H - g * 0.4 }); p('head', cyl(0, 0.05, 0.12, 7), '#7a3f22', g * 0.26, q.hy - 0.14, q.hz + 0.38, { rz: g * -2 }); }
    const hx = -0.56, y = 1.26 - 0.64 - 0.1; p('foreR', box(0.1, 0.11, 0.95, 0.03), '#c9ced8', hx, y, 0.32); p('foreR', cyl(0.075, 0.075, 0.3, 12), '#e8432f', hx, y, 0.02, { rx: H }); p('foreR', box(0.11, 0.34, 0.2, 0.05), '#aeb5c2', hx, y, 0.84); for (const g of [-1, 1]) p('foreR', box(0.11, 0.11, 0.24, 0.03), '#c9ced8', hx, y + g * 0.135, 1.0); p('foreR', tor(0.1, 0.04, 12), '#c9ced8', hx, y, -0.24, { ry: H });
  } });
  // Boss: the tyre king. Stacked tyres for a body and shoulders, a crown of exhaust pipes, hubcap belt
  human('tyreking', { skin: '#a8cf5c', shirt: '#3a3346', pants: '#7d2f55', shoes: '#33283c', hip: 0.52, chest: 1.3, w: 0.42, belly: 0.46, sh: 0.6, d: 0.84, al: 0.32, fl: 0.32, at: 0.13, ft: 0.14, wrist: 1.05, lt: 0.17, head: 0.4, hz: 0.14, hy: 1.66, hand: 0.19, sleeve: 0, foot: 1.3, jaw: true, noHem: true, more(p, q) {
    [[0.68, 0.43, 0.15], [0.94, 0.46, 0.155], [1.19, 0.4, 0.14]].forEach(([y, r, t], n) => { p('body', tor(r, t, 20), '#3a3346', 0, y, 0, { rx: H, sy: 0.88 }); p('body', tor(r + t * 0.98, 0.022, 20), n % 2 ? '#ffc31f' : '#fff6e6', 0, y, 0, { rx: H, sy: 0.88 }); for (let i = 0; i < 12; i++) { const a = i / 12 * 6.283 + n * 0.26; p('body', box(0.06, 0.17, 0.05), '#27212f', Math.sin(a) * (r + t * 0.95), y, Math.cos(a) * (r + t * 0.95) * 0.88, { ry: a }); } });
    for (const g of [-1, 1]) { const k = g > 0 ? 'L' : 'R'; p('arm' + k, tor(0.19, 0.095, 14), '#3a3346', g * 0.62, 1.27, 0.02, { rx: H, ry: g * 0.5 }); p('arm' + k, cyl(0.13, 0.13, 0.07, 12), '#d5d3dd', g * 0.64, 1.33, 0.02, { rz: g * -0.5 }); p('fore' + k, tor(0.16, 0.06, 13), '#ffc31f', g * 0.62, 0.75, 0.02, { rx: H }); p('fore' + k, cyl(0.165, 0.165, 0.05, 12), INK, g * 0.62, 0.75, 0.02); }
    p('body', cyl(0.18, 0.18, 0.07, 16), '#e6e3ee', 0, 0.62, 0.55, { rx: H }); for (let i = 0; i < 5; i++) p('body', ball(0.03, 6, 5), INK, Math.sin(i * 1.257) * 0.1, 0.62 + Math.cos(i * 1.257) * 0.1, 0.59); p('body', ball(0.055, 8, 6), '#e8432f', 0, 0.62, 0.595);
    p('head', lathe([[0.41, 0.17], [0.44, 0.2], [0.44, 0.3], [0.41, 0.33]], 18), '#ffc62e', 0, q.hy, q.hz); for (let i = 0; i < 7; i++) { const a = i / 7 * 6.283, s = Math.sin(a), c = Math.cos(a), t = i % 2 ? 0.2 : 0.3; p('head', cyl(0.075, 0.06, t, 9), '#c9ced8', s * 0.4, q.hy + 0.3 + t / 2, q.hz + c * 0.4, { rx: c * 0.18, rz: s * -0.18 }); p('head', cyl(0.055, 0.055, 0.03, 9), '#ff8a1f', s * 0.425, q.hy + 0.3 + t, q.hz + c * 0.425, { rx: c * 0.18, rz: s * -0.18 }); if (c > -0.3) p('head', ball(0.04, 7, 5), i % 2 ? '#4bd5f0' : '#ff5d7e', s * 0.445, q.hy + 0.25, q.hz + c * 0.445); }
    p('head', ball(0.38, 12, 7), '#7d2f55', 0, q.hy + 0.16, q.hz, { sy: 0.65 }); for (const [x, y, r] of [[0, -0.56, 0.13], [-0.13, -0.47, 0.1], [0.13, -0.47, 0.1]]) p('jaw', ball(r, 9, 7), '#7d2f55', x, q.hy + y * 0.68, q.hz + 0.36, { sy: 1.25 });
    for (const g of [-1, 1]) p('jaw', cyl(0, 0.05, 0.19, 6), BONE, g * 0.2, q.hy - 0.12, q.hz + 0.36, { rz: g * -0.2 });
  } });

  // Birds: a soft body, a head that bobs, a fan tail, and wings with a wrist
  const bird = (name, c) => {
    const y = 1.0, M = maker({ body: [null, [0, y, 0]], head: ['body', [0, y + 0.12, 0.28]], tail: ['body', [0, y + 0.02, -0.34]], wingL: ['body', [0.15, y + 0.1, 0.04]], tipL: ['wingL', [0.55, y + 0.1, 0.02]], wingR: ['body', [-0.15, y + 0.1, 0.04]], tipR: ['wingR', [-0.55, y + 0.1, 0.02]] }), { p } = M;
    p('body', ball(0.25, 14, 11), c.body, 0, y, 0, { sz: 1.65, sy: 0.92 }); p('body', ball(0.21, 12, 9), c.chest, 0, y - 0.035, 0.17, { sz: 1.15, sy: 0.95 }); p('head', cyl(0.13, 0.17, 0.2, 11), c.neck, 0, y + 0.13, 0.33, { rx: 0.75 });
    p('head', ball(0.175, 13, 10), c.head, 0, y + 0.25, 0.43); p('head', cyl(0.075, 0.02, 0.2, 7), c.beak, 0, y + 0.21, 0.65, { rx: -H - 0.12 }); p('head', ball(0.05, 7, 5), c.cere, 0, y + 0.26, 0.6, { sx: 1.3, sy: 0.7 });
    for (const g of [-1, 1]) { p('head', ball(0.058, 8, 6), '#ffb340', g * 0.13, y + 0.29, 0.52, { sx: 0.6 }); p('head', ball(0.032, 7, 5), INK, g * 0.153, y + 0.29, 0.533, { sx: 0.6 });
      const w = g > 0 ? 'wingL' : 'wingR', t = g > 0 ? 'tipL' : 'tipR'; // feathers lie in rows, darker towards the back
      p(w, ball(0.2, 11, 7), c.wing, g * 0.34, y + 0.1, 0.06, { sx: 1.35, sy: 0.22, sz: 0.95 }); for (let i = 0; i < 4; i++) p(w, ball(0.13, 8, 5), i % 2 ? c.dark : c.wing, g * (0.2 + i * 0.11), y + 0.085, -0.13 - i * 0.012, { sx: 0.62, sy: 0.16, sz: 1.75 });
      p(t, ball(0.17, 10, 6), c.wing, g * 0.68, y + 0.1, 0.04, { sx: 1.25, sy: 0.2, sz: 0.85 }); for (let i = 0; i < 5; i++) p(t, ball(0.12, 8, 5), i > 2 ? c.tip : i % 2 ? c.dark : c.wing, g * (0.62 + i * 0.075), y + 0.085, -0.13 + i * 0.022, { sx: 0.5, sy: 0.15, sz: 1.9 - i * 0.08, ry: g * (-0.15 - i * 0.2) });
      p('body', cap(0.028, 0.1), c.feet, g * 0.09, y - 0.2, -0.12, { rx: 1.1 }); p('body', ball(0.05, 6, 5), c.feet, g * 0.09, y - 0.22, -0.2, { sz: 1.7, sy: 0.5 }); }
    for (let i = -2; i <= 2; i++) p('tail', ball(0.12, 8, 5), i % 2 ? c.dark : c.tip, i * 0.06, y + 0.02, -0.47, { sx: 0.5, sy: 0.16, sz: 2, ry: i * 0.2 });
    M.done(name, false);
  };
  bird('pigeon', { body: '#9aa4bd', chest: '#b0889f', neck: '#3fa384', head: '#5f6f91', beak: '#4a4152', cere: '#fff6e6', wing: '#aab4cc', dark: '#5b6480', tip: '#3d4258', feet: '#ff7d6b' });
  bird('gull', { body: '#ffffff', chest: '#fffaf0', neck: '#ffffff', head: '#ffffff', beak: '#ffb520', cere: '#f0892a', wing: '#c5d2e4', dark: '#aebdd3', tip: '#3a3346', feet: '#ffb520' });

  { // the mower: engine with cooling fins, grass box, real wheels, blade under a red deck
    const M = maker({ body: [null, [0, 0.2, 0]], front: [null, [0, 0.17, 0.44]], back: [null, [0, 0.23, -0.4]], fan: ['body', [0, 0.72, 0.08]], blade: [null, [0, 0.08, 0.05]] }), { p } = M;
    p('body', lathe([[0.56, 0.14], [0.55, 0.3], [0.47, 0.37], [0, 0.4]], 20), '#e8432f', 0, 0, 0.05, { sz: 1.1 }); p('body', lathe([[0.575, 0.13], [0.575, 0.19]], 20), '#ffc31f', 0, 0, 0.05, { sz: 1.1 }); p('body', box(0.62, 0.1, 0.4, 0.04), '#c22f24', 0, 0.35, -0.3);
    p('body', cyl(0.25, 0.27, 0.12, 14), '#4b3b57', 0, 0.44, 0.08); for (let i = 0; i < 3; i++) p('body', cyl(0.27, 0.27, 0.025, 14), '#c9ced8', 0, 0.5 + i * 0.05, 0.08); p('body', cyl(0.23, 0.23, 0.16, 14), '#33283c', 0, 0.57, 0.08); p('body', box(0.14, 0.13, 0.22, 0.03), '#ffc31f', 0.27, 0.52, 0.12); p('body', cyl(0.05, 0.05, 0.22, 9), '#c9ced8', -0.29, 0.5, 0.18, { rx: H }); p('body', cyl(0.035, 0.035, 0.03, 8), INK, -0.29, 0.5, 0.3, { rx: H });
    p('fan', cyl(0.19, 0.2, 0.05, 14), '#e8432f', 0, 0.68, 0.08); for (let i = 0; i < 4; i++) p('fan', box(0.05, 0.03, 0.3), '#fff6e6', 0, 0.71, 0.08, { ry: i * 0.785 }); p('fan', ball(0.05, 8, 6), '#ffc31f', 0, 0.73, 0.08);
    for (const g of [-1, 1]) { p('body', cap(0.032, 0.86), '#d5d3dd', g * 0.27, 0.78, -0.72, { rx: -0.72 }); p('body', cyl(0.05, 0.05, 0.1, 9), '#ffc31f', g * 0.27, 0.62, -0.58, { rz: H }); }
    p('body', cap(0.045, 0.56), '#33283c', 0, 1.13, -1.03, { rz: H }); p('body', cap(0.02, 0.4), '#ffc31f', 0, 1.06, -0.93, { rz: H }); p('body', box(0.62, 0.42, 0.46, 0.1), '#4fae5a', 0, 0.46, -0.72); p('body', box(0.64, 0.07, 0.48), '#33283c', 0, 0.66, -0.72); for (let i = 0; i < 5; i++) p('body', cyl(0, 0.045, 0.2, 4), '#9be05a', -0.2 + i * 0.1, 0.76, -0.72 + (i % 2) * 0.1, { rz: (i - 2) * -0.2 });
    for (const [j, z, r, x] of [['front', 0.44, 0.17, 0.52], ['back', -0.4, 0.23, 0.5]]) for (const g of [-1, 1]) { p(j, cyl(r, r, 0.13, 14), '#2c2433', g * x, r, z, { rz: H }); p(j, cyl(r * 0.6, r * 0.6, 0.15, 10), '#fff6e6', g * x, r, z, { rz: H }); for (let i = 0; i < 3; i++) p(j, box(0.17, r * 1.1, r * 0.2), '#e8432f', g * x, r, z, { rx: i * 1.047 }); for (let i = 0; i < 8; i++) p(j, box(0.135, 0.05, 0.05), '#453a50', g * x, r + Math.cos(i * 0.785) * r, z + Math.sin(i * 0.785) * r, { rx: i * 0.785 }); }
    p('blade', box(1.2, 0.03, 0.12), '#e8edf5', 0, 0.08, 0.05); M.done('mower', false);
  }
  { // the robot vacuum: two sweeping brushes, eyes that look about, an antenna on a spring
    const M = maker({ body: [null, [0, 0.1, 0]], brushL: [null, [0.6, 0.06, 0.62]], brushR: [null, [-0.6, 0.06, 0.62]], eyes: ['body', [0, 0.72, 0.35]], ant: ['body', [0, 0.95, -0.2]] }), { p } = M;
    p('body', cyl(0.92, 0.96, 0.3, 24), '#33283c', 0, 0.24, 0); p('body', lathe([[0.93, 0.3], [0.94, 0.4], [0.86, 0.56], [0.6, 0.78], [0.3, 0.92], [0, 0.96]], 24), '#4bd5f0'); p('body', tor(0.95, 0.055, 26), '#ffc31f', 0, 0.36, 0, { rx: H }); p('body', cyl(0.3, 0.3, 0.05, 18), '#2f9fbd', 0, 0.94, -0.2, { rx: -0.2 }); p('body', cyl(0.12, 0.12, 0.06, 14), '#ff5d7e', 0.42, 0.77, -0.28, { rx: -0.3, rz: -0.4 }); p('body', box(1.0, 0.16, 0.2, 0.06), '#5b4a6b', 0, 0.22, 0.84); p('body', new THREE.TorusGeometry(0.16, 0.03, 5, 10, Math.PI), INK, 0, 0.5, 0.86, { rz: Math.PI, rx: -0.6 });
    for (const g of [-1, 1]) { p('eyes', ball(0.22, 13, 10), '#fffdf4', g * 0.25, 0.8, 0.44); p('eyes', ball(0.12, 10, 8), INK, g * 0.23, 0.81, 0.6, { sz: 0.6 }); p('eyes', ball(0.04, 6, 5), '#ffffff', g * 0.23 + 0.04, 0.86, 0.665); const j = g > 0 ? 'brushL' : 'brushR'; p(j, cyl(0.09, 0.09, 0.08, 10), '#ffc31f', g * 0.6, 0.1, 0.62); for (let i = 0; i < 5; i++) p(j, box(0.07, 0.04, 0.34), i % 2 ? '#ff5d7e' : '#fff6e6', g * 0.6 + Math.sin(i * 1.257) * 0.2, 0.06, 0.62 + Math.cos(i * 1.257) * 0.2, { ry: i * 1.257 }); }
    p('ant', cap(0.025, 0.34), INK, 0, 1.12, -0.2); p('ant', ball(0.085, 10, 8), '#ff5d4a', 0, 1.36, -0.2); M.done('robot', false);
  }
  { // the boombox: speaker cones on their own joint, so they can thump
    const M = maker({ body: [null, [0, 0, 0]], cones: ['body', [0, 0.42, 0.24]] }), { p } = M;
    p('body', box(1.5, 0.78, 0.42, 0.1), '#e8432f', 0, 0.44, 0); p('body', box(1.52, 0.1, 0.44, 0.04), '#fff6e6', 0, 0.72, 0); p('body', box(1.42, 0.62, 0.06, 0.03), '#33283c', 0, 0.4, 0.2); for (const g of [-1, 1]) { p('body', tor(0.25, 0.045, 20), '#c9ced8', g * 0.46, 0.4, 0.235); p('cones', cyl(0.22, 0.12, 0.05, 18), '#4b3b57', g * 0.46, 0.4, 0.235, { rx: H }); p('cones', ball(0.095, 11, 8), '#ffc31f', g * 0.46, 0.4, 0.26, { sz: 0.7 }); p('body', cyl(0.045, 0.045, 0.08, 10), '#c9ced8', g * 0.62, 0.81, 0); p('body', cap(0.04, 0.22), '#33283c', g * 0.62, 0.94, 0); p('body', box(0.14, 0.05, 0.3), INK, g * 0.55, 0.03, 0); }
    p('body', cap(0.055, 1.16), '#33283c', 0, 1.06, 0, { rz: H }); p('body', box(0.36, 0.24, 0.05, 0.02), '#fff0cf', 0, 0.45, 0.235); for (const g of [-1, 1]) { p('body', cyl(0.06, 0.06, 0.03, 8), INK, g * 0.09, 0.45, 0.265, { rx: H }); } for (let i = 0; i < 5; i++) p('body', box(0.055, 0.05, 0.05), ['#4bd5f0', '#ffc31f', '#9be05a', '#ff8fc0', '#fff6e6'][i], -0.14 + i * 0.07, 0.2, 0.24); for (let i = 0; i < 4; i++) p('body', cyl(0.05, 0.05, 0.06, 10), i % 2 ? '#ffc31f' : '#4bd5f0', -0.27 + i * 0.18, 0.84, 0.05); p('body', cap(0.015, 0.75), '#d5d3dd', 0.5, 1.2, -0.14, { rz: -0.5 }); p('body', ball(0.035, 7, 5), '#d5d3dd', 0.7, 1.56, -0.14); M.done('boombox', false);
  }
  { // the nail gun: a slide that kicks back
    const M = maker({ body: [null, [0, 0, 0]], slide: ['body', [0, 0.52, 0]] }), { p } = M;
    p('body', box(0.3, 0.28, 0.9, 0.08), '#f0503a', 0, 0.46, 0); p('body', box(0.32, 0.08, 0.66, 0.03), '#fff0cf', 0, 0.42, -0.02); p('slide', box(0.22, 0.13, 0.72, 0.04), '#4b3b57', 0, 0.65, 0.02); for (let i = 0; i < 4; i++) p('slide', box(0.23, 0.08, 0.035), '#c9ced8', 0, 0.67, -0.24 + i * 0.07); p('slide', box(0.05, 0.06, 0.08), '#ffc31f', 0, 0.74, 0.32);
    p('body', cyl(0.13, 0.13, 0.2, 14), '#4b3b57', 0, 0.48, 0.52, { rx: H }); p('body', cyl(0.07, 0.07, 0.22, 11), '#d5d3dd', 0, 0.48, 0.68, { rx: H }); p('body', tor(0.075, 0.028, 12), '#ffc31f', 0, 0.48, 0.79); p('body', box(0.2, 0.46, 0.24, 0.07), INK, 0, 0.16, -0.24, { rx: 0.22 }); for (let i = 0; i < 3; i++) p('body', box(0.21, 0.03, 0.2), '#6b5877', 0, 0.06 + i * 0.09, -0.27 + i * 0.02, { rx: 0.22 }); p('body', new THREE.TorusGeometry(0.1, 0.025, 6, 10, Math.PI), '#4b3b57', 0, 0.28, -0.02, { rz: Math.PI, ry: H }); p('body', box(0.05, 0.1, 0.04), '#ffc31f', 0, 0.25, -0.06, { rx: -0.2 });
    p('body', box(0.16, 0.5, 0.22, 0.04), '#d5d3dd', 0, 0.14, 0.24, { rx: -0.16 }); for (let i = 0; i < 4; i++) p('body', box(0.17, 0.03, 0.18), '#8a96a3', 0, 0.0 + i * 0.08, 0.265 - i * 0.013, { rx: -0.16 }); p('body', cyl(0.12, 0.12, 0.14, 14), '#4bd5f0', 0, 0.5, -0.5, { rx: H }); p('body', cyl(0.05, 0.05, 0.05, 9), '#fff6e6', 0, 0.5, -0.58, { rx: H }); M.done('nail', false);
  }
  const still = (name, parts) => { RIGS[name] = { geo: merge(parts, true) }; };
  // Dropped things
  still('meal', [P(lathe([[0, 0], [0.42, 0], [0.6, 0.1], [0.62, 0.14], [0.4, 0.09], [0, 0.08]], 22), '#fff6e6'), P(tor(0.6, 0.025, 22), '#4bd5f0', 0, 0.13, 0, { rx: H }), P(blob(0.29, 2, 0.05, 15), '#c9682f', -0.05, 0.36, 0, { sx: 1.35, sy: 0.92 }), P(ball(0.14, 11, 8), '#d98040', 0.12, 0.3, 0.22, { sx: 1.5 }), P(ball(0.14, 11, 8), '#d98040', 0.12, 0.3, -0.22, { sx: 1.5 }), ...[-0.2, 0.2].flatMap(z => [P(cap(0.05, 0.16), '#fff0dc', 0.38, 0.36, z, { rz: H }), P(ball(0.065, 8, 6), '#fff0dc', 0.5, 0.4, z), P(ball(0.065, 8, 6), '#fff0dc', 0.5, 0.33, z)]), ...[0, 1, 2, 3, 4, 5].map(i => P(blob(0.11, i, 0.12, 9), i % 2 ? '#5fbf4a' : '#8fdc5a', Math.sin(i * 1.05 + 0.6) * 0.46, 0.17, Math.cos(i * 1.05 + 0.6) * 0.42, { sy: 0.7 })), P(ball(0.09, 9, 7), '#ff5d4a', -0.42, 0.2, 0.2), P(ball(0.09, 9, 7), '#ff5d4a', -0.32, 0.2, 0.36)]);
  { const peel = []; for (let i = 0; i < 4; i++) { const a = i * H + 0.4, s = Math.sin(a), c = Math.cos(a); [[0.12, 0.3, 0.12, 0.9], [0.28, 0.2, 0.125, 0.5], [0.45, 0.1, 0.11, 0.12], [0.6, 0.07, 0.08, -0.1]].forEach(([r, y, w, t], n) => { const g = ball(w * 1.35, 9, 6), k = ball(w * 1.15, 8, 5); for (const [q, dy, col] of [[g, 0, n % 2 ? '#ffcf33' : '#ffd84a'], [k, 0.035, '#fff3c4']]) { q.scale(0.95, 0.3, 1.25); q.rotateX(t); q.rotateY(a); peel.push(P(q, col, s * r, y + dy, c * r)); } }); peel.push(P(ball(0.045, 7, 5), '#6b4a2a', s * 0.7, 0.07, c * 0.7)); } still('banana', [...peel, P(cyl(0.075, 0.14, 0.2, 9), '#ffd84a', 0, 0.4, 0), P(cyl(0.05, 0.06, 0.13, 8), '#8a6a2a', 0.01, 0.53, 0, { rz: -0.2 })]); }
  { const t = []; for (let i = 0; i < 18; i++) { const a = i / 18 * 6.283; for (const g of [-1, 1]) t.push(P(box(0.21, 0.06, 0.14), '#251f2d', g * 0.11, Math.cos(a + g * 0.09) * 0.845, Math.sin(a + g * 0.09) * 0.845, { rx: a + g * 0.09, ry: g * 0.3 })); } for (const g of [-1, 1]) { t.push(P(tor(0.7, 0.028, 24), '#fff6e6', g * 0.215, 0, 0, { ry: H }), P(cyl(0.4, 0.4, 0.07, 18), '#d5d3dd', g * 0.11, 0, 0, { rz: H }), P(cyl(0.12, 0.12, 0.1, 12), '#e8432f', g * 0.14, 0, 0, { rz: H })); for (let i = 0; i < 5; i++) t.push(P(box(0.05, 0.14, 0.11), '#4b3b57', g * 0.15, Math.cos(i * 1.257) * 0.26, Math.sin(i * 1.257) * 0.26, { rx: i * 1.257 })); } RIGS.tyre = { geo: merge([P(tor(0.62, 0.225, 24), '#3a3346', 0, 0, 0, { ry: H }), ...t], false) }; }
  const key = (c, d, gem) => [P(new THREE.TorusGeometry(0.25, 0.085, 9, 20), c, 0, 1.0, 0), ...[0, 1, 2].map(i => P(ball(0.11, 9, 7), c, Math.sin(i * H - H) * 0.32, 1.0 + Math.cos(i * H - H) * 0.32, 0)), P(ball(0.13, 11, 8), gem, 0, 1.0, 0, { sz: 0.6 }), P(cyl(0.12, 0.12, 0.1, 13), d, 0, 0.68, 0), P(cyl(0.07, 0.07, 0.62, 12), c, 0, 0.36, 0), P(tor(0.08, 0.03, 12), d, 0, 0.5, 0, { rx: H }), P(box(0.24, 0.1, 0.1, 0.03), c, 0.15, 0.1, 0), P(box(0.17, 0.1, 0.1, 0.03), c, 0.12, 0.27, 0), P(box(0.08, 0.17, 0.1, 0.03), d, 0.25, 0.135, 0)];
  still('woodkey', key('#c98a4b', '#8f5a2a', '#7fd06a')); still('goldkey', key('#ffc62e', '#e08a12', '#ff5d7e'));
})();
