{
const $ = id => document.getElementById(id);
const { PI, sin, cos, hypot, atan2, min, max, abs, floor, random, round, ceil, sqrt } = Math, TAU = PI * 2;
const rnd = (a, b) => a + random() * (b - a), pick = a => a[floor(random() * a.length)], clamp = (v, a, b) => max(a, min(b, v));
const mmss = t => `${floor(t / 60)}:${String(floor(t % 60)).padStart(2, '0')}`;
const calm = matchMedia('(prefers-reduced-motion:reduce)').matches;

// ---------- Saved progress ----------
const SAVE = 'horde-street-v1';
const meta = { coins: 0, level: 0, sel: 0, best: [0, 0, 0, 0, 0], stars: Array(LEVELS).fill(0), crowns: Array(LEVELS).fill(0), dark: false, combos: {}, hats: {}, hat: null, set: { music: true, shake: true, nums: true, buzz: true, fast: false, left: false }, shop: {}, mastery: {}, ability: { dash: 1 }, start: 'nail', equip: ['dash', null], old: false, hero: 'pip', pet: null, pets: {}, tips: {}, missions: [], lastMission: null, daily: { day: '', run: 0 }, sound: true };
Object.assign(meta, { log: { kills: 0, bosses: 0, elite: 0, gold: 0, barrel: 0, evolve: 0, ability: 0, rescue: 0, dare: 0, over: 0, merge: 0, rush: 0, clean: 0, streak: 0, time: 0, coins: 0, dmg: {}, foes: {} }, trophies: {}, heroXp: {}, perks: {} });
Object.assign(meta, { bag: Object.fromEntries(Object.keys(ITEMS).map(k => [k, [0, 0, 0, 0, 0]])), worn: {}, boxes: 0 });
const OLD = ['nail', 'saw', 'fire', 'bolt', 'rocket', 'bowl', 'boom', 'drone'];
const lockOf = k => { for (const l in UNLOCKS) if (UNLOCKS[l] === k) return +l; return 0; }; // level number to clear, 0 if always yours
function has(k) { return meta.level >= lockOf(k) || (meta.old && OLD.includes(k)); }
const totalStars = () => meta.stars.reduce((s, m) => s + (m & 1) + (m >> 1 & 1) + (m >> 2 & 1), 0);
function darkOpen() { return (meta.stars[LEVELS - 1] & 1) > 0; } // nightmare mode follows level 50
const crowns = () => meta.crowns.reduce((a, b) => a + b, 0);
function hatOpen(k) { const h = HATS[k]; return h.level ? darkOpen() : !!meta.hats[k]; }
function petOpen(k) { return meta.level >= PETS[k].level; }
function heroOpen(k) { return totalStars() >= HEROES[k].stars; }
try {
  const s = JSON.parse(localStorage.getItem(SAVE)) || {};
  meta.coins = max(0, floor(+s.coins || 0)); meta.sound = s.sound !== false;
  if ('open' in s && !('level' in s)) { meta.old = true; meta.level = (clamp(+s.open || 1, 1, 3) - 1) * 10; } // saves from the three-chapter version
  else { meta.old = s.old === true; meta.level = clamp(floor(+s.level || 0), 0, LEVELS - 1); }
  meta.sel = clamp(floor(+(s.sel ?? meta.level) || 0), 0, meta.level);
  meta.best = meta.best.map((_, i) => +s.best?.[i] || 0); meta.stars = meta.stars.map((_, i) => (+s.stars?.[i] || 0) & 7);
  meta.crowns = meta.crowns.map((_, i) => s.crowns?.[i] ? 1 : 0); meta.dark = s.dark === true && darkOpen();
  for (const k in COMBOS) if (s.combos?.[k]) meta.combos[k] = 1; for (const k in HATS) if (s.hats?.[k]) meta.hats[k] = 1;
  for (const k in meta.set) if (typeof s.set?.[k] === 'boolean') meta.set[k] = s.set[k];
  if (HEROES[s.hero] && heroOpen(s.hero)) meta.hero = s.hero; if (s.tips && typeof s.tips === 'object') for (const k of Object.keys(s.tips).slice(0, 120)) meta.tips[k] = 1;
  if (Array.isArray(s.missions)) meta.missions = s.missions.filter(m => m && MISSIONS[m.k] && m.need > 0).slice(0, 3).map(m => ({ k: m.k, n: clamp(+m.n || 0, 0, +m.need), need: +m.need }));
  for (const k in PETS) meta.pets[k] = clamp(floor(+s.pets?.[k] || 1), 1, 5); if (PETS[s.pet] && petOpen(s.pet)) meta.pet = s.pet; else if (s.pet === undefined) meta.pet = Object.keys(PETS).filter(petOpen).pop() || null;
  if (typeof s.daily?.day === 'string') meta.daily = { day: s.daily.day, run: floor(+s.daily.run || 0) };
  if (HATS[s.hat] && hatOpen(s.hat)) meta.hat = s.hat;
  for (const k in WEAPONS) meta.mastery[k] = clamp(floor(+s.mastery?.[k] || 0), 0, MASTERY);
  for (const k in ABILITIES) meta.ability[k] = clamp(floor(+s.ability?.[k] || 1), 1, 5);
  if (has(s.start) && WEAPONS[s.start]) meta.start = s.start;
  if (Array.isArray(s.equip)) meta.equip = [0, 1].map(i => ABILITIES[s.equip[i]] && has(s.equip[i]) ? s.equip[i] : null); if (!meta.equip[0]) meta.equip[0] = 'dash';
  for (const k in SHOP) meta.shop[k] = clamp(floor(+s.shop?.[k] || 0), 0, SHOP[k].max);
  loadLog(s);
} catch { /* first visit, or storage is off */ }
if (!meta.perks.pip) loadLog({});
const save = () => { try { localStorage.setItem(SAVE, JSON.stringify(meta)); } catch { /* storage is off */ } };
const owned = k => meta.shop[k] || 0;
Sound.set(meta.sound);

// ---------- Renderer ----------
const renderer = new THREE.WebGLRenderer({ canvas: $('gl'), antialias: true, powerPreference: 'high-performance' });
renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFShadowMap;
const scene = new THREE.Scene(), camera = new THREE.PerspectiveCamera(40, 1, .5, 220);
const hemi = new THREE.HemisphereLight('#fff', '#a07a8c', 1.7), sun = new THREE.DirectionalLight('#fff', 2.6);
sun.castShadow = true; sun.shadow.mapSize.set(2048, 2048); sun.shadow.bias = -.0006; sun.shadow.normalBias = .055;
const torch = new THREE.PointLight('#ffd9a0', 0, 17, 1.1); torch.visible = false;
scene.add(hemi, sun, sun.target, torch);
scene.fog = new THREE.Fog('#fff', 40, 90);
const over = $('over'), g2 = over.getContext('2d');
let W = 1, H = 1, dpr = min(devicePixelRatio || 1, 2), view = { w: 10, top: 14, bot: 9, far: 18 }, camOff = [0, 20, 13];

const lit = new THREE.MeshLambertMaterial({ vertexColors: true });
lit.onBeforeCompile = s => {
  s.vertexShader = s.vertexShader
    .replace('#include <common>', '#include <common>\nattribute vec3 aSwing; attribute vec2 iAnim;')
    .replace('#include <color_vertex>', '#include <color_vertex>\nvColor = mix(vColor, vec3(2.2), iAnim.y);')
    .replace('#include <begin_vertex>', `vec3 transformed = position;
      float sw = sin(iAnim.x) * aSwing.x; float sc = cos(sw), ss = sin(sw);
      vec2 q = transformed.yz - aSwing.yz; transformed.yz = aSwing.yz + vec2(q.x * sc - q.y * ss, q.x * ss + q.y * sc);`);
  // A soft edge light and a gentle shine, so round things look round
  s.fragmentShader = s.fragmentShader.replace('#include <opaque_fragment>', `
    vec3 eye = normalize(vViewPosition); float edge = 1. - max(0., dot(normal, eye));
    outgoingLight += (diffuseColor.rgb * .5 + .05) * edge * edge * edge;
    #if NUM_DIR_LIGHTS > 0
      float shine = max(0., dot(normal, normalize(eye + directionalLights[0].direction))); shine *= shine; shine *= shine; shine *= shine; shine *= shine; shine *= shine;
      outgoingLight += directionalLights[0].color * shine * .055;
    #endif
    #include <opaque_fragment>`);
};
const flat = new THREE.ShaderMaterial({
  transparent: true, depthWrite: false, side: THREE.DoubleSide,
  vertexShader: `attribute vec2 iAnim; varying vec3 c; varying float a; void main(){ c = instanceColor; a = iAnim.x; gl_Position = projectionMatrix * viewMatrix * modelMatrix * instanceMatrix * vec4(position, 1.); }`,
  fragmentShader: `varying vec3 c; varying float a; void main(){ gl_FragColor = vec4(c, a); #include <colorspace_fragment>\n }`.replace('#include', '\n#include'),
});

// One Batch draws every copy of one model with a single draw call. It is refilled each frame.
class Batch {
  constructor(geo, cap, { fx = false, shadow = !fx, lean = null } = {}) {
    this.cap = cap; this.n = 0; geo = geo.clone();
    this.anim = new THREE.InstancedBufferAttribute(new Float32Array(cap * 2), 2);
    geo.setAttribute('iAnim', this.anim);
    const m = this.mesh = new THREE.InstancedMesh(geo, fx ? flat : lit, cap);
    m.instanceColor = new THREE.InstancedBufferAttribute(new Float32Array(cap * 3).fill(1), 3);
    for (const a of [m.instanceMatrix, m.instanceColor, this.anim]) a.setUsage(THREE.DynamicDrawUsage);
    m.frustumCulled = false; m.castShadow = shadow; m.receiveShadow = !fx; if (fx) m.renderOrder = 2;
    scene.add(m);
    if (!lean) return;
    // The light twin casts the shadow, and stands in for the full model in a huge crowd or on a slow phone
    lean = lean.clone(); lean.setAttribute('iAnim', this.anim); this.full = geo; this.lean = lean;
    if (!shadow) return; m.castShadow = false;
    const t = this.twin = new THREE.InstancedMesh(lean, lit, cap); t.instanceMatrix = m.instanceMatrix; t.instanceColor = m.instanceColor; t.castShadow = true; t.frustumCulled = false; t.count = 0;
    t.onBeforeShadow = () => { t.count = m.count; }; t.onAfterShadow = () => { t.count = 0; }; scene.add(t);
  }
  tail(i, c, a, b) {
    const C = this.mesh.instanceColor.array, A = this.anim.array;
    C[i * 3] = c ? c.r : 1; C[i * 3 + 1] = c ? c.g : 1; C[i * 3 + 2] = c ? c.b : 1; A[i * 2] = a; A[i * 2 + 1] = b;
  }
  add(x, y, z, ry = 0, s = 1, { rx = 0, a = 0, b = 0, c = null, sy = s, sz = s } = {}) {
    if (this.n >= this.cap) return; const i = this.n++, m = this.mesh.instanceMatrix.array, o = i * 16;
    const Y = sin(ry), Z = cos(ry), X = sin(rx), K = cos(rx);
    m[o] = Z * s; m[o + 1] = 0; m[o + 2] = -Y * s; m[o + 3] = 0;
    m[o + 4] = Y * X * sy; m[o + 5] = K * sy; m[o + 6] = Z * X * sy; m[o + 7] = 0;
    m[o + 8] = Y * K * sz; m[o + 9] = -X * sz; m[o + 10] = Z * K * sz; m[o + 11] = 0;
    m[o + 12] = x; m[o + 13] = y; m[o + 14] = z; m[o + 15] = 1;
    this.tail(i, c, a, b);
  }
  line(x, y, z, x2, y2, z2, w, c, a) {
    const dx = x2 - x, dy = y2 - y, dz = z2 - z, L = hypot(dx, dy, dz) || 1, h = hypot(dx, dz) || .001;
    this.add((x + x2) / 2, (y + y2) / 2, (z + z2) / 2, atan2(dx, dz), w, { rx: -atan2(dy, h), sz: L, c, a });
  }
  flush() {
    const m = this.mesh, n = m.count = this.n; m.visible = n > 0; if (this.twin) this.twin.visible = n > 0;
    if (this.lean) m.geometry = plain || (packed && CROWD.has(this.k)) ? this.lean : this.full;
    if (n) for (const [a, k] of [[m.instanceMatrix, 16], [m.instanceColor, 3], [this.anim, 2]]) { a.clearUpdateRanges(); a.addUpdateRange(0, n * k); a.needsUpdate = true; }
    this.n = 0;
  }
}
const B = {};
let plain = false, packed = false; const CROWD = new Set(['walker', 'runner', 'hound', 'spitter', 'brute', 'bomber', 'splitter', 'guard', 'leaper', 'drummer', 'digger', 'thrower']);
for (const [k, n] of Object.entries({ bag: 5, chute: 5, dare: 1, leaper: 160, drummer: 90, digger: 120, thrower: 120, tyre: 8, jam: 24, pip: 1, chef: 1, zip: 1, chief: 1, nova: 1, box: 1, palm: 200, umbrella: 90, pine: 200, snowman: 90, tyres: 90, scrap: 200, container: 90, balloons: 200, stall: 90, barrel: 20, truck: 2, bus: 1, van: 1, ...Object.fromEntries(Object.keys(HATS).map(k => ['hat_' + k, 1])), dog: 1, cat: 1, turtle: 1, owl: 1, chick: 1, shop0: 40, shop1: 40, shop2: 40, shop3: 40, shop4: 40, shop5: 40, boost: 40, spring: 40, walker: 340, runner: 340, hound: 340, spitter: 120, brute: 120, bossA: 1, bossB: 1, bossC: 1, bossD: 1, bossE: 1, bomber: 200, splitter: 160, guard: 160, star: 2, parcel: 12, mower: 8, pole: 6, trolley: 20, pigeon: 16, gull: 8, hook: 14, skin: 60, lens: 8, snowball: 16, boombox: 6, sofa: 6, fridge: 6, piano: 6, lights: 1, castle: 1, blanket: 1, basket: 1, drain: 1, decoy: 1, car: 90, tree: 200, lamp: 120, bench: 90, hydrant: 60, planter: 90, barrier: 60, tower: 40, crate: 20, chest: 10, meat: 30, magnet: 10, bomb: 10, coin: 80, nail: 300, saw: 10, bowl: 24, glob: 160, bit: 520 }))
  B[k] = new Batch(GEO[k === 'decoy' ? 'pip' : k], n, { lean: LEAN[k === 'decoy' ? 'pip' : k], shadow: !['skin', 'hook', 'pigeon', 'gull', 'drain', 'blanket', 'nail', 'bit', 'glob', 'coin'].includes(k) });
const disc = new THREE.CircleGeometry(1, 28).rotateX(-PI / 2), ring = new THREE.RingGeometry(.86, 1, 40).rotateX(-PI / 2);
B.disc = new Batch(disc, 200, { fx: true }); B.ring = new Batch(ring, 80, { fx: true });
B.beam = new Batch(new THREE.BoxGeometry(1, 1, 1), 260, { fx: true }); B.orb = new Batch(new THREE.SphereGeometry(1, 14, 10), 60, { fx: true });
B.flame = new Batch(new THREE.ConeGeometry(.5, 1, 6).translate(0, .5, 0), 260, { fx: true });
for (const [k, n] of Object.entries({ wreck: 4, link: 60, pop: 40, gnome: 12, pot: 50 })) B[k] = new Batch(GEO[k], n, { shadow: k === 'wreck' || k === 'gnome' });
B.duck = new Batch(GEO.hat_duck, 9, { shadow: true }); B.spark = new Batch(new THREE.OctahedronGeometry(1), 420, { fx: true });
// Street dressing. `glow` is a soft additive pool of light: every lamp, burst and landmark shares this one draw call.
for (const [k, n] of Object.entries({ shopMark0: 6, shopMark1: 6, shopMark2: 6, shopMark3: 6, shopMark4: 6, jib: 6, wheel: 6, cabin: 48, bulbs: 24, bird: 60 })) B[k] = new Batch(GEO[k], n, { lean: LEAN[k], shadow: !['cabin', 'bulbs'].includes(k) });
for (const k in B) B[k].k = k;
B.glow = new Batch(new THREE.PlaneGeometry(2, 2).rotateX(-PI / 2), 90, { fx: true });
B.glow.mesh.material = new THREE.ShaderMaterial({
  transparent: true, depthWrite: false, blending: THREE.AdditiveBlending,
  vertexShader: `attribute vec2 iAnim; varying vec3 c; varying vec2 q; varying float a; void main(){ c = instanceColor; a = iAnim.x; q = position.xz; gl_Position = projectionMatrix * viewMatrix * modelMatrix * instanceMatrix * vec4(position, 1.); }`,
  fragmentShader: `varying vec3 c; varying vec2 q; varying float a; void main(){ float f = max(0., 1. - length(q)); gl_FragColor = vec4(c, a * f * f * (3. - 2. * f)); \n#include <colorspace_fragment>\n }`,
});
const col = Object.fromEntries(Object.entries({ white: '#fff', red: '#ff3b2f', orange: '#ff8a1f', yellow: '#ffd23e', blue: '#4bd5f0', deep: '#1f7bea', green: '#8ed04f', acid: '#c5e02c', violet: '#a98bff', goo: '#4c7a2c', mad: '#ff8f80', pink: '#ff6d92', ink: '#2c1a33', plum: '#8a35d6', ice: '#6fc4ff', g1: '#35c6e8', g2: '#7be04b', g3: '#ffb51f' }).map(([k, v]) => [k, new THREE.Color(v)]));
col.dirt = new THREE.Color('#8a5f3c'); col.soil = new THREE.Color('#6b4630'); col.jam = new THREE.Color('#c2255c');
const paint = ['#e35d4a', '#f3c14b', '#4e9bb8', '#f4ede4', '#7d6aa8', '#63ab86'].map(c => new THREE.Color(c));
const tints = ['#ffffff', '#ffe3d2', '#d9ecff', '#f3ffd8'].map(c => new THREE.Color(c));

// ---------- Street ----------
const TILE = 48, HALF = 6.5, WALK = 10;
let ground, world = 0, air = [], leaf = col.green, props = new Map();
const canvasTex = (w, h, draw) => { const c = document.createElement('canvas'); c.width = w; c.height = h; draw(c.getContext('2d')); const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; return t; };
function setChapter(i) {
  const c = CHAPTERS[i]; world = i; air = STREETS[i].air.map(q => new THREE.Color(q)); props.clear(); leaf = new THREE.Color(c.leaf);
  Sound.street(i, false);
  scene.background?.dispose?.(); scene.background = canvasTex(4, 256, g => { const l = g.createLinearGradient(0, 0, 0, 256); l.addColorStop(0, c.sky[0]); l.addColorStop(.62, c.sky[1]); g.fillStyle = l; g.fillRect(0, 0, 4, 256); });
  scene.fog.color.set(c.fog); sun.color.set(c.sun);
  setMood(i);
  const res = meta.set.fast ? 1024 : 1536, tex = canvasTex(res, res, g => {
    g.scale(res / 1024, res / 1024);
    const k = 1024 / TILE, o = 512, fill = (col, r) => { g.fillStyle = col; g.fillRect(o - r * k, 0, r * 2 * k, 1024); g.fillRect(0, o - r * k, 1024, r * 2 * k); };
    g.fillStyle = c.lawn; g.fillRect(0, 0, 1024, 1024);
    for (let n = 0; n < 900; n++) { g.fillStyle = n % 2 ? '#ffffff14' : '#00000010'; const s = rnd(4, 26); g.beginPath(); g.ellipse(random() * 1024, random() * 1024, s, s * .5, 0, 0, TAU); g.fill(); }
    fill(c.slab, WALK); fill(c.walk, WALK - .35);
    g.strokeStyle = c.slab; g.lineWidth = 2; g.beginPath();
    for (let p = 0; p <= 1024; p += 1024 / 24) for (const s of [-1, 1]) { const a = o + s * HALF * k, b = o + s * WALK * k; if (abs(p - o) > HALF * k) { g.moveTo(a, p); g.lineTo(b, p); g.moveTo(p, a); g.lineTo(p, b); } }
    g.stroke();
    fill('#0000002e', HALF + .25); fill(c.road, HALF);
    for (let n = 0; n < 700; n++) { g.fillStyle = n % 2 ? '#ffffff0d' : '#0000000f'; const along = random() * 1024, ac = o + rnd(-HALF, HALF) * k; g.fillRect(n % 4 < 2 ? ac : along, n % 4 < 2 ? along : ac, rnd(2, 12), rnd(2, 12)); }
    g.fillStyle = c.line;
    for (let p = 0; p < 1024; p += 1024 / 12) if (abs(p + 21 - o) > (WALK + 2) * k) { g.fillRect(o - 3, p, 6, 46); g.fillRect(p, o - 3, 46, 6); }
    for (let q = -HALF + .7; q < HALF - .5; q += 1.5) for (const s of [-1, 1]) { const e = o + s * (HALF + 1.7) * k - 1.1 * k; g.fillRect(o + q * k, e, .8 * k, 2.2 * k); g.fillRect(e, o + q * k, 2.2 * k, .8 * k); }
    paintStreet(g, i, c, k);
  });
  tex.wrapS = tex.wrapT = THREE.RepeatWrapping; tex.repeat.set(5, 5); tex.offset.set(.0, .0); tex.anisotropy = 8;
  if (ground) { ground.material.map.dispose(); ground.material.map = tex; }
  else { ground = new THREE.Mesh(new THREE.PlaneGeometry(TILE * 5, TILE * 5).rotateX(-PI / 2), new THREE.MeshLambertMaterial({ map: tex })); ground.receiveShadow = true; scene.add(ground); }
}
let mood = MOODS[0];
const glowCol = {}; // colours of the current street, made once per street
function setMood(i) {
  mood = MOODS[i]; hemi.color.set(mood.sky); hemi.groundColor.set(mood.low);
  for (const k of ['lamp', 'bird', 'dust', 'steps']) glowCol[k] = new THREE.Color(mood[k] || '#fff');
  for (const q of puffs) q.t = 9; for (const q of prints) q.t = 9; for (const q of scorch) q.t = 99;
}
// Painted detail on the ground of one tile. `k` is pixels per metre; shapes stay inside the tile so it repeats cleanly.
function paintStreet(g, i, c, k) {
  const o = 512, R = HALF * k, Wk = WALK * k, dot = (x, y, r, f, sy = 1) => { g.fillStyle = f; g.beginPath(); g.ellipse(x, y, r, r * sy, 0, 0, TAU); g.fill(); };
  const lawn = m => [(random() < .5 ? rnd(m, o - Wk - m) : rnd(o + Wk + m, 1024 - m)), (random() < .5 ? rnd(m, o - Wk - m) : rnd(o + Wk + m, 1024 - m))];
  const onRoad = f => { for (let n = 0; n < 2; n++) { g.save(); if (n) { g.translate(o, o); g.rotate(PI / 2); g.translate(-o, -o); } f(n); g.restore(); } }; // the same strip down each road
  const each = f => { for (const a of [0, 1]) for (const b of [0, 1]) { g.save(); g.translate(a ? 1024 : 0, b ? 1024 : 0); g.scale(a ? -1 : 1, b ? -1 : 1); f(o - R, o - Wk, a + b * 2); g.restore(); } }; // four corners, mirrored
  // Tyre marks, cracks, covers and drains
  onRoad(() => {
    g.lineCap = 'round';
    for (const [x, y, l] of [[o - 3.6 * k, 40, 250], [o + 3.2 * k, 690, 260]]) for (const w of [0, 1.5 * k]) { g.strokeStyle = '#00000016'; g.lineWidth = 5; g.beginPath(); g.moveTo(x + w, y); g.bezierCurveTo(x + w, y + l * .4, x + w + 26, y + l * .6, x + w + 18, y + l); g.stroke(); }
    g.strokeStyle = '#00000024'; g.lineWidth = 1.2;
    for (let n = 0; n < 7; n++) { let x = o + rnd(-R + 20, R - 20), y = rnd(30, 960); g.beginPath(); g.moveTo(x, y); for (let q = 0; q < 5; q++) g.lineTo(x += rnd(-13, 13), y += rnd(4, 12)); g.stroke(); }
    for (const [x, y] of [[o + 62, 190], [o - 70, 850]]) { dot(x, y, 13, '#00000038'); dot(x, y, 11, '#ffffff1c'); g.strokeStyle = '#00000040'; g.lineWidth = 1.5; for (let q = -6; q <= 6; q += 4) { g.beginPath(); g.moveTo(x - 7, y + q); g.lineTo(x + 7, y + q); g.stroke(); } }
    for (const y of [150, 860]) for (const s of [-1, 1]) { g.fillStyle = '#00000050'; g.fillRect(o + s * (R - 8) - 5, y, 10, 26); g.fillStyle = '#ffffff20'; for (let q = 3; q < 26; q += 5) g.fillRect(o + s * (R - 8) - 4, y + q, 8, 1.5); }
  });
  // Scuffs over the painted lines, so they look walked on
  g.fillStyle = c.road; g.globalAlpha = .5;
  for (let n = 0; n < 420; n++) { const a = rnd(-R, R), b = (random() < .5 ? -1 : 1) * (R + rnd(.5, 2.9) * k), s = rnd(.8, 2.6); if (abs(b) < R + 12) continue; n % 2 ? g.fillRect(o + a, o + b, s * 2, s) : g.fillRect(o + b, o + a, s, s * 2); }
  g.globalAlpha = 1;
  // Kerb: a light lip with a soft shadow on the road side
  each((r, w) => { g.strokeStyle = '#ffffff70'; g.lineWidth = 3; g.beginPath(); g.moveTo(r - 1, 0); g.lineTo(r - 1, r - 1); g.lineTo(0, r - 1); g.stroke(); g.strokeStyle = '#00000026'; g.lineWidth = 7; g.beginPath(); g.moveTo(r + 5, 0); g.lineTo(r + 5, r + 5); g.lineTo(0, r + 5); g.stroke(); });
  if (i === 0) { // fallen leaves and mown bands
    each((r, w) => { for (let q = 0; q < w; q += 34) { g.fillStyle = '#ffcf8a18'; g.fillRect(q, 0, 17, w - 6); } });
    for (let n = 0; n < 34; n++) { const [x, y] = lawn(30), m = rnd(10, 26); for (let q = 0; q < 16; q++) { g.fillStyle = ['#ff9a3dcc', '#e8663dcc', '#ffc64acc', '#a8503ccc'][q % 4]; const a = random() * TAU, d = sqrt(random()) * m; g.fillRect(x + cos(a) * d, y + sin(a) * d * .7, 4, 3); } }
    each((r, w) => { for (let n = 0; n < 40; n++) { g.fillStyle = n % 2 ? '#ff9a3dbb' : '#d9583cbb'; g.fillRect(r + rnd(-6, 16), rnd(0, r), 4, 3); } }); // blown against the kerb
  }
  if (i === 1) { // boardwalk planks, rippled sand and beach towels
    each((r, w) => {
      g.fillStyle = '#d9a86c'; g.fillRect(w + 7, 0, r - w - 10, r - 3); g.fillRect(0, w + 7, r - 3, r - w - 10);
      for (let q = 0; q < r; q += 11) { const f = ['#e6bb80', '#dcae72', '#eec791'][floor(random() * 3)]; g.fillStyle = f; if (q < w) { g.fillRect(w + 7, q, r - w - 10, 9.6); g.fillRect(q, w + 7, 9.6, r - w - 10); } else g.fillRect(w + 7, q, r - w - 10, 9.6); }
      g.strokeStyle = '#fff3cf55'; g.lineWidth = 2; for (let n = 0; n < 24; n++) { const x = rnd(12, w - 70), y = rnd(12, w - 16); g.beginPath(); g.moveTo(x, y); g.quadraticCurveTo(x + 14, y - 7, x + 28, y); g.quadraticCurveTo(x + 42, y + 7, x + 56, y); g.stroke(); }
      for (let n = 0; n < 14; n++) dot(r + rnd(0, 14), rnd(20, r - 20), rnd(6, 14), '#efcf961c', 2.6);
    });
    for (let n = 0; n < 9; n++) { const [x, y] = lawn(50), f = ['#e8432f', '#2f8fb0', '#ff8fb0'][n % 3]; g.save(); g.translate(x, y); g.rotate(rnd(-.6, .6)); g.fillStyle = '#fff6e6'; g.fillRect(-14, -24, 28, 48); g.fillStyle = f; for (let q = -20; q < 22; q += 14) g.fillRect(-14, q, 28, 7); g.restore(); }
    for (let n = 0; n < 60; n++) { const [x, y] = lawn(12); dot(x, y, rnd(1.5, 3), n % 2 ? '#fff6e6' : '#ff9f7a'); }
  }
  if (i === 2) { // drifts at the kerb, sledge tracks and trails of footprints
    each((r, w) => { for (let n = 0; n < 34; n++) dot(r + rnd(-5, 9), rnd(0, r), rnd(7, 19), n % 3 ? '#f6f8ffd0' : '#cfd8f4b0', 1.25); for (let n = 0; n < 30; n++) dot(rnd(0, r), r + rnd(-5, 9), rnd(7, 19), '#f6f8ffc8', .7); });
    for (let n = 0; n < 60; n++) { const [x, y] = lawn(34), s = rnd(12, 32); dot(x, y + 4, s, '#b7c1e650', .5); dot(x, y, s, '#ffffff', .5); }
    each((r, w) => { let x = rnd(30, 80), y = rnd(40, w - 60), a = rnd(.1, .8); for (let n = 0; n < 30 && x < w - 12 && y < w - 12 && y > 12; n++) { a += rnd(-.18, .18); x += cos(a) * 11; y += sin(a) * 11; const s = n % 2 ? 4 : -4; dot(x - sin(a) * s, y + cos(a) * s, 3.2, '#97a3d3', .8); }
      g.strokeStyle = '#aab4dc'; g.lineWidth = 2.4; const y0 = rnd(60, w - 60); for (const s of [0, 11]) { g.beginPath(); g.moveTo(20, y0 + s); g.bezierCurveTo(w * .4, y0 - 60 + s, w * .6, y0 + 60 + s, w - 16, y0 + s); g.stroke(); } });
  }
  if (i === 3) { // hazard kerbs, rust, patched steel plates
    each((r, w) => { for (let q = 0; q < r - 60; q += 26) { g.fillStyle = '#ffc43e'; g.fillRect(r - 7, q, 7, 13); g.fillRect(q, r - 7, 13, 7); g.fillStyle = '#33283c'; g.fillRect(r - 7, q + 13, 7, 13); g.fillRect(q + 13, r - 7, 13, 7); } });
    for (let n = 0; n < 40; n++) { const [x, y] = lawn(40), s = rnd(10, 38); dot(x, y, s, n % 3 ? '#c4694430' : '#3b222c28', .6); }
    for (let n = 0; n < 14; n++) { const [x, y] = lawn(50), w = rnd(34, 62), h = rnd(26, 46); g.save(); g.translate(x, y); g.rotate(rnd(-.4, .4)); g.fillStyle = '#00000030'; g.fillRect(-w / 2 + 3, -h / 2 + 3, w, h); g.fillStyle = n % 2 ? '#8b6a68' : '#a06a50'; g.fillRect(-w / 2, -h / 2, w, h); g.fillStyle = '#ffffff22'; for (let q = -w / 2 + 5; q < w / 2 - 3; q += 8) g.fillRect(q, -h / 2 + 4, 2, h - 8); for (const a of [-1, 1]) for (const b of [-1, 1]) dot(a * (w / 2 - 4), b * (h / 2 - 4), 2, '#33283c'); g.restore(); }
    onRoad(() => { for (let n = 0; n < 6; n++) { const x = o + rnd(-R + 30, R - 30), y = rnd(40, 980); dot(x, y, rnd(10, 24), '#1d142238', .7); dot(x + 4, y - 2, rnd(4, 9), '#b98fd028', .7); } });
  }
  if (i === 4) { // chequered fairground, stars and ticket stubs
    each((r, w) => { const s = w / 8; for (let a = 0; a < 8; a++) for (let b = 0; b < 8; b++) if ((a + b) % 2) { g.fillStyle = '#8f7fe02e'; g.fillRect(a * s, b * s, s, s); } });
    for (let n = 0; n < 260; n++) { const x = random() * 1016, y = random() * 1016; g.fillStyle = ['#ff8fc0', '#7fdcf5', '#ffd766', '#c9a8ff'][n % 4] + 'b0'; g.fillRect(x, y, n % 3 ? 4 : 2.5, n % 3 ? 2.5 : 4); }
    for (let n = 0; n < 12; n++) { const [x, y] = lawn(30); star(g, x, y, rnd(9, 17), n % 2 ? '#ffd76670' : '#ff9fd070'); }
    for (let q = 70; q < 330; q += 86) for (const s of [q, 1024 - q]) for (const a of [-1, 1]) { star(g, o + a * 4 * k, s, 15, '#ffd76640'); star(g, s, o + a * 4 * k, 15, '#ffd76640'); }
  }
  emblem(g, i, o, k);
}
const star = (g, x, y, r, f, n = 5, q = .45) => { g.fillStyle = f; g.beginPath(); for (let i = 0; i < n * 2; i++) { const a = i / n * PI - PI / 2, d = i % 2 ? r * q : r; g.lineTo(x + cos(a) * d, y + sin(a) * d); } g.fill(); };
function emblem(g, i, o, k) { // faded paint in the middle of the crossing
  const f = ['#ffcf8a38', '#e9fbf540', '#ffffff50', '#ffc43e38', '#ff9fd048'][i], hoop = (r, w) => { g.strokeStyle = f; g.lineWidth = w; g.beginPath(); g.arc(o, o, r * k, 0, TAU); g.stroke(); };
  hoop(4.2, 7); hoop(3.75, 2.5);
  if (i === 0) { hoop(1.2, 9); for (let n = 0; n < 12; n++) { const a = n / 12 * TAU, L = n % 2 ? 2.7 : 3.2; g.beginPath(); g.moveTo(o + cos(a) * 1.8 * k, o + sin(a) * 1.8 * k); g.lineTo(o + cos(a) * L * k, o + sin(a) * L * k); g.stroke(); } }
  if (i === 1) { star(g, o, o, 3.4 * k, f, 4, .22); star(g, o, o, 1.7 * k, f, 8, .5); }
  if (i === 2) { g.strokeStyle = f; g.lineWidth = 6; for (let n = 0; n < 6; n++) { const a = n / 6 * TAU, p = (r, b) => [o + cos(a + b) * r * k, o + sin(a + b) * r * k]; g.beginPath(); g.moveTo(o, o); g.lineTo(...p(3.2, 0)); g.moveTo(...p(2.8, .3)); g.lineTo(...p(2, 0)); g.lineTo(...p(2.8, -.3)); g.stroke(); } }
  if (i === 3) { hoop(1.9, 24); for (let n = 0; n < 8; n++) { g.save(); g.translate(o, o); g.rotate(n / 8 * TAU); g.fillStyle = f; g.fillRect(-9, -3.1 * k, 18, 16); g.restore(); } }
  if (i === 4) star(g, o, o, 3.3 * k, f);
}
// About one tile in three swaps a corner shop for the street's landmark. It keeps a shop's footprint, so walls work as before.
const mix = (i, j) => ((i * 92837111 ^ j * 689287499 ^ 40503) >>> 7) % 997;
function landmark(t, i, j, cx, cz) {
  const h = mix(i, j); if (h % 3) return; const a = h % 2 ? 1 : -1, b = h % 5 < 2 ? 1 : -1, x = cx + a * 17.6, z = cz + b * 17.4;
  const n = t.list.findIndex(p => p.k.startsWith('shop') && (p.x > cx) === (a > 0) && (p.z > cz) === (b > 0)); if (n >= 0) { t.list.splice(n, 1); t.rects.splice(n, 1); }
  t.list.push({ k: 'shopMark' + world, x, z, ry: 0, c: null, s: 1, mark: true }); t.rects.push([x, z, 2.9, 2.6]);
}
function flock(i, j, cx, cz, t) { // birds pecking on the pavements until someone comes close
  const out = []; for (let n = 0; n < 2; n++) {
    const h = mix(i * 3 + n, j * 5 - n), a = h % 2 ? 1 : -1, b = h % 4 < 2 ? 1 : -1, x = cx + a * (8.4 + h % 3 * .5), z = cz + b * (10.5 + h % 9);
    for (let q = 0; q < 4 + h % 3; q++) out.push({ x: x + sin(q * 2.4) * (.4 + q * .22), z: z + cos(q * 2.4) * (.4 + q * .25), dir: q * 1.9 + h, t: 0, v: 3.4 + q * .4 });
  }
  return out;
}
// Extra touches for single props. Returns true when it has drawn the prop itself.
const TALL = { tree: 1.5, pine: 1.4, palm: 1.7, balloons: 1.1, container: 1.9, umbrella: 1.5 }, alarmCol = new THREE.Color('#ffb020');
let frameDt = 0;
function dressProp(p, cx, cz) {
  if (p.k === 'lamp') { if (!G || state === 'menu' || G.tw.night) return false; const x = p.x + cos(p.ry) * .8, z = p.z - sin(p.ry) * .8, k = mood.glow; B.glow.add(x, .045, z, 0, 3.6, { c: glowCol.lamp, a: k }); B.glow.add(x, 3.2, z, 0, .8, { c: glowCol.lamp, a: min(1, k * 1.7) }); return false; }
  if (p.k === 'car' && p.alarm > 0) { // rocks on its springs with the lights flashing
    p.alarm -= frameDt; const on = calm || p.alarm * 2.5 % 1 < .5, s = sin(p.ry), c = cos(p.ry);
    if (on) for (let i = 0; i < 4; i++) { const u = i & 1 ? .75 : -.75, v = i & 2 ? 2.1 : -2.1; B.glow.add(p.x + c * u + s * v, .85, p.z - s * u + c * v, 0, .95, { c: alarmCol, a: .95 }); }
    B.car.add(p.x, 0, p.z, p.ry, p.s, { c: p.c, rx: calm ? 0 : sin(p.alarm * 22) * .035 * min(1, p.alarm), b: on ? .1 : 0 }); return true;
  }
  const w = TALL[p.k]; if (!w || !G) return false; // treetops duck out of the way when the hero is behind them
  const back = p.z - cz, hide = abs(p.x - cx) < w && back > .1 && back < 2.7; if (!hide && !(p.cut > .01)) return false;
  p.cut = (p.cut || 0) + ((hide ? 1 : 0) - (p.cut || 0)) * (calm ? 1 : .2); B[p.k].add(p.x, 0, p.z, p.ry, p.s, { c: p.c, sy: p.s * (1 - p.cut * .72) }); return true;
}
// Small pools that are reused, so running and explosions never allocate
const pool = (n, t) => Array.from({ length: n }, () => ({ x: 0, z: 0, r: 1, t, a: 0 }));
const puffs = pool(26, 9), prints = pool(40, 9), scorch = pool(12, 99), shine = { k: '', t: 9, x: 0, z: 0 };
let puffN = 0, printN = 0, scorchN = 0, stepAt = 0;
const puff = (x, z, r) => { const q = puffs[puffN++ % puffs.length]; q.x = x; q.z = z; q.r = r; q.t = 0; };
function burst(k) { shine.k = k; shine.t = 0; shine.x = G.p.x; shine.z = G.p.z; if (k !== 'level') { bits(G.p.x, .8, G.p.z, k === 'evo' ? col.violet : col.yellow, 14, 6, 1.1); bits(G.p.x, .8, G.p.z, col.white, 8, 7); } }
function blastJuice(x, z, r) {
  if (!seen({ x, z }, 3)) return;
  const q = scorch[scorchN++ % scorch.length]; q.x = x; q.z = z; q.r = r * .62; q.t = 0; bits(x, .4, z, col.yellow, 5, r * 3.2, .8);
  if (!meta.set.fast) for (let i = 0; i < 4; i++) { const a = i * 1.57 + x; puff(x + cos(a) * r * .45, z + sin(a) * r * .45, 1.5); }
  const T = tileAt(x, z); for (const p of T.list) if (p.k === 'car' && hypot(p.x - x, p.z - z) < r + 2.4) p.alarm = 3.2;
  for (const b of T.birds) if (!b.t && hypot(b.x - x, b.z - z) < r + 5) b.t = .001;
}
function drawLife(dt, p, T) {
  frameDt = dt; const N = G.tw.night, fast = meta.set.fast, i0 = round(p.x / TILE), j0 = round(p.z / TILE), moving = hypot(p.vx, p.vz) > 2 && !p.jump && !G.over;
  for (let i = i0 - 1; i <= i0 + 1; i++) for (let j = j0 - 1; j <= j0 + 1; j++) {
    const X = i * TILE, Z = j * TILE; if (abs(X - p.x) > view.w + 28 || Z - p.z < -view.top - 28 || Z - p.z > view.bot + 28) continue; const t = tileProps(i, j);
    for (const m of t.list) if (m.mark && abs(m.x - p.x) < view.w + 7 && m.z - p.z > -view.top - 6 && m.z - p.z < view.bot + 7) drawMark(m, T, fast);
    if (fast) continue;
    if (mood.bulbs && abs(X - p.x) < view.w + 9) for (const s of [-1, 1]) { const b = N ? 0 : .2 + .1 * sin(T * 3 + s); if (seen({ x: p.x, z: Z + s * 7.6 }, 5)) B.bulbs.add(X, 0, Z + s * 7.6, 0, 1, { b }); B.bulbs.add(X + s * 7.6, 0, Z, PI / 2, 1, { b }); }
    for (const b of t.birds) {
      if (b.t > 0) { b.t += dt; if (b.t > 24 && !seen(b, 6)) b.t = 0; if (b.t > 4) continue; }
      else { const dx = b.x - p.x, dz = b.z - p.z; if (dx * dx + dz * dz < 17) { b.t = .001; b.dir = atan2(dx, dz) + sin(b.v * 9) * .5; } }
      if (!seen(b, 5)) continue; const u = b.t, d = u * b.v * (1 + u * .5), s = 1.15 * min(1, (4 - u) * 2);
      if (u > 0) B.bird.add(b.x + sin(b.dir) * d, u * 2.6 + u * u * .5, b.z + cos(b.dir) * d, b.dir - PI / 2, s, { a: u * 26, c: glowCol.bird });
      else B.bird.add(b.x, 0, b.z, b.dir, s, { sz: .55, c: glowCol.bird, rx: 0, sy: s * (1 - .22 * max(0, sin(T * 5 + b.v * 7))) });
    }
  }
  // Running kicks up dust, and leaves prints where the ground is soft
  if (moving && dt && T - stepAt > .17 || T < stepAt) {
    stepAt = T; const s = printN % 2 ? .17 : -.17, x = p.x + cos(p.dir) * s, z = p.z - sin(p.dir) * s; if (!fast) puff(x - sin(p.dir) * .35, z - cos(p.dir) * .35, p.boost > 0 ? .7 : .36);
    const q = prints[printN++ % prints.length]; q.x = x; q.z = z; q.a = p.dir; q.t = mood.steps && !(p.ride > 0) ? 0 : 9;
  }
  for (const q of prints) if (q.t < 6) { q.t += dt; B.disc.add(q.x, .024, q.z, q.a, .17, { sz: .27, c: glowCol.steps, a: .75 * min(1, (6 - q.t) / 2) }); }
  for (const q of puffs) if (q.t < .55) { q.t += dt; const u = q.t / .55; B.disc.add(q.x, .1 + u * .5, q.z, 0, q.r * (.45 + u), { c: glowCol.dust, a: .42 * (1 - u) }); }
  let lit = 0; for (const q of scorch) if (q.t < .4) lit++; const share = min(1, 1.5 / (lit || 1)), warm = min(1, 2.5 / (G.fires.length || 1)); // many bursts share the light, so the hero never washes out
  for (const q of scorch) if (q.t < 7) { q.t += dt; B.disc.add(q.x, .021, q.z, 0, q.r, { c: col.ink, a: .3 * min(1, (7 - q.t) / 2) }); B.disc.add(q.x, .023, q.z, 0, q.r * .55, { c: col.ink, a: .25 * min(1, (7 - q.t) / 2) }); if (q.t < .4) B.glow.add(q.x, .6, q.z, 0, q.r * 2.7, { c: col.orange, a: .7 * share * (1 - q.t / .4) }); }
  for (const i of G.items) if (i.k === 'chest' && seen(i, 2)) { B.glow.add(i.x, .06, i.z, 0, 2.6 + .3 * sin(T * 4), { c: col.yellow, a: .6 }); B.beam.add(i.x, 2.6, i.z, T, .5, { sy: 5.2, c: col.yellow, a: .16 }); }
  if (shine.t < 1.1) { // level up, chest and evolution
    shine.t += dt; const u = min(1, shine.t / 1.1), k = shine.k, big = k === 'evo' ? 1.9 : k === 'chest' ? 1.35 : 1, c = k === 'evo' ? col.violet : k === 'chest' ? col.yellow : col.blue, e = 1 - (1 - u) ** 3, f = 1 - u;
    B.glow.add(p.x, .08, p.z, 0, 4.2 * big * (.5 + e * .5), { c, a: .85 * f }); B.ring.add(p.x, .1, p.z, 0, 3.4 * big * e, { c, a: .9 * f }); B.ring.add(p.x, .11, p.z, 0, 2.2 * big * e, { c: col.white, a: .8 * f });
    if (k !== 'level') B.beam.add(p.x, 4, p.z, 0, .9 * f * big, { sy: 8, c, a: .28 * f });
    for (let i = 0; i < 8; i++) { const a = i * .785 + u * 2.4, r = .9 * big * (.6 + u * .5); B.beam.add(p.x + sin(a) * r, .3 + e * 2.6 * (1 + i % 3 * .25), p.z + cos(a) * r, a, .09, { sy: .55 * f + .05, c: i % 2 ? col.white : c, a: f }); }
  }
  if (N && !fast) for (const f of G.fires) if (seen(f, 2)) B.glow.add(f.x, .07, f.z, 0, f.r * 2, { c: col.orange, a: .5 * warm });
}
function drawMark(m, T, fast) { // the moving parts and lights of a landmark
  const { x, z } = m, t = calm ? 0 : T, up = 1 - (m.cut || 0) * .93;
  if (world === 0) { for (let i = 0; i < 16; i++) { const a = i * .785, u = (t * .9 + i * .37) % 1, r = .3 + u * (i % 2 ? 1.75 : .85), h = (i % 2 ? 1.95 : 2.75) + u * 1.6 - u * u * (i % 2 ? 3 : 2.4); B.bit.add(x + sin(a) * r, h * up, z + cos(a) * r, a, .8, { c: i % 3 ? col.blue : col.white, b: .25 }); } B.ring.add(x, .61 * up, z, 0, 1.3 + (t * .5 % 1) * .85, { c: col.white, a: .5 * (1 - t * .5 % 1) }); }
  if (world === 1) { const a = t * .7; B.glow.add(x, 6.3 * up, z, 0, 1.7, { c: glowCol.lamp, a: .8 }); if (up > .9) for (const s of [0, PI]) { const X = x + sin(a + s) * 7, Z = z + cos(a + s) * 7; B.beam.line(x + sin(a + s) * .7, 6.2, z + cos(a + s) * .7, X, 4.6, Z, .5, glowCol.lamp, .17); B.glow.add(X, .06, Z, 0, 2.6, { c: glowCol.lamp, a: .3 }); } }
  if (world === 2 && !fast) for (let i = 0; i < 5; i++) { const a = i * 1.257; B.glow.add(x + sin(a) * 2.45, .5, z + cos(a) * 2.45, 0, .9, { c: i % 2 ? col.yellow : col.pink, a: .35 + .35 * sin(t * 3 + i * 2) }); }
  if (world === 3) { const a = sin(t * .22) * 1.5 + x; B.jib.add(x, 5.9 * up, z, a, 1, { sy: up }); if (sin(t * 4) > 0) B.glow.add(x, 7.3 * up, z, 0, 1.2, { c: col.red, a: .9 }); }
  if (world === 4) {
    const a = t * .35; B.wheel.add(x, 4 * up, z, PI / 2, 1, { rx: a, b: .16 + .08 * sin(t * 5), sy: up, sz: up }); if (up > .6) for (let i = 0; i < 8; i++) { const q = i * .785 + a; B.cabin.add(x + cos(q) * 2.85, 4 + sin(q) * 2.85, z, 0, .95, { c: paint[i % 6] }); }
    B.glow.add(x, .07, z + 1.5, 0, 6, { c: col.pink, a: .5 });
  }
}
// Furniture for one 48 m tile, the same every time you come back to it.
function tileProps(i, j) {
  const key = i + ',' + j; let t = props.get(key); if (t) return t;
  if (props.size > 200) props.clear();
  let seed = (i * 73856093 ^ j * 19349663 ^ 9176) >>> 0; const r = () => ((seed = (seed * 1664525 + 1013904223) >>> 0) >>> 8) / 16777216;
  const S = STREETS[world]; t = { list: [], solid: [], pads: [], rects: [] }; const cx = i * TILE, cz = j * TILE;
  const put = (k, x, z, ry, rad, c, s = 1) => {
    if (t.rects.some(q => abs(cx + x - q[0]) < q[2] + 1 && cz + z - q[1] > -q[3] - 1 && cz + z - q[1] < q[3] + 1.8)) return; // keep shop fronts clear
    const look = S.swap[k] || k; if (look !== k) c = look === 'container' ? paint[floor(r() * 6)] : null;
    t.list.push({ k: look, x: cx + x, z: cz + z, ry, c, s });
    if (look === 'container') { for (const q of [-1, 0, 1]) t.solid.push([cx + x + cos(ry) * q, cz + z - sin(ry) * q, .85]); return; }
    if (k === 'car' || k === 'planter') for (const q of k === 'car' ? [-1.1, 0, 1.1] : [-.7, .7]) t.solid.push(k === 'car' ? [cx + x + sin(ry) * q, cz + z + cos(ry) * q, 1] : [cx + x + cos(ry) * q, cz + z - sin(ry) * q, .6]);
    else if (rad) t.solid.push([cx + x, cz + z, rad]);
  };
  for (const s of [-1, 1]) for (const p of [-20, -14, 14, 20]) {
    if (r() < .42) put('car', s * (HALF - 1.4) + (r() - .5) * .5, p + r() * 2 - 1, (s > 0 ? 0 : PI) + (r() - .5) * .35, 0, paint[floor(r() * 6)]);
    if (r() < .32) put('car', p + r() * 2 - 1, s * (HALF - 1.4), PI / 2 + (r() - .5) * .5, 0, paint[floor(r() * 6)]);
  }
  for (const a of [-1, 1]) for (const b of [-1, 1]) if (r() < .78) {
    const x = cx + a * (16.8 + r() * 2.6), z = cz + b * (16.6 + r() * 2.6); t.list.push({ k: 'shop' + S.shops[floor(r() * 3)], x, z, ry: 0, c: null, s: 1 }); t.rects.push([x, z, 3.55, 2.6]);
  }
  landmark(t, i, j, cx, cz);
  for (const a of [-1, 1]) for (const b of [-1, 1]) {
    put('lamp', a * 7.6, b * 7.6, a > 0 ? PI : 0, .2);
    if (r() < .5) put('hydrant', a * 7.3, b * (12 + r() * 6), 0, .3);
    if (r() < .6) put('bench', a * 9.4, b * (14 + r() * 7), a > 0 ? -PI / 2 : PI / 2, .7);
    if (r() < .5) put('planter', a * (14 + r() * 6), b * 9.2, 0, 0, leaf);
    for (let n = 0; n < 5; n++) if (r() < .72) put('tree', a * (12 + r() * 11), b * (12 + r() * 11), r() * 6, .42, leaf, .8 + r() * .5);
  }
  if (r() < .5) put('barrier', (r() - .5) * 5, (r() < .5 ? -1 : 1) * (15 + r() * 6), (r() - .5) * .8, .9);
  if (S.pad) for (let n = 0; n < 4; n++) { // pads sit on the road, clear of the first few steps
    const along = (r() < .5 ? -1 : 1) * (6 + r() * 16), across = (r() - .5) * 6, x = cx + (n % 2 ? along : across), z = cz + (n % 2 ? across : along);
    if (t.solid.every(s => hypot(s[0] - x, s[1] - z) > s[2] + S.r * .7)) t.pads.push({ x, z, k: S.pad, r: S.r, wait: 0, ry: n % 2 ? PI / 2 : 0 });
  }
  t.birds = flock(i, j, cx, cz, t);
  props.set(key, t); return t;
}
const tileAt = (x, z) => tileProps(round(x / TILE), round(z / TILE));
function collide(o, r, onlyWalls) { // returns the wall it bumped into, if any
  const T = tileAt(o.x, o.z); let wall = null;
  if (!onlyWalls) for (const s of T.solid) { const q = r + s[2], dx = o.x - s[0]; if (dx > q || dx < -q) continue; const dz = o.z - s[1], d = dx * dx + dz * dz; if (d < q * q && d > 1e-6) { const l = sqrt(d); o.x = s[0] + dx / l * q; o.z = s[1] + dz / l * q; } }
  for (const w of T.rects) {
    const dx = o.x - w[0], dz = o.z - w[1], hx = w[2] + r, hz = w[3] + r; if (dx >= hx || dx <= -hx || dz >= hz || dz <= -hz) continue;
    if (hx - abs(dx) < hz - abs(dz)) { o.x = w[0] + (dx < 0 ? -hx : hx); wall = 'x'; } else { o.z = w[1] + (dz < 0 ? -hz : hz); wall = 'z'; } o.wallAt = w;
  }
  return wall;
}

// ---------- Game state ----------
let state = 'menu', G = null, menuT = 0, shake = 0;
let kit = { pet: meta.pet, hero: meta.hero, start: meta.start, equip: [...meta.equip] };
const heroMax = () => 100 * (1 + owned('hp') * .1) * (HEROES[kit.hero].hp || 1) * heroHp() * (1 + wearing().reduce((n, w) => n + (ITEMS[w[0]].add === 'hp' ? bonusOf(w) : 0), 0));
function newRun(lv) {
  G = {
    t: 0, lv, chapter: lv ? lv.w : meta.world, done: 0, count: 0, elites: 0, nextElite: lv?.goal === 'hunt' ? 16 : 42, nextHorde: 68, ab: {}, cds: [0, 0], marks: [], corpses: [], streak: 0, streakT: 0, nextStreak: 75, truckT: rnd(28, 45), friends: [], lost: null, helpT: 14, goldT: rnd(48, 62), splats: [], pet: null, barrelT: 5, slowmo: 0, gotStar: false, ev: 0, kills: 0, coins: 0, lvl: 1, xp: 0, pending: 0, life: owned('life'),
    p: { x: 0, z: 0, vx: 0, vz: 0, dir: 0, walk: 0, hp: heroMax(), hurt: 0, safe: 0 }, inv: { [kit.start]: 1 }, evo: {}, pas: {}, w: {},
    foes: [], shots: [], globs: [], bags: null, bagWait: 0, items: [], fires: [], fx: [], bits: [], txt: [], spawn: 0, crateT: 9, boss: null, arena: null, slow: 0, dealt: {}, clock: 0, over: false, ending: 0,
  };
  if (lv) { const L = lv.L; G.p.x = ((L * 5) % 9 - 4) * TILE; G.p.z = ((L * 7) % 11 - 5) * TILE + (L % 3 === 1 ? TILE / 2 : 0); collide(G.p, .5); } // a different corner of town each level
  Object.assign(G, { rush: false, rushN: 0, rushT: 6, dare: null, dareT: 20, prizes: 0, hits: 0, cleared: false, nextOver: 0, overN: 0 });
  if (lv?.goal === 'race') Object.assign(G, { left: 18, flag: null, legs: 0, heading: random() * TAU });
  if (lv?.goal === 'defend') { const v = { x: G.p.x + 4, z: G.p.z, hp: 1, max: 1, hurt: 0 }; for (let n = 0; n < 6; n++) collide(v, 2.3); v.hp = v.max = 1500 * lv.dmgx * (1 + lv.w * .62) * (lv.dark ? 1.5 : 1); G.van = v; }
  head.fill(-1); // empty grid until the first step
  G.tw = (lv && TWISTS[lv.twist]) || {}; G.st = stats();
}
function stats() {
  G.com = {}; for (const k in COMBOS) if (G.inv[COMBOS[k].a] && G.inv[COMBOS[k].b]) G.com[k] = true;
  const s = { atk: (1 + owned('atk') * .06) * (1 + crowns() * .01), haste: 0, dur: 1, area: 1, pick: 1.9 * (1 + owned('pick') * .15), speed: 1, armor: owned('armor') * .04, regen: 0, crit: .1, critx: 2, xp: 1, pierce: 0, coin: 1 + owned('coin') * .15 }, base = s.pick;
  for (const k in G.pas) for (const [q, v] of Object.entries(PASSIVES[k].add)) s[q] += (q === 'pick' ? base * v : v) * G.pas[k];
  for (const [q, v] of Object.entries(HEROES[kit.hero].add)) s[q] += v;
  heroBonus(s);
  for (const w of wearing()) if (ITEMS[w[0]].add !== 'hp') s[ITEMS[w[0]].add] += bonusOf(w) * (ITEMS[w[0]].add === 'pick' ? base : 1);
  s.max = heroMax(); return s;
}

// Uniform grid around the hero for fast "who is near" checks.
const GN = 72, head = new Int32Array(GN * GN).fill(-1); let nxt = new Int32Array(1024), ox = 0, oz = 0;
const cell = v => clamp(floor(v / 2), 0, GN - 1);
function regrid() {
  head.fill(-1); ox = G.p.x - GN; oz = G.p.z - GN; if (nxt.length < G.foes.length) nxt = new Int32Array(G.foes.length * 2);
  G.foes.forEach((e, i) => { if (e.under > 0) return; const c = cell(e.x - ox) + cell(e.z - oz) * GN; nxt[i] = head[c]; head[c] = i; });
}
function near(x, z, r, f) {
  const R = r + 1.6, x0 = cell(x - R - ox), x1 = cell(x + R - ox), z0 = cell(z - R - oz), z1 = cell(z + R - oz);
  for (let b = z0; b <= z1; b++) for (let a = x0; a <= x1; a++) for (let i = head[a + b * GN]; i >= 0; i = nxt[i]) {
    const e = G.foes[i]; if (!e || e.dead) continue; const q = r + e.r, dx = e.x - x, dz = e.z - z; if (dx * dx + dz * dz < q * q && f(e, dx, dz) === false) return;
  }
}
const seen = (e, m = 0) => abs(e.x - G.p.x) < view.w + m && e.z - G.p.z > -view.top - m && e.z - G.p.z < view.bot + m;
function nearest(x, z, rmax = 99) {
  let best = null, d = rmax * rmax;
  for (const e of G.foes) { if (e.dead || e.under > 0 || !seen(e)) continue; let q = (e.x - x) ** 2 + (e.z - z) ** 2; if (e.gold) q *= .3; if (e.k === 'drummer') q *= .6; if (e.still) q = q * 3 + (e.k === 'barrel' ? 60 : 25); if (q < d) { d = q; best = e; } }
  return best;
}

function rim(m = 1.5) { // a random point just off screen
  const w = view.w + m, a = view.top + m, b = view.bot + m, q = random() * (4 * w + 2 * (a + b));
  if (q < 2 * w) return [q - w, -a]; if (q < 4 * w) return [q - 3 * w, b];
  return q < 4 * w + a + b ? [-w, q - 4 * w - a] : [w, q - 4 * w - 2 * a - b];
}
function foe(k, x, z, o = {}) {
  const T = ENEMIES[k], C = CHAPTERS[G.chapter], lv = G.lv, still = k === 'crate' || k === 'barrel', hp = still ? 1 : T.hp * (lv ? hpScale(min(G.t, 210) * 1.7) * lv.hpx : hpScale(G.t) * C.hp) * (o.hp || 1) * (still ? 1 : G.tw.hp || 1), s = T.s * (o.s || 1) * rnd(.93, 1.07) * (still || o.set?.boss ? 1 : G.tw.s || 1);
  const e = { k, still, geo: k, x, z, hp, max: hp, sp: T.sp * (G.tw.sp || 1) * rnd(.88, 1.12) * (1 + G.t / 2600), dmg: T.dmg * (lv ? lv.dmgx : C.dmg) * (1 + G.t / 420) * (G.tw.dmg || 1), r: T.r * (o.s || 1) * (still ? 1 : G.tw.s || 1), s, xp: T.xp, dir: 0, ph: random() * 9, ph0: random(), flash: 0, kx: 0, kz: 0, bite: 0, cool: rnd(1, 3), saw: 0, ball: 0, rang: 0, slow: 0, frozen: 0, fuse: 0, tint: pick(tints), ...o.set };
  G.foes.push(e); return e;
}
function spawnOff(k, o) { const [x, z] = rim(); if (G.van && k !== 'crate') { const a = random() * TAU, R = view.far + 1; return foe(k, G.van.x + cos(a) * R, G.van.z + sin(a) * R, o); } return foe(k, G.p.x + x, G.p.z + z, o); }
function banner(t) { const b = $('banner'); b.textContent = t; b.classList.add('on'); clearTimeout(banner.id); banner.id = setTimeout(() => b.classList.remove('on'), 2300); }

function event([, type, k, n]) {
  if (type === 'elite') { spawnOff(k, { hp: k === 'brute' ? 9 : 22, s: 1.75, set: { elite: true, xp: 12 } }); banner('Elite incoming'); Sound.play('warn'); }
  if (type === 'horde') { banner('Horde incoming'); Sound.play('warn'); for (let i = 0; i < n; i++) { const a = i / n * TAU, R = view.far + 2; foe(k, G.p.x + cos(a) * R, G.p.z + sin(a) * R); } }
  if (type === 'boss') { const D = BOSSES[k], C = CHAPTERS[G.chapter]; spawnBoss(D, D.hp * C.hp, C.dmg, k === 2); }
}
function spawnBoss(D, hp, dx, final) {
  const p = G.p; for (const e of G.foes) if (!e.elite) kill(e, true);
  G.arena = { x: p.x, z: p.z, r: 13 };
  G.boss = foe('brute', p.x, p.z - 10, { set: { k: 'boss', geo: D.geo, boss: D, final, hp, max: hp, sp: D.sp, dmg: D.dmg * dx, r: (D.geo === 'hound' ? .5 : .62) * D.s, s: D.s, tint: null, xp: 0, mode: 'walk', mt: 2, mi: 0 } });
  if (G.bossLeft) { G.boss.hp *= G.bossLeft; if (G.bossLeft < .5) { G.boss.mad = true; G.boss.sp *= 1.2; G.boss.tint = col.mad; } G.bossLeft = 0; } // carried on mid-fight
  banner(D.name); Sound.play('warn'); shake = .5;
}

// ---------- Damage ----------
function text(x, y, z, s, big) { if (G.txt.length > 44) G.txt.shift(); G.txt.push({ x: x + rnd(-.3, .3), y, z, s: String(s), t: 0, big }); }
// Hits on the same enemy add up in one number, so a crowded fight stays readable
function hurtText(e, d, crit) {
  const f = e.txt; if (f && f.t < .3 && G.clock - f.born < .6) { f.v += d; f.s = String(max(1, round(f.v))); f.big ||= crit; f.t = min(f.t, .1); f.x = e.x; f.z = e.z; return; }
  text(e.x, 1.7 * e.s, e.z, max(1, round(d)), crit); e.txt = Object.assign(G.txt.at(-1), { v: d, born: G.clock });
}
function bits(x, y, z, c, n, v = 4, s = 1) { for (let i = 0; i < n && G.bits.length < 400; i++) { const a = random() * TAU, q = rnd(.3, 1) * v; G.bits.push({ x, y, z, vx: cos(a) * q, vy: rnd(2, 6), vz: sin(a) * q, t: 0, life: rnd(.35, .7), c, s: rnd(.5, 1.2) * s, r: random() * 6 }); } }
function hit(e, d, src, kx = 0, kz = 0) {
  if (e.under > 0) return; if (e.bubble > 0) d *= .15;
  if (e.dead) return; if (e.paint > G.t0) d *= G.evo.shot === 2 ? 1.6 : 1.25; if (G.ab.red > 0 && e.frozen > 0) d *= 1.4;
  const crit = random() < G.st.crit; d *= (HEROES[kit.hero].boost?.[src] || 1) * G.st.atk * (1 + (meta.mastery[src] || 0) * .08) * rnd(.9, 1.1) * (crit ? G.st.critx : 1);
  G.dealt[src] = (G.dealt[src] || 0) + min(d, e.hp); e.hp -= d; e.flash = 1;
  const k = e.boss || e.k === 'guard' ? 0 : e.elite ? .15 : e.k === 'brute' ? .4 : 1; e.kx += kx * k; e.kz += kz * k;
  if (!e.still) hurtText(e, d, crit);
  if (e.hp <= 0) { if (src === 'barrel' && !e.still) track('barrel'); kill(e, false, src); } else Sound.play('hit');
}
function kill(e, quiet, src) {
  if (e.dead) return; e.dead = true;
  if (e.k === 'crate') { bits(e.x, .5, e.z, col.orange, 8); Sound.play('glass'); return drop(pick(['meat', 'meat', 'coin', 'coin', 'magnet', 'bomb']), e.x, e.z); }
  if (e.k === 'barrel') { if (!quiet && !G.ending) blast(e.x, e.z, 3.3, 70 * hpScale(min(G.t, 210)), 'barrel'); return; }
  G.kills++; track('kill'); if (e.elite) track('elite'); if (e.boss) track('boss'); if (!quiet) Sound.play('die');
  logKill(e);
  if (!quiet && !G.ending) { G.streak++; G.streakT = 1.6; if (G.streak === G.nextStreak) { if (G.streak === 75) track('streak'); G.nextStreak += 150; G.ab.rage = max(G.ab.rage || 0, 4); const s = $('streak'); s.classList.remove('pop'); void s.offsetWidth; s.classList.add('pop'); Sound.play('evo'); tip('streak', 'Long kill streaks set you on fire for a few seconds'); } }
  meta.log.streak = max(meta.log.streak, G.streak);
  if (!e.boss && G.corpses.length < 70 && seen(e, 2)) { const p = G.p, l = hypot(e.x - p.x, e.z - p.z) || 1, v = rnd(4, 8); G.corpses.push({ geo: e.geo, x: e.x, y: .2, z: e.z, vx: (e.x - p.x) / l * v + e.kx * .4, vy: rnd(5, 8.5), vz: (e.z - p.z) / l * v + e.kz * .4, t: 0, s: e.s, dir: e.dir, tint: e.tint, spin: rnd(7, 13) }); }
  if (e.boss) G.slowmo = 1.1;
  bits(e.x, .8 * e.s, e.z, col.green, e.boss ? 60 : e.elite ? 24 : 3, e.boss ? 9 : 4, e.s);
  G.fx.push({ k: 'ring', x: e.x, z: e.z, r: e.r * 2.4, t: 0, life: .22, c: col.white, a: .5 });
  if (G.com.hot && src === 'nail' && random() < .3 && G.fires.length < 24) G.fires.push({ x: e.x, z: e.z, r: 1.2 * G.st.area, dmg: lvOf('fire', 'dmg') * .8, t: 0, life: 1.8, tick: .1, combo: true });
  if (e.paint > G.t0 && G.inv.shot) { near(e.x, e.z, 1.3 * G.st.area, q => { if (!q.still && !(q.paint > G.t0 + 1) && random() < .5) { q.paint = G.t0 + 3; q.paintC = e.paintC; } }); if (G.evo.shot === 2 && src !== 'burst' && G.shots.length < 240) { G.shots.push({ k: 'glow', src: 'shot', x: e.x, z: e.z, r: 1.6 * G.st.area, dmg: lvOf('shot', 'dmg') * .8, life: .06, tick: 0 }); G.fx.push({ k: 'ring', x: e.x, z: e.z, r: 1.8, t: 0, life: .25, c: e.paintC, a: 1 }); } bits(e.x, .8, e.z, e.paintC, 4, 4); }
  if (src === 'gas' && G.evo.gas === 2 && G.fires.length < 14) G.fires.push({ gas: true, x: e.x, z: e.z, r: 1.7 * G.st.area, dmg: lvOf('gas', 'dmg'), t: 0, life: 2.6, tick: .3, a: random() * TAU });
  if (e.xp) thank(e.xp); if (!quiet && random() < .018) drop('coin', e.x, e.z);
  if (e.gold && !quiet) { for (let i = 0; i < 12; i++) drop('coin', e.x + rnd(-2, 2), e.z + rnd(-2, 2)); drop('magnet', e.x, e.z); banner('Jackpot'); Sound.play('evo'); }
  if (!e.boss && !quiet) { if (G.splats.length > 44) G.splats.shift(); G.splats.push({ x: e.x + rnd(-.3, .3), z: e.z + rnd(-.3, .3), r: rnd(.22, .42) * e.s, t: G.clock }); }
  if (e.elite) { G.count++; drop('chest', e.x, e.z); }
  if (e.k === 'splitter' && !quiet && !G.ending) for (const s of [-.5, .5]) foe('runner', e.x + s, e.z, { s: .8, hp: .7 });
  if (e.boss) {
    G.boss = null; G.arena = null; G.globs.length = 0; shake = .8; Sound.play('boom'); drop('chest', e.x, e.z);
    for (let i = 0; i < 10; i++) { drop('coin', e.x + rnd(-3, 3), e.z + rnd(-3, 3)); thank(6); }
    if (G.rush) { G.rushN++; G.rushT = 7; G.t += 40; G.pending += 2; G.p.hp = min(G.st.max, G.p.hp + G.st.max * .3); }
    if (e.final && !G.lv && !G.rush) overtime(); else if (e.final) win();
  }
}
// A long run does not stop at the last boss: it goes on, harder and harder, for as long as you last
function overtime() {
  G.cleared = true; G.nextOver = G.t + 15; G.overN = 0; meta.log.over++; G.coins += 200 * (G.chapter + 1);
  banner('Street cleared'); if (!window.__bot) note('Overtime. It gets harder every minute, and every minute pays more coins'); Sound.play('win');
}
function overStep() {
  if (G.t < G.nextOver) return; const n = G.overN++, i = floor(n / 4); G.nextOver = G.t + 15;
  if (n % 4 === 3) { const D = LEVEL_BOSSES[i % 5], C = CHAPTERS[G.chapter]; return spawnBoss(D, 45000 * C.hp * 1.35 ** i, C.dmg * (1.2 + i * .12), false); }
  event([0, n % 4 === 1 ? 'elite' : 'horde', n % 4 === 1 ? pick(['brute', 'runner', 'spitter']) : pick(['runner', 'hound', 'walker']), 60]);
}
function win() {
  if (G.won || G.over) return; G.won = true; G.ending = 2.2; G.globs.length = G.marks.length = 0; for (const f of [...G.foes]) kill(f, true); G.boss = G.arena = null;
  if (G.lv) banner(`${G.lv.dark ? 'Nightmare' : 'Level'} ${G.lv.L + 1} clear`); Sound.play('evo');
  Sound.play('win');
}
// ---------- Grocery drops ----------
// Clearing zombies earns thanks from the neighbours, and a long streak earns more. When they are thankful enough they
// parachute a few grocery bags into the street. You can see what is in each one, and run to the one you want.
function thank(v) { G.xp += v * G.st.xp * (G.tw.xp || 1) * (G.lv ? 2.3 : 1) * THANKS * (1 + min(.4, G.streak / 250)); }
const bagSize = () => G.lvl < 3 ? 1 : G.lvl < 14 ? 2 : 3; // later drops are bigger, so they never come too often to run to
function draw(all) {
  if (!all.length) return null; for (const o of all) o.w *= 1 + ((WEAPONS[o.k] ? G.inv : G.pas)[o.k] || 0) * (WEAPONS[o.k] ? .9 : .15); // what you already carry turns up more often
  let q = random() * all.reduce((s, o) => s + o.w, 0), i = 0; while ((q -= all[i].w) > 0 && i < all.length - 1) i++; return all[i];
}
function pack(n, lead, used) { // fill one bag as if you already owned what is on top
  const { inv, pas } = G, out = []; G.inv = { ...inv }; G.pas = { ...pas };
  for (let i = 0; i < n; i++) {
    const o = i || !lead ? draw(options().filter(o => o.type !== 'evo' && (i || !used.has(o.k)))) || draw(options().filter(o => o.type !== 'evo')) : lead;
    if (!o) { out.push(i % 2 ? { type: 'cash', k: 'coin' } : { type: 'heal', k: 'meat' }); continue; }
    if (o.type === 'evo') { out.push({ type: 'evo', k: o.k, path: o.path }); continue; }
    const q = o.type === 'weapon' ? G.inv : G.pas, com = o.type === 'weapon' && !q[o.k] && combosWith(o.k)[0]; q[o.k] = (q[o.k] || 0) + 1; used.add(o.k);
    const same = out.find(a => a.k === o.k && a.to); if (same) { same.to++; same.n++; } else out.push({ type: o.type, k: o.k, to: q[o.k], n: 1, com });
  }
  G.inv = inv; G.pas = pas; return out;
}
function sendBags(n, gold) {
  const end = options().filter(o => o.type === 'evo'), k = end.length ? pick(end).k : null, leads = end.filter(o => o.k === k), used = new Set(), many = 3 + (kit.pet === 'dog' ? 1 : 0), L = [];
  for (let i = 0; i < many; i++) { const big = random() < .08 + owned('roll') * .07; L.push({ in: pack(n + (big ? 1 : 0), leads[i], used), big, i, got: 0, y: 9 + i * 1.6, down: false }); }
  G.bags = { list: L, gold, cost: gold ? 0 : n }; placeBags();
  banner(gold ? 'Golden groceries' : leads.length ? `${WEAPONS[k].name}: choose its final form` : 'Groceries coming down'); Sound.play(gold || leads.length ? 'evo' : 'level');
}
function placeBags() {
  const p = G.p, L = G.bags.list, n = L.length, on = G.flag, a0 = on ? atan2(on.z - p.z, on.x - p.x) : random() * TAU, wide = clamp(view.w * .62, 3.4, 6);
  L.forEach((b, i) => {
    const a = on ? a0 + (i - (n - 1) / 2) * .7 : a0 + i / n * TAU; b.x = p.x + cos(a) * (on ? 7 : wide); b.z = p.z + sin(a) * (on ? 7 : 5); b.got = 0;
    for (let q = 0; q < 4; q++) { const A = G.arena; if (A) { const dx = b.x - A.x, dz = b.z - A.z, m = hypot(dx, dz); if (m > A.r - 1.6) { b.x = A.x + dx / m * (A.r - 1.6); b.z = A.z + dz / m * (A.r - 1.6); } } collide(b, .9); }
  });
}
function bagStep(dt) {
  const p = G.p; if (G.ending || G.over) { G.bags = null; return; }
  while (G.xp >= xpFor(G.lvl)) { G.xp -= xpFor(G.lvl); G.lvl++; G.pending++; }
  if (!G.bags) {
    if ((G.bagWait -= dt) > 0) return; const n = bagSize();
    if (G.prizes > 0) { G.prizes--; sendBags(2, true); } else if (G.pending >= n) { const q = min(4, max(n, G.pending)); G.pending -= q; sendBags(q, false); }
    return;
  }
  const reach = 1.15 + max(0, G.st.pick - 1.9) * .35; let far = true;
  for (const b of G.bags.list) {
    if (!b.down) { b.y -= dt * 10; if (b.y <= 0) { b.y = 0; b.down = true; Sound.play('tap'); G.fx.push({ k: 'ring', x: b.x, z: b.z, r: 1.7, t: 0, life: .3, c: col.white, a: .8 }); } }
    const m = hypot(b.x - p.x, b.z - p.z); if (m < 15) far = false;
    b.got = clamp(b.got + (b.down && m < reach ? dt : -dt * 2), 0, HOLD); if (b.got >= HOLD) return takeBag(b);
  }
  if (far) { for (const b of G.bags.list) { b.y = 9 + b.i * 1.6; b.down = false; } placeBags(); } // left behind: they try again where you are now
}
function takeBag(b) {
  const combos = Object.keys(G.com).length, ok = o => o.type === 'heal' || o.type === 'cash' || options().some(q => q.k === o.k && q.type === o.type && (q.path || 0) === (o.path || 0));
  for (const o of b.in) for (let i = 0; i < (o.n || 1); i++) apply(ok(o) ? o : { type: 'cash', k: 'coin' });
  if (Object.keys(G.com).length === combos) banner(b.in.map(o => bagName(o)[0]).slice(0, 2).join(' + ') + (b.in.length > 2 ? ` + ${b.in.length - 2} more` : ''));
  for (const q of G.bags.list) if (q !== b) G.fx.push({ k: 'steam', x: q.x, z: q.z, r: 1.1, t: 0, life: .4 });
  G.fx.push({ k: 'ring', x: b.x, z: b.z, r: 3.2, t: 0, life: .4, c: col.yellow, a: 1 }); if (!b.in.some(o => o.type === 'evo')) Sound.play('coin'); G.bags = null; G.bagWait = .9; G.p.safe = max(G.p.safe, .8); checkpoint();
}
// [name, what it does] for one thing in a bag
function bagName(o) {
  if (o.type === 'heal') return ['Hot meal', 'Heal 40% of your health']; if (o.type === 'cash') return ['Loose change', '25 coins'];
  const W = WEAPONS[o.k]; if (o.type === 'evo') return [W.evo[o.path - 1].name, W.evo[o.path - 1].text];
  return [(W || PASSIVES[o.k]).name, o.com ? `Combo, ${COMBOS[o.com].name}: ${COMBOS[o.com].text}` : W ? W.text[o.to === o.n ? 0 : o.to - 1] : PASSIVES[o.k].text + (o.n > 1 ? `, times ${o.n}` : '')];
}
const nearBag = () => { let best = null, m = 1e9; for (const b of G.bags?.list || []) { const q = hypot(b.x - G.p.x, b.z - G.p.z); if (q < m) { m = q; best = b; } } return best; };
const BAGC = ['#4bd5f0', '#ff8fc0', '#9be05a', '#b79bff'].map(c => new THREE.Color(c));
function drawBags(T) {
  if (!G.bags) return; const near = nearBag();
  for (const b of G.bags.list) {
    const c = G.bags.gold ? col.yellow : BAGC[b.i % 4], s = b === near ? 1.35 : 1.15; B.bag.add(b.x, b.y, b.z, b.down ? .3 * sin(b.i * 2) : sin(T * 3 + b.i) * .3, s, { b: b.down ? .05 + .05 * sin(T * 5) : 0 });
    if (!b.down) B.chute.add(b.x, b.y + .9, b.z, T * .6 + b.i, 1.1, { c });
    B.ring.add(b.x, .05, b.z, 0, b.down ? 1.25 : .6 + b.y * .12, { c, a: .95 }); B.disc.add(b.x, .04, b.z, 0, 1.2, { c, a: .2 }); if (b.got > 0) B.disc.add(b.x, .045, b.z, 0, 1.2 * b.got / HOLD, { c, a: .75 });
  }
}
function bagLabels(point) {
  if (!G.bags) return; const near = nearBag();
  for (const b of [...G.bags.list].sort((a, q) => (a === near) - (q === near))) {
    point(b, G.bags.gold ? '#ffd23e' : '#' + BAGC[b.i % 4].getHexString(), b.in[0].k);
    const [x0, y0] = project(b.x, b.y + 1.5, b.z), u = b === near ? 38 : 32, w = b.in.length * u + 10; if (x0 < -20 || x0 > W + 20 || y0 < 60 || y0 > H) continue;
    const x = clamp(x0, w / 2 + 4, W - w / 2 - 4), y = y0 - u / 2 - 12; g2.lineWidth = 3; g2.strokeStyle = '#2c1a33'; g2.fillStyle = G.bags.gold || b.big ? '#ffe07a' : '#fff8ec'; g2.beginPath(); g2.roundRect(x - w / 2, y - u / 2 - 5, w, u + 10, 11); g2.stroke(); g2.fill();
    b.in.forEach((o, i) => {
      const im = picture(o.k), cx = x - w / 2 + 5 + u * (i + .5); if (im) g2.drawImage(im, cx - u / 2 + 2, y - u / 2 + 1, u - 4, u - 4);
      const t = o.type === 'evo' ? 'Max' : o.to === o.n ? 'New' : o.to || ''; if (!t) return; g2.font = '700 11px Rubik,sans-serif'; const q = g2.measureText(t).width + 8; g2.fillStyle = o.com ? '#7a4fd0' : o.type === 'evo' ? '#c9372c' : '#2c1a33'; g2.beginPath(); g2.roundRect(cx + u / 2 - q, y + u / 2 - 11, q, 14, 5); g2.fill(); g2.fillStyle = '#fff8ec'; g2.textAlign = 'center'; g2.textBaseline = 'middle'; g2.fillText(t, cx + u / 2 - q / 2, y + u / 2 - 3.5);
    });
  }
}
function drop(k, x, z) { const i = { k, x, z, t: 0 }; for (let n = 0; n < 3; n++) collide(i, .7); G.items.push(i); } // never inside a car
function hurtHero(d) {
  const p = G.p; if (p.safe > 0 || G.ab.shield > 0 || p.jump || p.ride > 0 || G.ending || G.over) return;
  if (G.pet?.k === 'turtle' && G.pet.cool <= 0) { G.pet.cool = PETS.turtle.p[meta.pets.turtle - 1]; p.safe = .6; G.fx.push({ k: 'ring', x: p.x, z: p.z, r: 2.2, t: 0, life: .4, c: col.green, a: 1 }); Sound.play('coin'); return; }
  G.scratched = true; G.hits++;
  p.hp -= d * max(.25, 1 - G.st.armor); p.hurt = 1; shake = max(shake, .18); Sound.play('hurt'); if (!calm && meta.set.buzz) try { navigator.vibrate?.(25); } catch { /* not allowed here */ }
  if (p.hp <= 0) {
    if (G.life) { G.life = 0; p.hp = G.st.max * .5; p.safe = 3; blast(p.x, p.z, 7, 200, 'nail'); banner('Second wind'); Sound.play('evo'); }
    else { p.hp = 0; G.over = true; G.ending = 1.4; Sound.play('lose'); bits(p.x, 1, p.z, col.yellow, 30); }
  }
}
function blast(x, z, r, d, src) {
  near(x, z, r, (e, dx, dz) => { const l = hypot(dx, dz) || 1; hit(e, d, src, dx / l * 7, dz / l * 7); });
  if (world === 3) for (const q of tileAt(x, z).pads) if (q.wait <= G.clock && hypot(q.x - x, q.z - z) < r + q.r) { q.wait = G.clock + 14; G.fires.push({ x: q.x, z: q.z, r: q.r * 1.15, dmg: 13 * hpScale(min(G.t, 210)), t: 0, life: 5, tick: 0, oil: true }); }
  G.fx.push({ k: 'boom', x, z, r, t: 0, life: .34 }, { k: 'ring', x, z, r: r * 1.25, t: 0, life: .4, c: col.white, a: .8 });
  bits(x, .5, z, col.orange, 10, r * 2.6, 1.3); Sound.play('boom'); if (seen({ x, z })) shake = max(shake, min(.35, r * .06));
  blastJuice(x, z, r);
}

// ---------- Weapons ----------
const form = k => WEAPONS[k].evo[G.evo[k] === 2 ? 1 : 0]; // at level 5 a weapon splits into one of two final forms
const lvOf = (k, f) => G.evo[k] ? form(k)[f] : WEAPONS[k][f]?.[G.inv[k] - 1];
function weapons(dt) {
  const S = G.st, rate = 1 / (1 + S.haste + (G.ab.rage > 0 ? 1 : 0));
  for (const k in G.inv) {
    const w = G.w[k] || (G.w[k] = { t: .3, a: 0 });
    if (w.was <= 0 && w.t > 0) w.t += max(w.was, -dt); // carry the overshoot over, or fast weapons fire less on slow screens
    w.t -= dt; w.a += dt; w.was = w.t;
    SHED[k](w, dt, lvOf(k, 'dmg'), lvOf(k, 'n'), lvOf(k, 'cd') * rate, (lvOf(k, 'r') || 0) * S.area, G.evo[k] ? G.evo[k] === 2 ? 2 : 1 : 0, rate);
  }
}
// The direction with the most zombies in it
function thick(p, reach = 12) {
  const c = new Float32Array(16); let any = false, b = 0; for (const e of G.foes) { if (e.dead || e.still || e.under > 0) continue; const dx = e.x - p.x, dz = e.z - p.z; if (dx * dx + dz * dz > reach * reach) continue; any = true; c[floor((atan2(dx, dz) + PI) / TAU * 16) % 16]++; }
  if (!any) return null; const v = i => c[i] + .6 * (c[(i + 1) % 16] + c[(i + 15) % 16]); for (let i = 1; i < 16; i++) if (v(i) > v(b)) b = i; return (b + .5) / 16 * TAU - PI;
}
const crowdNow = () => G.foes.filter(e => !e.dead && !e.still && !(e.under > 0) && seen(e));
// Sends a zombie flying. It hurts everyone it lands on, dead or alive
function fling(e, vx, vz, d, src, pop) {
  if (e.boss || e.still || e.gold || e.under > 0) return;
  if (e.dead) { const c = G.corpses.at(-1); if (c && c.x === e.x && c.z === e.z) { c.vx = vx; c.vz = vz; } if (G.shots.length < 280) G.shots.push({ k: 'body', x: e.x, z: e.z, vx, vz, life: .42, dmg: d, src, pop }); return; }
  const m = e.elite || e.k === 'brute' || e.k === 'guard' ? .45 : 1; e.fly = { t: .42, vx: vx * m, vz: vz * m, d, src, pop };
}
function bump(o, x, z, vx, vz, d, src) { near(x, z, .35, q => { if (q === o || q.bumped > G.t0) return; q.bumped = G.t0 + .35; hit(q, d, src, vx * .35, vz * .35); }); }
// A closed fuse: everything inside goes up
function ignite(P, dmg, bang, evo) {
  let area = 0, cx = 0, cz = 0; for (let i = 0; i < P.length; i++) { const a = P[i], b = P[(i + 1) % P.length]; area += a.x * b.z - b.x * a.z; cx += a.x / P.length; cz += a.z / P.length; } area = abs(area) / 2; if (area < 2.4) return false;
  const inside = (x, z) => { let c = false; for (let i = 0, j = P.length - 1; i < P.length; j = i++) if ((P[i].z > z) !== (P[j].z > z) && x < (P[j].x - P[i].x) * (z - P[i].z) / (P[j].z - P[i].z) + P[i].x) c = !c; return c; };
  let R = 0; for (const q of P) R = max(R, hypot(q.x - cx, q.z - cz)); near(cx, cz, R, e => { if (inside(e.x, e.z)) hit(e, bang, 'fire', (e.x - cx) * 2, (e.z - cz) * 2); });
  const pts = []; for (let i = 0; i < 90 && pts.length < min(26, 8 + area * 1.5); i++) { const x = cx + rnd(-R, R), z = cz + rnd(-R, R); if (inside(x, z)) pts.push([x, z]); }
  G.fx.push({ k: 'loop', x: cx, z: cz, pts, r: sqrt(area / PI), evo, t: 0, life: .7 }); if (G.fires.length < 30) G.fires.push({ x: cx, z: cz, r: sqrt(area / PI) * .85, dmg, t: 0, life: (evo === 1 ? 5 : 2) * G.st.dur, tick: .4, evo: evo === 1 });
  shake = max(shake, .22); Sound.play('boom'); return true;
}
const SPARK = [col.pink, col.blue, col.yellow, col.green, col.violet];
const WET = new Map([['#ff3d8b', 0], ['#18b8ff', 1], ['#ffd000', 2], ['#ff7a00', 3], ['#a45cff', 4]].map(([c, i]) => [SPARK[i], new THREE.Color(c).multiplyScalar(2.6)])); // strong enough to cover green skin

// Each weapon is a function called every frame: (its own state, dt, damage, count, reload, radius, final form 0 to 2, reload speed)
const FESTIVE = [col.yellow, col.pink, col.blue, col.green, col.orange, col.violet], JET = 12;
const SHED = {
  nail(w, dt, dmg, n, cd, r, evo) {
    if (w.t > 0) return; const p = G.p, e = nearest(p.x, p.z); if (!e) return; w.t = cd; const a = atan2(e.x - p.x, e.z - p.z); p.aim = a; p.aimT = .35;
    for (let i = 0; i < n; i++) { const q = a + (i - (n - 1) / 2) * .13 + (evo === 1 ? rnd(-.06, .06) : 0); G.shots.push({ k: 'nail', x: p.x + sin(a) * .8, y: 1, z: p.z + cos(a) * .8, vx: sin(q) * 19, vz: cos(q) * 19, life: 1.1, dmg, pierce: lvOf('nail', 'pierce') + G.st.pierce, hit: [] }); }
    Sound.play('nail');
  },
  shot(w, dt, dmg, n, cd, r, evo) { // paint
    if (w.t > 0) return; const p = G.p, e = nearest(p.x, p.z, 8.5); if (!e) return; w.t = cd; const a = atan2(e.x - p.x, e.z - p.z); p.aim = a; p.aimT = .35;
    for (let i = 0; i < n; i++) { const q = a + ((i + .5) / n - .5) * (evo === 1 ? 1.6 : 1) + rnd(-.05, .05), v = rnd(15, 21); G.shots.push({ k: 'shot', c: SPARK[floor(random() * 5)], x: p.x + sin(a) * .6, y: 1, z: p.z + cos(a) * .6, vx: sin(q) * v, vz: cos(q) * v, life: .38, dmg, pierce: 2 + G.st.pierce, hit: [], push: 2 }); }
    Sound.play('splat');
  },
  saw(w, dt, dmg, n, cd, r, evo, rate) {
    const p = G.p, W = min(view.w, 10) + 1.5, top = min(5.5, view.top - 1), bot = min(5, view.bot - 1); if (!w.m || w.m.length !== n) w.m = Array.from({ length: n }, (_, i) => ({ x: p.x + (i % 2 ? W : -W), z: p.z, to: p.z + (i - (n - 1) / 2) * 1.6 + (n === 1 ? .6 : 0), d: i % 2 ? -1 : 1, s: i % 2 ? -1 : 1 }));
    Sound.play('mow'); if (G.com.dance && (w.cast = (w.cast ?? 1) - dt) <= 0) { w.cast = 2.4 * rate; const c = crowdNow(); if (c.length) G.shots.push({ k: 'hook', src: 'combo', x: w.m[0].x, z: w.m[0].z, e: pick(c), out: true, dmg: lvOf('rang', 'dmg') * .8, life: 4, load: [] }); }
    for (const m of w.m) {
      m.x += m.d * 7 / rate * dt;
      if ((m.x - p.x) * m.d > W) { m.d *= -1; m.x = clamp(m.x, p.x - W, p.x + W); const c = evo === 2 && crowdNow(); if (c && c.length) m.to = pick(c).z; else { m.to = m.z + m.s * r * 1.8; if (m.to > p.z + bot || m.to < p.z - top) m.s *= -1; } } // next row
      m.to = clamp(m.to, p.z - top, p.z + bot); m.z += clamp(m.to - m.z, -dt * 9, dt * 9);
      near(m.x, m.z, r, (e, dx, dz) => { if (e.mow > G.t0) return; e.mow = G.t0 + .35; hit(e, dmg, 'saw', m.d * 3, dz * 4); if (evo === 1) fling(e, m.d * 6, (dz < 0 ? -1 : 1) * 14, dmg * .4, 'saw'); });
      if (random() < dt * 14) bits(m.x - m.d * .6, .3, m.z, col.green, 1, 2.5, .8);
    }
  },
  fire(w, dt, dmg, n, cd, r, evo) {
    const p = G.p, P = w.pts || (w.pts = []), life = n * G.st.dur; while (P.length && G.t0 - P[0].t > life) P.shift();
    const q = P.at(-1), d = q ? hypot(p.x - q.x, p.z - q.z) : 9; if (q && d > 5) P.length = 0;
    if (w.a > 1.5) tip('fuse', 'Walk in a loop. When the fuse meets itself, everything inside goes up');
    if (d > .4) {
      for (let i = 0; i < P.length - 8; i++) if (hypot(P[i].x - p.x, P[i].z - p.z) < .75 && ignite(P.slice(i), dmg, r, evo)) { P.length = 0; break; }
      P.push({ x: p.x, z: p.z, t: G.t0 });
    }
    if (G.com.leak) for (const f of G.fires) if (f.gas && f.t > .4) for (let i = 0; i < P.length; i += 3) if (hypot(f.x - P[i].x, f.z - P[i].z) < f.r) { f.t = f.life; blast(f.x, f.z, f.r * 1.7, (f.dmg + dmg) * 4, 'combo'); break; }
    if ((w.tick = (w.tick || 0) - dt) <= 0) { w.tick = .12; for (let i = 0; i < P.length; i += 2) near(P[i].x, P[i].z, .5 * G.st.area, e => { if (e.lit > G.t0) return; e.lit = G.t0 + .3; hit(e, dmg, 'fire'); }); }
  },
  bolt(w, dt, dmg, n, cd, r, evo, rate) {
    const p = G.p, Q = w.poles || (w.poles = []), l = Q.at(-1); w.zap = (w.zap || 0) - dt;
    if (w.a > 4) tip('cable', 'Keep zombies between you and the pole. The cable shocks them');
    if (w.t <= 0 && (!l || hypot(l.x - p.x, l.z - p.z) > 2)) { w.t = cd; Q.push({ x: p.x, z: p.z, born: G.t0, t: .5 }); if (Q.length > n) Q.shift(); Sound.play('mine'); }
    w.poles = Q.filter(q => hypot(q.x - p.x, q.z - p.z) < 14); const all = [...w.poles, p], L = w.lines = [];
    if (evo === 1) for (let i = 0; i < all.length; i++) for (let j = 0; j < i; j++) L.push([all[j], all[i]]); else for (let i = 1; i < all.length; i++) L.push([all[i - 1], all[i]]);
    if (w.zap <= 0 && L.length) {
      w.zap = .24 * rate; let any = false; const wide = .4 * G.st.area;
      for (const e of G.foes) { if (e.dead || e.under > 0) continue; for (const [a, b] of L) { const x = b.x - a.x, z = b.z - a.z, u = clamp(((e.x - a.x) * x + (e.z - a.z) * z) / (x * x + z * z || 1), 0, 1), X = a.x + x * u - e.x, Z = a.z + z * u - e.z; if (X * X + Z * Z < (wide + e.r) ** 2) { any = true; e.slow = max(e.slow || 0, .45); if (G.com.super && !e.still && !(e.frozen > 0) && random() < .3) e.frozen = 1.1; hit(e, dmg, 'bolt'); break; } } }
      if (any) Sound.play('bolt');
    }
    if (evo === 2) for (const q of w.poles) if ((q.t -= dt) <= 0) { q.t = .55 * rate; let m = 0; near(q.x, q.z, 4.2 * G.st.area, e => { if (e.still) return; zap(q.x, 1.9, q.z, e.x, .8, e.z, .1); hit(e, dmg * 1.5, 'bolt'); if (++m > 3) return false; }); if (m) Sound.play('zap'); }
  },
  rocket(w, dt, dmg, n, cd, r, evo) { // the trolley
    if (w.t > 0) return; const p = G.p, a = thick(p, 13); if (a === null) return; w.t = cd;
    for (let i = 0; i < n; i++) { const q = a + (evo === 1 ? i / n * TAU : (i - (n - 1) / 2) * .55), v = evo === 2 ? 10 : 11; G.shots.push({ k: 'cart', x: p.x + sin(q) * .6, z: p.z + cos(q) * .6, vx: sin(q) * v, vz: cos(q) * v, t: 0, life: evo === 2 ? 2.7 : 1.15, dmg, r, big: evo === 2 ? 1.9 : 1, load: [] }); }
    Sound.play('cart');
  },
  bowl(w, dt, dmg, n, cd, r, evo) {
    if (w.t > 0) return; const p = G.p, a = thick(p, 13); if (a === null) return; w.t = cd;
    for (let i = 0; i < n; i++) { const q = a + (evo === 2 ? i / n * TAU : (i - (n - 1) / 2) * .4); G.shots.push({ k: 'bowl', x: p.x, z: p.z, vx: sin(q) * 13, vz: cos(q) * 13, life: 1.25, dmg, roll: 0, pins: 0, big: evo === 1 ? 2.1 : 1, strike: evo === 1 }); }
    Sound.play('rang');
  },
  boom(w, dt, dmg, n, cd, r, evo) {
    if (w.t > 0) return; w.t = cd; const p = G.p, o = random() * TAU;
    for (let i = 0; i < n; i++) { const a = o + i / n * TAU, d = n > 1 ? r * .9 : 0; G.shots.push({ k: 'box', x: p.x + sin(a) * d, z: p.z + cos(a) * d, t: 0, beat: .25, life: 4.4 * G.st.dur, dmg, r, drop: evo === 2 }); }
    Sound.play('jump');
  },
  drone(w, dt, dmg, n, cd, r, evo, rate) { // birds
    const p = G.p, A = w.birds || (w.birds = []); while (A.length > n) A.pop(); while (A.length < n) A.push({ x: p.x + rnd(-9, 9), y: 7, z: p.z - 9, t: 0, stay: 0, dir: 0, i: A.length });
    if (G.com.orbit && (w.sky = (w.sky ?? 1) - dt) <= 0) { let e = null; for (const q of crowdNow()) if (!e || q.hp > e.hp) e = q; w.sky = e ? 2.6 * rate : .3; if (e) { G.fx.push({ k: 'sky', x: e.x, z: e.z, t: 0, life: .45 }); near(e.x, e.z, 1.7 * G.st.area, q => hit(q, lvOf('laser', 'dmg') * 11, 'combo')); shake = max(shake, .12); Sound.play('zap'); } }
    const c = A.some(b => !b.e) || random() < dt * 4 ? crowdNow() : [];
    for (const b of A) {
      if (b.e && (b.e.dead || b.e.under > 0 || b.stay <= 0 || !seen(b.e, 2))) b.e = null;
      if (!b.e && c.length) { let m = 1e9; for (let j = 0; j < 7; j++) { const e = pick(c), q = hypot(e.x - b.x, e.z - b.z) + (A.some(o => o.e === e) ? 5 : 0); if (q < m) { m = q; b.e = e; } } b.stay = 2.4; b.on = false; }
      const e = b.e, a = G.t0 * .9 + b.i / n * TAU, x = e ? e.x : p.x + sin(a) * 2.6, z = e ? e.z : p.z + cos(a) * 2.6, y = e ? 1.35 * e.s : 2.6, dx = x - b.x, dy = y - b.y, dz = z - b.z, d = hypot(dx, dy, dz), v = 15 * dt;
      if (d <= max(v, .3)) { b.x = x; b.y = y; b.z = z; if (e) { b.on = true; b.stay -= dt; if ((b.t -= dt) <= 0) { b.t = cd; hit(e, dmg, 'drone'); Sound.play('coo'); } } } else { b.x += dx / d * v; b.y += dy / d * v; b.z += dz / d * v; b.on = false; b.dir = atan2(dx, dz); }
      if (evo === 1) for (const i of G.items) if (i.k === 'coin' && !i.got && abs(i.x - b.x) < 1.6 && abs(i.z - b.z) < 1.6) { i.got = true; take('coin'); }
    }
  },
  rang(w, dt, dmg, n, cd, r, evo) { // hooks
    if (w.t > 0) return; const p = G.p, c = crowdNow().filter(e => hypot(e.x - p.x, e.z - p.z) < 12); if (!c.length) return; w.t = cd;
    for (let i = 0; i < n; i++) { let e = pick(c); for (let j = 0; j < 4; j++) { const q = pick(c); if (hypot(q.x - p.x, q.z - p.z) > hypot(e.x - p.x, e.z - p.z)) e = q; } G.shots.push({ k: 'hook', x: p.x, z: p.z, e, out: true, dmg, life: 4, load: [], net: evo === 1, pop: evo === 2 }); if (!i) { p.aim = atan2(e.x - p.x, e.z - p.z); p.aimT = .35; } }
    Sound.play('rang');
  },
  mine(w, dt, dmg, n, cd, r, evo) { // banana skins
    if (w.t > 0) return; w.t = cd; const p = G.p, on = G.shots.filter(s => s.k === 'skin'); for (let i = 0; i < on.length + n - 48; i++) on[i].life = 0;
    for (let i = 0; i < n; i++) { const q = n > 1 ? rnd(.7, 2.3) : 0, a = random() * TAU; G.shots.push({ k: 'skin', x: p.x + cos(a) * q, z: p.z + sin(a) * q, a, life: 14, arm: .3, uses: evo === 1 ? 4 : 1, dmg, r: evo === 2 ? r : 0 }); }
    Sound.play('mine');
  },
  laser(w, dt, dmg, n, cd, r, evo) { // the magnifying glass
    const p = G.p, A = w.spots || (w.spots = []); while (A.length > n) A.pop(); while (A.length < n) A.push({ x: p.x, z: p.z, heat: 0, wait: 0, tick: 0, i: A.length }); const c = A.some(s => !s.e || s.e.dead || s.wait <= 0) ? crowdNow() : [];
    for (const s of A) {
      s.wait -= dt; if (!s.e || s.e.dead || s.e.under > 0 || s.wait <= 0) { let e = null; if (c.length) if (evo === 2) e = pick(c); else for (const q of c) if (!A.some(o => o !== s && o.e === q) && (!e || q.hp - hypot(q.x - s.x, q.z - s.z) * 3 > e.hp - hypot(e.x - s.x, e.z - s.z) * 3)) e = q; if (e !== s.e) s.heat *= .75; s.e = e; s.wait = e ? 3 : .2; }
      const e = s.e; if (e) { const dx = e.x - s.x, dz = e.z - s.z, d = hypot(dx, dz) || 1, v = min(d, (d > 12 ? 60 : 8.5) * dt); s.x += dx / d * v; s.z += dz / d * v; }
      if ((s.tick -= dt) <= 0) { s.tick = .15; let any = false; near(s.x, s.z, r, q => { any = true; hit(q, dmg * (1 + s.heat), 'laser'); }); s.heat = clamp(s.heat + (any ? .14 : -.1), 0, evo === 1 ? 10 : 2.6); if (any && random() < .3) Sound.play('laser'); }
    }
  },
  ice(w, dt, dmg, n, cd, r, evo) {
    if (w.t > 0) return; const p = G.p, a = thick(p, 13); if (a === null) return; w.t = cd;
    for (let i = 0; i < n; i++) { const q = a + i / n * TAU; G.shots.push({ k: 'snow', x: p.x, z: p.z, vx: sin(q) * 6.5, vz: cos(q) * 6.5, life: evo === 1 ? 2.4 : 1.8, size: .32, grow: evo === 1 ? .95 : .4, dmg, roll: 0, cold: evo === 2 }); }
    Sound.play('toss');
  },
  gas(w, dt, dmg, n, cd, r) {
    if (w.t > 0) return; w.t = cd; const p = G.p; for (let i = 0; i < n; i++) { const a = random() * TAU; G.fires.push({ gas: true, x: p.x + cos(a) * 1.5, z: p.z + sin(a) * 1.5, r, dmg, t: 0, life: 5 * G.st.dur, tick: 0, a }); }
    Sound.play('gas');
  },
  hose(w, dt, dmg, n, cd, r, evo) { // the jet bends because each stretch of it left the nozzle a little earlier
    const p = G.p, S = G.st, R = r, e = nearest(p.x, p.z, R + 1), want = e ? 1 : 0, first = !w.trail;
    if (first) { w.trail = new Float32Array(JET); w.dir = p.dir; w.on = 0; w.st = w.tick = 0; }
    if (e) { const q = atan2(e.x - p.x, e.z - p.z) - w.dir; w.dir += w.on < .05 ? q : clamp(atan2(sin(q), cos(q)), -dt * 2.8, dt * 2.8); if (w.on < .05) w.trail.fill(w.dir); p.aim = w.dir; p.aimT = .2; }
    w.on = clamp(w.on + (want ? dt * 5 : -dt * 4), 0, 1);
    for (w.st += dt; w.st > .025; w.st -= .025) { w.trail.copyWithin(1, 0, JET - 1); w.trail[0] = w.dir + sin(w.a * 5) * .3; }
    w.len = R * w.on; w.n = n; w.wide = (evo === 1 ? .5 : evo ? .62 : .34) * S.area; if (w.on < .2 || (w.tick -= dt) > 0) return;
    w.tick = .15 / (1 + S.haste + (G.ab.rage > 0 ? 1 : 0));
    for (const e of G.foes) {
      if (e.dead) continue; const dx = e.x - p.x, dz = e.z - p.z, d = hypot(dx, dz); if (d > w.len + e.r) continue; const a = w.trail[min(JET - 1, floor(d / R * JET))];
      for (let i = 0; i < n; i++) {
        const b = a + jetAngle(i, n), sx = sin(b), cz = cos(b), f = dx * sx + dz * cz; if (f < 0 || abs(dx * cz - dz * sx) > e.r + w.wide) continue;
        if (evo === 1) e.slow = max(e.slow, .6); hit(e, dmg, 'hose', sx * 2.1, cz * 2.1); if (evo === 2 && !(e.washed > G.t0)) { e.washed = G.t0 + 1.2; fling(e, sx * 15, cz * 15, dmg, 'hose'); }
        if (G.com.live && !e.still && random() < .1) { let m = 0; near(e.x, e.z, 3.6, q => { if (q !== e && !q.still && m++ < 3) { zap(e.x, .9, e.z, q.x, .9, q.z, .08); hit(q, lvOf('bolt', 'dmg') * 1.1, 'combo'); } }); if (m) Sound.play('zap'); }
        break;
      }
    }
    if (G.com.steam) for (const f of [...G.fires, ...(G.w.fire?.pts || []).filter((q, i) => i % 4 === 0 && G.t0 - q.t > .5).map(q => (q.r = .9, q.dmg = lvOf('fire', 'dmg'), q))]) {
      if (f.gas || (f.wet || 0) > G.t0) continue; const dx = f.x - p.x, dz = f.z - p.z, d = hypot(dx, dz); if (d > w.len + f.r) continue; const b = w.trail[min(JET - 1, floor(d / R * JET))];
      if (d > 1 && (dx * sin(b) + dz * cos(b) < 0 || abs(dx * cos(b) - dz * sin(b)) > f.r + .3)) continue;
      f.wet = G.t0 + .9; G.fx.push({ k: 'steam', x: f.x, z: f.z, r: f.r * 1.5, t: 0, life: .7 }); near(f.x, f.z, f.r * 1.5, (e, x, z) => { const l = hypot(x, z) || 1; hit(e, f.dmg * 2, 'combo', x / l * 5, z / l * 5); }); Sound.play('glass');
    }
  },
  wreck(w, dt, dmg, n, cd, r, evo) {
    const p = G.p, L = evo ? 3.5 : 3, shaky = evo === 1; if (!w.balls || w.balls.length !== n) w.balls = Array.from({ length: n }, (_, i) => ({ x: p.x - cos(i / n * TAU) * L, z: p.z + sin(i / n * TAU) * L, vx: 0, vz: 0, shook: 0 }));
    for (const b of w.balls) {
      let dx = b.x - p.x, dz = b.z - p.z, d = hypot(dx, dz) || .01; if (d > 25) { b.x = p.x - L; b.z = p.z; b.vx = b.vz = 0; continue; }
      dx /= d; dz /= d; const spin = dx * (b.vz - p.vz) - dz * (b.vx - p.vx), way = spin < 0 ? -1 : 1, least = evo ? 9 : 7.5; // it never quite stops swinging, and always the way it was going
      const push = (abs(spin) < least ? 26 : 0) * dt * way, out = d < L * .92 ? 22 * dt : 0, drag = Math.exp(-.7 * dt);
      b.vx = b.vx * drag - dz * push + dx * out; b.vz = b.vz * drag + dx * push + dz * out;
      b.x += b.vx * dt; b.z += b.vz * dt; dx = b.x - p.x; dz = b.z - p.z; d = hypot(dx, dz) || .01;
      if (d > L) { dx /= d; dz /= d; b.x = p.x + dx * L; b.z = p.z + dz * L; const o = (b.vx - p.vx) * dx + (b.vz - p.vz) * dz; if (o > 0) { b.vx -= dx * o; b.vz -= dz * o; } }
      const v = b.v = min(18, hypot(b.vx, b.vz)), D = dmg * (.5 + v / 12);
      near(b.x, b.z, r, (e, x, z) => { if (e.wreck > G.t0) return; e.wreck = G.t0 + .32; hit(e, D, 'wreck', b.vx * .7 + x * 3, b.vz * .7 + z * 3); if (shaky && v > 6 && b.shook < G.t0) b.boom = true; });
      if (b.boom) { b.boom = false; b.shook = G.t0 + .7; G.fx.push({ k: 'ring', x: b.x, z: b.z, r: 3.2, t: 0, life: .4, c: col.yellow, a: 1 }); near(b.x, b.z, 3, (e, x, z) => { const l = hypot(x, z) || 1; hit(e, dmg * .5, 'wreck', x / l * 5, z / l * 5); }); shake = max(shake, .14); Sound.play('boom'); }
      if (G.com.opener) for (let i = 0; i < 2; i++) { const a = G.t0 * 7 + i * PI, R = r + .75; near(b.x + cos(a) * R, b.z + sin(a) * R, .5, e => { if (e.can > G.t0) return; e.can = G.t0 + .3; hit(e, lvOf('saw', 'dmg') * .6, 'combo'); }); }
    }
  },
  pop(w, dt, dmg, n, cd, r) {
    if (w.t > 0) return; const c = G.foes.filter(e => !e.dead && !e.still && seen(e)); if (!c.length) return; w.t = cd; const p = G.p;
    for (let i = 0; i < n; i++) { const e = pick(c); G.shots.push({ k: 'pop', x: p.x, y: 1, z: p.z, x0: p.x, z0: p.z, x1: e.x + rnd(-.5, .5), z1: e.z + rnd(-.5, .5), h: 5, t: -i * .16, life: 9, dmg, r, c: FESTIVE[floor(random() * 6)] }); }
    Sound.play('jump');
  },
  gnome(w, dt, dmg, n, cd, r, evo) {
    if (w.t > 0) return; w.t = cd; const p = G.p, on = G.shots.filter(s => s.k === 'gnome'); for (let i = 0; i < on.length + n - 10; i++) on[i].life = 0;
    for (let i = 0; i < n; i++) {
      const a = p.dir + PI + (i - (n - 1) / 2) * 1.1, d = n > 1 ? 1.5 : .8, x = p.x + sin(a) * d, z = p.z + cos(a) * d; G.shots.push({ k: 'gnome', x, z, dir: a, t: 0, cool: .3 + i * .15, life: 8 * G.st.dur, dmg, r, evo: evo === 1, big: evo === 2 ? 2.3 : 1 });
      if (G.com.lawn) for (let j = 0; j < 3; j++) { const q = a + j * TAU / 3; G.shots.push({ k: 'skin', src: 'combo', x: x + sin(q) * 1.3, z: z + cos(q) * 1.3, a: q, life: 8, arm: .4, uses: 1, dmg: lvOf('mine', 'dmg') * .7, r: 0 }); }
      bits(x, .3, z, col.green, 6, 2);
    }
    Sound.play('jump');
  },
};
const jetAngle = (i, n) => n === 2 ? i * PI : (i - (n - 1) / 2) * .55;
function popBurst(x, z, r, d, src, made, mini) {
  near(x, z, r, (e, dx, dz) => hit(e, d, src, dx * 2, dz * 2));
  G.fx.push({ k: 'pop', x, z, r, t: 0, life: calm ? .6 : 1, c: FESTIVE[floor(random() * 6)], c2: FESTIVE[floor(random() * 6)], n: mini ? 9 : 20 }); made.push({ k: 'glow', src, x, z, r: r * .9, dmg: d * .22, life: .95, tick: .3 }); Sound.play('boom');
}
function shedShot(s, dt, made) { // true when the shot was one of these
  if (s.k === 'pop') {
    s.t += dt / (s.mini ? .4 : .7); if (s.t < 0) return true; const t = min(1, s.t); s.x = s.x0 + (s.x1 - s.x0) * t; s.z = s.z0 + (s.z1 - s.z0) * t; s.y = 1 + (s.mini ? 2.4 * (1 - t) + sin(t * PI) * 1.5 : sin(t * PI * .75) * s.h);
    if (!s.mini && random() < dt * 40) G.bits.push({ x: s.x, y: s.y, z: s.z, vx: 0, vy: 1, vz: 0, t: 0, life: .35, c: s.c, s: .8, r: 0 });
    if (s.t >= 1) {
      s.life = 0; popBurst(s.x, s.z, s.r, s.dmg, 'pop', made, s.mini);
      if (G.evo.pop && G.evo.pop !== 2 && !s.mini) { const o = random() * TAU; for (let i = 0; i < 3; i++) { const a = o + i * TAU / 3; made.push({ k: 'pop', mini: true, x: s.x, y: 3, z: s.z, x0: s.x, z0: s.z, x1: s.x + cos(a) * s.r * 1.1, z1: s.z + sin(a) * s.r * 1.1, t: 0, life: 9, dmg: s.dmg * .4, r: s.r * .6, c: FESTIVE[i] }); } }
    }
  } else if (s.k === 'glow') { if ((s.tick -= dt) <= 0) { s.tick = .25; near(s.x, s.z, s.r, e => hit(e, s.dmg, s.src)); }
  } else if (s.k === 'gnome') {
    s.t += dt; if ((s.cool -= dt) <= 0) { const e = nearest(s.x, s.z, 8); s.cool = e ? .75 / (1 + G.st.haste + (G.ab.rage > 0 ? 1 : 0)) : .25; if (e) { s.dir = atan2(e.x - s.x, e.z - s.z); s.throwT = s.t; made.push({ k: 'pot', x: s.x, z: s.z, x0: s.x, z0: s.z, x1: e.x, z1: e.z, t: 0, life: 9, dmg: s.dmg, r: s.r, big: s.big }); } }
    if (G.com.garden && (s.spray = (s.spray ?? .5) - dt) <= 0) { s.spray = 1.1; let m = 0; near(s.x, s.z, 2.3, (e, dx, dz) => { const l = hypot(dx, dz) || 1; m++; hit(e, lvOf('hose', 'dmg') * 2, 'combo', dx / l * 9, dz / l * 9); }); if (m) G.fx.push({ k: 'steam', wet: true, x: s.x, z: s.z, r: 2.4, t: 0, life: .5 }); }
    if (s.life <= 0) { if (s.evo && s.t > 2) blast(s.x, s.z, 2.6, s.dmg * 1.6, 'gnome'); else bits(s.x, .5, s.z, col.red, 8, 3); }
  } else if (s.k === 'pot') {
    s.t += dt / .42; const t = min(1, s.t); s.x = s.x0 + (s.x1 - s.x0) * t; s.z = s.z0 + (s.z1 - s.z0) * t; s.y = .9 + sin(t * PI) * 1.7 - t * .6;
    if (t >= 1) { s.life = 0; near(s.x, s.z, s.r, (e, dx, dz) => hit(e, s.dmg, 'gnome', dx * 2, dz * 2)); bits(s.x, .3, s.z, col.orange, 5, 3, .8); bits(s.x, .4, s.z, col.pink, 2, 2); G.fx.push({ k: 'ring', x: s.x, z: s.z, r: s.r, t: 0, life: .25, c: col.orange, a: .8 }); }
  } else if (s.k === 'body') { s.x += s.vx * dt; s.z += s.vz * dt; bump(null, s.x, s.z, s.vx, s.vz, s.dmg, s.src); if (s.life <= 0 && s.pop) blast(s.x, s.z, 2.3 * G.st.area, s.pop, s.src);
  } else if (s.k === 'cart') {
    s.t += dt; if (s.big > 1 && !s.back && s.life < 1.7) { s.back = true; const a = atan2(G.p.x - s.x, G.p.z - s.z), t = thick(s, 9) ?? a, v = 12; s.vx = sin(t) * v; s.vz = cos(t) * v; Sound.play('cart'); }
    s.x += s.vx * dt; s.z += s.vz * dt; const room = s.big > 1 ? 16 : 6, l = hypot(s.vx, s.vz) || 1; let stop = s.life <= 0;
    near(s.x, s.z, .72 * s.big, e => {
      if (s.load.includes(e)) return; if (e.boss || e.still) { if (s.big === 1 || e.boss) stop = true; else hit(e, s.dmg, 'rocket'); return; }
      if (s.load.length < room && e.r < .8 && !e.gold) { s.load.push(e); hit(e, s.dmg * .3, 'rocket'); } else if (!(e.cart > G.t0)) { e.cart = G.t0 + .4; hit(e, s.dmg * .3, 'rocket', s.vz * .5, -s.vx * .5); }
    });
    s.load.forEach((e, i) => { if (e.dead) return; const q = s.big * .3; e.x = s.x + s.vx / l * (i % 3 - 1) * q + s.vz / l * ((i % 2) - .5) * q; e.z = s.z + s.vz / l * (i % 3 - 1) * q - s.vx / l * ((i % 2) - .5) * q; e.held = .1; e.up = .45 * s.big + floor(i / 3) * .3; });
    if (stop) {
      s.life = 0; for (const e of s.load) { e.held = 0; e.up = 0; } blast(s.x, s.z, s.r, s.dmg * (1 + .15 * s.load.length), 'rocket'); for (const e of s.load) if (!e.dead) fling(e, s.vx * 1.2 + rnd(-4, 4), s.vz * 1.2 + rnd(-4, 4), s.dmg * .4, 'rocket');
      if (G.com.party) popBurst(s.x, s.z, lvOf('pop', 'r') * G.st.area, lvOf('pop', 'dmg') * .8, 'combo', made); if (G.com.chain) for (let i = 0; i < 3; i++) { const a = random() * TAU; made.push({ k: 'skin', src: 'combo', x: s.x + cos(a) * 1.5, z: s.z + sin(a) * 1.5, a, life: 8, arm: .35, uses: 1, dmg: lvOf('mine', 'dmg') * .8, r: 0 }); }
    }
  } else if (s.k === 'bowl') {
    s.x += s.vx * dt; s.z += s.vz * dt; s.roll += dt * 22;
    near(s.x, s.z, .6 * s.big * G.st.area, (e, dx, dz) => {
      if (e.ball > G.t0) return; e.ball = G.t0 + .5; if (G.com.curl && !e.still) e.frozen = max(e.frozen, 1.3); hit(e, s.dmg, 'bowl', dx * 5, dz * 5); if (e.still) return;
      const l = hypot(s.vx, s.vz), side = (dx * s.vz - dz * s.vx) / l; if (!(G.com.curl && !e.dead)) fling(e, s.vx * 1.15 + s.vz / l * side * 9, s.vz * 1.15 - s.vx / l * side * 9, s.dmg * .7, 'bowl'); s.pins++; Sound.play('pin');
      if (G.com.bass && s.pins % 4 === 0) { G.fx.push({ k: 'ring', x: s.x, z: s.z, r: 4, t: 0, life: .45, c: col.pink, a: 1 }); near(s.x, s.z, 3.8, (e, dx, dz) => { const l = hypot(dx, dz) || 1; hit(e, lvOf('boom', 'dmg') * 2, 'combo', dx / l * 9, dz / l * 9); }); Sound.play('boom'); }
      if (s.pins === 10) { text(s.x, 2.4, s.z, 10, true); G.fx.push({ k: 'ring', x: s.x, z: s.z, r: 3.4, t: 0, life: .4, c: col.yellow, a: 1 }); if (s.strike) G.w.bowl.t = 0; }
    });
  } else if (s.k === 'box') {
    s.t += dt; near(s.x, s.z, s.r, e => { if (!e.boss && !e.still && !e.gold) e.dance = .12; });
    if ((s.beat -= dt) <= 0) {
      s.beat = .5 / (1 + G.st.haste + (G.ab.rage > 0 ? 1 : 0)); s.kick = s.t; G.fx.push({ k: 'ring', x: s.x, z: s.z, r: s.r, t: 0, life: .42, c: col.pink, a: .8 }); Sound.play('thump'); near(s.x, s.z, s.r, e => hit(e, s.dmg, 'boom'));
      if (G.com.mosh && G.w.saw?.m) for (const m of G.w.saw.m) { G.fx.push({ k: 'ring', x: m.x, z: m.z, r: 2.2, t: 0, life: .3, c: col.violet, a: .9 }); near(m.x, m.z, 2.2, (e, dx, dz) => hit(e, s.dmg * .8, 'combo', dx * 3, dz * 3)); }
    }
    if (s.life <= 0) { if (s.drop) { G.fx.push({ k: 'ring', x: s.x, z: s.z, r: s.r * 1.4, t: 0, life: .5, c: col.pink, a: 1 }, { k: 'boom', x: s.x, z: s.z, r: s.r, t: 0, life: .35 }); near(s.x, s.z, s.r, (e, dx, dz) => { const l = hypot(dx, dz) || 1; hit(e, s.dmg * 9, 'boom'); fling(e, dx / l * 19, dz / l * 19, s.dmg * 2, 'boom'); }); shake = max(shake, .3); Sound.play('boom'); } else bits(s.x, .5, s.z, col.pink, 8, 3); }
  } else if (s.k === 'hook') {
    const p = G.p, e = s.e, d0 = s.dmg, src = s.src || 'rang'; if (s.out && (e.dead || e.under > 0)) s.out = false;
    const gx = s.out ? e.x : p.x, gz = s.out ? e.z : p.z, dx = gx - s.x, dz = gz - s.z, d = hypot(dx, dz) || .01, v = min(d, (s.out ? 25 : 16) * dt); s.x += dx / d * v; s.z += dz / d * v;
    if (s.out && d < .7) { s.out = false; hit(e, d0, src); const take = q => { if (!q.boss && !q.still && !q.gold && !q.dead && q.r < .9 && !(q.held > 0)) s.load.push(q); }; take(e); if (s.net) near(s.x, s.z, 2.3 * G.st.area, q => { if (q !== e) { hit(q, d0 * .5, src); if (s.load.length < 7) take(q); } }); }
    if (!s.out) {
      s.load.forEach((q, i) => { if (q.dead) return; q.held = .1; const a = i * 2.4, o = i ? .55 : 0; q.x = s.x + sin(a) * o; q.z = s.z + cos(a) * o; }); near(s.x, s.z, (s.load.length ? .75 : .4) * G.st.area, q => { if (s.load.includes(q) || q.reel > G.t0) return; q.reel = G.t0 + .3; hit(q, d0 * .75, src, dz / d * 5, -dx / d * 5); });
      if (d < 1.5) { s.life = 0; for (const q of s.load) { q.held = 0; if (!q.dead) { hit(q, d0 * .6, src); fling(q, dx / d * 17 + rnd(-4, 4), dz / d * 17 + rnd(-4, 4), d0 * .9, src, s.pop ? d0 * 1.5 : 0); } } if (s.load.length) Sound.play('toss'); }
    }
  } else if (s.k === 'skin') {
    if ((s.arm -= dt) > 0) return true;
    near(s.x, s.z, .3, e => {
      if (e.slipped > G.t0 || e.still) return; e.slipped = G.t0 + 1; s.uses--; const src = s.src || 'mine', a = atan2(e.x - G.p.x, e.z - G.p.z) + rnd(-.9, .9), v = rnd(13, 18); hit(e, s.dmg * (e.boss ? 2 : 1), src); fling(e, sin(a) * v, cos(a) * v, s.dmg * .8, src); Sound.play('slip'); bits(e.x, .3, e.z, col.yellow, 4, 3);
      if (s.r) { G.fx.push({ k: 'ring', x: s.x, z: s.z, r: s.r, t: 0, life: .4, c: col.white, a: 1 }, { k: 'steam', x: s.x, z: s.z, r: s.r, t: 0, life: .5 }); near(s.x, s.z, s.r, q => { q.slow = 2; hit(q, s.dmg * .8, src); }); Sound.play('splat'); }
      if (s.uses <= 0) { s.life = 0; return false; }
    });
  } else if (s.k === 'snow') {
    s.size += s.grow * dt; s.x += s.vx * dt; s.z += s.vz * dt; s.roll += dt * 7 / s.size; const R = s.size * G.st.area;
    near(s.x, s.z, R, (e, dx, dz) => { if (e.snow > G.t0) return; e.snow = G.t0 + .4; s.size = min(s.grow > .5 ? 2.6 : 1.5, s.size + .035); e.slow = 2; if (s.cold) e.frozen = max(e.frozen, 1.4); hit(e, s.dmg * (.6 + s.size), 'ice', dx * 4, dz * 4); });
    if (s.life <= 0) { G.fx.push({ k: 'steam', x: s.x, z: s.z, r: R * 2, t: 0, life: .5 }, { k: 'ring', x: s.x, z: s.z, r: R * 2.4, t: 0, life: .4, c: col.ice, a: 1 }); near(s.x, s.z, R * 2, (e, dx, dz) => { e.slow = 2; hit(e, s.dmg * (.6 + s.size), 'ice', dx * 4, dz * 4); }); bits(s.x, .5, s.z, col.white, 10, 4, 1.2); Sound.play('glass'); }
  } else if (s.k === 'drop') {
    s.t += dt; if (s.t >= .55) { s.life = 0; blast(s.x, s.z, 2.8, s.dmg, 'strike'); }
  } else return false;
  return true;
}
function shedAbilities(A, p, dt) {
  if (A.flop && !p.jump) { blast(p.x, p.z, 5, A.flop.pow, 'flop'); G.fx.push({ k: 'ring', x: p.x, z: p.z, r: 7.5, t: 0, life: .55, c: col.blue, a: 1 }); p.safe = max(p.safe, .6); shake = max(shake, .4); A.flop = null; }
  const D = A.ducks; if (!D) return; D.x += D.d * 13 * dt;
  for (let i = 0; i < 9; i++) near(D.x - D.d * (i % 2) * 1.4, duckZ(D, i), 1.35, e => { if (e.duck === D.id) return; e.duck = D.id; hit(e, D.pow, 'ducks', D.d * 15, rnd(-3, 3)); });
  if ((D.end - D.x) * D.d < 0) A.ducks = null;
}
const duckZ = (D, i) => D.z - view.top + 1 + i / 8 * (view.top + view.bot - 1.5);
function drawShed(p, T) {
  const h = G.w.hose;
  if (h?.len > .3 && G.inv.hose) for (let j = 0; j < h.n; j++) {
    const o = jetAngle(j, h.n), seg = h.len / JET; let x0 = p.x + sin(h.trail[0] + o) * .5, z0 = p.z + cos(h.trail[0] + o) * .5, y0 = 1.05;
    for (let i = 1; i <= JET; i++) {
      const a = h.trail[i - 1] + o, d = .5 + seg * i, u = i / JET, x = p.x + sin(a) * d, z = p.z + cos(a) * d, y = 1.05 + sin(u * PI) * .35 - u * u * .85, q = h.wide * (.5 + u * .55), ex = x + (x - x0) * .3, ez = z + (z - z0) * .3; // overlap a little so the bends have no gaps
      B.beam.line(x0, y0, z0, ex, y, ez, q, col.ice, 1); B.beam.line(x0, y0 + q * .3, z0, ex, y + q * .3, ez, q * .6, col.blue, 1); if (i < 10) B.beam.line(x0, y0 + q * .55, z0, ex, y + q * .55, ez, q * .22, col.white, 1);
      x0 = x; z0 = z; y0 = y;
    }
    B.disc.add(x0, .05, z0, 0, h.wide * 2.6, { c: col.blue, a: .45 }); B.ring.add(x0, .06, z0, 0, h.wide * (2 + (T * 4 + j) % 1 * 2.4), { c: col.white, a: 1 - (T * 4 + j) % 1 });
    for (let i = 0; i < 9; i++) { const u = (T * 2.6 + i / 9) % 1, a = i * 2.4 + j; B.spark.add(x0 + cos(a) * u * 1.5, .1 + sin(u * PI) * .8, z0 + sin(a) * u * 1.5, a, .12 * (1.1 - u), { c: i % 2 ? col.white : col.blue, a: .95 }); }
  }
  if (G.inv.wreck && G.w.wreck?.balls) { const r = lvOf('wreck', 'r') * G.st.area; for (const b of G.w.wreck.balls) {
    const dx = b.x - p.x, dz = b.z - p.z, d = hypot(dx, dz) || 1, a = atan2(dx, dz), n = 11;
    B.wreck.add(b.x, r, b.z, a, r * 2, { rx: 1.2 }); for (let i = 0; i < n; i++) { const u = (i + .5) / n, q = .5 + u * (d - .5 - r * .9); B.link.add(p.x + dx / d * q, .85 + (r - .85) * u - sin(u * PI) * .25, p.z + dz / d * q, a + PI / 2, 1.05, { rx: i % 2 ? 1.57 : 0 }); }
    if (b.v > 8) for (let i = 1; i < 4; i++) B.disc.add(b.x - b.vx * i * .035, .05 + i * .002, b.z - b.vz * i * .035, 0, r * (1 - i * .15), { c: col.yellow, a: .3 - i * .06 });
    if (G.com.opener) for (let i = 0; i < 2; i++) { const q = T * 7 + i * PI; B.saw.add(b.x + cos(q) * (r + .75), .7, b.z + sin(q) * (r + .75), T * 24, .85); }
  } }
  for (const s of G.shots) {
    if (s.k === 'pop' && s.t >= 0) B.pop.add(s.x, s.y, s.z, atan2(s.x1 - s.x0, s.z1 - s.z0), s.mini ? .55 : 1.15, { rx: min(1, s.t) * 1.9, b: .25 });
    else if (s.k === 'pot') B.pot.add(s.x, s.y, s.z, s.t * 5, 1.15 * (s.big || 1), { rx: s.t * 7 });
    else if (s.k === 'gnome') { const k = min(1, s.t * 5, s.life * 4), t = s.t - (s.throwT ?? -9), hop = t < .25 ? sin(t / .25 * PI) : 0; B.gnome.add(s.x, hop * .3, s.z, s.dir, 1.25 * k * s.big, { rx: hop * .25, b: s.evo && s.life < 1 ? .5 + .5 * sin(T * 30) : 0 }); B.ring.add(s.x, .05, s.z, 0, .62 * k, { c: col.green, a: .7 }); }
    else if (s.k === 'cart') { B.trolley.add(s.x, abs(sin(s.t * 30)) * .05, s.z, atan2(s.vx, s.vz), 1.25 * s.big); }
    else if (s.k === 'bowl') { B.bowl.add(s.x, .55 * s.big, s.z, atan2(s.vx, s.vz), 1.15 * s.big, { rx: s.roll }); for (let i = 1; i < 4; i++) B.disc.add(s.x - s.vx * i * .04, .05 + i * .002, s.z - s.vz * i * .04, 0, .5 * s.big * (1 - i * .15), { c: col.violet, a: .3 - i * .06 }); }
    else if (s.k === 'box') { const k = min(1, s.t * 6, s.life * 5), q = 1 + .25 * max(0, 1 - (s.t - (s.kick || 0)) * 6); B.boombox.add(s.x, 0, s.z, 0, 1.15 * k, { sy: 1.15 * k * q }); B.disc.add(s.x, .035, s.z, 0, s.r * k, { c: SPARK[floor(T * 4) % 5], a: .2 }); for (let i = 0; i < 6; i++) { const a = T * 1.3 + i * TAU / 6; B.disc.add(s.x + sin(a) * s.r * .66, .04, s.z + cos(a) * s.r * .66, 0, s.r * .2 * k, { c: SPARK[(i + floor(T * 4)) % 5], a: .55 }); } }
    else if (s.k === 'hook') { B.hook.add(s.x, .9, s.z, atan2(s.x - p.x, s.z - p.z), 1.4); if (s.net && !s.out) { B.disc.add(s.x, .06, s.z, 0, 1.3, { c: col.white, a: .3 }); B.ring.add(s.x, .07, s.z, 0, 1.3, { c: col.white, a: .8 }); } let x0 = p.x, y0 = 1.5, z0 = p.z; for (let i = 1; i <= 4; i++) { const u = i / 4, x = p.x + (s.x - p.x) * u, y = 1.5 - .1 * u + sin(u * PI) * .5, z = p.z + (s.z - p.z) * u; B.beam.line(x0, y0, z0, x, y, z, .05, col.white, .95); x0 = x; y0 = y; z0 = z; } }
    else if (s.k === 'skin') B.skin.add(s.x, 0, s.z, s.a, 1.15 * min(1, (.3 - s.arm) * 5 + .2, s.life * 3));
    else if (s.k === 'snow') B.snowball.add(s.x, s.size, s.z, atan2(s.vx, s.vz), s.size * 2 * G.st.area, { rx: s.roll });
    else if (s.k === 'drop') { const u = s.t / .55; B[['sofa', 'fridge', 'piano'][s.m]].add(s.x, 13 * (1 - u * u), s.z, s.a, 1.5, { rx: (1 - u) * .7 }); B.disc.add(s.x, .06, s.z, 0, 1.5 * u, { c: col.ink, a: .45 }); }
  }
  if (G.inv.saw && G.w.saw?.m) { const r = lvOf('saw', 'r') * G.st.area; for (const m of G.w.saw.m) B.mower.add(m.x, abs(sin(T * 24)) * .03, m.z, m.d * PI / 2 - clamp(m.to - m.z, -.7, .7) * m.d, r * 1.35); }
  if (G.inv.fire && G.w.fire?.pts) { const P = G.w.fire.pts, hot = G.evo.fire, life = lvOf('fire', 'n') * G.st.dur; for (let i = 0; i < P.length; i++) { const q = P[i], u = 1 - (T - q.t) / life; if (i) B.beam.line(P[i - 1].x, .05, P[i - 1].z, q.x, .05, q.z, .16, i > P.length - 4 ? col.yellow : col.dirt, .9); B.flame.add(q.x, .03, q.z, i, .34 * min(1, u * 5 + .1), { sy: (.55 + .22 * sin(T * 13 + i * 2)) * min(1, u * 5 + .1), rx: -.3, c: i % 3 ? hot === 1 ? col.pink : col.orange : hot === 2 ? col.red : col.yellow, a: .9 }); } }
  if (G.inv.bolt && G.w.bolt?.poles) {
    for (const q of G.w.bolt.poles) { const k = min(1, (T - q.born) * 6); B.pole.add(q.x, 0, q.z, 0, 1.1 * k); if (G.evo.bolt === 2) B.ring.add(q.x, .06, q.z, 0, 4.2 * G.st.area, { c: col.blue, a: .35 }); }
    for (const [a, b] of G.w.bolt.lines || []) { const n = 5, y0 = a === p ? 1.1 : 2, y1 = b === p ? 1.1 : 2; let l = [a.x, y0, a.z]; for (let i = 1; i <= n && B.beam.n < 230; i++) { const u = i / n, j = i < n ? .16 : 0, q = [a.x + (b.x - a.x) * u + sin(T * 40 + i * 5) * j, y0 + (y1 - y0) * u - sin(u * PI) * .9 + cos(T * 33 + i * 3) * j, a.z + (b.z - a.z) * u]; B.beam.line(...l, ...q, .24, col.deep, .45); B.beam.line(...l, ...q, .09, col.white, 1); l = q; } }
  }
  if (G.inv.drone && G.w.drone?.birds) { const K = G.evo.drone === 1 ? B.gull : B.pigeon, s = G.evo.drone === 1 ? 1.9 : 1.35; for (const b of G.w.drone.birds) K.add(b.x, b.y + (b.on ? .1 : 0), b.z, b.dir - PI / 2, s, { a: b.on ? T * 9 + b.i : T * 26 + b.i, rx: 0, sy: s * (b.on ? 1 + .25 * sin(T * 22 + b.i) : 1) }); }
  if (G.inv.laser && G.w.laser?.spots) { const r = lvOf('laser', 'r') * G.st.area; for (const s of G.w.laser.spots) { const h = min(1, s.heat / 3), c = h > .6 ? col.white : col.yellow; B.lens.add(s.x, 3.1 + sin(T * 3 + s.i) * .1, s.z + .3, 0, 1.3); B.beam.line(s.x, .05, s.z, s.x, 3.1, s.z + .3, r * .45, col.yellow, .22 + h * .2); B.disc.add(s.x, .06, s.z, 0, r, { c: col.orange, a: .35 + h * .3 }); B.disc.add(s.x, .07, s.z, 0, r * (.35 + h * .3), { c, a: .9 }); B.glow.add(s.x, .08, s.z, 0, r * 2.4, { c: col.orange, a: .35 + h * .35 }); } }
  for (const f of G.fx) {
    const u = f.t / f.life;
    if (f.k === 'pop') {
      const e = 1 - (1 - u) ** 4, fall = u * u * 2.6; if (u < .14) B.orb.add(f.x, 2.4, f.z, 0, f.r * (.25 + u), { c: f.c, a: .55 * (1 - u * 7) }); B.disc.add(f.x, .05, f.z, 0, f.r, { c: f.c, a: .32 * (1 - u) });
      for (let i = 0; i < f.n; i++) { const a = i * 2.39996, q = sqrt((i + .5) / f.n), y = 2.6 + (1 - q) * 1.6 * e - fall, x = f.x + cos(a) * q * f.r * e * 1.1, z = f.z + sin(a) * q * f.r * e * 1.1; B.spark.add(x, max(.1, y), z, a, .2 * (1.15 - u), { sy: .42 * (1.15 - u), c: i % 3 ? i % 2 ? f.c : f.c2 : col.white, a: 1 }); }
    }
    if (f.k === 'loop') { B.disc.add(f.x, .05, f.z, 0, f.r * 1.1, { c: col.yellow, a: .6 * (1 - u) }); f.pts.forEach(([x, z], i) => { const g = clamp(u * 1.4 - (i % 5) * .05, 0, 1); B.flame.add(x, .02, z, i, .75 * (1 - g), { sy: 3.4 * sin(g * PI), rx: -.2, c: i % 3 ? f.evo === 1 ? col.pink : col.orange : col.yellow, a: .95 }); }); }
    if (f.k === 'steam') { B.disc.add(f.x, .06, f.z, 0, f.r * sqrt(u), { c: f.wet ? col.blue : col.white, a: .6 * (1 - u) }); for (let i = 0; i < 5 && B.orb.n < 50; i++) { const a = i * 1.257; B.orb.add(f.x + cos(a) * f.r * .6 * sqrt(u), .3 + u * (f.wet ? .5 : 2), f.z + sin(a) * f.r * .6 * sqrt(u), 0, f.r * .32 * (.4 + u), { c: f.wet ? col.blue : col.white, a: .5 * (1 - u) }); } }
  }
  const D = G.ab.ducks; if (D) for (let i = 0; i < 9; i++) { const x = D.x - D.d * (i % 2) * 1.4, z = duckZ(D, i), q = sin(T * 13 + i * 2); B.duck.add(x, abs(q) * .35, z, D.d * PI / 2, 3.4, { rx: q * .12 }); B.ring.add(x - D.d, .06, z, 0, 1.2 + abs(q) * .5, { c: col.blue, a: .5 }); }
}
function zap(x, y, z, x2, y2, z2, w) {
  const pts = [[x, y, z]], n = 6; for (let i = 1; i < n; i++) { const t = i / n; pts.push([x + (x2 - x) * t + rnd(-.5, .5), y + (y2 - y) * t, z + (z2 - z) * t + rnd(-.3, .3)]); } pts.push([x2, y2, z2]);
  G.fx.push({ k: 'zap', pts, w, t: 0, life: .18 });
}
function spill(e, dmg, made) { // the nails stuck in it fly out again
  const m = min(14, e.nails * (G.evo.nail === 2 ? 3 : 1) + 1), o = random() * TAU; e.nails = 0; if (G.shots.length > 260) return;
  for (let i = 0; i < m; i++) { const a = o + i / m * TAU; made.push({ k: 'nail', spill: true, x: e.x, y: .9, z: e.z, vx: sin(a) * 17, vz: cos(a) * 17, life: .24, dmg: dmg * (G.evo.nail === 2 ? .8 : .6), pierce: 1, hit: [e] }); }
}
function shots(dt) {
  const p = G.p, made = [];
  for (const s of G.shots) {
    s.life -= dt;
    if (shedShot(s, dt, made)) continue;
    if (s.hit) {
      s.x += s.vx * dt; s.z += s.vz * dt;
      near(s.x, s.z, .22, e => { if (s.hit.includes(e)) return; s.hit.push(e); if (s.k === 'shot') { e.paint = G.t0 + 5; e.paintC = s.c; } const h = .1 * (s.push || 1); hit(e, s.dmg, s.k, s.vx * h, s.vz * h); if (s.k === 'nail' && !s.spill && !e.still) { e.nails = (e.nails || 0) + 1; if (e.dead || e.nails > 3) spill(e, s.dmg, made); } if (s.k === 'shot' && G.com.shells && random() < .25) { let o = null; near(e.x, e.z, 4, q => { if (q !== e && !q.still && random() < .4) { o = q; return false; } }); if (o) { zap(e.x, .9, e.z, o.x, .9, o.z, .08); hit(o, lvOf('bolt', 'dmg') * 1.4, 'combo'); } } if (--s.pierce <= 0) { s.life = 0; return false; } });
    }
  }
  G.shots = G.shots.filter(s => s.life > 0); G.shots.push(...made);
  for (const f of G.fires) {
    f.t += dt; if (f.gas) { const e = nearest(f.x, f.z, 9); if (e) { const l = hypot(e.x - f.x, e.z - f.z) || 1; f.x += (e.x - f.x) / l * 2.4 * dt; f.z += (e.z - f.z) / l * 2.4 * dt; } }
    if ((f.tick -= dt) <= 0) { f.tick = .4; near(f.x, f.z, f.r, e => { if (f.gas) e.slow = .6; hit(e, f.dmg, f.src ? f.src : f.gas ? 'gas' : f.combo ? 'combo' : f.pet ? 'chick' : f.oil ? 'barrel' : 'fire'); }); }
  }
  if (G.com.leak) for (const f of G.fires) if (f.gas && f.t > .4) for (const q of G.fires) if (!q.gas && hypot(f.x - q.x, f.z - q.z) < f.r + q.r * .7) { f.t = f.life; blast(f.x, f.z, f.r * 1.7, (f.dmg + q.dmg) * 4, 'combo'); break; }
  G.fires = G.fires.filter(f => f.t < f.life);
}

// ---------- Enemies ----------
function bossMove(e, dt) {
  if (e.frozen > 0) { e.frozen -= dt; dt *= .35; }
  const p = G.p, dx = p.x - e.x, dz = p.z - e.z, l = hypot(dx, dz) || 1; e.mt -= dt;
  if (!e.mad && e.hp < e.max / 2) { // second half of the fight
    e.mad = true; e.sp *= 1.2; e.mode = 'walk'; e.mt = 1; e.tint = col.mad; banner(`${e.boss.name} is furious`); Sound.play('warn'); shake = .6; G.slowmo = .5;
    G.fx.push({ k: 'ring', x: e.x, z: e.z, r: 9, t: 0, life: .6, c: col.red, a: 1 }); if (l < 4) { p.vx += dx / l * 16; p.vz += dz / l * 16; } if (G.p.hp < G.st.max * .6) drop('meat', G.arena?.x ?? p.x, G.arena?.z ?? p.z);
  }
  if (e.mode === 'walk') { e.dir = atan2(dx, dz); e.x += dx / l * e.sp * dt; e.z += dz / l * e.sp * dt; if (e.mt <= 0) { e.mode = e.boss.moves[e.mi++ % e.boss.moves.length]; e.mt = e.mad ? .7 : .85; e.again = e.mad && e.mode === 'charge' ? 2 : 0; e.dir = atan2(dx, dz); e.act = false; } }
  else if (e.mode === 'charge') { if (e.mt <= 0) { e.mode = 'dash'; e.mt = .62; Sound.play('boom'); } }
  else if (e.mode === 'dash') { e.x += sin(e.dir) * 19 * dt; e.z += cos(e.dir) * 19 * dt; bits(e.x, .2, e.z, col.white, 1, 2); if (e.mt <= 0) { if (e.again-- > 0) { e.mode = 'charge'; e.mt = .5; e.dir = atan2(dx, dz); } else { e.mode = 'walk'; e.mt = e.mad ? rnd(1.6, 2.2) : rnd(1.4, 2.2); } shake = max(shake, .25); } }
  else if (e.mode === 'spiral') { if (!e.act) { e.act = true; e.mt = 2; e.sa = random() * TAU; e.st = 0; } if ((e.st -= dt) <= 0) { e.st = .1; e.sa += .42; for (const q of [0, PI]) glob(e.x, e.z, e.sa + q, 5, e.dmg * .55); } if (e.mt <= 0) { e.mode = 'walk'; e.mt = rnd(1.4, 2.2); } }
  else if (SIGNATURE[e.mode]) signature(e);
  else if (e.mt <= 0) {
    if (e.mode === 'slam') for (let i = 0; i < 6; i++) { const a = random() * TAU, q = i ? rnd(1.5, 6) : 0; G.marks.push({ x: p.x + cos(a) * q, z: p.z + sin(a) * q, r: 2, t: 1.05 + i * .13, dmg: e.dmg }); }
    else if (e.mode === 'burst') { const n = e.boss.big || e.final && e.boss === BOSSES[2] ? 18 : 13, o = random(); for (let i = 0; i < n; i++) glob(e.x, e.z, (i + o) / n * TAU, 5.4, e.dmg * .6); if (e.mad) for (let i = 0; i < n; i++) glob(e.x, e.z, (i + o + .5) / n * TAU, 3.4, e.dmg * .6); }
    else for (let i = 0; i < 12; i++) { const a = i / 12 * TAU; foe('runner', G.arena.x + cos(a) * 11.5, G.arena.z + sin(a) * 11.5); }
    e.mode = 'walk'; e.mt = rnd(1.4, 2.2); Sound.play('glass');
  }
  const A = G.arena; if (A) { const ax = e.x - A.x, az = e.z - A.z, d = hypot(ax, az), m = A.r - e.r; if (d > m) { e.x = A.x + ax / d * m; e.z = A.z + az / d * m; } }
}
function glob(x, z, a, v, dmg) { if (G.globs.length < 150) G.globs.push({ x, z, vx: sin(a) * v, vz: cos(a) * v, dmg, life: 5 }); }
function foes(dt) {
  const p = G.p, F = G.foes, far = view.far + 9;
  regrid();
  for (let i = 0; i < F.length; i++) {
    const e = F[i]; if (e.dead) continue; e.flash = max(0, e.flash - dt * 9);
    const van = G.van && !G.ab.decoy && e.ph0 < .5 && !e.gold && !e.still ? G.van : null, goal = van || (G.ab.decoy && !e.boss ? G.ab.decoy : p); let dx = goal.x - e.x, dz = goal.z - e.z, d = hypot(dx, dz) || .001;
    if (e.still) { if (e.k === 'crate' && hypot(p.x - e.x, p.z - e.z) < 1.1) kill(e); else if (d > 45) e.dead = true; continue; }
    if (e.held > 0) { e.held -= dt; e.kx = e.kz = 0; e.fly = null; continue; }
    if (e.fly) { const f = e.fly; f.t -= dt; e.x += f.vx * dt; e.z += f.vz * dt; e.dir += dt * 15; e.kx = e.kz = 0; bump(e, e.x, e.z, f.vx, f.vz, f.d, f.src); const wall = collide(e, e.r * .8); if (wall || f.t <= 0) { e.fly = null; if (f.pop) blast(e.x, e.z, 2.3 * G.st.area, f.pop, f.src); else if (wall) hit(e, f.d * 1.5, f.src); } continue; }
    if (e.dance > 0) { e.dance -= dt; e.kx = e.kz = 0; e.dir = sin(G.t0 * 6 + e.ph0 * 9) * 1.3; e.ph += dt * 13; continue; }
    if (e.frozen > 0 && !e.boss) { e.frozen -= dt; e.kx = e.kz = 0; continue; }
    if (e.k === 'bomber') { if (e.fuse) { e.flash = .5 + .5 * sin(e.fuse * 40); if ((e.fuse -= dt) <= 0) { if (hypot(p.x - e.x, p.z - e.z) < 2.3) hurtHero(e.dmg); G.fx.push({ k: 'boom', x: e.x, z: e.z, r: 2.3, t: 0, life: .34 }); Sound.play('boom'); kill(e, true); continue; } } else if (d < 1.7) e.fuse = .65; }
    if (e.gold) { // runs away, dropping coins
      e.gold -= dt; if (e.gold <= 0 || d > 26) { e.dead = true; if (e.gold <= 0) G.fx.push({ k: 'ring', x: e.x, z: e.z, r: 2, t: 0, life: .4, c: col.yellow, a: 1 }); continue; }
      if ((e.cool -= dt) <= 0) { e.cool = 1.3; drop('coin', e.x, e.z); } e.turn = (e.turn || 0) + rnd(-3, 3) * dt; const l = atan2(-dx, -dz) + e.turn * .8, v = e.sp * (e.slow ? .6 : 1); e.slow = max(0, e.slow - dt); e.x += (sin(l) * v + e.kx * .3) * dt; e.z += (cos(l) * v + e.kz * .3) * dt; const f = Math.exp(-9 * dt); e.kx *= f; e.kz *= f; e.dir = l; e.ph += dt * v * 3; if (collide(e, .4)) e.turn += dt * 6; continue;
    }
    if (e.boss) bossMove(e, dt);
    else {
      if (d > far && !G.arena) { const [x, z] = rim(); e.x = goal.x + x; e.z = goal.z + z; continue; } // bring stragglers back around
      e.slow = max(0, e.slow - dt);
      if (e.affix && d < 13 && (e.power = (e.power ?? 2) - dt) <= 0) {
        if (e.affix === 'volatile') { e.power = 1.1; G.marks.push({ x: e.x, z: e.z, r: 1.7, t: 1, dmg: e.dmg * .8 }); }
        else if (e.affix === 'leader') { e.power = 5; for (let n = 0; n < 5; n++) foe('runner', e.x + rnd(-1.5, 1.5), e.z + rnd(-1.5, 1.5)); G.fx.push({ k: 'ring', x: e.x, z: e.z, r: 3, t: 0, life: .4, c: col.violet, a: 1 }); }
        else e.power = 9;
      }
      let v = e.sp * (e.slow ? .55 : 1) * (e.fuse ? .3 : 1);
      if (e.affix) trick(e, dt, d);
      if (e.hype > 0) { e.hype -= dt; v *= 1.22; }
      if (HABITS[e.k]) { const m = HABITS[e.k](e, dt, goal, d); if (m === null) continue; v *= m; }
      if (e.k === 'spitter') { if (d < 6.5) v *= d < 5 ? -.5 : 0; if (d < 10 && (e.cool -= dt) <= 0) { e.cool = e.elite ? 1.4 : 3.2; const a = atan2(dx, dz); for (const q of e.elite ? [-.3, 0, .3] : [0]) glob(e.x, e.z, a + q, 6, e.dmg); } }
      e.x += (dx / d * v + e.kx) * dt; e.z += (dz / d * v + e.kz) * dt;
      const f = Math.exp(-9 * dt); e.kx *= f; e.kz *= f;
      // stay out of each other: only the grid cell the enemy stands in
      const c = cell(e.x - ox) + cell(e.z - oz) * GN; let n = 0;
      for (let j = head[c]; j >= 0 && n < 7; j = nxt[j], n++) { const o = F[j]; if (j === i || o.dead) continue; const qx = e.x - o.x, qz = e.z - o.z, m = (e.r + o.r) * .92, q = qx * qx + qz * qz; if (q < m * m && q > 1e-6) { const l = sqrt(q), h = (m - l) * min(1, dt * 9) * (o.r > e.r * 1.3 ? 1 : .5); e.x += qx / l * h; e.z += qz / l * h; } }
      if (world === 2 || world === 3) for (const q of tileAt(e.x, e.z).pads) { const qx = q.x - e.x, qz = q.z - e.z; if (qx * qx + qz * qz < q.r * q.r) e.slow = max(e.slow, .1); }
      if (van) { // stops at the bodywork and hits it
        const q = 1.55 + e.r; if (d < q) { e.x = van.x - dx / d * q; e.z = van.z - dz / d * q; if (e.k === 'bomber') { if (!e.fuse) e.fuse = .65; if (e.fuse < .05) vanHit(e, e.dmg * 4); } else if (e.bite <= 0) { e.bite = .7; vanHit(e, e.dmg); } }
      }
      const wall = collide(e, e.r * .8);
      if (wall) { const w = e.wallAt, slide = v * dt * .9; if (wall === 'z') e.x += (abs(goal.x - w[0]) > w[2] ? Math.sign(dx) : e.ph0 > .5 ? 1 : -1) * slide; else e.z += (abs(goal.z - w[1]) > w[3] ? Math.sign(dz) : e.ph0 > .5 ? 1 : -1) * slide; } // walk around shops
      const t = atan2(dx, dz) - e.dir; e.dir += atan2(sin(t), cos(t)) * min(1, dt * 8); e.ph += dt * v * 3.4 / e.s;
    }
    if (e.boss) e.ph += dt * (e.mode === 'dash' ? 22 : 7);
    dx = p.x - e.x; dz = p.z - e.z; const q = e.r + .36; if ((e.bite -= dt) <= 0 && dx * dx + dz * dz < q * q && e.k !== 'bomber') { e.bite = .7; hurtHero(e.dmg); }
    if (G.ab.shield > 0 && !e.boss && hypot(dx, dz) < 1.9 + e.r) { const l = hypot(dx, dz) || 1; if (e.k === 'brute' || e.elite) { e.kx = -dx / l * 9; e.kz = -dz / l * 9; } else fling(e, -dx / l * 16, -dz / l * 16, 9 * hpScale(min(G.t, 210)), 'shield'); Sound.play('slip'); }
  }
  G.foes = F.filter(e => !e.dead);
  regrid(); // the list just moved up, so the old grid would point weapons at the wrong zombies
  for (const s of G.globs) { s.x += s.vx * dt; s.z += s.vz * dt; s.life -= dt; if (hypot(s.x - p.x, s.z - p.z) < .58) { s.life = 0; hurtHero(s.dmg); bits(s.x, .7, s.z, col.acid, 6); } }
  G.globs = G.globs.filter(s => s.life > 0);
}
// ---------- What the special kinds do. Each returns a speed factor, or null when it moves by itself ----------
const aimed = k => { let n = 0; for (const m of G.marks) if (m.kind === k) n++; return n; }; // never too many circles at once
const markAt = (e, x, z, r, t) => G.marks.push({ x, z, r, t, dmg: e.dmg, by: e, kind: e.k });
const HABITS = {
  leaper(e, dt, goal, d) {
    if (!e.act) {
      if ((e.cool -= dt) <= 0 && d > 3 && d < 8.5) { if (aimed('leaper') > 2) { e.cool = .6; return 1; } e.act = 1.25; e.x0 = e.x; e.z0 = e.z; e.x1 = goal.x; e.z1 = goal.z; e.dir = atan2(goal.x - e.x, goal.z - e.z); markAt(e, goal.x, goal.z, 1.5, 1.25); return null; }
      return 1;
    }
    e.act -= dt; e.kx = e.kz = 0; const u = clamp(1 - e.act / .45, 0, 1); // crouch first, then fly
    e.x = e.x0 + (e.x1 - e.x0) * u; e.z = e.z0 + (e.z1 - e.z0) * u; e.lift = sin(u * PI) * 2.6;
    if (e.act <= 0) { e.act = 0; e.lift = 0; e.cool = rnd(3, 4.5); e.bite = .7; e.slow = .8; collide(e, e.r * .8); }
    return null;
  },
  drummer(e, dt, goal, d) {
    if ((e.cool -= dt) <= 0 && d < 14) {
      e.cool = 3; e.beat = 1; G.fx.push({ k: 'ring', x: e.x, z: e.z, r: 4.6, t: 0, life: .55, c: col.yellow, a: 1 });
      near(e.x, e.z, 4.6, o => { if (o === e || o.still || o.boss) return; o.hype = 3.1; o.hp = min(o.max, o.hp + o.max * (o.elite ? .03 : .15)); });
    }
    e.beat = max(0, (e.beat || 0) - dt * 3); return d < 5 ? -.6 : d < 6.5 ? 0 : 1;
  },
  digger(e, dt, goal, d) {
    if (e.rest > 0) { e.rest -= dt; return 0; }
    if (!e.act) {
      if ((e.cool -= dt) <= 0 && d < 10) { if (aimed('digger') > 1) { e.cool = .8; return 1; } e.act = 1.5; e.under = .01; const v = G.p, k = goal === v ? .5 : 0; e.x0 = e.x; e.z0 = e.z; e.x1 = goal.x + (v.vx || 0) * k; e.z1 = goal.z + (v.vz || 0) * k; const at = { x: e.x1, z: e.z1 }; collide(at, .5); e.x1 = at.x; e.z1 = at.z; markAt(e, e.x1, e.z1, 1.6, 1.5); bits(e.x, .2, e.z, col.dirt, 10, 3); return null; }
      return 1;
    }
    e.act -= dt; e.kx = e.kz = 0; const u = clamp(1 - e.act / 1.5, 0, 1); e.under = 1; e.x = e.x0 + (e.x1 - e.x0) * u; e.z = e.z0 + (e.z1 - e.z0) * u;
    if (e.act <= 0) { e.act = e.under = 0; e.rest = 1.7; e.cool = rnd(3.5, 5); e.bite = 1; bits(e.x, .2, e.z, col.dirt, 16, 5); }
    return null;
  },
  thrower(e, dt, goal, d) {
    if ((e.cool -= dt) <= 0 && d < 11) {
      if (aimed('thrower') > 1) e.cool = .7;
      else { e.cool = rnd(3.6, 4.6); const x = goal.x + rnd(-.6, .6), z = goal.z + rnd(-.6, .6); G.marks.push({ x, z, r: 1.6, t: 1.3, dmg: e.dmg, kind: 'thrower' }); if (G.hz.length < 24) G.hz.push({ k: 'goo', x, z, r: 1.6, t: 1.3, life: 3.2, x0: e.x, z0: e.z }); }
    }
    return d < 6 ? -.6 : d < 8 ? 0 : 1;
  },
};
function trick(e, dt, d) { // the elite powers that need a clock of their own
  if (e.bubble > 0) e.bubble -= dt;
  if (d > 13 || (e.trick = (e.trick ?? 2) - dt) > 0) return;
  if (e.affix === 'bubble') { e.trick = 5; e.bubble = 2; }
  else if (e.affix === 'stormy') { e.trick = 3.8; const a = atan2(G.p.x - e.x, G.p.z - e.z); for (const q of [0, PI / 2]) lane(e.x, e.z, a + q, 1.3, 20, 1.15, e.dmg, col.red, e); }
  else e.trick = 99;
}

// ---------- Hazards: girders, tyres, stamps, hooks and hoops. `t` counts down to the moment they strike ----------
function lane(x, z, dir, w, len, t, dmg, c, by) { G.hz.push({ k: 'lane', x, z, dir, w, len, t, life: .35, dmg, c, by }); }
// The one move each street boss has to itself: how long it stands still, a hint, and what it does
const SIGNATURE = {
  girders: { time: 1.7, tip: 'Stand between the red lanes before the girders land', go(e) {
    const p = G.p, a = random() * PI; for (let n = 0; n < (e.mad ? 2 : 1); n++) for (const q of [-1, 0, 1]) { const b = a + n * PI / 2; lane(p.x + cos(b) * q * 4.6, p.z - sin(b) * q * 4.6, b, 2.1, 26, 1.3 + n * .9, e.dmg, col.orange); }
  } },
  tyres: { time: 1.6, tip: 'The tyres bounce off the fence. Watch the lines and step aside', go(e) {
    const n = e.mad ? 5 : 3, a = atan2(G.p.x - e.x, G.p.z - e.z); for (let i = 0; i < n; i++) { const b = a + (i - (n - 1) / 2) * .5; G.hz.push({ k: 'tyre', x: e.x, z: e.z, vx: sin(b) * 8, vz: cos(b) * 8, t: .9, life: 5.5, dmg: e.dmg * .8, roll: 0 }); }
  } },
  decree: { time: 2.6, tip: 'Get into a green circle before the stamp comes down', go(e) {
    const A = G.arena || e, p = G.p, safe = [], a = random() * TAU; for (let i = 0; i < (e.mad ? 1 : 2); i++) { let x = p.x + sin(a + i * 2.6) * 5, z = p.z + cos(a + i * 2.6) * 5; const d = hypot(x - A.x, z - A.z); if (d > 9.5) { x = A.x + (x - A.x) / d * 9.5; z = A.z + (z - A.z) / d * 9.5; } safe.push({ x, z }); }
    G.hz.push({ k: 'stamp', x: A.x, z: A.z, r: 13, safe, sr: 2.5, t: 2.4, life: .3, dmg: e.dmg * 1.1 });
  } },
  hook: { time: 4.9, tip: 'The hook swings around the boss. Step inside the white ring', go(e) {
    const a = atan2(G.p.x - e.x, G.p.z - e.z), way = random() < .5 ? 1 : -1; for (let i = 0; i < (e.mad ? 2 : 1); i++) G.hz.push({ k: 'hook', x: e.x, z: e.z, a: a - way * 1.6 + i * PI, w: way * 1.5, r0: 4.4, t: 1.2, life: e.mad ? 2.6 : 3.6, dmg: e.dmg });
  } },
  hoops: { time: 3, tip: 'The hoop of fire closes in. Slip out through the gap', go(e) {
    const A = G.arena || e, p = G.p, to = atan2(A.x - p.x, A.z - p.z); for (let i = 0; i < (e.mad ? 2 : 1); i++) G.hz.push({ k: 'hoop', x: p.x, z: p.z, R: 7, gap: to + rnd(-.7, .7) + i * .9, t: .9 + i * 1.5, life: 2.6, dmg: e.dmg });
  } },
};
function signature(e) {
  const S = SIGNATURE[e.mode];
  if (!e.act) { e.act = true; e.mt = S.time; S.go(e); tip(e.mode, S.tip); Sound.play('warn'); }
  else if (e.mt <= 0) { e.mode = 'walk'; e.mt = rnd(1.4, 2.2); }
}
const inGap = (h, x, z) => { const a = atan2(x - h.x, z - h.z) - h.gap; return abs(atan2(sin(a), cos(a))) < .55; };
function hazards(dt) {
  const p = G.p, H = G.hz ||= [];
  for (const m of G.marks) if (m.by && (m.by.dead || m.by.frozen > 0)) { m.t = 0; const e = m.by; e.act = e.under = e.lift = 0; e.cool = 2; } // beaten or frozen in time: no strike
  if (G.marks.some(m => m.t === 0)) G.marks = G.marks.filter(m => m.t !== 0);
  if (!H.length) return; if (G.ending) { H.length = 0; return; }
  for (const h of H) {
    if (h.k !== 'goo' && !h.by && !G.boss || h.by && (h.by.dead || h.by.frozen > 0)) { h.life = 0; continue; }
    const first = h.t > 0; h.t -= dt; if (h.t > 0) continue; h.life -= dt; h.rest = (h.rest || 0) - dt;
    const dx = p.x - h.x, dz = p.z - h.z, d = hypot(dx, dz); let on = false;
    if (h.k === 'lane') { if (first) { on = abs(dx * cos(h.dir) - dz * sin(h.dir)) < h.w / 2 + .2 && abs(dx * sin(h.dir) + dz * cos(h.dir)) < h.len / 2; if (seen(h, 6)) shake = max(shake, .2); Sound.play(h.by ? 'zap' : 'boom'); } }
    else if (h.k === 'stamp') { if (first) { on = d < h.r + 1 && !h.safe.some(s => hypot(s.x - p.x, s.z - p.z) < h.sr); shake = max(shake, .5); Sound.play('boom'); } }
    else if (h.k === 'tyre') {
      h.x += h.vx * dt; h.z += h.vz * dt; h.roll += dt * 10; on = d < .95; const A = G.arena;
      if (A) { const ax = h.x - A.x, az = h.z - A.z, q = hypot(ax, az), out = (h.vx * ax + h.vz * az) / (q || 1); if (q > A.r - .7 && out > 0) { h.vx -= 2 * out * ax / q; h.vz -= 2 * out * az / q; Sound.play('jump'); } }
    } else if (h.k === 'hook') { h.a += h.w * dt; const q = atan2(dx, dz) - h.a; on = d > h.r0 && abs(atan2(sin(q), cos(q))) * d < .75; }
    else if (h.k === 'hoop') { const R = h.R * max(0, h.life / 2.6); on = R > .1 && abs(d - R) < .4 && (d < .4 || !inGap(h, p.x, p.z)); }
    if (on && h.rest <= 0) { h.rest = 1.2; hurtHero(h.dmg); }
  }
  G.hz = H.filter(h => h.life > 0);
}
function drawHazards(T) {
  for (const h of G.hz || []) {
    const wait = h.t > 0;
    if (h.k === 'goo') {
      if (wait) { const u = 1 - h.t / 1.3; B.jam.add(h.x0 + (h.x - h.x0) * u, 1.3 + sin(u * PI) * 3.4 - u, h.z0 + (h.z - h.z0) * u, T * 9, 1.6, { rx: T * 8, b: .15 }); }
      else { const a = min(1, h.life * 2); B.disc.add(h.x, .028, h.z, 0, h.r, { c: col.jam, a: .75 * a }); B.disc.add(h.x - .4, .031, h.z - .3, 0, h.r * .45, { c: col.pink, a: .7 * a }); }
    } else if (h.k === 'lane') {
      if (wait) { B.beam.add(h.x, .05, h.z, h.dir, h.w, { sy: .02, sz: h.len, c: col.red, a: .22 + .3 * clamp(1 - h.t, 0, 1) }); if (!h.by && h.t < .3) B.beam.add(h.x, .4 + h.t * 30, h.z, h.dir, h.w * .55, { sy: .5, sz: h.len * .9, c: h.c, a: 1 }); }
      else if (h.by) B.beam.add(h.x, .3, h.z, h.dir, h.w * (.4 + h.life), { sy: .3, sz: h.len, c: col.white, a: h.life * 2.5 });
      else { B.beam.add(h.x, .3, h.z, h.dir, h.w * .55, { sy: .5, sz: h.len * .9, c: h.c, a: min(1, h.life * 6) }); B.beam.add(h.x, .04, h.z, h.dir, h.w, { sy: .02, sz: h.len, c: col.yellow, a: h.life * 2 }); }
    } else if (h.k === 'tyre') {
      const a = atan2(h.vx, h.vz); if (wait) B.beam.add(h.x + sin(a) * 6, .05, h.z + cos(a) * 6, a, 1, { sy: .02, sz: 12, c: col.red, a: .2 + .4 * (1 - h.t) });
      else { B.ring.add(h.x, .05, h.z, 0, 1, { c: col.red, a: .8 }); B.tyre.add(h.x, .85, h.z, a, min(1, h.life * 3), { rx: h.roll }); }
    } else if (h.k === 'stamp') {
      B.disc.add(h.x, .045, h.z, 0, h.r, { c: wait ? col.red : col.white, a: wait ? .18 + .3 * (1 - h.t / 2.4) : h.life * 2 });
      for (const s of h.safe) { B.disc.add(s.x, .055, s.z, 0, h.sr, { c: col.green, a: .85 }); B.ring.add(s.x, .06, s.z, 0, h.sr * (1 + .06 * sin(T * 9)), { c: col.white, a: 1 }); }
    } else if (h.k === 'hook') {
      const x = sin(h.a), z = cos(h.a), L = 12.5; B.ring.add(h.x, .06, h.z, 0, h.r0, { c: col.white, a: .9 });
      B.beam.line(h.x + x * h.r0, .05, h.z + z * h.r0, h.x + x * L, .05, h.z + z * L, 1.3, col.red, wait ? .25 + .3 * (1 - h.t / 1.2) : .35);
      if (wait) for (let i = 1; i < 5; i++) { const b = h.a + h.w * i * .16; B.disc.add(h.x + sin(b) * 7, .06, h.z + cos(b) * 7, 0, .34 - i * .05, { c: col.red, a: .8 }); } // which way it will swing
      B.beam.line(h.x, 2.6, h.z, h.x + x * L, 1.1, h.z + z * L, .3, col.yellow, 1); for (const q of [5.5, 8.5, 11.5]) B.orb.add(h.x + x * q, .9, h.z + z * q, 0, .5, { c: col.ink, a: 1 });
    } else if (h.k === 'hoop') {
      const R = h.R * (wait ? 1 : h.life / 2.6), n = 34; for (let i = 0; i < n; i++) { const a = i / n * TAU, x = h.x + sin(a) * R, z = h.z + cos(a) * R; if (inGap(h, x, z)) continue; B.flame.add(x, .03, z, i, wait ? .4 : .65, { sy: (wait ? .5 : 1.3) + .25 * sin(T * 13 + i * 2), c: i % 3 ? col.orange : col.yellow, a: .9 }); }
      B.disc.add(h.x + sin(h.gap) * R, .05, h.z + cos(h.gap) * R, 0, min(.9, R * .4), { c: col.green, a: .7 });
    }
  }
}
function drawHabit(e, T) { // extra parts, and whole poses the usual drawing cannot do
  if (e.hype > 0 && B.ring.n < 60) B.ring.add(e.x, .045, e.z, 0, e.r * 1.5, { c: col.yellow, a: min(.8, e.hype) });
  if (e.bubble > 0) B.orb.add(e.x, .9 * e.s, e.z, 0, 1.15 * e.s, { c: col.blue, a: .35 + .1 * sin(T * 12) });
  if (e.frozen > 0) return false;
  if (e.under > 0) { const u = 1 - e.act / 1.5; if (u < .15) B.digger.add(e.x, -u * 14, e.z, e.dir, e.s, { a: T * 20, c: e.tint }); for (let i = 0; i < 3; i++) B.orb.add(e.x + sin(i * 2.1 + e.ph0 * 6) * .3, 0, e.z + cos(i * 2.1 + e.ph0 * 6) * .3, 0, .42 + .06 * sin(T * 22 + i * 2), { c: i ? col.dirt : col.soil, a: 1 }); return true; }
  if (e.k === 'leaper' && e.act > 0) { const crouch = e.act > .45; B.leaper.add(e.x, e.lift || 0, e.z, e.dir, e.s, { sy: e.s * (crouch ? .68 + .04 * sin(T * 40) : 1.12), rx: crouch ? .25 : .5, a: crouch ? 0 : 1.6, b: crouch ? .25 + .2 * sin(T * 30) : e.flash * .8, c: e.tint }); if (e.elite) B.ring.add(e.x, .05, e.z, T * 2, e.r * 1.7, { c: col[AFFIXES[e.affix]?.c || 'red'], a: .9 }); return true; }
  if (e.k === 'drummer') B.ring.add(e.x, .05, e.z, 0, .8 + (e.beat || 0) * .3, { c: col.yellow, a: .9 });
  if (e.rest > 0) for (let i = 0; i < 3; i++) B.bit.add(e.x + sin(T * 5 + i * 2.1) * .5, 2.2 * e.s, e.z + cos(T * 5 + i * 2.1) * .5, T * 4, .9, { c: col.yellow, b: .3 }); // out of breath
  return false;
}
function levelDirector(dt) {
  const L = G.lv, p = G.p; if (!G.boss) G.t += dt; const t = G.t;
  if (!G.starOut && t > 12) { G.starOut = true; const a = random() * TAU; drop('star', p.x + cos(a) * 30, p.z + sin(a) * 30); }
  if (L.goal === 'survive' || L.goal === 'defend') { G.done = t; }
  if (L.goal === 'race') raceStep(dt);
  if (L.goal === 'kills') G.done = G.kills;
  if (L.goal === 'hunt') G.done = G.count;
  if (L.goal === 'collect') for (const i of G.items) if (i.k === 'parcel' && hypot(i.x - p.x, i.z - p.z) > 60) { const a = random() * TAU, d = rnd(20, 30); i.x = p.x + cos(a) * d; i.z = p.z + sin(a) * d; for (let n = 0; n < 5; n++) collide(i, 1); } // never a long walk back
  if (L.goal === 'collect') { let out = G.items.filter(i => i.k === 'parcel').length; while (out < min(2, L.need - G.done)) { out++; const a = random() * TAU, d = rnd(20, 30); drop('parcel', p.x + cos(a) * d, p.z + sin(a) * d); } }
  if (L.need && G.done >= L.need) return win();
  if (G.boss) return;
  if (L.boss && t >= L.at) return spawnBoss(L.boss, L.hp, L.dmgx, true);
  if (t >= G.nextElite) {
    const hunt = L.goal === 'hunt'; G.nextElite += hunt ? 20 : 55;
    if (!hunt || G.elites < L.need) { G.elites++; const k = pick(Object.keys(L.mix)); spawnOff(k, { hp: (k === 'brute' || k === 'guard' ? 5 : 17), s: 1.7, set: { elite: true, xp: 12 } }); const e = G.foes.at(-1), af = L.L >= 5 ? pick(Object.keys(AFFIXES)) : null; if (af) { const q = AFFIXES[af]; e.affix = af; e.sp *= q.sp; e.hp = e.max = e.hp * q.hp; } banner(af ? `${AFFIXES[af].name} elite` : 'Elite incoming'); Sound.play('warn'); }
  }
  if (t >= G.nextHorde) { G.nextHorde += 60; event([0, 'horde', pick(Object.keys(L.mix).filter(k => /walker|runner|hound/.test(k))), round(24 + L.L * .4)]); }
  const goal = min(280, (26 + L.L * .4) + (72 + L.L * 1.9) * min(1.4, t / 130)); spawnMix(dt, min(300, goal * (G.tw.n || 1) * (G.van ? .6 - L.w * .07 : 1)), L.mix);
}
function spawnMix(dt, goal, mix) {
  G.spawn += dt * (3 + goal * .24);
  while (G.spawn > 1) { G.spawn--; if (G.foes.length >= goal) continue; let q = random() * Object.values(mix).reduce((a, b) => a + b), k; for (k in mix) if ((q -= mix[k]) <= 0) break; spawnOff(k); }
  if ((G.truckT -= dt) <= 0 && !G.items.some(i => i.k === 'truck')) { G.truckT = rnd(75, 100); const a = random() * TAU, d = rnd(11, 15); drop('truck', G.p.x + cos(a) * d, G.p.z + sin(a) * d); tip('truck', 'A monster truck! Get in and flatten everything'); }
  if ((G.barrelT -= dt) <= 0) { G.barrelT = G.tw.barrels ? rnd(.7, 1.5) : rnd(5, 9); if (G.foes.filter(e => e.k === 'barrel').length < (G.tw.barrels ? 19 : 9)) { const b = spawnOff('barrel'); collide(b, .5); } }
  if ((G.crateT -= dt) <= 0) { G.crateT = rnd(13, 20); spawnOff('crate'); }
}
// All ten bosses in a row, with a short breather and two free levels between them
function rushStep(dt) {
  if (G.boss) return; G.t += dt; spawnMix(dt, 26, { walker: 6, runner: 1 });
  if (G.bags || G.pending >= bagSize() || G.prizes > 0) G.rushT = max(G.rushT, 2.5); // finish shopping first
  if ((G.rushT -= dt) <= 0) spawnBoss(RUSH[G.rushN], rushHp(G.rushN), rushDmg(G.rushN), G.rushN === RUSH.length - 1);
}
function director(dt) {
  if (G.ending) return; if (G.lv) return levelDirector(dt);
  if (G.rush) return rushStep(dt);
  if (!G.boss) { G.t += dt; while (G.ev < EVENTS.length && G.t >= EVENTS[G.ev][0]) event(EVENTS[G.ev++]); }
  if (G.boss) return;
  if (G.cleared) { overStep(); if (G.boss) return; }
  let w = WAVES[0], w2 = null; for (const q of WAVES) if (G.t >= q[0]) w = q; else { w2 = q; break; }
  const goal = min(w2 ? w[1] + (w2[1] - w[1]) * (G.t - w[0]) / (w2[0] - w[0]) : w[1], 300);
  spawnMix(dt, goal, w[2]);
}

// ---------- Abilities ----------
function useAbility(i) {
  const k = kit.equip[i]; if (state !== 'play' || !k || G.cds[i] > 0 || G.over || G.ending) return; track('ability');
  const A = ABILITIES[k], p = G.p, v = A.p[meta.ability[k] - 1], pow = v * hpScale(G.t); G.cds[i] = A.cd * (HEROES[kit.hero].cool || 1);
  if (k === 'dash') { const [x, z] = moveVec(), a = hypot(x, z) > .1 ? atan2(x, z) : p.dir; G.ab.dash = { t: .24, x: sin(a), z: cos(a), pow, hit: [] }; p.safe = max(p.safe, .5); Sound.play('zap'); }
  if (k === 'freeze') { G.ab.red = v; G.fx.push({ k: 'ring', x: p.x, z: p.z, r: view.far, t: 0, life: .6, c: col.red, a: 1 }, { k: 'ring', x: p.x, z: p.z, r: view.far * .7, t: 0, life: .5, c: col.white, a: 1 }); Sound.play('warn'); }
  if (k === 'strike') { G.ab.strike = { n: 12, t: 0, pow }; Sound.play('warn'); }
  if (k === 'shield') { G.ab.shield = v; Sound.play('level'); }
  if (k === 'decoy') { G.ab.decoy = { x: p.x, z: p.z, t: 4.5, pow }; Sound.play('coin'); }
  if (k === 'rage') { G.ab.rage = v; Sound.play('evo'); }
  if (k === 'heal') { G.ab.picnic = { x: p.x, z: p.z, t: 6, life: 6, left: v / 100 * (HEROES[kit.hero].food || 1), rate: v / 300 * (HEROES[kit.hero].food || 1) }; Sound.play('level'); }
  if (k === 'flop') { const [x, z] = moveVec(), a = hypot(x, z) > .1 ? atan2(x, z) : p.dir; if (!(p.ride > 0)) p.jump = { t: 0, x: sin(a), z: cos(a) }; G.ab.flop = { pow }; Sound.play('jump'); }
  if (k === 'ducks') { const d = sin(p.dir) < 0 ? -1 : 1, w = view.w + 3; G.ab.ducks = { d, x: p.x - d * w, end: p.x + d * w, z: p.z, pow, id: G.t0 }; Sound.play('engine'); Sound.play('jump'); }
  if (k === 'hole') { const e = nearest(p.x, p.z, 9); G.ab.hole = { x: e ? e.x : p.x, z: e ? e.z : p.z, t: 3.2, tick: 0, pow }; Sound.play('boom'); }
}
function abilities(dt) {
  const A = G.ab, p = G.p; for (const i of [0, 1]) G.cds[i] = max(0, G.cds[i] - dt);
  shedAbilities(A, p, dt);
  if (A.red > 0) { A.red -= dt; for (const e of G.foes) if (!e.still && seen(e, 2)) e.frozen = max(e.frozen, min(A.red, .15)); }
  if (A.picnic) { const q = A.picnic; q.t -= dt; if (hypot(p.x - q.x, p.z - q.z) < 2.3 && q.left > 0 && !G.over) { const m = min(q.left, q.rate * dt); q.left -= m; p.hp = min(G.st.max, p.hp + G.st.max * m); if (random() < dt * 14) bits(p.x, .8, p.z, col.green, 1, 2.5); } if (q.t <= 0) A.picnic = null; }
  if (A.rage > 0 && (A.lick = (A.lick || 0) - dt) <= 0 && G.fires.length < 30) { A.lick = .22; G.fires.push({ x: p.x, z: p.z, r: .85, dmg: 5 * hpScale(min(G.t, 210)), t: 0, life: 1.5, tick: 0, src: 'rage' }); }
  A.shield = max(0, (A.shield || 0) - dt); A.rage = max(0, (A.rage || 0) - dt);
  if (A.dash) { const d = A.dash; p.x += d.x * 27 * dt; p.z += d.z * 27 * dt; near(p.x, p.z, 1.3, e => { if (d.hit.includes(e)) return; d.hit.push(e); hit(e, d.pow, 'dash', d.x * 9, d.z * 9); fling(e, d.x * 18 + rnd(-6, 6), d.z * 18 + rnd(-6, 6), d.pow * .4, 'dash'); }); bits(p.x, .5, p.z, col.yellow, 2, 1.5); if ((d.t -= dt) <= 0) A.dash = null; }
  if (A.strike && (A.strike.t -= dt) <= 0) { const s = A.strike; s.t = .14; const c = G.foes.filter(e => !e.dead && seen(e)), e = c.length && random() < .7 ? pick(c) : null, x = e ? e.x : p.x + rnd(-1, 1) * min(view.w, 12), z = e ? e.z : p.z + rnd(-view.top, view.bot) * .85; if (G.shots.length < 300) G.shots.push({ k: 'drop', m: s.n % 3, a: random() * TAU, x, z, t: 0, life: 9, dmg: s.pow }); if (--s.n <= 0) A.strike = null; }
  if (A.decoy && (A.decoy.t -= dt) <= 0) { blast(A.decoy.x, A.decoy.z, 4.2, A.decoy.pow, 'decoy'); A.decoy = null; }
  if (A.hole) { const h = A.hole; near(h.x, h.z, 7, (e, dx, dz) => { if (e.boss) return; const l = hypot(dx, dz) || 1, m = min(l, 7 * dt); e.x -= dx / l * m; e.z -= dz / l * m; }); if ((h.tick -= dt) <= 0) { h.tick = .3; near(h.x, h.z, 2.6, (e, dx, dz) => { hit(e, h.pow, 'hole'); if (!e.dead && !e.boss && !e.elite && !e.still && !e.gold && e.hp < e.max * .5 && hypot(dx, dz) < 1.3) hit(e, e.hp * 9, 'hole'); }); } if ((h.t -= dt) <= 0) A.hole = null; }
  for (const m of G.marks) if ((m.t -= dt) <= 0) { m.t = -1; if (hypot(p.x - m.x, p.z - m.z) < m.r + .2) hurtHero(m.dmg); G.fx.push({ k: 'boom', x: m.x, z: m.z, r: m.r, t: 0, life: .3 }); Sound.play('boom'); } G.marks = G.marks.filter(m => m.t > 0);
}

// ---------- Input ----------
const keys = {}, stick = { on: false, id: null, x0: 0, y0: 0, x: 0, y: 0 };
function moveVec() {
  let x = (keys.d || keys.arrowright ? 1 : 0) - (keys.a || keys.arrowleft ? 1 : 0), z = (keys.s || keys.arrowdown ? 1 : 0) - (keys.w || keys.arrowup ? 1 : 0);
  if (pad.x || pad.z) { x = pad.x; z = pad.z; }
  if (stick.on) { x = (stick.x - stick.x0) / 46; z = (stick.y - stick.y0) / 46; if (hypot(x, z) < .15) x = z = 0; }
  const l = hypot(x, z); return l > 1 ? [x / l, z / l] : [x, z];
}
addEventListener('pointerdown', e => { if (e.isPrimary) stick.on = false; document.body.classList.remove('byKey'); }, true); // the only finger down, so an older one was lost
addEventListener('pointermove', e => { if (e.pointerId === stick.id && e.pointerType === 'mouse' && !e.buttons) stick.on = false; });
addEventListener('gesturestart', e => e.preventDefault()); // pinch zoom on iPhones
addEventListener('dragstart', e => e.preventDefault());
addEventListener('pointerdown', e => { Sound.start(); if (state !== 'play' || e.target.closest('button') || stick.on) return; Object.assign(stick, { on: true, id: e.pointerId, x0: e.clientX, y0: e.clientY, x: e.clientX, y: e.clientY }); });
addEventListener('pointermove', e => { if (!stick.on || e.pointerId !== stick.id) return; stick.x = e.clientX; stick.y = e.clientY; const dx = stick.x - stick.x0, dy = stick.y - stick.y0, l = hypot(dx, dy); if (l > 52) { stick.x0 = stick.x - dx / l * 52; stick.y0 = stick.y - dy / l * 52; } });
for (const n of ['pointerup', 'pointercancel']) addEventListener(n, e => { if (e.pointerId === stick.id) stick.on = false; });
addEventListener('contextmenu', e => e.preventDefault());
// WASD, Q and E go by where the key is, so they work on every keyboard layout
const keyName = e => /^Key[WASDQE]$/.test(e.code) ? e.code[3].toLowerCase() : (e.key || '').toLowerCase();
addEventListener('keydown', e => {
  if (e.ctrlKey || e.metaKey || e.altKey) { for (const q in keys) keys[q] = false; return; } // a shortcut can swallow the key-up
  const k = keyName(e); keys[k] = true; Sound.start();
  if (state !== 'play' && /^arrow/.test(k)) { e.preventDefault(); moveFocus(/up|left/.test(k) ? -1 : 1); }
  if (state === 'play' && /arrow| /.test(k)) e.preventDefault();
  if (e.repeat) return;
  if (k === 'escape' || k === 'p') { if (state === 'play') pause(); else if (k === 'escape' || state === 'pause') goBack(); }
  if (state === 'play') { if (k === ' ' || k === 'q') useAbility(0); if (k === 'e') useAbility(1); }
});
addEventListener('keyup', e => { keys[keyName(e)] = false; });
const calmDown = () => { stick.on = false; for (const k in keys) keys[k] = false; if (state === 'play' && !window.__bot) pause(); checkpoint(); };
addEventListener('blur', calmDown); document.addEventListener('visibilitychange', () => { if (document.hidden) calmDown(); });
document.addEventListener('visibilitychange', () => Sound.hush(document.hidden)); // no music from a locked phone
$('gl').addEventListener('webglcontextlost', () => { if (state === 'play') pause(); });

// ---------- Gamepad: stick or d-pad, A and B for abilities, Start to pause ----------
const pad = { x: 0, z: 0, was: [], on: false };
function padStep(now) {
  const g = navigator.getGamepads && [...navigator.getGamepads()].find(q => q?.connected && q.mapping === 'standard');
  if (!g) { if (pad.on) { pad.on = false; pad.x = pad.z = 0; pad.was = []; if (state === 'play') pause(); } return; }
  const down = i => !!g.buttons[i]?.pressed, hit = i => down(i) && !pad.was[i], l = hypot(g.axes[0], g.axes[1]), k = l > .2 ? min(1, (l - .2) / .7) / l : 0;
  pad.on = true; pad.x = down(15) - down(14) || g.axes[0] * k; pad.z = down(13) - down(12) || g.axes[1] * k;
  if (state === 'play') { if (hit(0)) useAbility(0); if (hit(1)) useAbility(1); if (hit(9)) pause(); }
  else {
    const d = abs(pad.z) > .5 ? Math.sign(pad.z) : abs(pad.x) > .5 ? Math.sign(pad.x) : 0;
    if (!d) pad.next = 0; else if (now > (pad.next || 0)) { moveFocus(d); pad.next = now + (pad.next ? 160 : 380); }
    const a = document.activeElement; if (hit(0)) { if (a?.matches('button')) a.click(); else moveFocus(1); } else if (hit(1) || (hit(9) && state === 'pause')) goBack();
  }
  pad.was = g.buttons.map(b => b.pressed);
}

// ---------- Pet ----------
function petStep(dt) {
  const k = kit.pet, p = G.p; if (!k || !PETS[k]) return;
  const q = G.pet || (G.pet = { k, x: p.x - 1.2, z: p.z + .6, dir: 0, ph: 0, cool: 2, flash: 0, aim: null }), pow = PETS[k].p[(meta.pets[k] || 1) - 1], rise = hpScale(min(G.t, 210));
  q.cool -= dt; q.flash = max(0, q.flash - dt * 4); let tx = p.x - cos(p.dir) * 1.3, tz = p.z + sin(p.dir) * 1.3, sp = 7;
  if (k === 'dog') {
    if (q.aim && (q.aim.got || q.aim.fly || hypot(q.aim.x - p.x, q.aim.z - p.z) > pow + 5)) q.aim = null;
    if (!q.aim && q.cool <= 0) { q.cool = .15; let d = pow * pow; for (const a of G.items.filter(i => i.k === 'coin')) { const m = (a.x - p.x) ** 2 + (a.z - p.z) ** 2; if (!a.fly && m < d && m > G.st.pick ** 2) { d = m; q.aim = a; } } }
    if (q.aim) { tx = q.aim.x; tz = q.aim.z; sp = 11; if (hypot(tx - q.x, tz - q.z) < .7) { for (const a of G.items) if (a.k === 'coin' && hypot(a.x - q.x, a.z - q.z) < 2) { a.got = true; take('coin'); } q.aim = null; q.flash = .4; } }
  }
  if (k === 'cat') {
    if (!q.aim && q.cool <= 0) q.aim = nearest(p.x, p.z, 7); if (q.aim?.dead) q.aim = null;
    if (q.aim) { tx = q.aim.x; tz = q.aim.z; sp = 14; if (hypot(tx - q.x, tz - q.z) < .8) { near(q.x, q.z, 1.1, e => hit(e, pow * rise, 'cat', (e.x - p.x) * 1.5, (e.z - p.z) * 1.5)); G.fx.push({ k: 'ring', x: tx, z: tz, r: 1.5, t: 0, life: .2, c: col.white, a: 1 }); q.aim = null; q.cool = .7; } }
  }
  if (k === 'owl' && q.cool <= 0) { const e = nearest(p.x, p.z, 9); if (e) { q.cool = 7; q.flash = 1; near(e.x, e.z, 2.6, a => { a.frozen = max(a.frozen, pow); }); G.fx.push({ k: 'ring', x: e.x, z: e.z, r: 3, t: 0, life: .5, c: col.blue, a: 1 }); zap(q.x, 1.6, q.z, e.x, .5, e.z, .1); Sound.play('glass'); } }
  if (k === 'chick') { const e = nearest(p.x, p.z, 6); if (e) { tx = e.x; tz = e.z; } if (q.cool <= 0 && e) { q.cool = 1.1; G.fires.push({ x: q.x, z: q.z, r: 1.35, dmg: pow * rise, t: 0, life: 2.4, tick: 0, pet: true }); } }
  const dx = tx - q.x, dz = tz - q.z, d = hypot(dx, dz); if (d > 25) { q.x = p.x; q.z = p.z; return; }
  if (d > .25) { const m = min(d, sp * dt * min(1.6, .4 + d * .5)); q.x += dx / d * m; q.z += dz / d * m; q.ph += m * 4; const a = atan2(dx, dz) - q.dir; q.dir += atan2(sin(a), cos(a)) * min(1, dt * 12); } else if (k === 'owl') q.ph += dt * 9;
  collide(q, .25, true);
}

// ---------- Catch the bus, and guard the van ----------
const lose = why => { if (G.over || G.won) return; G.why = why; G.over = true; G.ending = 1.4; Sound.play('lose'); };
function raceStep(dt) {
  const p = G.p, L = G.lv; G.left -= dt;
  if (!G.flag) { // the next beacon, always roughly onwards
    G.heading += rnd(-.75, .75); const last = G.done === L.need - 1, d = rnd(27, 33), f = { x: p.x + cos(G.heading) * d, z: p.z + sin(G.heading) * d, bus: last };
    for (let n = 0; n < 5; n++) collide(f, last ? 3.4 : 1.2); G.flag = f; if (last) banner('There is the bus');
  }
  const f = G.flag, d = hypot(f.x - p.x, f.z - p.z);
  if (d < (f.bus ? 3.6 : 2.6)) {
    G.done++; G.flag = null; G.left += 7; Sound.play('coin'); G.fx.push({ k: 'ring', x: f.x, z: f.z, r: 6, t: 0, life: .5, c: col.yellow, a: 1 });
    p.hp = min(G.st.max, p.hp + G.st.max * .06); G.xp += xpFor(G.lvl) * .7 / (G.st.xp || 1); if (G.done < L.need) banner(`${L.need - G.done} to go`);
  }
  const s = ceil(G.left); if (s <= 5 && s !== G.beep) { G.beep = s; Sound.play('tap'); }
  if (G.left <= 0) { G.left = 0; lose('You missed the bus'); }
}
function vanStep(dt) {
  const v = G.van, p = G.p; v.hurt = max(0, v.hurt - dt * 5);
  let dx = p.x - v.x, dz = p.z - v.z, d = hypot(dx, dz) || 1; if (d < 1.9 && !p.jump) { p.x = v.x + dx / d * 1.9; p.z = v.z + dz / d * 1.9; }
  if (d < 4.2 && !G.over) v.hp = min(v.max, v.hp + v.max * .015 * dt);
  if (v.hp < v.max * .3 && !v.warned) { v.warned = true; banner('The van is nearly wrecked'); Sound.play('warn'); }
}
function vanHit(e, d) { const v = G.van; if (G.ending || G.over) return; v.hp -= d * .5; v.hurt = 1; Sound.play('hit'); if (v.hp <= 0) { v.hp = 0; blast(v.x, v.z, 5, 200, 'barrel'); lose('The van was wrecked'); } }

// ---------- Dares ----------
const awayFrom = o => o ? atan2(G.p.z - o.z, G.p.x - o.x) + rnd(-1, 1) : random() * TAU; // two things to do never land on the same spot
function dareStep(dt) {
  const p = G.p, D = G.dare; if (G.over || G.ending) { G.dare = null; return; }
  if (!D) {
    if (G.boss || G.rush || ['race', 'defend'].includes(G.lv?.goal) || (G.dareT -= dt) > 0) return;
    const a = awayFrom(G.lost), d = rnd(12, 17), s = { x: p.x + cos(a) * d, z: p.z + sin(a) * d, got: 0, on: false, t0: G.clock, k0: G.kills }; for (let n = 0; n < 4; n++) collide(s, 1.4);
    G.dare = s; tip('dare', 'A dare. Stand by the purple sign to take it on, or just walk past'); return;
  }
  if (G.boss) { G.dare = null; G.dareT = 20; if (D.on) banner('Dare called off'); return; }
  const d = hypot(p.x - D.x, p.z - D.z);
  if (!D.on) {
    D.got = clamp(D.got + (d < 2.4 ? dt : -dt / 3), 0, 1); if (d > 50 || G.clock - D.t0 > 45 && D.got <= 0) { G.dare = null; G.dareT = 8; return; }
    if (D.got < 1) return;
    const k = pick(Object.keys(DARES)), Q = DARES[k]; Object.assign(D, { on: true, k, t: Q.time, n: Q.n || clamp(round((G.kills - D.k0) / max(4, G.clock - D.t0) * 20 * 1.2 / 5) * 5, 20, 220), done: 0, k0: G.kills, h0: G.hits });
    if (k === 'grab') D.coins = Array.from({ length: D.n }, (_, i) => { const a = i / D.n * TAU + rnd(-.2, .2), r = rnd(6, 10); drop('coin', D.x + cos(a) * r, D.z + sin(a) * r); return G.items.at(-1); });
    banner(Q.name); Sound.play('warn'); return;
  }
  D.t -= dt;
  if (D.k === 'sweep') D.done = G.kills - D.k0;
  if (D.k === 'dodge') { D.done += dt; if (G.hits > D.h0) D.t = 0; }
  if (D.k === 'grab') D.done = D.coins.filter(c => c.got).length;
  if (D.k === 'hold' && d < 4.5) D.done += dt;
  const won = D.done >= D.n; if (!won && D.t > 0) return;
  G.dare = null; G.dareT = rnd(38, 50);
  if (won) { G.prizes++; meta.log.dare++; banner('Dare won'); Sound.play('evo'); burst('chest'); } else { banner('Dare lost'); Sound.play('hurt'); }
}
function drawDare(T) {
  const D = G.dare; if (!D) return; B.dare.add(D.x, 0, D.z, 0, 1.15, { b: D.on ? 0 : .12 + .12 * sin(T * 5) });
  if (D.k === 'hold') { B.ring.add(D.x, .05, D.z, 0, 4.5, { c: col.violet, a: .95 }); B.disc.add(D.x, .04, D.z, 0, 4.5, { c: col.violet, a: .22 }); }
  else if (D.coins) { for (const c of D.coins) if (!c.got) { B.ring.add(c.x, .05, c.z, 0, .8 + .15 * sin(T * 6), { c: col.violet, a: 1 }); B.beam.add(c.x, 1.4, c.z, 0, .22, { sy: 2.8, c: col.yellow, a: .35 }); } }
  else if (!D.on) { B.ring.add(D.x, .05, D.z, 0, 2.4, { c: col.violet, a: .95 }); B.disc.add(D.x, .04, D.z, 0, 2.4 * D.got, { c: col.violet, a: .6 }); }
}
const dareHud = () => {
  const D = G.dare?.on ? G.dare : null; hud.set('dareOn', D ? D.k + D.k0 : '', v => { $('dare').hidden = !v; if (v) { $('dare').children[0].textContent = DARES[D.k].text(D.n); } });
  if (D) { hud.set('dareT', `${ceil(max(0, D.t))}s`, v => { $('dare').children[1].textContent = v; }); hud.set('dareP', min(1, D.done / D.n).toFixed(2), v => { $('dare').querySelector('u').style.transform = `scaleX(${v})`; }); }
};

// ---------- Survivors you can rescue, and the golden zombie ----------
function rescues(dt) {
  const p = G.p; if (G.over || G.ending) return;
  if (!G.lost && G.friends.length < 3 && !G.boss && (G.helpT -= dt) <= 0) {
    const k = pick(Object.keys(HEROES).filter(q => q !== kit.hero && !G.friends.some(f => f.k === q))), a = awayFrom(G.dare), d = rnd(13, 18), s = { k, x: p.x + cos(a) * d, z: p.z + sin(a) * d, got: 0, dir: 0 };
    for (let n = 0; n < 3; n++) collide(s, .7); G.lost = s; tip('help', 'Someone needs help! Stand in their circle to rescue them');
  }
  const s = G.lost; if (s) {
    const d = hypot(p.x - s.x, p.z - s.z); s.dir = atan2(p.x - s.x, p.z - s.z); s.got = clamp(s.got + (d < 2.4 ? dt / 1.6 : -dt / 4), 0, 1);
    if (s.got >= 1) { addFriend(s.k, s.x, s.z); G.lost = null; G.helpT = rnd(32, 42); banner(`${HEROES[s.k].name} joins you`); Sound.play('evo'); G.fx.push({ k: 'ring', x: s.x, z: s.z, r: 5, t: 0, life: .5, c: col.yellow, a: 1 }); near(s.x, s.z, 5, (e, dx, dz) => { const l = hypot(dx, dz) || 1; e.kx += dx / l * 14; e.kz += dz / l * 14; }); }
    if (s.got >= 1) meta.log.rescue++;
    else if (d > 55) { G.lost = null; G.helpT = 6; }
  }
  const pow = 8 * hpScale(min(G.t, 210)) * (G.lv ? G.lv.hpx ** .7 : 1);
  G.friends.forEach((f, i) => {
    const a = p.dir + PI + (i - (G.friends.length - 1) / 2) * 1.05, tx = p.x + sin(a) * 1.9, tz = p.z + cos(a) * 1.9, dx = tx - f.x, dz = tz - f.z, d = hypot(dx, dz);
    if (d > 24) { f.x = tx; f.z = tz; } else if (d > .2) { const m = min(d, 6.6 * dt * min(1.7, .3 + d * .5)); f.x += dx / d * m; f.z += dz / d * m; f.walk += m * 2.9; if (f.aimT <= 0) f.dir = atan2(dx, dz); }
    collide(f, .3); f.aimT -= dt;
    if ((f.cool -= dt) <= 0) { const e = nearest(f.x, f.z, 9.5); f.cool = e ? .62 : .2; if (e) { f.dir = atan2(e.x - f.x, e.z - f.z); f.aimT = .35; const l = hypot(e.x - f.x, e.z - f.z) || 1; G.fx.push({ k: 'trace', x: f.x, z: f.z, x2: e.x, z2: e.z, t: 0, life: .1 }); hit(e, pow, 'friend', (e.x - f.x) / l * 3, (e.z - f.z) / l * 3); } }
  });
  if (!G.boss && (G.goldT -= dt) <= 0) {
    G.goldT = rnd(70, 90); const a = random() * TAU, e = foe('runner', p.x + cos(a) * 9, p.z + sin(a) * 9, { hp: 9, s: 1.25, set: { gold: 14, geo: 'walker', tint: col.yellow, xp: 10, sp: 3.9 } }); collide(e, .5);
    banner('Golden zombie'); Sound.play('coin'); tip('gold', 'Catch the golden zombie before it gets away. It is full of coins');
  }
}
function addFriend(k, x, z) { G.friends.push({ k, x, z, dir: 0, walk: 0, cool: rnd(.2, .8), aimT: 0 }); }

// ---------- Tips, each shown once ever ----------
let tipT = 0;
function tip(k, text) { if (meta.tips[k] || window.__bot || performance.now() < tipT) return; meta.tips[k] = 1; save(); note(text); }
function note(text) { tipT = performance.now() + 5200; const b = $('tip'); b.textContent = text; b.classList.add('on'); clearTimeout(tip.id); tip.id = setTimeout(() => b.classList.remove('on'), 4600); }
function coach() {
  if (!G.lv || G.clock < 1) return; const p = G.p, touch = matchMedia('(pointer:coarse)').matches;
  tip('move', touch ? 'Drag anywhere to move. Your weapon fires by itself' : 'Move with WASD or the arrow keys. Your weapon fires by itself');
  if (G.flag) tip('race', 'Run to the light before the clock hits zero. Every beacon gives you more time');
  if (G.van) tip('van', 'Most zombies go for the van. Stand close to it to repair it');
  if (G.bags?.list.some(b => b.down)) tip('bags', 'The neighbours sent food and tools. Stand on the bag you want');
  if (G.kills > 4) tip('thanks', 'Every zombie you clear earns thanks from the neighbours. Streaks earn more');
  if (G.clock > 12) tip('ability', `${touch ? 'Tap the round button' : 'Press Space'} to use ${ABILITIES[kit.equip[0]].name}`);
  if (G.starOut && !G.gotStar) tip('star', 'Follow the yellow arrow to a hidden star. Stars unlock heroes');
  if (G.clock % 1 > .1) return;
  if (G.foes.some(e => e.k === 'barrel' && seen(e, -2))) tip('barrel', 'Red barrels blow up when you shoot them');
  if (G.items.some(i => i.k === 'chest')) tip('chest', 'Elites and bosses drop toolboxes. Pick one up for golden groceries');
  for (const e of G.foes) if (KIND_TIPS[e.k] && !meta.tips[e.k] && seen(e, -1.5)) { tip(e.k, KIND_TIPS[e.k]); break; }
  const S = STREETS[world]; if (S.pad && tileAt(p.x, p.z).pads.some(q => seen(q, -2))) tip(S.pad, S.tip);
}

// ---------- One step of the game ----------
function step(dt) {
  G.clock += dt; G.t0 = G.clock; const p = G.p, S = G.st;
  meta.log.time += dt; if (G.clock > (G.trophyT || 1)) { G.trophyT = G.clock + 1; trophyCheck(true); }
  if (G.ending) { G.ending -= dt; if (G.ending <= 0) return finish(); }
  Sound.intensity(G.foes.length / 80 + (G.boss ? .4 : 0)); Sound.danger(G.ending ? 1 : p.hp / S.max);
  const [mx, mz] = G.over ? [0, 0] : moveVec(), sp = 4.9 * S.speed * (G.ab.rage > 0 ? 1.25 : 1);
  let grip = 14, pace = 1; p.boost = max(0, (p.boost || 0) - dt);
  if (!p.jump && !(p.ride > 0)) for (const q of tileAt(p.x, p.z).pads) if (hypot(q.x - p.x, q.z - p.z) < q.r) {
    if (q.k === 'ice') grip = 1.7; if (q.k === 'oil') pace = .68;
    if (q.k === 'boost' && p.boost < .8) { if (p.boost <= 0) Sound.play('zap'); p.boost = 1.3; }
    if (q.k === 'spring' && q.wait <= G.clock) { q.wait = G.clock + 3; const a = hypot(mx, mz) > .1 ? atan2(mx, mz) : p.dir; p.jump = { t: 0, x: sin(a), z: cos(a) }; Sound.play('jump'); }
  }
  if (!p.jump && G.hz?.some(h => h.k === 'goo' && h.t <= 0 && hypot(h.x - p.x, h.z - p.z) < h.r)) pace *= .68;
  if (p.boost > 0) { pace = 1.75; if (random() < dt * 40) bits(p.x, .3, p.z, col.blue, 1, 1); }
  if (p.ride > 0) {
    p.ride -= dt; pace = 2.1; grip = 7; p.rideTick = (p.rideTick || 0) - dt; if (hypot(p.vx, p.vz) > 2) Sound.play('engine');
    if (p.rideTick <= 0) { p.rideTick = .12; near(p.x + sin(p.dir) * .6, p.z + cos(p.dir) * .6, 1.7, (e, dx, dz) => { if (e.runOver > G.clock) return; e.runOver = G.clock + .3; const l = hypot(dx, dz) || 1; hit(e, 75 * hpScale(min(G.t, 210)) * (G.lv ? G.lv.hpx : 1), 'truck', dx / l * 12, dz / l * 12); }); }
    if (p.ride <= 0) { p.safe = 1.2; blast(p.x, p.z, 4.5, 90 * hpScale(min(G.t, 210)), 'truck'); }
  }
  if (p.jump) { const j = p.jump; j.t += dt / .75; p.vx = j.x * 11; p.vz = j.z * 11; p.x += p.vx * dt; p.z += p.vz * dt; if (j.t >= 1) { p.jump = null; blast(p.x, p.z, 3.2, 60 * hpScale(min(G.t, 210)), 'dash'); } }
  else { const k = min(1, dt * grip); p.vx += (mx * sp * pace - p.vx) * k; p.vz += (mz * sp * pace - p.vz) * k; p.x += p.vx * dt; p.z += p.vz * dt; }
  abilities(dt); if (!p.jump) collide(p, p.ride > 0 ? 1 : .36, p.ride > 0); petStep(dt); rescues(dt);
  if (G.van) vanStep(dt);
  dareStep(dt);
  if ((G.streakT -= dt) <= 0) { G.streak = 0; G.nextStreak = 75; }
  for (const c of G.corpses) { c.t += dt; c.vy -= 24 * dt; c.x += c.vx * dt; c.y = max(0, c.y + c.vy * dt); c.z += c.vz * dt; } G.corpses = G.corpses.filter(c => c.t < .6);
  coach(); if (G.clock > (G.nextSave || 3)) { G.nextSave = G.clock + 4; checkpoint(); }
  const A = G.arena; if (A) { const dx = p.x - A.x, dz = p.z - A.z, d = hypot(dx, dz); if (d > A.r - .6) { p.x = A.x + dx / d * (A.r - .6); p.z = A.z + dz / d * (A.r - .6); } }
  p.aimT = max(0, (p.aimT || 0) - dt);
  const face = p.aimT > 0 && !(p.ride > 0) ? p.aim : hypot(mx, mz) > .1 ? atan2(mx, mz) : p.dir, t = face - p.dir; p.dir += atan2(sin(t), cos(t)) * min(1, dt * 14);
  p.walk += dt * hypot(p.vx, p.vz) * 2.9; p.hurt = max(0, p.hurt - dt * 5); p.safe = max(0, p.safe - dt); if (!G.over) p.hp = min(S.max, p.hp + S.max * S.regen * dt);
  hazards(dt);
  director(dt); foes(dt); if (!G.over) weapons(dt); shots(dt);
  for (const i of G.items) { i.t += dt; if (!i.got && !G.over && hypot(i.x - p.x, i.z - p.z) < (i.k === 'coin' ? max(1.1, S.pick * .7) : i.k === 'truck' ? 1.9 : p.ride > 0 ? 2 : 1.1)) { i.got = true; take(i.k); } }
  G.items = G.items.filter(i => !i.got);
  for (const b of G.bits) { b.t += dt; b.vy -= 16 * dt; b.x += b.vx * dt; b.y += b.vy * dt; b.z += b.vz * dt; if (b.y < .08) { b.y = .08; b.vy *= -.4; b.vx *= .6; b.vz *= .6; } } G.bits = G.bits.filter(b => b.t < b.life);
  for (const f of G.fx) f.t += dt; G.fx = G.fx.filter(f => f.t < f.life);
  for (const f of G.txt) f.t += dt; G.txt = G.txt.filter(f => f.t < .65);
  bagStep(dt);
}
function take(k) {
  const p = G.p;
  if (k === 'coin') { G.coins += round(5 * G.st.coin * (G.tw.coins || 1)); Sound.play('coin'); }
  if (k === 'meat') { p.hp = min(G.st.max, p.hp + G.st.max * .3 * (HEROES[kit.hero].food || 1)); banner(`Healed ${30 * (HEROES[kit.hero].food || 1)}%`); Sound.play('coin'); }
  if (k === 'magnet') { for (const i of G.items) if (i.k === 'coin' && !i.got) { i.got = true; take('coin'); } thank(6); banner('Every coin on the street'); Sound.play('level'); }
  if (k === 'bomb') { for (const e of G.foes) if (seen(e, 1)) hit(e, 110 * hpScale(G.t), 'pickup'); G.fx.push({ k: 'boom', x: p.x, z: p.z, r: view.far, t: 0, life: .4 }); shake = .5; Sound.play('boom'); }
  if (k === 'star') { G.gotStar = true; track('star'); banner('Star found'); Sound.play('evo'); }
  if (k === 'truck') { p.ride = 8; p.jump = null; banner('Monster truck'); Sound.play('evo'); }
  if (k === 'parcel') { G.done++; banner(`${G.lv.need - G.done} to go`); Sound.play('coin'); }
  if (k === 'chest') { track('chest'); const cash = round(rnd(20, 45) * G.st.coin); G.coins += cash; G.prizes++; burst('chest'); banner(`Toolbox: ${cash} coins`); Sound.play('evo'); }
}

// ---------- Upgrades ----------
function options() {
  const o = [], full = q => Object.keys(q).length >= 6;
  for (const k in WEAPONS) { const l = G.inv[k] || 0; if (G.evo[k] || (!l && !has(k))) continue; if (l === 5) o.push({ k, type: 'evo', path: 1, w: 1 }, { k, type: 'evo', path: 2, w: 1 }); else if (l || !full(G.inv)) o.push({ k, type: 'weapon', w: l ? 1.5 : combosWith(k).length ? 1.5 : 1 }); }
  for (const k in PASSIVES) { const l = G.pas[k] || 0; if (l < 5 && (l || !full(G.pas))) o.push({ k, type: 'passive', w: .95 }); }
  return o;
}
const combosWith = k => Object.keys(COMBOS).filter(q => { const c = COMBOS[q]; return (c.a === k && G.inv[c.b]) || (c.b === k && G.inv[c.a]); });
function apply(o) {
  burst(o.type === 'evo' ? 'evo' : 'level');
  if (o.type === 'weapon') {
    const c = G.inv[o.k] ? [] : combosWith(o.k); G.inv[o.k] = (G.inv[o.k] || 0) + 1;
    if (c.length) { banner(`Combo: ${COMBOS[c[0]].name}`); Sound.play('evo'); G.fx.push({ k: 'ring', x: G.p.x, z: G.p.z, r: 5, t: 0, life: .6, c: col.violet, a: 1 }); for (const k of c) meta.combos[k] = 1; save(); }
  }
  if (o.type === 'evo') { track('evolve'); G.evo[o.k] = o.path || 1; G.w[o.k] = { t: 0, a: 0 }; Sound.play('evo'); }
  if (o.type === 'passive') G.pas[o.k] = (G.pas[o.k] || 0) + 1;
  if (o.type === 'heal') G.p.hp = min(G.st.max, G.p.hp + G.st.max * .4);
  if (o.type === 'cash') G.coins += 25;
  G.st = stats();
}
const pips = (l, m) => Array.from({ length: m }, (_, i) => `<u class="${i < l ? 'on' : ''}"></u>`).join('');
const slots = () => `<div class="slots">${Object.keys(G.inv).map(k => `<div class="${G.evo[k] ? 'evo' : ''}"><img src="${ICONS[k]}" alt="${WEAPONS[k].name}"><em>${G.evo[k] ? 'Max' : G.inv[k]}</em></div>`).join('')}${'<div></div>'.repeat(6 - Object.keys(G.inv).length)}${Object.keys(G.pas).map(k => `<div><img src="${ICONS[k]}" alt="${PASSIVES[k].name}"><em>${G.pas[k]}</em></div>`).join('')}${'<div></div>'.repeat(6 - Object.keys(G.pas).length)}</div>`;
function sheet(html, st) { const was = focusKey(); $('sheet').innerHTML = html; $('modal').hidden = false; $('modal').scrollTop = 0; state = st; focusIn(was); }
// Keyboard, gamepad and screen readers: focus goes into the sheet and stays on the same button when it redraws
function focusKey() {
  const a = document.activeElement; if (!a || !$('sheet').contains(a) || a === $('sheet')) return '';
  if (a.id) return '#' + a.id; const d = Object.entries(a.dataset)[0]; return d ? `[data-${d[0]}="${d[1]}"]` : '';
}
function focusIn(was) {
  const s = $('sheet'); $('hud').inert = true; s.setAttribute('aria-label', s.querySelector('h2')?.textContent || '');
  for (const b of s.querySelectorAll('.gear button, .buy button')) { const n = b.closest('.gear, .buy').querySelector('b'); if (n && !b.hasAttribute('aria-label')) b.setAttribute('aria-label', `${n.textContent}: ${b.textContent}`); }
  const b = was && s.querySelector(was); (b && !b.disabled ? b : s).focus({ preventScroll: true });
}
$('sheet').tabIndex = -1;
function moveFocus(d) {
  const on = [...(state === 'menu' ? $('menu') : $('sheet')).querySelectorAll('button:not(:disabled)')].filter(b => b.offsetParent), i = on.indexOf(document.activeElement);
  document.body.classList.add('byKey');
  if (on.length) on[i < 0 ? d > 0 ? 0 : on.length - 1 : (i + d + on.length) % on.length].focus();
}
const goBack = () => { if (state === 'pause') resume(); else if (state === 'shop') [...$('sheet').querySelectorAll('button')].find(b => b.textContent === 'Done')?.click(); };
function resume() {
  document.activeElement?.blur?.(); $('hud').inert = false;
  $('modal').hidden = true; state = 'play'; last = 0; Sound.music(true); }
const SETTINGS = { sound: ['Sound', 'All effects and music'], music: ['Music', 'Turn off to keep only the effects'], shake: ['Screen shake', 'Explosions rattle the camera'], nums: ['Damage numbers', 'Turn off for a calmer screen'], buzz: ['Vibration', 'Your phone buzzes when you get hurt'], left: ['Buttons on the left', 'Puts the ability buttons under your left thumb'], fast: ['Faster graphics', 'No shadows and a softer picture, for slow phones'] };
const setOn = k => k === 'sound' ? meta.sound : meta.set[k];
function applySettings() {
  Sound.set(meta.sound); Sound.tune(meta.set.music); document.body.classList.toggle('left', meta.set.left);
  if (sun.castShadow === meta.set.fast) { sun.castShadow = !meta.set.fast; plain = meta.set.fast; dpr = meta.set.fast ? 1 : min(devicePixelRatio || 1, 2); resize(); }
}
function settings(back) {
  $('menu').hidden = true;
  sheet(`<h2>Settings</h2>${Object.entries(SETTINGS).map(([k, [n, t]]) => `<div class="buy"><div><b>${n}</b><span>${t}</span></div><button data-s="${k}" class="${setOn(k) ? 'sel' : 'off'}" aria-pressed="${!!setOn(k)}" aria-label="${n}">${setOn(k) ? 'On' : 'Off'}</button></div>`).join('')}<button class="big" id="go">Done</button>`, G ? 'pause' : 'shop');
  $('go').onclick = back;
  $('sheet').querySelectorAll('[data-s]').forEach(b => b.onclick = () => { const k = b.dataset.s, y = $('modal').scrollTop; if (k === 'sound') meta.sound = !meta.sound; else meta.set[k] = !meta.set[k]; applySettings(); save(); Sound.play('tap'); settings(back); $('modal').scrollTop = y; });
}
function pause() {
  if (!G || G.ending || (state !== 'play' && state !== 'pause')) return; Sound.music(false);
  sheet(`<h2>Paused</h2>${slots()}${Object.keys(G.com).map(k => `<p class="note"><b>${COMBOS[k].name}</b><br>${COMBOS[k].text}</p>`).join('')}${damageHTML()}<button class="big" id="go">Continue</button><div class="row"><button id="opts">Settings</button><button id="quit">End run</button></div>`, 'pause');
  $('go').onclick = resume; $('opts').onclick = () => settings(pause); $('quit').onclick = finish;
}
const short = n => n >= 1e6 ? (n / 1e6).toFixed(1) + 'M' : n >= 1e4 ? round(n / 1e3) + 'k' : n >= 1e3 ? (n / 1e3).toFixed(1) + 'k' : round(n);
const NAMED = { truck: 'Monster truck', friend: 'Rescued friends', combo: 'Weapon combos' };
function damageHTML() {
  const d = Object.entries(G.dealt).filter(([k]) => WEAPONS[k] || ABILITIES[k] || PETS[k] || NAMED[k]).sort((a, b) => b[1] - a[1]); if (!d.length) return '';
  return `<div class="dmg">${d.map(([k, v]) => `<p><span>${G.evo[k] ? form(k).name : (WEAPONS[k] || ABILITIES[k] || PETS[k] || { name: NAMED[k] }).name}</span><i style="width:${max(2, v / d[0][1] * 100)}%"></i><em>${short(v)}</em></p>`).join('')}</div>`;
}
const crownSVG = on => `<svg viewBox="0 0 24 24" class="st ${on ? 'on' : ''}"><path d="M2 6l5 5 5-8 5 8 5-5-2.4 14H4.4z"/></svg>`;
const starSVG = on => `<svg viewBox="0 0 24 24" class="st ${on ? 'on' : ''}"><path d="M12 1.6l3.1 6.6 7.2.9-5.3 5 1.4 7.1L12 17.7l-6.4 3.5L7 14.1l-5.3-5 7.2-.9z"/></svg>`;
const thing = k => k === 'slot2' ? { name: 'Second ability slot', text: 'Carry two abilities into every level', icon: 'star', kind: 'New slot' } : WEAPONS[k] ? { name: WEAPONS[k].name, text: WEAPONS[k].text[0], icon: k, kind: 'New weapon' } : { name: ABILITIES[k].name, text: ABILITIES[k].text, icon: k, kind: 'New ability' };
// What the coins in the bank could buy right now
const canShop = () => Object.keys(SHOP).filter(k => owned(k) < SHOP[k].max && meta.coins >= SHOP[k].cost * (owned(k) + 1)).length;
const canGear = () => bagReady() || (meta.mastery[meta.start] || 0) < MASTERY && meta.coins >= masteryCost(meta.mastery[meta.start] || 0) || meta.equip.some(k => k && (meta.ability[k] || 1) < 5 && meta.coins >= abilityCost((meta.ability[k] || 1) - 1)) || (meta.pet && meta.pets[meta.pet] < 5 && meta.coins >= petCost((meta.pets[meta.pet] || 1) - 1)) ? 1 : 0;
function celebrate(n) { // stars land one by one, coins count up, paper falls
  const c = $('sheet').querySelector('.sum div:last-child b'), to = +c.textContent; if (calm) return;
  const s = $('sheet').querySelectorAll('.stars .st.on'); s.forEach((e, i) => { e.style.animationDelay = `${.25 + i * .3}s`; e.classList.add('land'); setTimeout(() => state === 'end' && Sound.play('star'), 330 + i * 300); });
  const t0 = performance.now(); const tick = () => { if (!c.isConnected) return; const u = min(1, (performance.now() - t0) / 900); c.textContent = round(to * u * (2 - u)); if (u < 1) requestAnimationFrame(tick); }; tick();
  if (n) { const d = document.createElement('div'); d.className = 'paper'; d.setAttribute('aria-hidden', 'true'); d.innerHTML = Array.from({ length: 36 }, (_, i) => `<i style="left:${rnd(0, 100)}%;background:${['#ffc62e', '#f0553d', '#1f8f8a', '#a98bff', '#fff8ec'][i % 5]};animation-delay:${rnd(0, .7)}s;animation-duration:${rnd(1.8, 3)}s"></i>`).join(''); $('sheet').append(d); }
}
function finish() {
  $('banner').classList.remove('on'); $('tip').classList.remove('on');
  Sound.music(false); dropRun(); if (G.won && G.lv) { track('clear'); if (G.p.hp >= G.st.max / 2) track('healthy'); }
  Sound.menu();
  logRun();
  if (!G.lv) return finishLong(); if (G.lv.daily) return finishDaily();
  const L = G.lv.L, won = !!G.won, starsWere = totalStars(), before = meta.stars[L]; let gain = won ? round(G.lv.pay * (before & 1 ? .5 : 1)) : round(min(1, G.lv.need ? G.done / G.lv.need : G.t / G.lv.at) * G.lv.pay * .3), fresh = null, now = 0;
  if (won) {
    now = 1 | (G.p.hp >= G.st.max / 2 ? 2 : 0) | (G.gotStar ? 4 : 0); meta.stars[L] |= now; for (const b of [2, 4]) if (now & b && !(before & b)) gain += 40 + L * 4;
    if (meta.level === L && L < LEVELS - 1) { meta.level++; fresh = UNLOCKS[L + 1]; if (fresh && has(fresh) && meta.old && OLD.includes(fresh)) fresh = null; if (fresh === 'slot2') meta.equip[1] = Object.keys(ABILITIES).find(k => has(k) && k !== meta.equip[0]) || null; }
  }
  const crown = won && G.lv.dark && !meta.crowns[L]; if (G.lv.dark) gain = round(won ? G.lv.pay * (crown ? 1 : .5) : gain); if (crown) meta.crowns[L] = 1; const opened = won && L === LEVELS - 1 && !(before & 1);
  const loot = won ? findLoot(1 + (G.lv.goal === 'boss' ? 1 : 0) + (crown ? 1 : 0), G.lv.w, G.lv.dark) : '';
  const total = G.coins + gain; meta.coins += total; meta.sel = won ? min(L + 1, meta.level) : L; save();
  logCoins(total);
  const joined = Object.keys(HEROES).filter(k => HEROES[k].stars > starsWere && heroOpen(k));
  const pal = won && !(before & 1) && Object.keys(PETS).find(k => PETS[k].level === L + 1 && petOpen(k)); if (pal && !meta.pet) { meta.pet = pal; save(); }
  const f = fresh && thing(fresh), row = [['Clear the level', 1], ['Finish with half your health', 2], ['Find the star', 4]];
  sheet(`<h2>${won ? L === LEVELS - 1 ? 'You saved the city' : `${G.lv.dark ? 'Nightmare' : 'Level'} ${L + 1} clear` : G.why || 'Overrun'}</h2>${won ? `<div class="stars">${row.map(([t, b]) => `<div>${starSVG(now & b)}<span>${t}</span></div>`).join('')}</div>` : `<p>${G.lv.text}. You got ${clamp(floor((G.lv.need ? G.done / G.lv.need : G.boss ? .5 + .5 * (1 - G.boss.hp / G.boss.max) : G.t / G.lv.at * .5) * 100), 0, 99)}% of the way.${canShop() ? ' You can afford an upgrade.' : ''}</p>`}
  ${crown ? `<div class="card evo">${crownSVG(1)}<div><b>Nightmare crown</b><span>You have ${crowns()}. All your damage is ${crowns()}% higher.</span></div></div>` : ''}${opened ? `<div class="card evo">${crownSVG(1)}<div><b>Nightmare mode is open</b><span>Every level again, much harder, with a crown on each. Switch to it on the map.</span></div></div>` : ''}
  ${loot}${f ? `<div class="card evo"><img alt="" src="${ICONS[f.icon]}"><div><b>${f.name}</b><span>${f.text}</span><div class="pips">${f.kind} unlocked</div></div></div>` : ''}
  ${pal ? `<div class="card evo"><img alt="" src="${ICONS[pal]}"><div><b>${PETS[pal].name}</b><span>${PETS[pal].text}</span><div class="pips">New pet, find them under Gear</div></div></div>` : ''}${joined.map(k => `<div class="card evo"><img alt="" src="${ICONS[k]}"><div><b>${HEROES[k].name}</b><span>${HEROES[k].text}</span><div class="pips">New hero, find them under Heroes</div></div></div>`).join('')}
  <div class="sum"><div><b>${mmss(G.t)}</b><span>time</span></div><div><b>${G.kills}</b><span>defeated</span></div><div><b>${total}</b><span>coins</span></div></div>
  ${missionNote()}<button class="big" id="again">${won && L < LEVELS - 1 ? 'Next level' : 'Try again'}</button><div class="row"><button id="toGear" class="${canGear() ? 'dotted' : ''}">Gear</button><button id="toShop" class="${canShop() ? 'dotted' : ''}">Upgrades</button></div><button id="home">Home</button>${won ? '' : damageHTML()}`, 'end');
  celebrate(won); $('again').onclick = () => play(); $('home').onclick = home; $('toGear').onclick = () => { home(); gear('w'); }; $('toShop').onclick = () => { home(); shop(); };
}
const missionNote = () => (ready() ? `<p class="note">${ready()} mission${ready() > 1 ? 's' : ''} ready to collect at home</p>` : '') + endNotes();
function finishDaily() {
  const won = !!G.won, day = G.lv.daily, first = won && meta.daily.day !== day, total = G.coins + (first ? dailyPay() : 0);
  if (first) meta.daily = { day, run: meta.daily.day === dayBefore(day) ? meta.daily.run + 1 : 1 }; if (meta.daily.run >= HATS.halo.days) meta.hats.halo = 1; meta.coins += total; save();
  logCoins(total);
  const loot = first ? findLoot(2, G.lv.w) : '';
  sheet(`<h2>${won ? 'Challenge won' : G.why || 'Overrun'}</h2><p>${first ? meta.daily.run > 1 ? `That makes ${meta.daily.run} days in a row.` : 'Come back tomorrow for a new one.' : won ? 'You already had the reward for this one.' : 'You can try again as often as you like today.'}</p><div class="sum"><div><b>${mmss(G.t)}</b><span>time</span></div><div><b>${G.kills}</b><span>defeated</span></div><div><b>${total}</b><span>coins</span></div></div>${loot}${missionNote()}<button class="big" id="again">${won ? 'Home' : 'Try again'}</button>${won ? '' : '<button id="home">Home</button>'}`, 'end');
  celebrate(won); $('again').onclick = () => won ? home() : play('daily'); if (!won) $('home').onclick = home;
}
function finishRush() {
  const n = G.rushN, best = n > meta.log.rush, total = G.coins + n * 60 + (G.won ? 400 : 0), loot = findLoot(floor(n / 3) + (G.won ? 1 : 0), min(4, floor(n / 2))); meta.log.rush = max(meta.log.rush, n);
  meta.coins += total; save(); logCoins(total);
  sheet(`<h2>${G.won ? 'Every boss beaten' : `${n} of ${RUSH.length} bosses`}</h2><p>${best ? 'Your best boss rush so far.' : `Your best is ${meta.log.rush} bosses.`}</p><div class="sum"><div><b>${mmss(G.clock)}</b><span>time</span></div><div><b>${n}</b><span>bosses</span></div><div><b>${total}</b><span>coins</span></div></div>${loot}${endNotes()}${damageHTML()}<button class="big" id="again">Play again</button><button id="home">Home</button>`, 'end');
  celebrate(!!G.won); $('again').onclick = () => play('rush'); $('home').onclick = home;
}
function finishLong() {
  if (G.rush) return finishRush();
  const won = G.cleared, i = G.chapter, total = G.coins + round(G.t / 6 + (won ? max(0, G.t - 480) * (i + 1) * .6 : 0)), best = G.t > meta.best[i];
  meta.coins += total; meta.best[i] = max(meta.best[i], floor(G.t)); save();
  logCoins(total);
  const loot = findLoot(min(5, floor(G.t / 150)), i);
  sheet(`<h2>${won ? 'Street cleared' : 'Overrun'}</h2><p>${best ? 'Your longest run on this street.' : `Your best here is ${mmss(meta.best[i])}.`}</p><div class="sum"><div><b>${mmss(G.t)}</b><span>survived</span></div><div><b>${G.kills}</b><span>defeated</span></div><div><b>${total}</b><span>coins</span></div></div>${loot}${endNotes()}${damageHTML()}<button class="big" id="again">Play again</button><button id="home">Home</button>`, 'end');
  $('again').onclick = () => play(true); $('home').onclick = home;
}

// ---------- Menu ----------
function menuUI() {
  Sound.menu();
  const q = levelNow(); meta.world = q.w; $('chapter').classList.toggle('dark', meta.dark);
  $('chName').textContent = `${meta.dark ? 'Nightmare' : 'Level'} ${meta.sel + 1}`; $('chInfo').textContent = q.text; $('street').textContent = CHAPTERS[q.w].name;
  $('chTwist').textContent = q.twist ? TWISTS[q.twist].name : ''; $('shopBtn').classList.toggle('dotted', canShop() > 0); $('gearBtn').classList.toggle('dotted', canGear() > 0); $('missBtn').classList.toggle('dotted', ready() > 0); $('dailyBtn').classList.toggle('dotted', meta.daily.day !== today());
  $('chStars').innerHTML = meta.dark ? crownSVG(meta.crowns[meta.sel]) : [1, 2, 4].map(b => starSVG(meta.stars[meta.sel] & b)).join('');
  $('prev').disabled = !meta.sel; $('next').disabled = meta.sel >= meta.level; $('bankN').textContent = meta.coins; $('starN').textContent = `${totalStars()} / ${LEVELS * 3}`;
  trophyCheck(); if (trophiesReady()) $('missBtn').classList.add('dotted'); $('heroBtn').classList.toggle('dotted', Object.keys(HEROES).some(perkWaits));
}
let shown = -1; const street = w => { if (w !== shown) { shown = w; setChapter(w); } };
function home() { state = 'menu'; G = null; $('modal').hidden = true; $('hud').hidden = true; $('menu').hidden = false; $('banner').classList.remove('on'); Sound.music(false); menuUI(); street(meta.world);
  $('play').focus({ preventScroll: true });
}
const levelNow = () => meta.dark ? nightmare(meta.sel) : levelInfo(meta.sel);
function play(long, saved, date) { // long: true for the long run, 'daily' for the daily challenge
  Sound.start(); const day = long === 'daily' ? saved?.day || date || today() : null, lv = long === true || long === 'rush' ? null : day ? dailyLevel(day) : levelNow();
  if (lv) meta.world = lv.w; street(meta.world); kit = saved?.kit || lv?.kit || { pet: meta.pet, hero: meta.hero, start: meta.start, equip: [...meta.equip] }; newRun(lv); if (saved) restore(saved); else if (long === 'rush') { G.rush = true; G.pending = 6; }
  $('menu').hidden = true; $('hud').hidden = false; $('boss').hidden = true; hud.c = {}; $('goal').textContent = '';
  $('abil').innerHTML = [0, 1].map(i => kit.equip[i] ? `<button data-i="${i}" aria-label="${ABILITIES[kit.equip[i]].name}"><img alt="" src="${ICONS[kit.equip[i]]}"><i></i><b></b></button>` : '').join('');
  $('abil').querySelectorAll('button').forEach(b => { b.onpointerdown = e => { e.preventDefault(); useAbility(+b.dataset.i); }; b.onclick = e => { if (!e.detail) useAbility(+b.dataset.i); }; });
  resume(); banner(lv ? lv.text : G.rush ? 'Boss rush' : CHAPTERS[meta.world].name); const tw = lv && TWISTS[lv.twist]; if (tw && !window.__bot) note(`${tw.name}: ${tw.text}`);
}

// ---------- Daily challenge: the same for everyone on the same date ----------
const today = () => { const d = new Date(); return `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}`; };
const dayBefore = day => { const [y, m, q] = day.split('-').map(Number), d = new Date(y, m - 1, q - 1); return `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}`; };
const yesterday = () => { const d = new Date(); d.setDate(d.getDate() - 1); return `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}`; };
function dailyLevel(day) {
  let h = 2166136261; for (const c of day) h = Math.imul(h ^ c.charCodeAt(0), 16777619) >>> 0;
  const r = () => { h = (Math.imul(h, 1664525) + 1013904223) >>> 0; return (h >>> 8) / 16777216; }, from = a => a[floor(r() * a.length)]; r();
  const goal = from(['survive', 'kills', 'hunt', 'race', 'defend']), w = floor(r() * 5), hero = from(Object.keys(HEROES)), start = from(Object.keys(WEAPONS)), ab = Object.keys(ABILITIES), one = ab.splice(floor(r() * ab.length), 1)[0], two = from(ab), twist = from(TWIST_ORDER);
  return { ...levelInfo(clamp(meta.level, 4, 44), goal), w, twist, daily: day, kit: { pet: from(Object.keys(PETS)), hero, start, equip: [one, two] } };
}
const dailyPay = () => 200 + meta.level * 14;
function daily() {
  $('menu').hidden = true; const d = dailyLevel(today()), k = d.kit, tw = TWISTS[d.twist], done = meta.daily.day === today(), run = done || meta.daily.day === yesterday() ? meta.daily.run : 0; street(d.w);
  sheet(`<h2>Daily challenge</h2><p>${done ? 'Done for today. A new one arrives tomorrow.' : `Win today for ${dailyPay()} coins.`} ${run > 1 ? `You are on a ${run} day run.` : ''}</p>
  <div class="card evo"><img alt="" src="${ICONS[k.hero]}"><div><b>${d.text}</b><span>Play as ${HEROES[k.hero].name} on ${CHAPTERS[d.w].name}</span></div></div>
  <div class="card"><img alt="" src="${ICONS[k.start]}"><div><b>${tw.name}</b><span>${tw.text}</span><span>Start with ${WEAPONS[k.start].name.toLowerCase()}, ${ABILITIES[k.equip[0]].name.toLowerCase()} and ${ABILITIES[k.equip[1]].name.toLowerCase()}</span></div></div>
  <button class="big" id="go">${done ? 'Play again' : 'Play'}</button><button id="home">Done</button>`, 'shop');
  $('go').onclick = () => play('daily'); $('home').onclick = home;
}

// ---------- Missions ----------
const missionPay = m => round((90 + meta.level * 7) * MISSIONS[m.k][2] / 5) * 5, missionText = m => MISSIONS[m.k][0].replace('#', m.need);
function fillMissions() {
  while (meta.missions.length < 3) { const k = pick(Object.keys(MISSIONS).filter(q => q !== meta.lastMission && !meta.missions.some(m => m.k === q) && (q !== 'boss' || meta.level > 3) && (q !== 'elite' || meta.level > 1))); meta.missions.push({ k, n: 0, need: round(MISSIONS[k][1] * (1 + min(meta.level, 40) / 40)) }); }
}
function track(k, n = 1) { count(k, n); for (const m of meta.missions) if (m.k === k) m.n = min(m.need, m.n + n); }
function count(k, n) { if (k === 'elite' || k === 'barrel' || k === 'evolve' || k === 'ability') meta.log[k] += n; } // lifetime totals for trophies
const ready = () => meta.missions.filter(m => m.n >= m.need).length;
function missions() {
  $('menu').hidden = true;
  sheet(`<h2>Missions</h2><p>They fill up while you play. Collect one to get another.</p>${meta.missions.map((m, i) => `<div class="buy"><div><b>${missionText(m)}</b><div class="bar"><i style="width:${m.n / m.need * 100}%"></i></div><span>${m.n} of ${m.need}</span></div><button data-m="${i}" ${m.n >= m.need ? '' : 'disabled'}>${missionPay(m)} coins</button></div>`).join('')}<button id="home">Done</button>`, 'shop');
  jobTabs('m');
  $('home').onclick = home; $('sheet').querySelectorAll('[data-m]').forEach(b => b.onclick = () => { const [m] = meta.missions.splice(+b.dataset.m, 1); logCoins(missionPay(m)); meta.coins += missionPay(m); meta.lastMission = m.k; fillMissions(); save(); Sound.play('evo'); missions(); });
}
$('dailyBtn').onclick = daily; $('missBtn').onclick = missions;

// ---------- Trophies, records, the zombie book and hero levels ----------
const allTrophies = Object.values(TROPHIES).flatMap(g => Object.entries(g)), allBosses = [...new Map([...MINI_BOSSES, ...LEVEL_BOSSES, ...BOSSES].map(b => [b.name, b])).values()];
const bookKinds = Object.keys(ENEMIES).filter(k => k !== 'crate' && k !== 'barrel' && ENEMIES[k].dmg > 0);
const clears = () => meta.stars.reduce((n, m) => n + (m & 1), 0), nice = n => floor(n).toLocaleString('en-US');
// ---------- The bag ----------
function loadBag(s) {
  for (const k in ITEMS) meta.bag[k] = GRADES.map((_, g) => clamp(floor(+s.bag?.[k]?.[g] || 0), 0, 999));
  for (const q in SLOTS) { const w = s.worn?.[q]; meta.worn[q] = Array.isArray(w) && ITEMS[w[0]]?.slot === q && meta.bag[w[0]][w[1]] ? [w[0], +w[1]] : null; }
  meta.boxes = s.bag ? clamp(floor(+s.boxes || 0), 0, 99) : meta.level ? 1 + floor(meta.level / 5) : 0; // a head start for anyone who played before there was a bag
}
const wearing = () => Object.values(meta.worn).filter(Boolean), bonusOf = ([k, g]) => ITEMS[k].v * GRADES[g].x;
const itemName = (k, g) => `${GRADES[g].name} ${ITEMS[k].name.toLowerCase()}`, itemText = (k, g) => `${+(bonusOf([k, g]) * 100).toFixed(2)}% ${ITEMS[k].text}`;
const bagReady = () => meta.boxes > 0 || Object.values(meta.bag).some(b => b.some((n, g) => g < 4 && n > 1));
function mergeItem(k, g) {
  const b = meta.bag[k], s = ITEMS[k].slot, w = meta.worn[s]; if (g > 3 || b[g] < 2) return; b[g] -= 2; b[g + 1]++; meta.log.merge++;
  if (w && w[0] === k && (w[1] === g || !b[w[1]])) meta.worn[s] = [k, g + 1];
}
function findLoot(n, w, dark) { // adds what was found to the bag and returns the cards to show
  let html = ''; for (let i = 0; i < n; i++) {
    const k = pick(Object.keys(ITEMS)), s = ITEMS[k].slot; let g = 0; while (g < 3 && random() < (g ? .2 : .18 + w * .05 + (dark ? .25 : 0))) g++;
    meta.bag[k][g]++; const on = !meta.worn[s]; if (on) meta.worn[s] = [k, g];
    html += `<div class="card loot" style="--g:${GRADES[g].c}"><img alt="" src="${ICONS[k]}"><div><b>${itemName(k, g)}</b><span>${itemText(k, g)}</span><div class="pips">${on ? 'You put it on' : 'Found, it is in your bag'}</div></div></div>`;
  }
  return html;
}
function loadLog(s) {
  loadBag(s);
  const num = v => { v = +v; return v > 0 && isFinite(v) ? v : 0; };
  for (const k in meta.log) if (typeof meta.log[k] === 'number') meta.log[k] = num(s.log?.[k]);
  for (const k in WEAPONS) if (num(s.log?.dmg?.[k])) meta.log.dmg[k] = num(s.log.dmg[k]);
  for (const k of [...Object.keys(ENEMIES), 'gold', ...[...MINI_BOSSES, ...LEVEL_BOSSES, ...BOSSES].map(b => b.name)]) if (num(s.log?.foes?.[k])) meta.log.foes[k] = floor(num(s.log.foes[k]));
  if (!s.log) meta.stars.forEach((m, L) => { const b = m & 1 && levelInfo(L).boss; if (b) { meta.log.bosses++; meta.log.foes[b.name] = 1; } }); // older saves: bosses on cleared levels count once
  for (const g of Object.values(TROPHIES)) for (const k in g) if ([1, 2].includes(s.trophies?.[k])) meta.trophies[k] = s.trophies[k];
  for (const k in HEROES) { meta.heroXp[k] = floor(num(s.heroXp?.[k])); meta.perks[k] = PERKS.map((_, i) => [0, 1].includes(s.perks?.[k]?.[i]) ? s.perks[k][i] : -1); }
}
function heroAtLevel(k) { let l = 1, x = meta.heroXp[k] || 0; while (l < HERO_MAX && x >= heroNeed(l)) x -= heroNeed(l++); return { l, x, need: l < HERO_MAX ? heroNeed(l) : 0 }; }
const perksOf = k => { const l = heroAtLevel(k).l; return PERKS.map((p, i) => l >= p.at ? p.pick[meta.perks[k]?.[i]] : null).filter(Boolean); };
const perkWaits = k => heroOpen(k) && PERKS.some((p, i) => meta.perks[k][i] < 0 && heroAtLevel(k).l >= p.at);
function heroHp() { return perksOf(kit.hero).reduce((n, p) => n * (p.hp || 1), 1); }
function heroBonus(s) { s.atk *= 1 + (heroAtLevel(kit.hero).l - 1) * .01; for (const p of perksOf(kit.hero)) for (const q in p.add) s[q] += p.add[q]; }

function logKill(e) {
  const k = e.boss ? e.boss.name : e.gold ? 'gold' : e.k, L = meta.log; L.kills++; if (e.boss) L.bosses++; if (e.gold) L.gold++;
  if (!L.foes[k] && k !== 'walker') toast('In the zombie book', bookName(k), ICONS[k === 'gold' ? k : e.geo]);
  L.foes[k] = (L.foes[k] || 0) + 1;
}
function logCoins(n) { meta.log.coins += max(0, floor(+n || 0)); }
let grown = null; // hero level reached in the run that just ended
function logRun() {
  const L = meta.log, k = kit.hero, was = heroAtLevel(k).l; if (G.won && G.lv && !G.scratched) L.clean++;
  for (const w in G.dealt) if (WEAPONS[w]) L.dmg[w] = (L.dmg[w] || 0) + G.dealt[w];
  meta.heroXp[k] = (meta.heroXp[k] || 0) + round(G.clock / 5 * (G.won ? 1.5 : 1)); const l = heroAtLevel(k).l; grown = l > was ? { k, l } : null;
}
function trophyNow(t) {
  if (t.of === 'bossKinds') return allBosses.filter(b => meta.log.foes[b.name]).length;
  if (t.of === 'dressed') return Object.keys(SLOTS).filter(q => Object.keys(ITEMS).some(k => ITEMS[k].slot === q && meta.bag[k][4])).length;
  if (t.of === 'combos') return Object.keys(meta.combos).length;
  if (t.of === 'mastery') return max(...Object.values(meta.mastery));
  if (t.of === 'levels') return clears();
  if (t.of === 'heroLevel') return max(...Object.keys(HEROES).map(k => heroAtLevel(k).l));
  if (t.of === 'street') { let m = 0; for (let w = 0; w < LEVELS / 10; w++) { let n = 0; for (let i = 0; i < 10; i++) { const v = meta.stars[w * 10 + i]; n += (v & 1) + (v >> 1 & 1) + (v >> 2 & 1); } m = max(m, n); } return m; }
  return meta.log[t.of] || 0;
}
const trophyNeed = t => t.need || { bossKinds: allBosses.length, combos: Object.keys(COMBOS).length, mastery: MASTERY }[t.of];
function trophyCheck(show) { for (const [k, t] of allTrophies) if (!meta.trophies[k] && trophyNow(t) >= trophyNeed(t)) { meta.trophies[k] = 1; if (show) toast('Trophy earned', t.name, ICONS[t.pic]); } }
const trophiesReady = () => allTrophies.filter(([k]) => meta.trophies[k] === 1).length;
function endNotes() {
  trophyCheck(); save(); const n = trophiesReady();
  return `${grown ? `<p class="note">${HEROES[grown.k].name} is now level ${grown.l}${heroOpen(grown.k) && PERKS.some(p => p.at === grown.l) ? '. Pick a perk under Heroes' : ''}</p>` : ''}${n ? `<p class="note">${n} ${n > 1 ? 'trophies' : 'trophy'} ready to collect under Missions</p>` : ''}`;
}
// Small notices wait their turn in the bottom corner, away from the hero and the buttons
const toasts = []; let toasting = false;
function toast(kind, name, pic) { if (window.__bot || toasts.length > 5) return; toasts.push([kind, name, pic]); if (!toasting) nextToast(); }
function nextToast() {
  const t = toasts.shift(), b = $('toast'); toasting = !!t; if (!t) return;
  if (!G) { toasts.length = 0; toasting = false; return; }
  b.innerHTML = `<img alt="" src="${t[2]}"><div><span>${t[0]}</span><b>${t[1]}</b></div>`; b.classList.add('on'); if (t[0][0] === 'T') Sound.play('star');
  setTimeout(() => { b.classList.remove('on'); setTimeout(nextToast, 350); }, 2600);
}
function jobTabs(on) { // one strip for the four pages behind the Missions button
  const d = document.createElement('div'); d.className = 'row tabs jobs';
  d.innerHTML = [['m', 'Missions', ready()], ['t', 'Trophies', trophiesReady()], ['r', 'Records'], ['z', 'Zombies']].map(([k, t, dot]) => `<button data-j="${k}" class="${k === on ? 'sel' : ''} ${dot ? 'dotted' : ''}">${t}</button>`).join('');
  $('sheet').querySelector('h2').after(d); d.querySelectorAll('button').forEach(b => b.onclick = () => { Sound.play('tap'); ({ m: missions, t: trophies, r: records, z: book })[b.dataset.j](); });
  $('home').onclick = home;
}
function trophies() {
  $('menu').hidden = true; trophyCheck(); const n = allTrophies.filter(([k]) => meta.trophies[k]).length, r = trophiesReady();
  const row = ([k, t]) => { const need = trophyNeed(t), v = min(need, trophyNow(t)), s = meta.trophies[k], full = s || v >= need; return `<div class="buy pic trophy ${s ? '' : 'todo'} ${s === 1 ? 'won' : ''}"><img alt="" src="${ICONS[t.pic] || ICONS.star}"><div><b>${t.name}</b><span>${t.text}</span>${full ? '' : `<div class="bar"><i style="width:${v / need * 100}%"></i></div><span>${nice(v)} of ${nice(need)}</span>`}</div>${s === 2 ? '<em>Collected</em>' : `<button data-c="${k}" ${s === 1 ? '' : 'disabled'}>${t.pay} coins</button>`}</div>`; };
  const wait = allTrophies.filter(([k]) => meta.trophies[k] === 1);
  sheet(`<h2>Trophies</h2><p>${n} of ${allTrophies.length} earned. You have ${nice(meta.coins)} coins.</p>${r > 1 ? `<button id="allT" class="up">Collect all ${r}: ${wait.reduce((a, [, t]) => a + t.pay, 0)} coins</button>` : ''}${r ? `<h3>Ready to collect</h3>${wait.map(row).join('')}` : ''}${Object.entries(TROPHIES).map(([g, o]) => { const l = Object.entries(o), rest = l.filter(([k]) => meta.trophies[k] !== 1).sort((a, b) => (meta.trophies[a[0]] || 0) - (meta.trophies[b[0]] || 0)); return rest.length ? `<h3>${g}<span>${l.filter(([k]) => meta.trophies[k]).length} of ${l.length}</span></h3>${rest.map(row).join('')}` : ''; }).join('')}<button id="home">Done</button>`, 'shop');
  jobTabs('t'); const pay = ks => { for (const k of ks) { const t = allTrophies.find(q => q[0] === k)[1]; meta.trophies[k] = 2; meta.coins += t.pay; logCoins(t.pay); } save(); Sound.play('evo'); const y = $('modal').scrollTop; trophies(); $('modal').scrollTop = y; };
  if ($('allT')) $('allT').onclick = () => pay(wait.map(w => w[0]));
  $('sheet').querySelectorAll('[data-c]').forEach(b => b.onclick = () => pay([b.dataset.c]));
}
function records() {
  $('menu').hidden = true; const L = meta.log, d = Object.entries(L.dmg).sort((a, b) => b[1] - a[1]).slice(0, 5), t = L.time, long = max(...meta.best);
  const hero = Object.keys(HEROES).filter(k => meta.heroXp[k]).sort((a, b) => meta.heroXp[b] - meta.heroXp[a])[0];
  const fav = (pic, kind, name, more) => `<div class="card fav"><img alt="" src="${ICONS[pic]}"><div><span>${kind}</span><b>${name}</b><span>${more}</span></div></div>`;
  const cells = [[nice(L.kills), 'zombies defeated'], [t < 3600 ? `${floor(t / 60)}m` : `${floor(t / 3600)}h ${floor(t % 3600 / 60)}m`, 'time played'], [nice(L.streak), 'best streak'], [clears(), 'levels cleared'], [totalStars(), 'stars'], [long ? mmss(long) : '0:00', 'longest long run'], [nice(L.coins), 'coins earned'], [nice(L.bosses), 'bosses beaten'], [nice(L.elite), 'elites defeated'], [nice(L.gold), 'golden zombies'], [nice(L.rescue), 'survivors rescued'], [nice(L.evolve), 'weapons evolved']];
  sheet(`<h2>Records</h2>${d.length ? fav(d[0][0], 'Favourite weapon', WEAPONS[d[0][0]].name, `${short(d[0][1])} damage so far`) : '<p>Play a level and your records will start to fill up.</p>'}${hero ? fav(hero, 'Favourite hero', HEROES[hero].name, `Level ${heroAtLevel(hero).l}`) : ''}<div class="sum recs">${cells.map(([a, b]) => `<div><b>${a}</b><span>${b}</span></div>`).join('')}</div>${d.length > 1 ? `<h3>Most damage</h3><div class="dmg">${d.map(([k, v]) => `<p><span>${WEAPONS[k].name}</span><i style="width:${max(2, v / d[0][1] * 100)}%"></i><em>${short(v)}</em></p>`).join('')}</div>` : ''}<button id="home">Done</button>`, 'shop');
  jobTabs('r');
}
const bookName = k => BOOK[k]?.[0] || ENEMIES[k]?.name || k[0].toUpperCase() + k.slice(1);
function bookText(k) { // new kinds describe themselves until someone writes a line for them
  if (BOOK[k]) return BOOK[k][1]; const e = ENEMIES[k]; if (typeof e?.text === 'string') return e.text; if (!e) return 'A tough one. Learn its moves and wait for a gap.';
  return e.sp >= 2.8 ? 'Fast. Keep some room around you.' : e.hp >= 50 ? 'Slow to go down. Do not let it corner you.' : e.xp >= 3 ? 'Trouble in a crowd. Pick it out first.' : 'Easy to beat alone, dangerous in numbers.';
}
function book() {
  $('menu').hidden = true; const f = meta.log.foes, kinds = [...bookKinds, 'gold'], met = [...kinds, ...allBosses.map(b => b.name)].filter(k => f[k]).length;
  const where = k => { if (k === 'gold') return 'Turns up once in a while on any street'; const c = CAST.find(q => q[0] === k); return c ? `Look out for it from level ${c[1] + 1}` : 'Still out there somewhere'; };
  const bossAt = b => { const w = LEVEL_BOSSES.findIndex(q => q.name === b.name), m = MINI_BOSSES.findIndex(q => q.name === b.name); return w >= 0 ? `Waits on level ${w * 10 + GOALS.indexOf('boss') + 1}` : m >= 0 ? `Waits on level ${m * 10 + GOALS.indexOf('mini') + 1}` : 'Found on long runs'; };
  const row = (k, pic, hint) => `<div class="gear zed ${f[k] ? '' : 'lock'}"><img alt="" src="${ICONS[pic] || ICONS.walker}"><div><b>${f[k] ? bookName(k) : 'Not met yet'}</b><span>${f[k] ? bookText(k) : hint}</span>${f[k] ? `<span class="n">${nice(f[k])} defeated</span>` : ''}</div></div>`;
  sheet(`<h2>Zombie book</h2><p>${met} of ${kinds.length + allBosses.length} pages filled. Defeat something once to add it.</p><h3>On the street</h3>${kinds.map(k => row(k, k, where(k))).join('')}<h3>Bosses</h3>${allBosses.map(b => row(b.name, b.geo, bossAt(b))).join('')}<button id="home">Done</button>`, 'shop');
  jobTabs('z');
}
function heroLevels() { // adds the level bar and perks to each hero on the Heroes screen
  const rows = $('sheet').querySelectorAll('.gear'); Object.keys(HEROES).forEach((k, n) => {
    if (!heroOpen(k) || !rows[n]) return; const h = heroAtLevel(k), d = document.createElement('div'); d.className = 'grow';
    d.innerHTML = `<div class="lv"><b>Level ${h.l}</b><div class="bar"><i style="width:${h.need ? h.x / h.need * 100 : 100}%"></i></div><span>${h.l > 1 ? `+${h.l - 1}% damage` : `${h.x} of ${h.need}`}</span></div>${PERKS.map((p, i) => h.l < p.at ? '' : `<div class="perks ${meta.perks[k][i] < 0 ? 'wait' : ''}">${p.pick.map((q, j) => `<button data-p="${k},${i},${j}" class="${meta.perks[k][i] === j ? 'sel' : ''}" aria-pressed="${meta.perks[k][i] === j}"><b>${q.name}</b><span>${q.text}</span></button>`).join('')}</div>`).join('')}`;
    rows[n].append(d);
  });
  const p = document.createElement('p'); p.textContent = 'Heroes level up as you play them. Pick a perk at levels 5 and 10, and swap it any time.'; $('sheet').querySelector('p').after(p);
  $('sheet').querySelectorAll('[data-p]').forEach(b => b.onclick = () => { const [k, i, j] = b.dataset.p.split(','), y = $('modal').scrollTop; meta.perks[k][i] = +j; save(); Sound.play('tap'); heroes(); $('modal').scrollTop = y; });
}

// ---------- Carry on after the page was closed mid-level ----------
const RUN = 'horde-street-run', KEEP = ['t', 'ev', 'done', 'count', 'kills', 'coins', 'lvl', 'xp', 'life', 'pending', 'nextElite', 'nextHorde', 'gotStar', 'inv', 'evo', 'pas', 'dealt', 'cds', 'clock', 'van', 'left', 'heading'];
KEEP.push('rush', 'rushN', 'rushT', 'scratched', 'prizes', 'cleared', 'nextOver', 'overN');
const dropRun = () => { try { localStorage.removeItem(RUN); } catch { /* storage is off */ } };
function checkpoint() {
  if (!G || G.over || G.won || G.ending || window.__bot || !['play', 'pause'].includes(state)) return;
  const s = { v: 1, dark: !!G.lv?.dark, pals: G.friends.map(f => f.k), sel: G.lv?.L, long: !G.lv, day: G.lv?.daily, world: G.chapter, kit, hp: G.p.hp, x: G.p.x, z: G.p.z, boss: G.boss ? G.boss.hp / G.boss.max : 0, chests: 0 };
  s.ride = G.p.ride; s.chests += G.items.filter(i => i.k === 'chest').length; // a dropped chest is not lost
  for (const k of KEEP) s[k] = G[k]; if (G.bags) { s.pending += G.bags.cost; s.prizes += G.bags.gold ? 1 : 0; } // bags you have not picked come down again
  try { localStorage.setItem(RUN, JSON.stringify(s)); } catch { /* storage is off */ } save();
}
function restore(s) {
  for (const k of KEEP) if (s[k] != null && typeof s[k] === typeof G[k] && Array.isArray(s[k]) === Array.isArray(G[k])) G[k] = s[k];
  for (const k in G.evo) if (!WEAPONS[k]) delete G.evo[k]; else G.evo[k] = G.evo[k] === 2 ? 2 : 1;
  for (const q of [G.inv, G.pas]) for (const k in q) q[k] = clamp(floor(+q[k] || 1), 1, 5);
  G.cds = [0, 1].map(i => +G.cds[i] || 0); G.p.ride = clamp(+s.ride || 0, 0, 8);
  G.st = stats(); Object.assign(G.p, { hp: clamp(+s.hp || 1, 1, G.st.max), x: +s.x || 0, z: +s.z || 0, safe: 3 }); G.pending = clamp(floor(+G.pending || 0), 0, 60); G.prizes = clamp(floor((+G.prizes || 0) + (+s.chests || 0)), 0, 20); G.elites = G.count; G.starOut = !!G.gotStar; G.bossLeft = s.boss; G.helpT = rnd(10, 20); for (const k of [].concat(s.pals || []).slice(0, 3)) if (HEROES[k] && k !== kit.hero && !G.friends.some(f => f.k === k)) addFriend(k, G.p.x - 1, G.p.z + 1); if (s.boss && !G.lv) G.ev = max(0, G.ev - 1);
}
function offerRun() {
  let s; try { s = JSON.parse(localStorage.getItem(RUN)); } catch { /* damaged or missing */ }
  if (!s || s.v !== 1 || !HEROES[s.kit?.hero] || !WEAPONS[s.kit.start] || !s.kit.equip?.every?.(k => !k || ABILITIES[k]) || !Object.keys(s.inv || {}).length || !Object.keys(s.inv).every(k => WEAPONS[k]) || !Object.keys(s.pas || {}).every(k => PASSIVES[k]) || (!s.long && !(s.sel >= 0 && s.sel < LEVELS))) return dropRun();
  $('menu').hidden = true; const name = s.day ? 'the daily challenge' : s.rush === true ? 'your boss rush' : s.long ? 'your long run' : `${s.dark ? 'nightmare' : 'level'} ${s.sel + 1}`;
  sheet(`<h2>Carry on?</h2><p>You left ${name} at ${mmss(+s.t || 0)}, with ${+s.kills || 0} zombies defeated.</p><button class="big" id="go">Carry on</button><button id="home">Give up and keep ${+s.coins || 0} coins</button>`, 'shop');
  $('go').onclick = () => { if (s.long) meta.world = clamp(+s.world || 0, 0, 4); else if (!s.day) { meta.sel = clamp(s.sel, 0, meta.level); meta.dark = s.dark === true && darkOpen(); } play(s.long ? true : s.day ? 'daily' : false, s); };
  $('home').addEventListener('click', () => { logCoins(s.coins); });
  $('home').onclick = () => { meta.coins += max(0, floor(+s.coins || 0)); dropRun(); save(); home(); };
}
addEventListener('pagehide', checkpoint);

function turn(d) { meta.sel = clamp(meta.sel + d, 0, meta.level); save(); menuUI(); street(meta.world); Sound.play('tap'); }
$('play').onclick = () => play(); $('prev').onclick = () => turn(-1); $('next').onclick = () => turn(1); $('pauseBtn').onclick = pause;
$('setBtn').onclick = () => settings(home);
function map(w = floor(meta.sel / 10)) {
  $('menu').hidden = true; street(w); const open = meta.level >= w * 10;
  const next = Object.keys(UNLOCKS).map(Number).find(l => l > meta.level && !(meta.old && OLD.includes(UNLOCKS[l])));
  sheet(`<div class="top"><button id="mp" aria-label="Previous street" ${w ? '' : 'disabled'}>‹</button><h2>${CHAPTERS[w].name}</h2><button id="mn" aria-label="Next street" ${w < 4 ? '' : 'disabled'}>›</button></div>
  ${darkOpen() ? `<div class="row two"><button id="day" class="${meta.dark ? '' : 'sel'}">Normal</button><button id="dark" class="${meta.dark ? 'sel' : ''}">Nightmare</button></div>${meta.dark ? `<p>${crowns()} of ${LEVELS} crowns. Each one adds 1% damage forever.</p>` : ''}` : w === 4 ? '<p>Clear level 50 to open Nightmare mode.</p>' : ''}
  <div class="levels">${Array.from({ length: 10 }, (_, i) => { const L = w * 10 + i, q = meta.dark ? nightmare(L) : levelInfo(L), lock = L > meta.level; return `<button data-l="${L}" class="${q.boss ? 'bossy' : ''} ${L === meta.sel ? 'cur' : ''}" ${lock ? 'disabled' : ''}><b>${L + 1}</b><span>${q.text}${q.twist ? `<small>${TWISTS[q.twist].name}</small>` : ''}</span><em>${meta.dark ? crownSVG(meta.crowns[L]) : [1, 2, 4].map(b => starSVG(meta.stars[L] & b)).join('')}</em></button>`; }).join('')}</div>
  ${next ? `<div class="card"><img alt="" src="${ICONS[thing(UNLOCKS[next]).icon]}"><div><b>${thing(UNLOCKS[next]).name}</b><span>Clear level ${next} to unlock it</span></div></div>` : ''}
  <button id="rush" ${meta.level >= 10 ? '' : 'disabled'}>Boss rush: ${meta.level >= 10 ? `all ${RUSH.length} bosses in a row${meta.log.rush ? `. Best ${meta.log.rush}` : ''}` : 'clear level 10 to open'}</button>
  <button id="long" ${open ? '' : 'disabled'}>Long run: 3 bosses, then overtime${meta.best[w] ? `. Best ${mmss(meta.best[w])}` : ''}</button><button id="home">Done</button>`, 'shop');
  if ($('dark')) { $('dark').onclick = () => { meta.dark = true; save(); map(w); }; $('day').onclick = () => { meta.dark = false; save(); map(w); }; }
  $('mp').onclick = () => map(w - 1); $('mn').onclick = () => map(w + 1); $('home').onclick = home; $('rush').onclick = () => { meta.world = w; play('rush'); }; $('long').onclick = () => { meta.world = w; play(true); };
  $('sheet').querySelectorAll('[data-l]').forEach(b => b.onclick = () => { meta.sel = +b.dataset.l; save(); home(); });
}
function bagTab(found = '') {
  $('menu').hidden = true; const rows = [], on = wearing(), pairs = Object.values(meta.bag).some(b => b.some((n, g) => g < 4 && n > 1));
  for (const s in SLOTS) {
    const own = []; for (const k in ITEMS) if (ITEMS[k].slot === s) meta.bag[k].forEach((n, g) => { if (n) own.push([k, g, n]); }); own.sort((a, b) => b[1] - a[1]);
    rows.push(`<h3>${SLOTS[s]}<span>${on.some(w => ITEMS[w[0]].slot === s) ? '' : own.length ? 'Nothing on' : 'None yet'}</span></h3>${own.map(([k, g, n]) => { const w = on.some(q => q[0] === k && q[1] === g); return `<div class="gear loot" style="--g:${GRADES[g].c}"><img alt="" src="${ICONS[k]}"><div><b>${itemName(k, g)}${n > 1 ? ` x${n}` : ''}</b><span>${itemText(k, g)}</span></div><div class="acts"><button data-w="${k} ${g}" class="${w ? 'sel' : ''}">${w ? 'Wearing' : 'Wear'}</button>${g < 4 ? `<button data-m="${k} ${g}" class="up" ${n > 1 ? '' : 'disabled'}>${n > 1 ? 'Merge 2' : 'Need 2'}</button>` : ''}</div></div>`; }).join('')}`);
  }
  sheet(`<h2>Gear</h2><p>${meta.coins} coins to spend</p><div class="row tabs five">${tabs('b')}</div><p>Levels you clear leave something behind. Two that match merge into a better one.</p>${found}<button id="box" class="${meta.boxes ? 'big' : ''}" ${meta.boxes || meta.coins >= BOX ? '' : 'disabled'}>${meta.boxes ? `Open a free box (${meta.boxes})` : `Open a mystery box, ${BOX} coins`}</button><div class="row two"><button id="best" ${rows.join('').includes('data-w') ? '' : 'disabled'}>Wear the best</button><button id="mall" ${pairs ? '' : 'disabled'}>Merge all</button></div>${rows.join('')}<button id="home">Done</button>`, 'shop');
  $('home').onclick = home; tabClicks(); const again = f => { const y = f ? 0 : $('modal').scrollTop; save(); bagTab(f); $('modal').scrollTop = y; };
  $('box').onclick = () => { if (meta.boxes) meta.boxes--; else meta.coins -= BOX; Sound.play('evo'); again(findLoot(1, floor(meta.level / 10))); };
  $('mall').onclick = () => { for (const k in ITEMS) for (let g = 0; g < 4; g++) while (meta.bag[k][g] > 1) mergeItem(k, g); Sound.play('evo'); again(); };
  $('best').onclick = () => { for (const s in SLOTS) { let b = meta.worn[s]; for (const k in ITEMS) if (ITEMS[k].slot === s) meta.bag[k].forEach((n, g) => { if (n && (!b || g > b[1])) b = [k, g]; }); meta.worn[s] = b; } Sound.play('tap'); again(); };
  $('sheet').querySelectorAll('[data-w]').forEach(b => b.onclick = () => { const [k, g] = b.dataset.w.split(' '), s = ITEMS[k].slot, w = meta.worn[s]; meta.worn[s] = w && w[0] === k && w[1] === +g ? null : [k, +g]; Sound.play('tap'); again(); });
  $('sheet').querySelectorAll('[data-m]').forEach(b => b.onclick = () => { const [k, g] = b.dataset.m.split(' '); mergeItem(k, +g); Sound.play('evo'); again(); });
}
function gear(tab) {
  if (tab === 'b') return bagTab();
  if (tab === 'p') return petsTab(); if (tab === 'c') return combosTab();
  $('menu').hidden = true; const W = tab === 'w', set = W ? WEAPONS : ABILITIES;
  const keys = Object.keys(set).sort((a, b) => (has(b) - has(a)) || lockOf(a) - lockOf(b));
  sheet(`<h2>Gear</h2><p>${meta.coins} coins to spend</p><div class="row tabs five">${tabs(tab)}</div>
  <p>${W ? 'Pick the weapon you start with. Mastery adds 8% damage a level, forever.' : has('slot2') ? 'Pick two. Space or Q uses the first, E the second, or tap the buttons.' : 'Pick one. Clear level 5 for a second slot.'}</p>
  ${keys.map(k => {
    const o = set[k], ok = has(k), l = W ? meta.mastery[k] || 0 : meta.ability[k] || 1, m = W ? MASTERY : 5, c = W ? masteryCost(l) : abilityCost(l - 1), on = W ? meta.start === k : meta.equip.includes(k);
    if (!ok) return `<div class="gear lock"><img alt="" src="${ICONS[k]}"><div><b>${o.name}</b><span>Clear level ${lockOf(k)} to unlock</span></div></div>`;
    return `<div class="gear"><img alt="" src="${ICONS[k]}"><div><b>${o.name}</b><span>${W ? o.text[0] : `${o.text}. ${o.p[l - 1]} ${o.up}, ready every ${o.cd}s`}</span><div class="pips">${pips(l, m)}</div></div><div class="acts"><button data-e="${k}" class="${on ? 'sel' : ''}">${on ? W ? 'Starting' : 'Equipped' : W ? 'Start with' : 'Equip'}</button><button data-u="${k}" class="up" ${l >= m || meta.coins < c ? 'disabled' : ''}>${l >= m ? 'Max' : `${c} coins`}</button></div></div>`;
  }).join('')}<button id="home">Done</button>`, 'shop');
  const again = () => { const y = $('modal').scrollTop; save(); gear(tab); $('modal').scrollTop = y; };
  $('home').onclick = home; tabClicks();
  $('sheet').querySelectorAll('[data-e]').forEach(b => b.onclick = () => {
    const k = b.dataset.e; Sound.play('tap'); if (W) meta.start = k; else if (!has('slot2')) meta.equip = [k, null];
    else if (meta.equip.includes(k)) { if (meta.equip[1]) meta.equip = [meta.equip.find(q => q !== k), null]; } else meta.equip = meta.equip[1] ? [meta.equip[1], k] : [meta.equip[0], k]; again();
  });
  $('sheet').querySelectorAll('[data-u]').forEach(b => b.onclick = () => { const k = b.dataset.u; if (W) { meta.coins -= masteryCost(meta.mastery[k] || 0); meta.mastery[k] = (meta.mastery[k] || 0) + 1; } else { meta.coins -= abilityCost(meta.ability[k] - 1); meta.ability[k]++; } Sound.play('coin'); again(); });
}
function petsTab() {
  $('menu').hidden = true;
  sheet(`<h2>Gear</h2><p>${meta.coins} coins to spend</p><div class="row tabs five">${tabs('p')}</div><p>One pet comes along to every level.</p>${Object.entries(PETS).map(([k, o]) => {
    if (!petOpen(k)) return `<div class="gear lock"><img alt="" src="${ICONS[k]}"><div><b>${o.name}</b><span>Clear level ${o.level} to meet this pet</span></div></div>`;
    const l = meta.pets[k] || 1, c = petCost(l - 1), on = meta.pet === k; return `<div class="gear"><img alt="" src="${ICONS[k]}"><div><b>${o.name}</b><span>${o.text}. ${o.p[l - 1]} ${o.up}</span><div class="pips">${pips(l, 5)}</div></div><div class="acts"><button data-e="${k}" class="${on ? 'sel' : ''}">${on ? 'With you' : 'Bring'}</button><button data-u="${k}" class="up" ${l >= 5 || meta.coins < c ? 'disabled' : ''}>${l >= 5 ? 'Max' : `${c} coins`}</button></div></div>`; }).join('')}<button id="home">Done</button>`, 'shop');
  $('home').onclick = home; tabClicks();
  const again = () => { save(); petsTab(); };
  $('sheet').querySelectorAll('[data-e]').forEach(b => b.onclick = () => { meta.pet = meta.pet === b.dataset.e ? null : b.dataset.e; Sound.play('tap'); again(); });
  $('sheet').querySelectorAll('[data-u]').forEach(b => b.onclick = () => { const k = b.dataset.u; meta.coins -= petCost((meta.pets[k] || 1) - 1); meta.pets[k] = (meta.pets[k] || 1) + 1; Sound.play('coin'); again(); });
}
function hats() {
  $('menu').hidden = true;
  sheet(`<h2>Hats</h2><div class="row two"><button id="thero">Heroes</button><button class="sel">Hats</button></div><p>${meta.coins} coins to spend. Hats are just for looks and fit every hero.</p><div class="hats">${Object.entries(HATS).map(([k, h]) => { const ok = hatOpen(k), on = meta.hat === k; return `<button data-t="${k}" class="${on ? 'sel' : ''}" ${ok || (h.cost && meta.coins >= h.cost) ? '' : 'disabled'}><img alt="" src="${ICONS['hat_' + k]}"><b>${h.name}</b><span>${on ? 'Wearing' : ok ? 'Wear' : h.cost ? `${h.cost} coins` : h.text}</span></button>`; }).join('')}</div><button id="home">Done</button>`, 'shop');
  $('home').onclick = home; $('thero').onclick = heroes;
  $('sheet').querySelectorAll('[data-t]').forEach(b => b.onclick = () => { const k = b.dataset.t, y = $('modal').scrollTop; if (hatOpen(k)) { meta.hat = meta.hat === k ? null : k; Sound.play('tap'); } else { meta.coins -= HATS[k].cost; meta.hats[k] = 1; meta.hat = k; Sound.play('evo'); } save(); hats(); $('modal').scrollTop = y; });
}
function combosTab() {
  $('menu').hidden = true; const n = Object.keys(meta.combos).length;
  sheet(`<h2>Gear</h2><div class="row tabs five">${tabs('c')}</div><p>${n} of ${Object.keys(COMBOS).length} combos found. Carry both weapons in one level to set one off.</p>${Object.entries(COMBOS).map(([k, c]) => { const f = meta.combos[k]; return `<div class="gear pair ${f ? '' : 'lock'}"><div class="duo"><img alt="" src="${ICONS[c.a]}">${f ? `<img alt="" src="${ICONS[c.b]}">` : '<i>?</i>'}</div><div><b>${f ? c.name : 'Not found yet'}</b><span>${f ? `${WEAPONS[c.a].name} and ${WEAPONS[c.b].name.toLowerCase()}. ${c.text}` : `${WEAPONS[c.a].name} and something else`}</span></div></div>`; }).join('')}<button id="home">Done</button>`, 'shop');
  $('home').onclick = home; tabClicks();
}
const tabs = on => [['b', 'Bag'], ['w', 'Weapons'], ['a', 'Abilities'], ['p', 'Pets'], ['c', 'Combos']].map(([k, t]) => `<button data-tab="${k}" class="${k === on ? 'sel' : ''}">${t}</button>`).join('');
const tabClicks = () => $('sheet').querySelectorAll('[data-tab]').forEach(b => b.onclick = () => gear(b.dataset.tab));
function heroes() {
  $('menu').hidden = true;
  sheet(`<h2>Heroes</h2><div class="row two"><button class="sel">Heroes</button><button id="thats">Hats</button></div><p>You have ${totalStars()} stars. Earn up to 3 on every level.</p>${Object.entries(HEROES).map(([k, h]) => { const ok = heroOpen(k), on = meta.hero === k; return `<div class="gear ${ok ? '' : 'lock3'}"><img alt="" src="${ICONS[k]}"><div><b>${h.name}</b><span>${h.text}</span></div><div class="acts">${ok ? `<button data-h="${k}" class="${on ? 'sel' : ''}">${on ? 'Playing' : 'Choose'}</button>` : `<strong>${starSVG(1)} ${h.stars}</strong>`}</div></div>`; }).join('')}<button id="home">Done</button>`, 'shop');
  heroLevels();
  $('thats').onclick = hats; $('home').onclick = home; $('sheet').querySelectorAll('[data-h]').forEach(b => b.onclick = () => { meta.hero = b.dataset.h; save(); Sound.play('tap'); heroes(); });
}
$('heroBtn').onclick = heroes;
function shop() {
  $('menu').hidden = true;
  sheet(`<h2>Upgrades</h2><p>${meta.coins} coins to spend. These last forever.</p>${Object.entries(SHOP).map(([k, s]) => { const l = owned(k), c = s.cost * (l + 1); return `<div class="buy pic"><img alt="" src="${ICONS[SHOP_PIC[k]] || ICONS.coin}"><div><b>${s.name}</b><span>${s.text}</span><div class="pips">${s.max > 1 ? `Level ${l} of ${s.max}` : l ? 'Owned' : 'Not owned'}</div></div><button data-k="${k}" ${l >= s.max || meta.coins < c ? 'disabled' : ''}>${l >= s.max ? 'Max' : c + ' coins'}</button></div>`; }).join('')}<button id="home">Done</button>`, 'shop');
  $('home').onclick = home;
  $('sheet').querySelectorAll('[data-k]').forEach(b => b.onclick = () => { const k = b.dataset.k, y = $('modal').scrollTop; meta.coins -= SHOP[k].cost * (owned(k) + 1); meta.shop[k] = owned(k) + 1; save(); Sound.play('coin'); shop(); $('modal').scrollTop = y; });
}
$('shopBtn').onclick = shop; $('mapBtn').onclick = () => map(); $('gearBtn').onclick = () => gear('w');

// ---------- Drawing ----------
const v3 = new THREE.Vector3(), cam = { x: 0, z: 0 };
const project = (x, y, z) => { v3.set(x, y, z).project(camera); return [(v3.x + 1) / 2 * W, (1 - v3.y) / 2 * H]; };
function resize() {
  W = max(1, innerWidth); H = max(1, innerHeight); renderer.setPixelRatio(dpr); renderer.setSize(W, H, false); over.width = W * dpr; over.height = H * dpr;
  camera.aspect = W / H; const k = camera.aspect < .8 ? 1.42 : 1.08; camOff = [0, 19 * k, 12.5 * k];
  camera.position.set(...camOff); camera.lookAt(0, .6, -.6); camera.updateProjectionMatrix(); camera.updateMatrixWorld();
  const at = (x, y) => { v3.set(x, y, .5).unproject(camera).sub(camera.position); const t = -camera.position.y / v3.y; return [camera.position.x + v3.x * t, camera.position.z + v3.z * t]; };
  const a = at(1, 1), b = at(1, -1); view = { w: (a[0] + b[0]) / 2, top: -a[1], bot: b[1] }; view.far = hypot(max(view.w, 6), max(view.top, view.bot));
}
addEventListener('resize', resize);
function sunAt(x, z, r) {
  const s = sun.shadow.camera; if (s.right !== r) { s.left = s.bottom = -r; s.right = s.top = r; s.near = 1; s.far = 90; s.updateProjectionMatrix(); }
  const q = r * 2 / 2048 * 8; x = round(x / q) * q; z = round(z / q) * q; sun.position.set(x - 22, 32, z + 9); sun.target.position.set(x, 0, z);
  sun.position.y = mood.y;
}
function drawProps(cx, cz) {
  const i0 = round(cx / TILE), j0 = round(cz / TILE), w = view.w + 6;
  for (let i = i0 - 1; i <= i0 + 1; i++) for (let j = j0 - 1; j <= j0 + 1; j++) for (const p of tileProps(i, j).list) {
    if (abs(p.x - cx) > w || p.z - cz < -view.top - 6 || p.z - cz > view.bot + 6) continue;
    if (p.k.startsWith('shop')) { // a building in front of the hero folds down so you can always see yourself
      const back = p.z - 2.6 - cz, hide = G && abs(p.x - cx) < 4.7 && back > -.4 && back < 2.9; p.cut = (p.cut || 0) + ((hide ? 1 : 0) - (p.cut || 0)) * (calm ? 1 : .2);
      B[p.k].add(p.x, 0, p.z, p.ry, p.s, { sy: p.s * (1 - p.cut * .93) }); continue;
    }
    if (dressProp(p, cx, cz)) continue;
    B[p.k].add(p.x, 0, p.z, p.ry, p.s, { c: p.c });
  }
  ground.position.set(i0 * TILE, 0, j0 * TILE);
}
// Leaves, snow, embers or confetti: a box of flecks that wraps around the camera
function weather(cx, cz, T, n = world === 2 ? 90 : 44) {
  const fall = [1.1, .5, 2.2, -1.3, 1.5][world], w = 34, h = 13, wrap = (v, s) => ((v % s) + s) % s;
  for (let i = 0; i < n; i++) { const a = i * 7.13, x = wrap(a * 5.3 + T * (.6 + i % 3 * .3) + sin(T + a) - cx, w) - w / 2, z = wrap(a * 9.7 + sin(T * .7 + a) - cz, w) - w / 2, y = wrap(a * 3.1 - T * fall * (.8 + i % 5 * .1), h); B.bit.add(cx + x, y, cz + z, a + T, world === 2 ? .42 : .5, { rx: T * 2 + a, c: air[i % air.length], sy: world === 2 ? .42 : .14, b: .15 }); }
}
function heroAt(k, x, y, z, ry, s, o) { // the hero with a hat that tilts along
  B[k].add(x, y, z, ry, s, o); if (!meta.hat) return; const h = HEAD[k] * s, t = o.rx || 0;
  B['hat_' + meta.hat].add(x + sin(ry) * h * sin(t), y + h * cos(t), z + cos(ry) * h * sin(t), ry, s * 1.05, { rx: t - .06, b: o.b || 0 });
}
function drawGame(dt) {
  const p = G.p, T = G.clock;
  cam.x = p.x; cam.z = p.z; shake = max(0, shake - dt * 1.6); const q = calm || !meta.set.shake ? 0 : shake * shake * 2.2;
  camera.position.set(cam.x + camOff[0] + rnd(-q, q), camOff[1] + rnd(-q, q), cam.z + camOff[2]); camera.lookAt(cam.x, .6, cam.z - .6); camera.updateMatrixWorld();
  const N = G.tw.night, near0 = camera.position.y + 4; torch.visible = !!N; if (N) { torch.intensity = 34; torch.position.set(p.x, 4.5, p.z + .5); } hemi.intensity = N ? .2 : 1.7; sun.intensity = N ? .16 : 2.6;
  scene.fog.near = G.tw.fog ? near0 - 2 : 34; scene.fog.far = G.tw.fog ? near0 + 8 : 70; sunAt(p.x, p.z - 3, clamp(view.far + 2, 16, 30)); drawProps(p.x, p.z);
  if (!N) { hemi.intensity = mood.hemi; sun.intensity = mood.sun; }
  drawLife(dt, p, T);
  weather(p.x, p.z, T);
  for (let i = -1; i < 2; i++) for (let j = -1; j < 2; j++) for (const q of tileProps(round(p.x / TILE) + i, round(p.z / TILE) + j).pads) {
    if (!seen(q, 4)) continue;
    if (q.k === 'boost') B.boost.add(q.x, 0, q.z, q.ry, 1, { b: .12 + .12 * sin(T * 6) }); if (q.k === 'spring') B.spring.add(q.x, 0, q.z, 0, 1, { b: q.wait > T ? .4 : 0 });
    if (q.k === 'ice') { B.disc.add(q.x, .03, q.z, 0, q.r, { c: col.ice, a: .7 }); B.disc.add(q.x - .5, .035, q.z - .5, 0, q.r * .55, { c: col.white, a: .5 }); B.ring.add(q.x, .036, q.z, 0, q.r, { c: col.white, a: .9 }); }
    if (q.k === 'oil') { B.disc.add(q.x, .03, q.z, 0, q.r, { c: col.ink, a: q.wait > T ? .35 : .85 }); B.disc.add(q.x + .7, .034, q.z + .5, 0, q.r * .5, { c: col.ink, a: .6 }); B.ring.add(q.x - .4, .036, q.z - .4, 0, q.r * .5, { c: col.violet, a: .35 }); }
  }
  for (const s of G.splats) { const q = G.clock - s.t; if (q < 9 && seen(s, 1)) { B.disc.add(s.x, .022, s.z, 0, s.r * min(1, .5 + q * 5), { c: col.goo, a: .5 * min(1, (9 - q) / 3) }); B.disc.add(s.x + s.r * 1.2, .021, s.z + s.r * .6, 0, s.r * .4, { c: col.goo, a: .5 * min(1, (9 - q) / 3) }); } }
  drawDare(T);
  if (G.van) { const v = G.van; B.van.add(v.x, 0, v.z, 0, 1.05, { b: v.hurt * .35 }); B.ring.add(v.x, .05, v.z, 0, 4.2, { c: col.green, a: .35 }); if (v.hp < v.max * .5) B.flame.add(v.x + 1.6, 1.5, v.z, T, .6, { sy: 1 + .3 * sin(T * 12), c: col.orange, a: .8 }); }
  if (G.flag) { const f = G.flag, u = T * .8 % 1; if (f.bus) B.bus.add(f.x, abs(sin(T * 9)) * .04, f.z, 0, 1); B.ring.add(f.x, .06, f.z, 0, 2.6 + u * 1.2, { c: col.yellow, a: 1 - u }); B.disc.add(f.x, .04, f.z, 0, 2.6, { c: col.yellow, a: .35 }); if (!f.bus) { B.beam.line(f.x, 0, f.z, f.x, 14, f.z, 1.5, col.yellow, .3); B.beam.line(f.x, 0, f.z, f.x, 14, f.z, .5, col.white, .5); } }
  for (const f of G.friends) { B[f.k].add(f.x, abs(sin(f.walk)) * .07, f.z, f.dir, .9, { a: f.walk }); B.ring.add(f.x, .05, f.z, 0, .55, { c: col.blue, a: .7 }); }
  if (G.lost) { const s = G.lost; B[s.k].add(s.x, abs(sin(T * 7)) * .22, s.z, s.dir, .9, { a: T * 9 }); B.disc.add(s.x, .04, s.z, 0, 2.4 * s.got, { c: col.green, a: .5 }); B.ring.add(s.x, .06, s.z, 0, 2.4, { c: col.green, a: .7 + .3 * sin(T * 5) }); }
  for (const c of G.corpses) B[c.geo].add(c.x, c.y, c.z, c.dir, c.s * min(1, (.6 - c.t) * 5), { rx: -c.t * c.spin, c: c.tint, b: max(0, .7 - c.t * 5) });
  if (p.boost > 0) B.ring.add(p.x, .07, p.z, 0, .9 + (T * 4 % 1) * .5, { c: col.blue, a: 1 - T * 4 % 1 });
  if (!(G.over && G.ending < .9)) { if (p.ride > 0) B.truck.add(p.x, abs(sin(p.walk * 1.5)) * .08, p.z, p.dir, 1.15, { b: p.ride < 1.5 ? .35 + .35 * sin(T * 25) : 0 }); heroAt(kit.hero, p.x, p.ride > 0 ? 1.05 + abs(sin(p.walk * 1.5)) * .08 : p.jump ? sin(p.jump.t * PI) * 3.6 : abs(sin(p.walk)) * .07, p.z, p.dir, 1, { a: p.walk, b: p.safe ? .3 + .3 * sin(T * 20) : p.hurt * .7, rx: p.jump ? p.jump.t * TAU : p.ride > 0 ? 0 : hypot(p.vx, p.vz) * .018 }); }
  if (G.pet) { const q = G.pet; B[q.k].add(q.x, (q.k === 'owl' ? 1.1 : 0) + abs(sin(q.ph)) * .12, q.z, q.dir, 1.25, { a: q.ph, b: q.k === 'turtle' && q.cool > 0 ? 0 : q.flash || 0 }); if (q.k === 'turtle' && q.cool <= 0) B.ring.add(p.x, .06, p.z, 0, 1, { c: col.green, a: .7 }); }
  const A = G.ab;
  if (A.shield > 0) { const q = 1.12 * min(1, A.shield * 4); B.castle.add(p.x, 0, p.z, 0, q, { sy: q * (1 + .07 * sin(T * 11)), b: A.shield < 1 ? .3 + .3 * sin(T * 25) : 0 }); }
  if (A.red > 0) { const y = 2.5 + sin(T * 3) * .05; B.lights.add(p.x, y, p.z, 0, 1.4 * min(1, A.red * 4)); B.glow.add(p.x, .08, p.z, 0, 5, { c: col.red, a: .35 }); }
  if (A.picnic) { const q = A.picnic, k = min(1, q.t * 3, (q.life - q.t) * 6); B.blanket.add(q.x, .02, q.z, .3, k); B.basket.add(q.x + 1.2, .06, q.z - 1.1, -.4, k * .9); B.ring.add(q.x, .1, q.z, 0, 2.3, { c: col.green, a: q.left > 0 ? .8 : .2 }); }
  if (A.rage > 0) for (let i = 0; i < 6; i++) { const a = T * 6 + i; B.flame.add(p.x + cos(a) * .6, .1, p.z + sin(a) * .6, i, .35, { sy: .9 + .3 * sin(T * 13 + i), c: i % 2 ? col.orange : col.red, a: .8 }); }
  if (A.decoy) { const s = 1.25 + .08 * sin(T * 9); B.decoy.add(A.decoy.x, .15 + abs(sin(T * 5)) * .25, A.decoy.z, T * 2, s, { b: A.decoy.t < 1 ? .5 + .5 * sin(T * 30) : 0, c: col.pink }); B.ring.add(A.decoy.x, .06, A.decoy.z, 0, 1 + (T * 1.2 % 1) * 2.4, { c: col.pink, a: 1 - T * 1.2 % 1 }); }
  if (A.hole) { const h = A.hole, k = min(1, h.t * 3, (3.2 - h.t) * 5); B.drain.add(h.x, .02, h.z, 0, 1.25 * k); for (let i = 0; i < 4; i++) { const u = 1 - (T * .9 + i / 4) % 1; B.ring.add(h.x, .13 + i * .01, h.z, 0, 6 * u * k, { c: i % 2 ? col.blue : col.white, a: .7 * (1 - u) + .1 }); } for (let i = 0; i < 26; i++) { const u = (T * .8 + i / 26) % 1, a = i * 2.4 + u * 5, d = 5.5 * (1 - u) + .5; B.spark.add(h.x + sin(a) * d, .2, h.z + cos(a) * d, a, .16 * k, { sz: .4, c: i % 3 ? col.blue : col.white, a: .9 }); } }
  for (const m of G.marks) { B.disc.add(m.x, .05, m.z, 0, m.r, { c: col.red, a: .28 }); B.ring.add(m.x, .06, m.z, 0, m.r, { c: col.red, a: .9 }); B.disc.add(m.x, .07, m.z, 0, m.r * clamp(1 - m.t, 0, 1), { c: col.orange, a: .5 }); }
  drawHazards(T);
  for (const e of G.foes) {
    if (!seen(e, 3)) continue; if (drawHabit(e, T)) continue; if (e.frozen > 0) { B[e.geo].add(e.x, 0, e.z, e.dir, e.s, { a: e.ph, b: e.flash * .6, c: A.red > 0 ? col.mad : col.ice }); continue; }
    if (e.fly || e.held > 0) { const u = e.fly ? 1 - e.fly.t / .42 : 0; B[e.geo].add(e.x, e.fly ? .3 + sin(u * PI) * 1.1 : e.up || .1, e.z, e.dir, e.s, { a: T * 20, b: e.flash * .8, c: e.paint > G.t0 ? WET.get(e.paintC) : e.tint, rx: e.fly ? -u * 5 : -.7 }); continue; }
    const y = e.still ? 0 : abs(sin(e.dance > 0 ? T * 6.3 : e.ph)) * (e.dance > 0 ? .45 : .06) * e.s, warn = e.boss && !['walk', 'dash'].includes(e.mode);
    B[e.geo].add(e.x, y, e.z, e.dir, e.s, { a: e.ph, b: max(e.flash * (e.boss ? .22 : .8), warn ? .2 + .2 * sin(T * 30) : 0), c: e.paint > G.t0 ? WET.get(e.paintC) : e.tint, rx: e.boss && e.mode === 'dash' ? .3 : 0 });
    if (e.elite) B.ring.add(e.x, .05, e.z, T * 2, e.r * 1.7, { c: col[AFFIXES[e.affix]?.c || 'red'], a: .9 });
    if (e.boss && e.mode === 'charge') B.beam.add(e.x + sin(e.dir) * 6.5, .05, e.z + cos(e.dir) * 6.5, e.dir, e.r * 2, { sy: .02, sz: 13, c: col.red, a: .2 + .4 * (1 - e.mt / .85) });
    if (e.boss && (e.mode === 'burst' || e.mode === 'summon')) B.ring.add(e.x, .06, e.z, 0, e.r * 3 * (1.2 - e.mt), { c: col.acid, a: .8 });
  }
  if (G.arena) for (let i = 0; i < 40; i++) { const a = i / 40 * TAU; B.barrier.add(G.arena.x + cos(a) * G.arena.r, 0, G.arena.z + sin(a) * G.arena.r, -a + PI / 2, 1.05); }
  drawBags(T);
  for (const i of G.items) { if (i.k === 'truck') { B.truck.add(i.x, 0, i.z, .6, 1.15, { b: .15 + .15 * sin(T * 6) }); B.ring.add(i.x, .05, i.z, 0, 2 + (T % 1) * 1.2, { c: col.yellow, a: 1 - T % 1 }); continue; } B[i.k].add(i.x, i.k === 'chest' ? 0 : .12 + sin(T * 4) * .08, i.z, i.k === 'chest' ? 0 : T * 2, i.k === 'chest' ? 1.2 : i.k === 'coin' ? 1 : 1.25); if (i.k !== 'coin') B.ring.add(i.x, .05, i.z, 0, .9 + (T * .8 % 1) * .7, { c: i.k === 'chest' ? col.yellow : col.white, a: .9 * (1 - T * .8 % 1) }); }
  for (const s of G.shots) {
    if (s.k === 'nail') B.nail.add(s.x, s.y, s.z, atan2(s.vx, s.vz), s.spill ? .95 : 1.15, { b: .3 }); if (s.k === 'shot') { B.bit.add(s.x, .9, s.z, s.x * 3, 1.7, { rx: s.z * 3, c: s.c }); B.beam.add(s.x - s.vx * .015, .9, s.z - s.vz * .015, atan2(s.vx, s.vz), .16, { sz: .5, c: s.c, a: .7 }); }
  }
  for (const f of G.fires) {
    if (f.gas) { const k = min(1, f.t * 3, (f.life - f.t) * 2); B.disc.add(f.x, .05, f.z, 0, f.r, { c: col.acid, a: .35 * k }); for (let i = 0; i < 4 && B.orb.n < 50; i++) { const q = T * .8 + i * 1.57 + f.a; B.orb.add(f.x + cos(q) * f.r * .5, .5, f.z + sin(q) * f.r * .5, 0, f.r * .5, { sy: f.r * .35, c: i % 2 ? col.acid : col.green, a: .4 * k }); } continue; }
    const a = min(1, f.t * 6, (f.life - f.t) * 3), c1 = f.evo ? col.plum : col.red, c2 = f.evo ? col.pink : col.orange; B.disc.add(f.x, .04, f.z, 0, f.r, { c: c1, a: .5 * a }); B.disc.add(f.x, .05, f.z, 0, f.r * .7, { c: c2, a: .5 * a });
    for (let i = 0; i < 9; i++) { const q = i * 2.4 + f.x, d = f.r * sqrt((i + .5) / 9) * .92, h = (1.15 + .4 * sin(T * 11 + i * 1.9)) * a; B.flame.add(f.x + cos(q) * d, .03, f.z + sin(q) * d, i, .42 * a, { sy: h, rx: -.35, c: i % 3 ? c2 : f.evo ? col.white : col.yellow, a: .85 }); }
  }
  drawShed(p, T);
  for (const s of G.globs) B.glob.add(s.x, .75, s.z, atan2(s.vx, s.vz), 1 + sin(T * 14) * .1);
  for (const b of G.bits) B.bit.add(b.x, b.y, b.z, b.r + b.t * 5, b.s * (1 - b.t / b.life), { rx: b.t * 8, c: b.c });
  for (const f of G.fx) {
    const u = f.t / f.life, x = f.follow ? p.x : f.x, z = f.follow ? p.z : f.z;
    if (f.k === 'ring') B.ring.add(x, .09, z, 0, f.r * (.3 + .7 * sqrt(u)), { c: f.c, a: f.a * (1 - u) });
    if (f.k === 'boom') { const e = 1 - (1 - u) ** 3; B.orb.add(x, .2, z, 0, f.r * e * .8, { sy: min(2.6, f.r * e * .55), c: u < .25 ? col.white : col.orange, a: .8 * (1 - u) }); B.disc.add(x, .06, z, 0, f.r * e, { c: col.yellow, a: .7 * (1 - u) }); }
    if (f.k === 'sky') { B.beam.line(x, 0, z, x, 16, z, 1.3 * (1 - u), col.red, .5); B.beam.line(x, 0, z, x, 16, z, .5 * (1 - u), col.white, 1); B.disc.add(x, .07, z, 0, 1.7 * (.5 + u), { c: col.red, a: .7 * (1 - u) }); }
    if (f.k === 'trace') B.beam.line(x, .95, z, f.x2, .8, f.z2, .1, col.yellow, 1 - u);
    if (f.k === 'boltHit') B.disc.add(x, .07, z, 0, f.r * (.4 + u), { c: col.blue, a: .8 * (1 - u) });
    if (f.k === 'zap') for (let i = 1; i < f.pts.length; i++) { B.beam.line(...f.pts[i - 1], ...f.pts[i], f.w * 2.6, col.deep, .45 * (1 - u)); B.beam.line(...f.pts[i - 1], ...f.pts[i], f.w, col.white, 1 - u * u); }
  }
}
const crowd = Array.from({ length: 74 }, (_, i) => { const row = floor(sqrt(i)) * .95, a = i * 2.39996; return { k: i % 13 === 5 ? 'brute' : i % 4 === 1 ? 'runner' : i % 9 === 3 ? 'spitter' : 'walker', x: sin(a) * (1.8 + row * 1.15), z: -3.1 - row * 1.75 - abs(cos(a)) * 1.4, s: rnd(.92, 1.1), ph: i * 1.7, c: tints[i % 4] }; });
function drawMenu(dt) {
  menuT += dt; const T = menuT, tall = W / H < .8;
  const side = W > H ? 1.35 : 0; camera.position.set(side + sin(T * .22) * .5, tall ? 2.7 : 2.1, tall ? 9 : 5.7); camera.lookAt(side, tall ? .15 : 1, -1); camera.updateMatrixWorld();
  torch.visible = false; hemi.intensity = 1.7; sun.intensity = 2.6; scene.fog.near = 9; scene.fog.far = 62; sunAt(0, -5, 18); ground.position.set(0, 0, 0);
  hemi.intensity = mood.hemi + .4; sun.intensity = 2.6; sun.position.z += 20; sun.position.y = 30; // light the hero's face
  weather(0, -3, T); for (const s of [-1, 1]) for (let i = 0; i < 5; i++) { const k = STREETS[world].swap.tree || 'tree'; B[k].add(s * (8.8 + i % 2), 0, -2.5 - i * 5, i * 2, 1.5, { c: k === 'tree' ? leaf : null }); }
  if (meta.pet) B[meta.pet].add(-1, (meta.pet === 'owl' ? .9 : 0) + abs(sin(T * 3)) * .05, .75, .35, 1.15, { a: meta.pet === 'owl' ? T * 9 : sin(T * 4) * .2 });
  heroAt(meta.hero, 0, abs(sin(T * 2.6)) * .025, .5, .3 + sin(T * .7) * .12, meta.hat ? 2.12 / (HEAD[meta.hero] + .45) : 1.12, { a: sin(T * 1.3) * .12 });
  for (const e of crowd) B[e.k].add(e.x + sin(T + e.ph) * .06, abs(sin(T * 3 + e.ph)) * .05, e.z, atan2(-e.x, 3 - e.z), e.s * ENEMIES[e.k].s, { a: T * 3 + e.ph, c: e.c });
  for (let i = 0; i < 9; i++) for (const s of [-1, 1]) B.tower.add(s * (13 + (i * 37 % 5)), -((i * 53) % 4), -7 - i * 6, s > 0 ? -PI / 2 : PI / 2, 1.25, { c: paint[(i * 2 + (s > 0 ? 3 : 0)) % 6] });
  for (let i = 0; i < 9; i++) B.tower.add((i - 4) * 6.2, -((i * 53) % 5), -52, 0, 1.3, { c: paint[i % 6] });
  for (const s of [-1, 1]) { for (let i = 0; i < 4; i++) B.lamp.add(s * 7.4, 0, -3 - i * 9, s > 0 ? PI : 0, 1.25); B.car.add(s * 5, 0, -3.4 - (s > 0 ? 5 : 0), s * .5, 1, { c: paint[s > 0 ? 2 : 0] }); }
}
// Damage numbers are pre-drawn digits, which is far cheaper than drawing text.
const digits = [['#fff8ec', 34], ['#ffd23e', 50]].map(([c, s]) => { const w = s * .62, cv = document.createElement('canvas'); cv.width = w * 10; cv.height = s * 1.2; const draw = () => { const g = cv.getContext('2d'); g.clearRect(0, 0, cv.width, cv.height); g.font = `700 ${s}px "Passion One",Impact,sans-serif`; g.textAlign = 'center'; g.textBaseline = 'middle'; g.lineWidth = s * .2; g.lineJoin = 'round'; g.strokeStyle = '#2c1a33'; g.fillStyle = c; for (let i = 0; i < 10; i++) { g.strokeText(i, w * (i + .5), s * .62); g.fillText(i, w * (i + .5), s * .62); } }; draw(); document.fonts?.load('700 30px "Passion One"').then(draw, () => {}); return { cv, w, h: s * 1.2 }; });
let mark = 0; const pics = {};
const picture = k => { const i = pics[k] || (pics[k] = Object.assign(new Image(), { src: ICONS[k] || '' })); return i.complete && i.naturalWidth ? i : null; };
function drawOver() {
  g2.setTransform(dpr, 0, 0, dpr, 0, 0); g2.clearRect(0, 0, W, H); if (!G || state === 'menu') return;
  if (meta.set.nums) for (const f of G.txt) { const [x, y] = project(f.x, f.y + f.t * 1.5, f.z), d = digits[f.big ? 1 : 0], k = .52 * (1 + max(0, .12 - f.t) * 4), w = d.w * k * .8; g2.globalAlpha = min(1, (.65 - f.t) * 5) * (hypot(f.x - G.p.x, f.z - G.p.z) < 1.8 ? .3 : 1); for (let i = 0; i < f.s.length; i++) g2.drawImage(d.cv, +f.s[i] * d.w, 0, d.w, d.h, x + (i - f.s.length / 2) * w, y - d.h * k / 2, d.w * k, d.h * k); }
  g2.globalAlpha = 1; const p = G.p;
  if (!G.over) { const [x, y] = project(p.x, 0, p.z), u = clamp(p.hp / G.st.max, 0, 1); g2.fillStyle = '#2c1a33'; g2.beginPath(); g2.roundRect(x - 27, y + 15, 54, 10, 5); g2.fill(); g2.fillStyle = u > .5 ? '#7fdc4e' : u > .25 ? '#ffc62e' : '#ff4a38'; g2.beginPath(); g2.roundRect(x - 25, y + 17, max(6, 50 * u), 6, 3); g2.fill(); }
  if (!G.over) { let n = 0; near(p.x, p.z, 1.6, () => { n++; }); mark += ((n > 3 ? 1 : 0) - mark) * .12; if (mark > .02) { const [x, y0] = project(p.x, 2.5, p.z), y = y0 - 6 - (calm ? 0 : abs(sin(G.clock * 6)) * 7); g2.globalAlpha = mark; g2.fillStyle = '#ffc62e'; g2.strokeStyle = '#2c1a33'; g2.lineWidth = 5; g2.lineJoin = 'round'; g2.beginPath(); g2.moveTo(x - 13, y - 14); g2.lineTo(x + 13, y - 14); g2.lineTo(x, y + 2); g2.closePath(); g2.stroke(); g2.fill(); g2.globalAlpha = 1; } }
  const point = (o, c, ic) => { let [x, y] = project(o.x, .6, o.z); if (x > 20 && x < W - 20 && y > 90 && y < H - 20) return; const a = atan2(y - H / 2, x - W / 2), s = min((W / 2 - 28) / abs(cos(a) || .001), (H / 2 - 100) / abs(sin(a) || .001)); const im = ic && picture(ic); if (im) { const bx = W / 2 + cos(a) * s - cos(a) * 25, by = H / 2 + sin(a) * s - sin(a) * 25; g2.fillStyle = '#fff8ec'; g2.strokeStyle = '#2c1a33'; g2.lineWidth = 3; g2.beginPath(); g2.arc(bx, by, 17, 0, TAU); g2.fill(); g2.stroke(); g2.drawImage(im, bx - 14, by - 14, 28, 28); }
    g2.save(); g2.translate(W / 2 + cos(a) * s, H / 2 + sin(a) * s); g2.rotate(a); g2.fillStyle = c; g2.strokeStyle = '#2c1a33'; g2.lineWidth = 4; g2.beginPath(); g2.moveTo(15, 0); g2.lineTo(-9, 12); g2.lineTo(-4, 0); g2.lineTo(-9, -12); g2.closePath(); g2.stroke(); g2.fill(); g2.restore(); };
  for (const i of G.items) if (['chest', 'star', 'parcel', 'truck'].includes(i.k) || (i.k !== 'coin' && hypot(i.x - p.x, i.z - p.z) < 24)) point(i, i.k === 'chest' || i.k === 'star' ? '#ffc62e' : i.k === 'parcel' ? '#38b6c9' : i.k === 'truck' ? '#ff5a42' : '#fff8ec', i.k); for (const e of G.foes) if (e.boss || e.elite || e.gold) point(e, e.gold ? '#ffd23e' : '#f0553d', e.gold ? 'coin' : e.boss ? null : e.k); if (G.lost) point(G.lost, '#7fdc4e', G.lost.k);
  for (const e of G.foes) if ((e.elite || e.gold) && seen(e)) { const [x, y] = project(e.x, 2.15 * e.s, e.z), u = clamp(e.hp / e.max, 0, 1); g2.fillStyle = '#2c1a33'; g2.beginPath(); g2.roundRect(x - 26, y - 5, 52, 10, 5); g2.fill(); g2.fillStyle = e.gold ? '#ffd23e' : '#ff5a42'; g2.beginPath(); g2.roundRect(x - 24, y - 3, max(6, 48 * u), 6, 3); g2.fill(); }
  if (G.lost) { const [x, y0] = project(G.lost.x, 2.6, G.lost.z), y = y0 - 18, w = 62; g2.fillStyle = '#fff8ec'; g2.strokeStyle = '#2c1a33'; g2.lineWidth = 3; g2.beginPath(); g2.roundRect(x - w / 2, y - 14, w, 28, 9); g2.stroke(); g2.fill(); g2.fillStyle = '#2c1a33'; g2.font = '700 20px "Passion One",Impact,sans-serif'; g2.textAlign = 'center'; g2.textBaseline = 'middle'; g2.fillText('Help!', x, y + 1); }
  if (G.dare && !G.dare.on) { const [x, y0] = project(G.dare.x, 3.1, G.dare.z), y = y0 - 10; g2.fillStyle = '#a98bff'; g2.strokeStyle = '#2c1a33'; g2.lineWidth = 3; g2.beginPath(); g2.roundRect(x - 31, y - 14, 62, 28, 9); g2.stroke(); g2.fill(); g2.fillStyle = '#2c1a33'; g2.font = '700 20px "Passion One",Impact,sans-serif'; g2.textAlign = 'center'; g2.textBaseline = 'middle'; g2.fillText('Dare', x, y + 1); }
  bagLabels(point);
  if (G.dare && (!G.dare.on || G.dare.k === 'hold')) point(G.dare, '#a98bff', 'dare');
  if (G.flag) point(G.flag, '#ffd23e', G.flag.bus ? 'bus' : null);
  if (G.van) { const v = G.van; point(v, '#ff9ac0', 'van'); const [x, y] = project(v.x, 4.9, v.z), u = clamp(v.hp / v.max, 0, 1); g2.fillStyle = '#2c1a33'; g2.beginPath(); g2.roundRect(x - 48, y - 7, 96, 14, 7); g2.fill(); g2.fillStyle = u > .5 ? '#ff9ac0' : u > .25 ? '#ffc62e' : '#ff4a38'; g2.beginPath(); g2.roundRect(x - 45, y - 4, max(8, 90 * u), 8, 4); g2.fill(); }
  const low = !G.over && !G.ending && p.hp < G.st.max * .28 ? .3 + (calm ? 0 : .14 * sin(G.clock * 7)) : 0;
  if (p.hurt > 0 || low) { const r = g2.createRadialGradient(W / 2, H / 2, min(W, H) * .3, W / 2, H / 2, hypot(W, H) * .55); r.addColorStop(0, '#e8202000'); r.addColorStop(1, '#e82020'); g2.globalAlpha = max(p.hurt * .5, low); g2.fillStyle = r; g2.fillRect(0, 0, W, H); g2.globalAlpha = 1; }
  if (stick.on && state === 'play') { g2.fillStyle = '#2c1a3355'; g2.beginPath(); g2.arc(stick.x0, stick.y0, 56, 0, TAU); g2.fill(); g2.fillStyle = '#fff8ecdd'; g2.beginPath(); g2.arc(stick.x, stick.y, 25, 0, TAU); g2.fill(); }
}
const hud = { c: {}, set(id, v, f) { if (this.c[id] !== v) { this.c[id] = v; f ? f(v) : $(id).textContent = v; } } };
function drawHud() {
  hud.set('late', G.lv?.goal === 'race' && G.left < 6, v => $('time').classList.toggle('late', v));
  dareHud();
  const L = G.lv; hud.set('time', mmss(L?.goal === 'race' ? ceil(G.left) : L?.goal === 'survive' || L?.goal === 'defend' ? max(0, ceil(L.need - G.t)) : G.rush ? G.clock : G.t));
  if (G.rush) hud.set('goal', `Boss ${min(G.rushN + 1, RUSH.length)} of ${RUSH.length}`);
  hud.set('streak', G.streak >= 25 ? G.streak : 0, v => { $('streak').textContent = v ? `${v} streak` : ''; });
  if (L) hud.set('goal', L.goal === 'survive' ? 'Survive' : L.goal === 'defend' ? 'Guard the van' : L.goal === 'race' ? `Beacons ${G.done} / ${L.need}` : L.boss ? G.boss ? `Beat ${L.boss.name}` : `${L.boss.name} in ${max(0, ceil(L.at - G.t))}` : `${{ kills: 'Defeated', hunt: 'Elites', collect: 'Parcels' }[L.goal]} ${min(G.done, L.need)} / ${L.need}`);
  $('abil').querySelectorAll('button').forEach(b => { const i = +b.dataset.i, c = G.cds[i], m = ABILITIES[kit.equip[i]].cd * (HEROES[kit.hero].cool || 1); hud.set('cd' + i, ceil(c * 4) / 4, () => { b.classList.toggle('wait', c > 0); b.children[1].style.background = c > 0 ? `conic-gradient(#0000 ${(1 - c / m) * 360}deg,#2c1a33cc 0)` : 'none'; b.children[2].textContent = c > 0 ? ceil(c) : ''; }); }); hud.set('kills', G.kills); hud.set('coins', G.coins); 
  const need = bagSize(); hud.set('xp', G.bags ? 1 : min(1, (G.pending + G.xp / xpFor(G.lvl)) / need).toFixed(2), v => $('run').style.left = `${v * 100}%`);
  hud.set('lvl', G.bags ? 'Pick a bag' : need > 1 ? `Next groceries: ${need} things` : 'Next groceries');
  const nb = G.bags && nearBag(); hud.set('offer', nb ? nb.i + nb.in.map(o => o.k + (o.to || o.path || '')).join() : '', () => { $('offer').hidden = !nb; if (nb) $('offer').innerHTML = nb.in.map(o => { const [n, t] = bagName(o); return `<p><img alt="" src="${ICONS[o.k]}"><span><b>${n}</b>${t}</span></p>`; }).join(''); });
  hud.set('boss', !!G.boss, v => { Sound.street(world, v); $('boss').hidden = !v; if (v) $('boss').firstElementChild.textContent = G.boss.boss.name; });
  if (G.boss) hud.set('bossHp', (max(0, G.boss.hp / G.boss.max)).toFixed(3), v => $('boss').querySelector('i').style.transform = `scaleX(${v})`);
}

let last = 0, slow = 0, frames = 0;
function render(dt) {
  if (G && state !== 'menu') { drawGame(dt); drawHud(); } else drawMenu(dt);
  packed = !!G && G.foes.length > (packed ? 90 : 115); for (const k in B) B[k].flush(); renderer.render(scene, camera); drawOver();
}
function loop(now) {
  padStep(now);
  requestAnimationFrame(loop); const raw = last ? (now - last) / 1000 : 1 / 60, dt = min(.05, raw); last = now;
  if (state === 'play' && !window.__bot) { const q = G.slowmo > 0 && !calm ? .3 : 1; G.slowmo -= dt; const n = dt > .026 ? 2 : 1; for (let i = 0; i < n && state === 'play'; i++) step(dt * q / n); }
  render(state === 'play' || state === 'menu' || state === 'shop' ? dt : 0);
  if (raw < .2) { slow += raw; if (++frames === 90) { if (slow / 90 > .024 && !meta.set.fast) { if (!plain) plain = true; else if (dpr > 1) { dpr = max(1, dpr - .5); resize(); } else if (sun.shadow.mapSize.x > 1024) { sun.shadow.mapSize.set(1024, 1024); sun.shadow.map?.dispose(); sun.shadow.map = null; } } slow = frames = 0; } } // step quality down on slow devices
}

// Item pictures are photographs of the real 3D models.
function shootIcons() {
  const s = new THREE.Scene(), c = new THREE.PerspectiveCamera(30, 1, .1, 20), l = new THREE.DirectionalLight('#fff', 3.2); l.position.set(-2, 4, 4); s.add(new THREE.HemisphereLight('#fff', '#c9a3b0', 2.4), l);
  const r = new THREE.WebGLRenderer({ antialias: true, alpha: true, preserveDrawingBuffer: true }); r.setSize(144, 144); const mat = new THREE.MeshLambertMaterial({ vertexColors: true }); mat.onBeforeCompile = lit.onBeforeCompile;
  const models = { ...Object.fromEntries(Object.entries(GEO.icons).filter(([, v]) => v).map(([k, v]) => [k, merge(v, false)])), meat: GEO.meat, coin: GEO.coin, chest: GEO.chest, bag: GEO.bag, parcel: GEO.parcel, truck: GEO.truck, dare: GEO.dare, bus: GEO.bus, van: GEO.van, ...Object.fromEntries(Object.keys(ENEMIES).filter(k => GEO[k]).map(k => [k, GEO[k]])), ...Object.fromEntries([...Object.keys(HEROES), ...Object.keys(PETS), ...Object.keys(HATS).map(k => 'hat_' + k)].map(k => [k, GEO[k]])) };
  for (const b of LEVEL_BOSSES) if (GEO[b.geo]) models[b.geo] = GEO[b.geo];
  for (const [k, g] of Object.entries(models)) { const q = g.clone(); q.center(); q.computeBoundingSphere(); const m = new THREE.Mesh(q, mat), R = q.boundingSphere.radius; m.rotation.set(HEROES[k] ? .1 : .35, HEROES[k] ? .35 : k === 'nail' || k === 'shoes' || k === 'rocket' ? 1.1 : -.5, 0); s.add(m); c.position.set(0, 0, R * (HEROES[k] ? 3.3 : 3.75)); c.lookAt(0, 0, 0); r.render(s, c); ICONS[k] = r.domElement.toDataURL(); s.remove(m); q.dispose(); }
  { const q = GEO.walker.clone(); q.center(); q.computeBoundingSphere(); mat.color.set('#ffd23e'); mat.emissive.set('#a86a00'); const m = new THREE.Mesh(q, mat); m.rotation.set(.35, -.5, 0); s.add(m); c.position.set(0, 0, q.boundingSphere.radius * 3.75); c.lookAt(0, 0, 0); r.render(s, c); ICONS.gold = r.domElement.toDataURL(); q.dispose(); } // the golden zombie
  r.dispose(); r.forceContextLoss();
}
shootIcons(); $('run').src = ICONS.bag; resize(); applySettings(); fillMissions(); menuUI(); street(meta.world); $('load').hidden = true; offerRun();
if (location.hash === '#dev') window.__lit = lit, window.__hs = { set lean(v) { plain = v; }, get G() { return G; }, get state() { return state; }, step, play, apply, render, options, event, keys, meta, near, useAbility, has, drop, tileAt, heroOpen, checkpoint, dailyLevel, playDay: d => play('daily', null, d), daily, track, get kit() { return kit; }, get world() { return world; }, levelInfo, win, rescues, get view() { return view; }, renderer, set chapter(c) { meta.world = c; } };
requestAnimationFrame(loop);
}
