// Turns the web game's models (../game/models.js) into small text files that Roblox rebuilds as smooth meshes.
// Run: node tools/export-models.js
const fs = require('fs'), path = require('path'), vm = require('vm');
const web = path.join(__dirname, '../../game'), out = path.join(__dirname, '../src/shared/Mesh');
const warn = console.warn; console.warn = () => {}; const T = globalThis.THREE = require(path.join(web, 'three.min.js')); console.warn = warn;
// The shapes are built once as they are (zombies, floors) and a few times with finer building blocks (everything else, see tools/fine.js)
const src = { models: fs.readFileSync(path.join(web, 'models.js'), 'utf8'), rigs: fs.readFileSync(path.join(__dirname, 'rigs.js'), 'utf8').replace('const RIGS = {};', 'lean = true; const RIGS = {};') };
const studio = Q => {
  let { models, rigs } = src;
  if (Q) {
    const swap = (from, to) => { if (!models.includes(from)) throw Error('models.js has changed: ' + from); models = models.replace(from, to); };
    for (const k of ['ball', 'cap', 'tor', 'lathe', 'pip5']) swap(`const ${k} = (`, `const ${k} = FINE.${k}, ${k}0 = (`);
    for (const k of ['box', 'cyl']) { swap(`function ${k}(`, `function ${k}0(`); models = `const ${k} = (...a) => FINE.${k}(...a);\n` + models; }
    swap('if (lean) k = 2;', 'k = FINE.k;'); swap('n = seg(n);\n  const g', 'n = FINE.more(n, r);\n  const g');
    models = models.replace('const T3 = THREE;', '').replace(/new T3\.TorusGeometry\(/g, 'FINE.torus(').replace(/new T3\.LatheGeometry\(\[/g, 'FINE.gore([').replace(/new T3\.ConeGeometry\(/g, 'FINE.cone('); rigs = rigs.replace(/new THREE\.TorusGeometry\(/g, 'FINE.torus(');
    models = models.replace('function solid(', 'const FINE = MAKE(THREE, solid, ' + Q + ', (...a) => box0(...a));\nfunction solid(').replace(/^(const (?:box|cyl) = .*\n)+/, m => 'const T3 = THREE;\n' + m);
  }
  return vm.runInThisContext(`((MAKE) => {${models}\n${rigs}\nlean = false; return { GEO, LEAN, merge, P, box, ball, cyl, blob, tor, cap, lathe, solid, pip5, RIGS, PEOPLE }; })`)(require('./fine.js'));
};
const plain = studio(0), { merge, P, box, blob, solid } = plain;
const ROUGH = /^(walker|runner|brute|spitter|bomber|foreman|tyreking|lid|mole|coach|frost|ringmaster|trench|nurse|dj|gran|cook|frog|sheet|captain|queen|professor|mayor|courier|trolley|paster|washer|ladder|hush|gong|purl|suds)\d?$/; // zombies and bosses
fs.rmSync(out, { recursive: true, force: true }); fs.mkdirSync(out, { recursive: true });

const clean = g => { const c = g.clone(); return c; };
// name: [shape, studs per metre, { up: lift, turn, group: whole model rolls, at: [x,y,z] in metres that becomes the middle }]
const shapes = ({ GEO, LEAN, merge, P, box, ball, cyl, blob, tor, cap, lathe, RIGS }) => {
const icon = k => merge(GEO.icons[k], false);
const L = {
  walker: [LEAN.walker, 2.9], runner: [LEAN.runner, 2.9], brute: [LEAN.brute, 2.9], spitter: [LEAN.spitter, 2.9], bomber: [LEAN.bomber, 2.9], foreman: [GEO.bossA, 2.9], tyreking: [GEO.bossB, 2.9],
  mower: [GEO.mower, 3.6], ball: [GEO.bowl, 3.5, { up: 1.75, group: 'roll' }], boombox: [GEO.boombox, 3.6], pigeon: [GEO.pigeon, 3.6, { up: 3.8, turn: -Math.PI / 2 }], gull: [GEO.gull, 5.2, { up: 3.8, turn: -Math.PI / 2 }],
  banana: [GEO.skin, 3.6], glob: [GEO.glob, 3.2, { up: 2.2 }], tyre: [GEO.tyre, 2.5, { up: 2.25, group: 'roll' }], coin: [GEO.coin, 3.6], meal: [GEO.meat, 3], toolbox: [GEO.chest, 3.1], crate: [GEO.crate, 3.1], bag: [GEO.bag, 3], chute: [GEO.chute, 3.6, { up: 3.4 }],
  nail: [icon('nail'), 2.5, { at: [0, 0.42, -0.25] }],
  ...Object.fromEntries(['coffee', 'battery', 'fuel', 'powder', 'shoes', 'vest', 'kit', 'clover'].map(k => [k, [icon(k), 3]])),
  hardhat: [merge([P(lathe([[0.62, 0], [0.6, 0.06], [0.5, 0.08], [0.47, 0.3], [0.33, 0.5], [0, 0.6]], 24), '#ffc31f'), P(cyl(0.3, 0.34, 0.05, 20), '#ffc31f', 0, 0.04, 0.4), P(box(0.1, 0.1, 0.9, 0.04), '#f59f1a', 0, 0.55, 0), P(cyl(0.15, 0.15, 0.06, 16), '#e8432f', 0, 0.3, 0.44, { rx: 1.45 })]), 2.8],
  woolhat: [merge([P(ball(0.5, 24, 14), '#e8432f', 0, 0.28, 0, { sy: 0.95 }), P(tor(0.46, 0.13, 26), '#fff6e6', 0, 0.16, 0, { rx: 1.571 }), P(tor(0.45, 0.05, 26), '#4bd5f0', 0, 0.44, 0, { rx: 1.571 }), P(blob(0.19, 2, 0.12, 12), '#fff6e6', 0, 0.84, 0)]), 2.8],
  workgloves: [merge([-1, 1].flatMap(s => [P(box(0.44, 0.5, 0.24, 0.1), '#c98a4b', s * 0.36, 0.52, 0), P(box(0.46, 0.2, 0.28, 0.06), '#2f8f8a', s * 0.36, 0.16, 0), ...[-0.15, 0, 0.15].map(x => P(cap(0.075, 0.22), '#d9a066', s * 0.36 + x, 0.86, 0)), P(cap(0.08, 0.2), '#d9a066', s * 0.08, 0.6, 0.06, { rz: s * 0.7 })])), 2.7],
  boxgloves: [merge([-1, 1].flatMap(s => [P(ball(0.34, 20, 14), '#e8432f', s * 0.38, 0.68, 0, { sy: 1.12 }), P(ball(0.16, 12, 9), '#c9331f', s * 0.13, 0.6, 0.18, { sy: 1.4 }), P(cyl(0.2, 0.24, 0.3, 16), '#fff6e6', s * 0.38, 0.2, 0), P(tor(0.23, 0.04, 16), '#ffc31f', s * 0.38, 0.32, 0, { rx: 1.571 })])), 2.7],
  raincoat: [merge([P(lathe([[0, 0], [0.5, 0], [0.48, 0.1], [0.36, 0.7], [0.27, 0.92], [0, 0.95]], 22), '#ffc62e', 0, 0, 0, { sz: 0.7 }), P(ball(0.27, 16, 12), '#f0ae17', 0, 1.0, -0.08), P(ball(0.19, 14, 10), '#2c1a33', 0, 1.0, 0.07), P(box(0.05, 0.8, 0.06), '#f59f1a', 0, 0.42, 0.29, { rx: -0.2 }), ...[0.25, 0.48, 0.7].map(y => P(ball(0.045, 8, 6), '#fff6e6', 0.09, y, 0.36 - y * 0.18)), ...[-1, 1].map(s => P(cap(0.12, 0.42), '#ffc62e', s * 0.44, 0.58, 0, { rz: s * 0.42 }))]), 2.8],
  toolbelt: [merge([P(tor(0.56, 0.1, 26), '#8a5a3a', 0, 0.55, 0, { rx: 1.571 }), P(box(0.26, 0.24, 0.12, 0.03), '#ffc31f', 0, 0.55, 0.62), ...[-1, 1].flatMap(s => [P(box(0.32, 0.4, 0.2, 0.05), '#b8703f', s * 0.42, 0.36, 0.44, { ry: s * 0.75 }), P(cyl(0.05, 0.05, 0.4, 8), s > 0 ? '#e8432f' : '#4e9bb8', s * 0.44, 0.7, 0.46)]), P(box(0.3, 0.12, 0.12, 0.03), '#cfcbd8', 0.44, 0.92, 0.46)]), 2.8],
  lunchbox: [merge([P(box(1, 0.6, 0.5, 0.08), '#4bb0c9', 0, 0.32, 0), P(box(1.02, 0.2, 0.52, 0.08), '#2f8fb0', 0, 0.66, 0), P(new T.TorusGeometry(0.2, 0.05, 8, 16, Math.PI), '#33283c', 0, 0.76, 0), ...[-0.28, 0.28].map(x => P(box(0.12, 0.18, 0.06), '#ffc31f', x, 0.56, 0.26)), P(ball(0.13, 12, 9), '#e8432f', 0, 0.28, 0.25, { sz: 0.4 }), P(cap(0.02, 0.06), '#5fbf4a', 0.02, 0.43, 0.27)]), 2.8],
  wellies: [merge([-1, 1].flatMap(s => [P(cyl(0.21, 0.19, 0.62, 18), '#3fa66a', s * 0.27, 0.55, -0.1), P(ball(0.23, 16, 11), '#3fa66a', s * 0.27, 0.2, 0.18, { sz: 1.35, sy: 0.8 }), P(cyl(0.2, 0.2, 0.24, 16), '#3fa66a', s * 0.27, 0.18, -0.1), P(box(0.42, 0.1, 0.8, 0.04), '#2c1a33', s * 0.27, 0.04, 0.08), P(tor(0.21, 0.04, 18), '#ffc31f', s * 0.27, 0.85, -0.1, { rx: 1.571 }), P(cyl(0.17, 0.17, 0.02, 16), '#1f5a3a', s * 0.27, 0.86, -0.1)])), 2.8],
  bolt: [merge([P(cyl(0.42, 0.42, 0.24, 6), '#b9b3c4', 0, 0.9, 0), P(cyl(0.2, 0.2, 0.7, 14), '#8a96a3', 0, 0.45, 0), ...[0.2, 0.34, 0.48, 0.62].map(y => P(tor(0.2, 0.035, 14), '#d5d3dd', 0, y, 0, { rx: 1.4 }))]), 2.7],
  ...Object.fromEntries([['woodkey', '#c98a4b', '#8f5a2a'], ['goldkey', '#ffc31f', '#e08a12']].map(([k, a, b]) => [k, [merge([P(tor(0.26, 0.09, 20), a, 0, 1.0, 0), P(ball(0.1, 10, 8), b, 0, 1.0, 0), P(cyl(0.08, 0.08, 0.7, 12), a, 0, 0.42, 0), P(tor(0.09, 0.04, 12), b, 0, 0.7, 0, { rx: 1.571 }), P(box(0.24, 0.1, 0.1, 0.02), a, 0.14, 0.14, 0), P(box(0.18, 0.1, 0.1, 0.02), a, 0.11, 0.32, 0)]), 2.7]])),
  robot: [merge([P(cyl(0.95, 1.02, 0.3, 20), '#33283c', 0, 0.3, 0), P(ball(0.92, 20, 12), '#4bd5f0', 0, 0.42, 0, { sy: 0.72 }), P(tor(0.93, 0.07, 22), '#ffc31f', 0, 0.45, 0, { rx: 1.571 }), ...[-1, 1].flatMap(s => [P(ball(0.24, 12, 9), '#ffffff', s * 0.3, 0.78, 0.66), P(ball(0.12, 9, 7), '#2c1a33', s * 0.28, 0.8, 0.85), P(cyl(0.3, 0.3, 0.2, 12), '#241d2c', s * 0.92, 0.3, -0.2, { rz: 1.571 })]), P(cap(0.035, 0.4), '#33283c', 0, 1.3, -0.25), P(ball(0.12, 10, 8), '#ff5a4a', 0, 1.6, -0.25)]), 1.7],
  car: [LEAN.car, 3.1], bus: [GEO.bus, 4], van: [LEAN.van, 3.7], tree: [GEO.tree, 3.5], palm: [LEAN.palm, 3.9], pine: [LEAN.pine, 3.6], balloons: [GEO.balloons, 3.3], lamp: [GEO.lamp, 3.3], bench: [GEO.bench, 3.1], umbrella: [GEO.umbrella, 3.3], snowman: [LEAN.snowman, 2.8], stall: [LEAN.stall, 3.3], hydrant: [GEO.hydrant, 3.2], planter: [LEAN.planter, 3.1], barrier: [LEAN.barrier, 3.6], bulbs: [LEAN.bulbs, 3.9], tower: [LEAN.tower, 3.4],
  ...Object.fromEntries([0, 1, 2, 3, 5].map(i => ['shop' + i, [GEO['shop' + i], 3.8]])), mark0: [GEO.shopMark0, 3.8], mark1: [GEO.shopMark1, 3.8], mark2: [GEO.shopMark2, 3.8], mark4: [GEO.shopMark4, 3.8], wheel: [LEAN.wheel, 3.8], cabin: [LEAN.cabin, 3.8],
};
// ---------- Jointed models take the place of the web ones ----------
const SCALE = { mower: 3.6, robot: 1.9, boombox: 3.6, pigeon: 3.6, gull: 5, nail: 2.5, meal: 3, banana: 3.6, tyre: 2.5, woodkey: 2.7, goldkey: 2.7, dog: 2.7, rocket: 2.6, snowball: 3.4, star: 2.7, board: 2.2, gnome: 4.4, record: 3.1, hose: 2.4, lantern: 3, stand: 3.3, fountain: 3.2, boat: 3.3, carousel: 3.2, container: 3, gazebo: 3.1, tramp: 2.75, kite: 2.9, vacuum: 3, bee: 3.2, spark: 2.8, medal: 2.8, puddle: 2.75, ticker: 2.7, yarn: 3.4, bubble: 2.8, cheese: 3.5, brolly: 3.2, steps: 2.9, hatmayor: 1, hatphones: 1, hatdetective: 1, ...Object.fromEntries(['cone', 'pan', 'party', 'lamp', 'bananas', 'propeller', 'fish', 'nightcap', 'crown', 'stars', 'disco', 'cake', 'trophy'].map(k => ['hat' + k, 1])), cat: 2.6, hedgehog: 2.9, raccoon: 2.6, tortoise: 2.7, duck: 2.8, parcel: 2.6, soda: 2.4, pot: 2.6 };
Object.assign(SCALE, { cornerisle: 1, cornergreen: 1, cornerhouse: 3.05, puff: 3, postbox: 2.5, growa: 2.3, growb: 2.3, growc: 2.3, growd: 2.3, plinth: 2.6, bigduck: 2.7, hedgie: 2.8 }); // your corner
for (const [name, { geo, joints }] of Object.entries(RIGS)) L[name] = [geo, SCALE[name] || 2.9, { joints, ...(name === 'nail' && { at: [0, 0.16, -0.24] }), ...(name === 'tyre' && { up: 2.25, group: 'roll' }), ...(name === 'snowball' && { up: 2.7, group: 'roll' }), ...(name === 'yarn' && { up: 2.2, group: 'roll' }), ...(name === 'cheese' && { up: 4, group: 'roll' }), ...((name === 'star' || name === 'rocket' || name === 'record' || name === 'bee' || name === 'spark' || name === 'medal' || name === 'bubble') && { up: 2.2 }) }];

L.workgloves = [merge([...GEO.icons.g_work.map(q => { const geo = q.geo.clone(); geo.rotateZ(0.12); geo.translate(-0.42, 0, 0); return { ...q, geo }; }), ...GEO.icons.g_work.map(q => { const geo = q.geo.clone(); geo.rotateY(Math.PI); geo.rotateZ(-0.12); geo.translate(0.42, 0, -0.1); return { ...q, geo }; })], false), 2.6];

return L;
};
const L = shapes(plain);

// ---------- The ground of each street, in studs ----------
let seed = 7; const R = (a = 1, b = 0) => { seed = (seed * 16807) % 2147483647; return b + (a - b) * (seed / 2147483647); };
const rr = (a, b) => R(b, a), C = new T.Color(), mixc = (a, b, t) => '#' + new T.Color(a).lerp(new T.Color(b), t).getHexString();
const ROAD = 20, WALK = 31, END = 176, YARD = 128;
const flat = (pts, y) => { const pos = [], nor = [], tri = []; for (const [x, z] of pts) { pos.push(x, y, z); nor.push(0, 1, 0); } for (let i = 1; i < pts.length - 1; i++) tri.push([0, i, i + 1]); return solid(pos, nor, tri); };
const rect = (x, z, w, d, y, a = 0) => { const c = Math.cos(a), s = Math.sin(a); return flat([[-1, -1], [1, -1], [1, 1], [-1, 1]].map(([p, q]) => [x + p * w / 2 * c + q * d / 2 * s, z - p * w / 2 * s + q * d / 2 * c]), y); };
const disc = (x, z, r, y, n = 12, wob = 0, sq = 1) => flat([...Array(n)].map((_, i) => { const a = i / n * 6.2832, q = r * (1 + wob * R(1, -1)); return [x + Math.cos(a) * q, z + Math.sin(a) * q * sq]; }), y);
const hoop = (x, z, r, w, y, n = 36) => { const pos = [], nor = [], tri = []; for (let i = 0; i <= n; i++) { const a = i / n * 6.2832; for (const q of [r - w / 2, r + w / 2]) { pos.push(x + Math.cos(a) * q, y, z + Math.sin(a) * q); nor.push(0, 1, 0); } if (i < n) tri.push([i * 2, i * 2 + 1, i * 2 + 2], [i * 2 + 1, i * 2 + 3, i * 2 + 2]); } return solid(pos, nor, tri); };
const starF = (x, z, r, y, n = 5, k = 0.45) => { const pos = [x, y, z], nor = [0, 1, 0], tri = []; for (let i = 0; i < n * 2; i++) { const a = i / n * Math.PI, q = i % 2 ? r * k : r; pos.push(x + Math.sin(a) * q, y, z - Math.cos(a) * q); nor.push(0, 1, 0); tri.push([0, i + 1, (i + 1) % (n * 2) + 1]); } return solid(pos, nor, tri); };
const blade = (x, z, h, a) => { const w = 0.28, c = Math.cos(a), s = Math.sin(a), l = h * 0.35; return solid([x - c * w, 0, z + s * w, x + c * w, 0, z - s * w, x + s * l, h, z + c * l], [0, 1, 0, 0, 1, 0, 0, 1, 0], [[0, 1, 2]]); }; // seen from the camera side
const LOOKS = [
  { road: '#6d5a72', line: '#ffe2a8', walk: '#e0a584', lawn: '#c9864f', tuft: ['#e0a05c', '#b8703f', '#dc9650'], bits: ['#ff9a3d', '#e8663d', '#ffc64a', '#a8503c'] },
  { road: '#4e93a0', line: '#fff3cf', walk: '#f1dcae', lawn: '#e9b96c', tuft: ['#7cc47a', '#5fae6e', '#a5d684'], bits: ['#fff6e6', '#ff9f7a', '#f6dca0', '#fff6e6'] },
  { road: '#7d83ad', line: '#ffffff', walk: '#e3e4f4', lawn: '#e2e6f8', tuft: ['#b9c4ea', '#cdd6f4', '#a9b6e2'], bits: ['#ffffff', '#f6f8ff', '#cfd8f4', '#ffffff'] },
  { road: '#4a4078', line: '#ff9fd0', walk: '#957bc0', lawn: '#5b55a0', tuft: ['#7a72c8', '#6a62b4', '#8f7fe0'], bits: ['#ff8fc0', '#7fdcf5', '#ffd766', '#c9a8ff'] },
  { road: '#4a4c92', line: '#4bf0e0', walk: '#7a78c0', lawn: '#3f8088', tuft: ['#3f8f8f', '#357a86', '#52ab9f'], bits: ['#ff5fb0', '#ffe27a', '#4bf0e0', '#ff8fd0'] },
  { road: '#5a7d8c', line: '#fff3cf', walk: '#c9a878', lawn: '#4a9ab0', tuft: ['#6cc0c4', '#3f8a9c', '#8fd8d0'], bits: ['#ffffff', '#d8f2f4', '#f6dca0', '#9adbe0'] },
  { road: '#9a8a80', line: '#fff6e6', walk: '#ecccc0', lawn: '#7fb85a', tuft: ['#9bd06e', '#66a048', '#b4dd82'], bits: ['#ff9fc8', '#ffd0e2', '#ffffff', '#ff7fb0'] },
  { road: '#5c5f6e', line: '#ffe23e', walk: '#8f93a3', lawn: '#75695e', tuft: ['#8a8a5a', '#6f7a58', '#9a946a'], bits: ['#ffe23e', '#8fd0ff', '#c9ced8', '#4a4d5a'] },
  { road: '#80606a', line: '#ffd76a', walk: '#f0e2c8', lawn: '#5a9a62', tuft: ['#78b87a', '#4a8552', '#93cc8a'], bits: ['#e8432f', '#ffd76a', '#ffffff', '#ff8a6a'] },
];
// How each street is cut. e, w: that arm of the crossing is a walking street with its own floor; plaza: a round square in the middle
const CUT = [{}, { e: 'planks', w: 'planks' }, { plaza: 44 }, { e: 'checks', w: 'checks' }, { w: 'dance' }, { e: 'planks' }, { e: 'garden', w: 'garden' }, {}, { e: 'marble', w: 'marble', plaza: 44 }];
LOOKS.forEach((c, i) => {
  const cut = CUT[i], shut = x => (x > ROAD && cut.e) || (x < -ROAD && cut.w), kerb0 = cut.plaza ? Math.sqrt(cut.plaza ** 2 - ROAD ** 2) : ROAD;
  // Road markings, repairs, covers and the painted emblem in the middle
  let m = []; const put = (g, col) => { g.computeBoundingBox(); const b = g.boundingBox, x = (b.min.x + b.max.x) / 2, z = (b.min.z + b.max.z) / 2; if (shut(x) && Math.abs(z) < ROAD + 1 || cut.plaza && Math.hypot(x, z) > 14 && Math.hypot(x, z) < cut.plaza + 3) return; m.push(P(g, col)); }, dark = mixc(c.road, '#000000', 0.16), pale = mixc(c.road, '#ffffff', 0.1);
  for (let n = 0; n < 34; n++) { const v = n % 2, a = rr(-ROAD + 3, ROAD - 3), b = rr(-END, END), g = n % 3 ? disc(v ? a : b, v ? b : a, rr(2, 5), 0.05 + n * 0.003, 9, 0.22, rr(0.5, 1)) : rect(v ? a : b, v ? b : a, rr(4, 9), rr(4, 8), 0.05 + n * 0.003, rr(-0.1, 0.1)); put(g, n % 3 === 2 ? pale : dark); }
  for (let n = 0; n < 30; n++) { let v = n % 2, x = rr(-ROAD + 2, ROAD - 2), z = rr(-END, END); for (let q = 0; q < 5; q++) { const a = rr(-0.7, 0.7), l = rr(1.2, 2.6), nx = x + Math.sin(a) * l, nz = z + Math.cos(a) * l; put(v ? rect((x + nx) / 2, (z + nz) / 2, 0.16, l, 0.165, a) : rect((z + nz) / 2, (x + nx) / 2, l, 0.16, 0.165, -a), mixc(c.road, '#000000', 0.34)); x = nx; z = nz; } }
  const em = mixc(c.road, c.line, 0.3);
  put(hoop(0, 0, 13, 0.9, 0.18, 48), em); put(hoop(0, 0, 11.6, 0.35, 0.18, 48), em);
  if (i === 0) { put(hoop(0, 0, 3.6, 1.1, 0.18), em); for (let n = 0; n < 12; n++) { const a = n / 12 * 6.2832, l = n % 2 ? 3 : 4.4, q = 5.4 + l / 2; put(rect(Math.sin(a) * q, Math.cos(a) * q, 0.9, l, 0.18, a), em); } }
  if (i === 1) { put(starF(0, 0, 10.4, 0.18, 4, 0.22), em); put(starF(0, 0, 5, 0.184, 8, 0.5), mixc(c.road, c.line, 0.45)); }
  if (i === 2) for (let n = 0; n < 6; n++) { const a = n / 6 * 6.2832; put(rect(Math.sin(a) * 5, Math.cos(a) * 5, 0.7, 10, 0.18, a), em); for (const s of [-1, 1]) put(rect(Math.sin(a) * 7.6 + Math.sin(a + s * 0.8) * 1.3, Math.cos(a) * 7.6 + Math.cos(a + s * 0.8) * 1.3, 0.6, 3, 0.183, a + s * 0.8), em); }
  if (i === 4) for (let a = -4; a < 4; a++) for (let b = -4; b < 4; b++) if (Math.hypot(a + 0.5, b + 0.5) < 4.3) put(rect(a * 2.6 + 1.3, b * 2.6 + 1.3, 2.3, 2.3, 0.18), mixc(c.road, ['#ff5fb0', '#4bf0e0', '#ffe27a', '#8a5af0'][(a + b * 3 + 40) % 4], 0.6)); // a dance floor
  if (i === 5) { put(hoop(0, -6.6, 2.2, 0.9, 0.18), em); put(rect(0, 1.6, 1.2, 12.4, 0.18), em); put(rect(0, -2.4, 7, 1.1, 0.18), em); for (const s of [-1, 1]) for (let n = 0; n < 5; n++) { const a = s * (0.2 + n * 0.27); put(rect(Math.sin(a) * 7.6, Math.cos(a) * 7.6, 2.4, 1.2, 0.184, a), em); } } // an anchor
  if (i === 6) for (const [x, z] of [[0, 0], ...[0, 1, 2, 3, 4, 5].map(n => [Math.sin(n * 1.0472) * 6.6, Math.cos(n * 1.0472) * 6.6])]) { put(starF(x, z, 3.3, 0.18, 5, 0.62), mixc(c.road, '#ff9fc8', 0.55)); put(disc(x, z, 1, 0.19), mixc(c.road, '#ffe27a', 0.6)); }
  if (i === 7) { put(flat([[2.5, -10], [-5.5, 1.5], [-0.8, 1.5], [-3, 10], [5.8, -2.4], [1.2, -2.4]].reverse(), 0.18), mixc(c.road, c.line, 0.55)); }
  if (i === 8) { put(starF(0, 0, 9.6, 0.18, 5), mixc(c.road, c.line, 0.5)); put(starF(0, 0, 6, 0.186, 5), mixc(c.road, '#e8432f', 0.45)); }
  if (i === 3) put(starF(0, 0, 10.6, 0.18), em);
  for (let q = -END; q < END; q += 10) if (Math.abs(q) > WALK + 5) { put(rect(0, q, 0.7, 5, 0.2), c.line); put(rect(q, 0, 5, 0.7, 0.2), c.line); }
  for (const s of [-1, 1]) {
    for (let q = -ROAD + 2.4; q < ROAD - 1; q += 4.4) { put(rect(q, s * 25.5, 2.5, 7.4, 0.2), c.line); put(rect(s * 25.5, q, 7.4, 2.5, 0.2), c.line); }
    for (const v of [0, 1]) for (const e of [-1, 1]) { const len = END - 33, mid = e * (33 + len / 2), a = s * (ROAD - 1.6); put(v ? rect(a, mid, 0.35, len, 0.2) : rect(mid, a, len, 0.35, 0.2), mixc(c.road, c.line, 0.55)); }
  }
  for (const [x, z] of [[12, -45], [-9, 62], [58, 8], [-70, -11], [-46, 10], [9, 92]]) { put(disc(x, z, 2.3, 0.2, 18), dark); put(hoop(x, z, 1.9, 0.3, 0.23, 18), mixc(c.road, '#ffffff', 0.3)); for (let q = -1; q <= 1; q++) put(rect(x, z + q * 0.8, 2.4, 0.26, 0.23), mixc(c.road, '#000000', 0.42)); }
  const lay = (g, col) => m.push(P(g, col)), mid = mixc(c.walk, c.lawn, 0.35);
  for (const [s, kind] of [[1, cut.e], [-1, cut.w]]) if (kind) {
    const x0 = cut.plaza || ROAD, mx = s * (x0 + END) / 2, base = kind === 'garden' ? c.lawn : kind === 'planks' ? mixc('#8a5a3a', c.walk, 0.25) : kind === 'dance' ? mixc(c.road, '#000000', 0.25) : mixc(c.walk, '#5a3a4a', 0.32);
    lay(rect(mx, 0, END - x0, ROAD * 2, 0.08), base);
    if (kind === 'planks') for (let x = x0 + 1.4, n = 0; x < END; x += 2.7, n++) for (const h of [-1, 1]) lay(rect(s * x, h * 10 + (n % 2 ? 2 : -2), 2.45, h > 0 === (n % 2 > 0) ? 15.8 : 23.8, 0.14), mixc(mixc('#d9a066', c.walk, 0.3), n % 3 ? '#fff6e6' : '#8a5a3a', rr(0.02, 0.2)));
    if (kind === 'checks') for (let x = 0; x0 + x * 8 < END; x++) for (let z = 0; z < 5; z++) lay(rect(s * (x0 + 4 + x * 8), -16 + z * 8, 7.7, 7.7, 0.14), (x + z) % 2 ? mixc(c.walk, '#ff8fc0', 0.45) : mixc(c.walk, '#fff6e6', 0.55));
    if (kind === 'dance') for (let x = 0; x0 + x * 6.6 < END; x++) for (let z = 0; z < 6; z++) lay(rect(s * (x0 + 3.4 + x * 6.6), -16.5 + z * 6.6, 6, 6, 0.14), mixc(c.road, ['#ff5fb0', '#4bf0e0', '#ffe27a', '#8a5af0'][(x * 3 + z * 5 + (x * z) % 3) % 4], 0.42));
    if (kind === 'marble') for (let x = 0; x0 + x * 10 < END; x++) for (let z = 0; z < 4; z++) { lay(rect(s * (x0 + 5 + x * 10), -15 + z * 10, 9.6, 9.6, 0.13), mixc(c.walk, '#ffffff', 0.35 + (x + z) % 2 * 0.3)); if ((x + z) % 2) lay(rect(s * (x0 + 5 + x * 10), -15 + z * 10, 4, 4, 0.15, 0.7854), mixc(c.walk, '#e8432f', 0.42)); }
    if (kind === 'garden') { for (let n = 0; n < 16; n++) lay(disc(s * rr(x0 + 8, YARD), rr(-15, 15), rr(3, 7), 0.09 + n * 0.002, 11, 0.16, 0.7), n % 2 ? mixc(c.lawn, '#ffffff', 0.12) : mixc(c.lawn, '#2a4a2a', 0.1)); for (let x = x0 + 2; x < END; x += 3.1) for (const h of [-1, 1]) lay(disc(s * x, Math.sin(x * 0.07) * 7 + h * 1.7, rr(1.35, 1.8), 0.17, 9, 0.12, 0.9), mixc(c.walk, '#ffffff', rr(0, 0.25))); for (let n = 0; n < 60; n++) { const x = s * rr(x0 + 3, YARD), z = rr(12, 19) * (n % 2 ? 1 : -1); for (let q = 0; q < 4; q++) lay(blade(x + rr(-0.6, 0.6), z + rr(-0.6, 0.6), rr(0.8, 1.8), rr(0, 6.28)), c.tuft[q % 3]); lay(starF(x, z, 0.7, 0.3, 5, 0.6), c.bits[n % 4]); } }
    if (!cut.plaza) { const g = box(1.1, 0.5, ROAD * 2, 0.12); g.translate(s * (ROAD + 0.55), 0, 0); lay(g, mixc(c.walk, '#ffffff', 0.35)); }
  }
  if (cut.plaza) { // rings of stone
    const step = 5; for (let r = 14; r < cut.plaza - 1; r += step) { const n = Math.round(r * 6.2832 / 6); for (let q = 0; q < n; q++) { const a = (q + (r % 2) * 0.5) / n * 6.2832, b = a + 6.2832 / n - 0.25 / r, r1 = r + step - 0.25, pt = (t, u) => [Math.sin(t) * u, Math.cos(t) * u]; lay(flat([pt(a, r), pt(a, r1), pt((a + b) / 2, r1 * 1.002), pt(b, r1), pt(b, r)], 0.21), mixc(mixc(c.walk, r === 24 || r === 39 ? c.line : '#ffffff', r === 24 || r === 39 ? 0.55 : rr(0.05, 0.3)), '#6a5a7a', rr(0, 0.1))); } }
    m.unshift(P(hoop(0, 0, (14 + cut.plaza) / 2, cut.plaza - 14, 0.19, 60), mixc(c.walk, '#5a3a4a', 0.3)));
  }
  L['road' + (i + 1)] = [merge(m, false), 1];
  // One corner: kerb, paving stones, grass or sand or snow, and things lying about. It is turned to make all four
  for (let half = 0; half < 2; half++) {
    m = []; const lip = mixc(c.walk, '#ffffff', 0.35), gap = mixc(c.walk, '#5a3a4a', 0.32);
    if (!half) {
      for (const v of [0, 1]) { const len = END - kerb0, g = box(1.1, 0.5, len, 0.12); if (v) g.rotateY(Math.PI / 2); g.translate(v ? kerb0 + len / 2 : ROAD + 0.55, 0, v ? ROAD + 0.55 : kerb0 + len / 2); m.push(P(g, lip)); }
      const w = WALK - ROAD - 1.1; m.push(P(rect(ROAD + 1.1 + w / 2, (ROAD + END) / 2 + 0.55, w, END - ROAD - 1.1, 0.08), gap), P(rect((WALK + END) / 2, ROAD + 1.1 + w / 2, END - WALK, w, 0.08), gap));
      const s = w / 3; for (let a = 0; a < 3; a++) for (let b = 0; b * s < END - ROAD - 1.1; b++) { const u = ROAD + 1.1 + s * (a + 0.5), q = ROAD + 1.1 + s * (b + 0.5); m.push(P(rect(u, q, s - 0.22, s - 0.22, 0.14), mixc(mixc(c.walk, '#ffffff', rr(0, 0.16)), '#8a5a6a', rr(0, 0.12)))); if (b > 2) m.push(P(rect(q, u, s - 0.22, s - 0.22, 0.14), mixc(mixc(c.walk, '#ffffff', rr(0, 0.16)), '#8a5a6a', rr(0, 0.12)))); }
      const e = mixc(c.lawn, '#2c1a33', 0.25); m.push(P(rect(WALK + 0.3, (WALK + END) / 2, 0.6, END - WALK, 0.1), e), P(rect((WALK + END) / 2, WALK + 0.3, END - WALK, 0.6, 0.1), e));
    } else {
      for (let n = 0; n < 46; n++) m.push(P(disc(rr(WALK + 6, YARD - 4), rr(WALK + 6, YARD - 4), rr(3, 9), 0.06 + n * 0.002, 11, 0.16, rr(0.55, 1)), n % 2 ? mixc(c.lawn, '#ffffff', 0.1) : mixc(c.lawn, '#4a2a4a', 0.09)));
      for (let n = 0; n < 24; n++) m.push(P(disc(WALK + 3 + n * 4, WALK + 26 + Math.sin(n * 0.7) * 3, rr(1.4, 1.9), 0.17, 9, 0.12, 0.8), mixc(c.walk, '#ffffff', rr(0, 0.2))));
      for (let n = 0; n < 120; n++) { const x = rr(WALK + 2, YARD - 3), z = rr(WALK + 2, YARD - 3); for (let q = 0; q < 4; q++) m.push(P(blade(x + rr(-0.6, 0.6), z + rr(-0.6, 0.6), rr(0.7, 1.7), rr(0, 6.28)), c.tuft[q % 3])); }
      for (let n = 0; n < 26; n++) { const x = rr(WALK + 4, YARD - 6), z = rr(WALK + 4, YARD - 6), r = rr(1.5, 4); for (let q = 0; q < 7; q++) { const a = rr(0, 6.28), d = Math.sqrt(R()) * r; m.push(P(i === 2 ? disc(x + Math.cos(a) * d, z + Math.sin(a) * d, rr(0.7, 2), 0.2 + q * 0.004, 9, 0.1, 0.6) : rect(x + Math.cos(a) * d, z + Math.sin(a) * d, 0.7, 0.45, 0.2 + q * 0.004, rr(0, 3)), c.bits[q % 4])); } }
      for (let n = 0; n < 9; n++) { const g = blob(rr(0.7, 1.5), n, 0.12, 9); m.push(P(g, mixc(c.walk, '#6a5a70', 0.35), rr(WALK + 3, YARD - 8), 0.25, rr(WALK + 3, YARD - 8), { sy: 0.65 })); }
    }
    L[(half ? 'yard' : 'pave') + (i + 1)] = [merge(m, false), 1];
  }
});

// ---------- Finer versions ----------
const LIMIT = {}, limit = (n, names) => names.split(' ').forEach(k => { LIMIT[k] = n; }); // triangles; the rest gets 1500
limit(1000, 'coin crate star glob meal parcel bee spark medal soda pot record goldkey woodkey coffee battery fuel powder shoes vest kit hardhat lunchbox toolbelt workgloves toolbox cabin telescope board');
limit(1200, 'bag chute lamp hydrant bench barrier bulbs rocket ball lantern hose');
limit(2600, 'yarn mark0 mark1 mark2 mark4 kite growd'); limit(5600, 'van boat'); limit(4600, 'bus mark2'); limit(3600, 'nail wheel gazebo fountain tramp palm'); limit(2800, 'stand stall snowman container umbrella balloons pond'); limit(4000, 'robot'); limit(5900, 'carousel'); limit(2960, 'tower cheese'); limit(5400, 'shop0 shop1 shop2 shop3 shop5');
const finer = [1.35, 1, 0.85, 0.72, 0.6, 0.5, 0.42, 0.34, 0.26].map(q => shapes(studio(q)));
for (const name of Object.keys(L)) if (!ROUGH.test(name) && !/^(road|pave|yard|cornerisle|cornergreen)/.test(name)) L[name] = finer.map(f => f[name]).find(f => f[0].index.count / 3 <= (LIMIT[name] || 1500)) || L[name];

// ---------- Writing ----------
fs.writeFileSync(path.join(__dirname, 'people.json'), JSON.stringify(plain.PEOPLE)); // for tools/blender_people.py
let total = 0, tris = 0; const heavy = [];
for (const [name, [geo, scale, o = {}]] of Object.entries(L)) {
  const g = clean(geo); if (o.at) g.translate(-o.at[0], -o.at[1], -o.at[2]); if (o.turn) g.rotateY(o.turn);
  const A = g.attributes, I = g.index ? g.index.array : [...Array(A.position.count).keys()], groups = new Map();
  for (let t = 0; t < I.length; t += 3) {
    const q = I[t], k = A.aSwing ? [A.aSwing.getX(q), A.aSwing.getY(q), A.aSwing.getZ(q)] : [0, 0, 0], key = k.map(v => v.toFixed(2)).join();
    if (!groups.has(key)) groups.set(key, { k, idx: [] }); groups.get(key).idx.push(I[t], I[t + 1], I[t + 2]);
  }
  const rows = [], names = Object.keys(o.joints || {}); let mine = 0;
  if (o.joints && groups.size !== names.length) throw Error(name + ': a joint has no parts');
  const order = [...groups.values()]; if (o.joints) order.sort((a, b) => a.k[0] - b.k[0]);
  for (let { k, idx } of order) {
    const map = new Map(), V = [], F = [], pal = new Map(), at = i => {
      const c = new T.Color(A.color.getX(i), A.color.getY(i), A.color.getZ(i)).convertLinearToSRGB(), rgb = [c.r, c.g, c.b].map(v => Math.max(0, Math.min(255, Math.round(v * 255 / 3) * 3)));
      const v = [A.position.getX(i) * scale, A.position.getY(i) * scale + (o.up || 0), A.position.getZ(i) * scale], n = [A.normal.getX(i), A.normal.getY(i), A.normal.getZ(i)].map(q => Math.max(-127, Math.min(127, Math.round(q * 126))));
      const key = [...v.map(q => q.toFixed(3)), ...n.map(q => Math.round(q / 5)), ...rgb].join(); if (!map.has(key)) { map.set(key, V.length); const ck = rgb.join(); if (!pal.has(ck)) pal.set(ck, pal.size); V.push({ v, n, c: pal.get(ck) }); } return map.get(key);
    };
    for (let t = 0; t < idx.length; t += 3) { const f = [at(idx[t]), at(idx[t + 1]), at(idx[t + 2])]; if (f[0] !== f[1] && f[1] !== f[2] && f[0] !== f[2]) F.push(f); }
    if (!F.length) continue; if (V.length > 60000 || F.length > 19500) throw Error(name + ' is too big');
    const lo = [0, 1, 2].map(a => Math.min(...V.map(q => q.v[a]))), hi = [0, 1, 2].map(a => Math.max(...V.map(q => q.v[a]))), mid = lo.map((v, a) => (v + hi[a]) / 2), half = Math.max(...lo.map((v, a) => (hi[a] - v) / 2), 0.001);
    const b = Buffer.alloc(6 + pal.size * 3 + V.length * 11 + F.length * 6); let p = 0; const u16 = v => { b.writeUInt16LE(v, p); p += 2; };
    u16(V.length); u16(F.length); u16(pal.size); for (const c of pal.keys()) for (const v of c.split(',')) b[p++] = +v;
    for (const q of V) { for (let a = 0; a < 3; a++) { b.writeInt16LE(Math.round((q.v[a] - mid[a]) / half * 32000), p); p += 2; } for (let a = 0; a < 3; a++) b.writeInt8(q.n[a], p++); u16(q.c); }
    for (const f of F) for (const v of f) u16(v);
    tris += F.length; mine += F.length; const f3 = v => +v.toFixed(3);
    let rig = ''; if (o.joints) { const j = names[k[0]], [up, piv] = o.joints[j], at = o.at || [0, 0, 0]; rig = ` joint = "${j}", up = ${up ? `"${up}"` : 'nil'}, pivot = { ${piv.map((v, a) => f3((v - at[a]) * scale)).join(', ')} },`; }
    rows.push(`\t{ roll = ${o.group === 'roll'}, x = ${f3(mid[0])}, y = ${f3(mid[1])}, z = ${f3(mid[2])}, half = ${half.toFixed(5)},${rig} data = "${b.toString('base64')}" },`);
  }
  if (o.joints) heavy.push(name + ' ' + mine); const text = `-- Made by tools/export-models.js. Do not edit by hand.\nreturn {\n${rows.join('\n')}\n}\n`; total += text.length; if (text.length > 190000) console.log('big', name, text.length); fs.writeFileSync(path.join(out, name + '.luau'), text);
}
if (process.env.SHOW) console.log(Object.entries(L).filter(([k]) => !ROUGH.test(k)).map(([k, [g]]) => k + ' ' + g.index.count / 3 + (finer.findIndex(f => f[k]?.[0] === g) + 1 || '-').toString().padStart(3, '/')).join('  '));
console.log(Object.keys(L).length + ' models, ' + tris + ' triangles, ' + Math.round(total / 1024) + ' KB');
console.log('jointed: ' + heavy.join(', '));
