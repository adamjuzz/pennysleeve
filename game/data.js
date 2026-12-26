// Numbers to tune live here. Level arrays read left to right, level 1 to 5; `evo` is the evolved form.
const CHAPTERS = [
  { name: 'Sunset Avenue', hp: 1, dmg: 1, sky: ['#ff8a5c', '#ffd08a'], fog: '#f7ab78', sun: '#ffe0b0', road: '#6d5a72', line: '#ffe2a8', walk: '#e0a584', slab: '#d29474', lawn: '#c9864f', leaf: '#ff9a3d' },
  { name: 'Palm Boardwalk', hp: 1.6, dmg: 1.35, sky: ['#3fb9c4', '#fbeec2'], fog: '#b6e0d4', sun: '#fff3cf', road: '#4e93a0', line: '#fff3cf', walk: '#f1dcae', slab: '#e4c98f', lawn: '#e9b96c', leaf: '#2fa58c' },
  { name: 'Whiteout Square', hp: 2.4, dmg: 1.75, sky: ['#7b7fc4', '#f4d9e6'], fog: '#cfc9e8', sun: '#fff0f2', road: '#7d83ad', line: '#ffffff', walk: '#e3e4f4', slab: '#cdd0ea', lawn: '#e2e6f8', leaf: '#ffffff' },
  { name: 'Rust Yard', hp: 3, dmg: 2, sky: ['#a8402f', '#f0b27a'], fog: '#d98d68', sun: '#ffdcb8', road: '#57474f', line: '#ffcf6b', walk: '#b9806a', slab: '#a46c58', lawn: '#8c4f43', leaf: '#d9a441' },
  { name: 'Midnight Fair', hp: 3.6, dmg: 2.3, sky: ['#2a1a5e', '#d65a9c'], fog: '#7a4596', sun: '#e2d8ff', road: '#4a4078', line: '#ff9fd0', walk: '#957bc0', slab: '#846ab0', lawn: '#5b55a0', leaf: '#ff7fc0' },
];

const WEAPONS = {
  nail:   { name: 'Nail gun', pair: 'coffee', evoName: 'Nail storm', icon: 'nail', dmg: [12, 12, 15, 17, 21], n: [1, 2, 2, 3, 4], cd: [.42, .46, .44, .42, .4], pierce: [1, 1, 2, 2, 3], evo: { dmg: 24, n: 3, cd: .13, pierce: 4 },
    text: ['Fires at the nearest enemy', 'Two nails per shot', 'More damage, nails go through one more', 'Three nails per shot', 'Four nails, more piercing'], evoText: 'Never stops firing' },
  saw:    { name: 'Buzz saws', pair: 'battery', evoName: 'Ring of teeth', icon: 'saw', dmg: [12, 13, 17, 19, 24], n: [2, 3, 3, 4, 5], r: [2.3, 2.4, 2.7, 2.8, 3], evo: { dmg: 30, n: 8, r: 3.4 },
    text: ['Blades circle you for a few seconds', 'Three blades', 'Wider and sharper', 'Four blades', 'Five blades, more damage'], evoText: 'Eight blades that never switch off' },
  fire:   { name: 'Firebomb', pair: 'fuel', evoName: 'Inferno', icon: 'fire', dmg: [7, 8, 10, 11, 14], n: [1, 2, 2, 3, 4], cd: [4, 3.9, 3.7, 3.5, 3.3], r: [1.7, 1.75, 2, 2.1, 2.3], evo: { dmg: 19, n: 6, cd: 2.9, r: 2.8 },
    text: ['Throws a bottle that leaves burning ground', 'Two bottles', 'Bigger, hotter fires', 'Three bottles', 'Four bottles'], evoText: 'Surrounds you with violet flame' },
  bolt:   { name: 'Tesla coil', pair: 'magnet', evoName: 'Thunderhead', icon: 'bolt', dmg: [24, 26, 31, 34, 42], n: [2, 3, 4, 5, 6], cd: [2.4, 2.3, 2.2, 2.05, 1.9], evo: { dmg: 56, n: 9, cd: 1.1 },
    text: ['Lightning strikes two random enemies', 'Three strikes', 'Four stronger strikes', 'Five strikes', 'Six strikes'], evoText: 'Every strike jumps to the enemies around it' },
  rocket: { name: 'Rockets', pair: 'powder', evoName: 'The big one', icon: 'rocket', dmg: [30, 34, 38, 44, 54], n: [1, 1, 2, 2, 3], cd: [2.7, 2.4, 2.4, 2.1, 2], r: [2, 2.3, 2.4, 2.7, 2.9], evo: { dmg: 130, n: 2, cd: 1.7, r: 5 },
    text: ['Launches a rocket that explodes', 'Bigger blast, faster reload', 'Two rockets', 'Bigger blast, faster reload', 'Three rockets'], evoText: 'Giant rockets that clear the street' },
  bowl:   { name: 'Bowling ball', pair: 'shoes', evoName: 'Perfect strike', icon: 'bowl', dmg: [18, 21, 23, 27, 33], n: [1, 1, 2, 2, 3], cd: [5, 5, 5, 4.8, 4.6], evo: { dmg: 52, n: 4, cd: 4.4 },
    text: ['Rolls through crowds and bounces off the screen edge', 'Hits harder', 'Two balls', 'Hits harder', 'Three balls'], evoText: 'Four heavy balls that never leave' },
  boom:   { name: 'Boombox', pair: 'vest', evoName: 'Subwoofer', icon: 'boom', dmg: [6, 7, 9, 11, 14], r: [2, 2.3, 2.6, 2.9, 3.2], evo: { dmg: 24, r: 4.3 },
    text: ['A beat that hurts and pushes back anything close', 'Louder', 'Louder and stronger', 'Louder and stronger', 'Louder and stronger'], evoText: 'A huge beat that also slows enemies' },
  drone:  { name: 'Drone', pair: 'kit', evoName: 'Gunship pair', icon: 'drone', dmg: [7, 8, 9, 11, 13], n: [3, 4, 5, 6, 8], cd: [1.7, 1.6, 1.5, 1.4, 1.3], evo: { dmg: 17, n: 10, cd: .9 },
    text: ['Follows you and sprays short bursts', 'Longer bursts', 'Longer bursts, more damage', 'Longer bursts, more damage', 'Longer bursts, more damage'], evoText: 'Two drones with heavy guns' },
  shot:   { name: 'Scatter gun', pair: 'clover', evoName: 'Street sweeper', icon: 'shot', dmg: [9, 10, 12, 14, 17], n: [5, 6, 7, 8, 10], cd: [1.1, 1.05, 1, .95, .9], evo: { dmg: 24, n: 16, cd: .55 },
    text: ['A wide blast at close range that knocks enemies back', 'More pellets', 'More pellets, more damage', 'More pellets, more damage', 'Ten pellets'], evoText: 'A wall of pellets, twice as often' },
  rang:   { name: 'Boomerang', pair: 'mitt', evoName: 'Whirlwind', icon: 'rang', dmg: [16, 18, 21, 24, 29], n: [1, 2, 2, 3, 4], cd: [2.2, 2.2, 2, 2, 1.9], evo: { dmg: 40, n: 8, cd: 1.6 },
    text: ['Cuts through everything on the way out and back', 'Two boomerangs', 'Faster and sharper', 'Three boomerangs', 'Four boomerangs'], evoText: 'Eight at once, in every direction' },
  mine:   { name: 'Street mines', pair: 'powder', evoName: 'Minefield', icon: 'mine', dmg: [34, 38, 44, 50, 60], n: [1, 1, 2, 2, 3], cd: [1.9, 1.7, 1.8, 1.6, 1.6], r: [1.8, 2, 2.1, 2.3, 2.5], evo: { dmg: 95, n: 4, cd: 1, r: 3.2 },
    text: ['Drops a mine where you walk', 'Faster, bigger blast', 'Two mines', 'Faster, bigger blast', 'Three mines'], evoText: 'Covers the street with big mines' },
  laser:  { name: 'Laser pointer', pair: 'scope', evoName: 'Lighthouse', icon: 'laser', dmg: [9, 11, 13, 16, 20], n: [1, 1, 1, 2, 2], cd: [3.4, 3.2, 3, 3, 2.7], evo: { dmg: 26, n: 4, cd: 0 },
    text: ['A long beam that burns everything in line', 'Hotter', 'Hotter, recharges faster', 'A second beam behind you', 'Hotter, recharges faster'], evoText: 'Four beams that never stop turning' },
  ice:    { name: 'Snow machine', pair: 'battery', evoName: 'Deep freeze', icon: 'ice', dmg: [10, 11, 13, 15, 18], n: [8, 9, 11, 13, 16], cd: [2.6, 2.5, 2.4, 2.2, 2], evo: { dmg: 28, n: 24, cd: 1.5 },
    text: ['A ring of ice shards that slows enemies', 'More shards', 'More shards, more damage', 'More shards, more damage', 'Sixteen shards'], evoText: 'Freezes enemies solid' },
  gas:    { name: 'Stink cloud', pair: 'book', evoName: 'Evacuation', icon: 'gas', dmg: [6, 7, 9, 11, 13], n: [1, 2, 2, 3, 3], cd: [4.5, 4.4, 4.2, 4, 3.7], r: [1.6, 1.7, 1.9, 2, 2.2], evo: { dmg: 20, n: 5, cd: 3.2, r: 3 },
    text: ['A cloud that drifts after enemies and slows them', 'Two clouds', 'Bigger and smellier', 'Three clouds', 'Bigger and smellier'], evoText: 'Five giant clouds' },
};
const PASSIVES = {
  coffee:  { name: 'Espresso', text: 'Weapons reload 8% faster', add: { haste: .08 } },
  battery: { name: 'Spare battery', text: 'Effects last 12% longer', add: { dur: .12 } },
  fuel:    { name: 'Fuel can', text: 'Areas are 9% bigger', add: { area: .09 } },
  magnet:  { name: 'Magnet', text: 'Pick up gems from 35% further away', add: { pick: .35 } },
  powder:  { name: 'Gunpowder', text: '10% more damage', add: { atk: .1 } },
  shoes:   { name: 'Running shoes', text: 'Move 7% faster', add: { speed: .07 } },
  vest:    { name: 'Padded vest', text: 'Take 9% less damage', add: { armor: .09 } },
  kit:     { name: 'First aid kit', text: 'Heal 0.6% of health every second', add: { regen: .006 } },
  clover:  { name: 'Lucky clover', text: '6% more chance of a double hit', add: { crit: .06 } },
  scope:   { name: 'Scope', text: 'Double hits do 25% more', add: { critx: .5 } },
  book:    { name: 'Comic book', text: 'Learn 10% faster', add: { xp: .1 } },
  mitt:    { name: "Catcher's mitt", text: 'Shots go through one more enemy', add: { pierce: 1 } },
};
const ENEMIES = {
  walker:  { hp: 10, sp: 1.7, dmg: 6, r: .42, s: 1, xp: 1 },
  runner:  { hp: 9, sp: 3, dmg: 5, r: .38, s: .95, xp: 1 },
  hound:   { hp: 8, sp: 3.7, dmg: 5, r: .4, s: 1, xp: 1 },
  spitter: { hp: 22, sp: 1.6, dmg: 8, r: .45, s: 1.05, xp: 3 },
  brute:   { hp: 80, sp: 1.35, dmg: 13, r: .75, s: 1.45, xp: 6 },
  bomber:  { hp: 14, sp: 3.1, dmg: 18, r: .45, s: 1, xp: 2 },
  splitter:{ hp: 34, sp: 1.5, dmg: 9, r: .6, s: 1.15, xp: 2 },
  guard:   { hp: 60, sp: 1.8, dmg: 11, r: .5, s: 1.15, xp: 4 },
  leaper:  { hp: 22, sp: 1.9, dmg: 10, r: .42, s: 1.05, xp: 3 },
  drummer: { hp: 40, sp: 1.8, dmg: 7, r: .48, s: 1.12, xp: 6 },
  digger:  { hp: 38, sp: 1.6, dmg: 10, r: .5, s: 1.1, xp: 4 },
  thrower: { hp: 32, sp: 1.6, dmg: 8, r: .48, s: 1.1, xp: 4 },
  barrel:  { hp: 1, sp: 0, dmg: 0, r: .5, s: 1.1, xp: 0 },
  crate:   { hp: 1, sp: 0, dmg: 0, r: .55, s: 1, xp: 0 },
};
// from second, enemies on the street, mix of kinds
const WAVES = [
  [0, 20, { walker: 1 }], [35, 38, { walker: 5, runner: 1 }], [75, 58, { walker: 4, runner: 3 }],
  [120, 70, { walker: 4, hound: 3 }], [165, 95, { walker: 5, runner: 3, spitter: .6, leaper: .5 }], [215, 120, { walker: 5, brute: .8, hound: 2, drummer: .3 }],
  [260, 145, { runner: 4, walker: 5, spitter: 1 }], [310, 175, { walker: 6, brute: 1.2, runner: 3, digger: .6 }], [360, 205, { hound: 5, walker: 5, spitter: 1.2, brute: .8, guard: .6 }],
  [410, 240, { walker: 5, runner: 4, brute: 1.6, thrower: .7, drummer: .3 }], [450, 270, { runner: 5, hound: 4, brute: 2, walker: 5, leaper: .6 }],
];
const EVENTS = [
  [60, 'elite', 'walker'], [100, 'horde', 'walker', 34], [150, 'boss', 0], [195, 'elite', 'runner'], [235, 'horde', 'hound', 36],
  [270, 'elite', 'spitter'], [300, 'boss', 1], [345, 'horde', 'runner', 55], [375, 'elite', 'brute'], [430, 'elite', 'brute'], [440, 'horde', 'walker', 70], [480, 'boss', 2],
];
const BOSSES = [
  { name: 'The Foreman', geo: 'bossA', hp: 1600, sp: 2.5, dmg: 18, s: 2, moves: ['charge', 'girders'] },
  { name: 'Tyre King', geo: 'bossB', hp: 13000, sp: 2.4, dmg: 20, s: 2.2, moves: ['tyres', 'burst', 'charge'] },
  { name: 'The Mayor', geo: 'bossC', hp: 70000, sp: 2.7, dmg: 24, s: 2.6, moves: ['charge', 'decree', 'burst', 'summon', 'charge'] },
];
// ---------- Campaign: 5 streets, 10 levels each ----------
const LEVELS = 50;
const GOALS = ['survive', 'kills', 'race', 'hunt', 'mini', 'collect', 'defend', 'kills', 'hunt', 'boss'];
const LEVEL_BOSSES = [
  { name: 'The Foreman', geo: 'bossA', sp: 2.5, dmg: 17, s: 2, moves: ['charge', 'girders'] },
  { name: 'Tyre King', geo: 'bossB', sp: 2.4, dmg: 17, s: 2.2, moves: ['tyres', 'charge', 'burst'] },
  { name: 'The Mayor', geo: 'bossC', sp: 2.7, dmg: 17, s: 2.5, big: 1, moves: ['charge', 'decree', 'burst', 'summon'] },
  { name: 'Crane Boss', geo: 'bossD', sp: 2.5, dmg: 17, s: 2.4, moves: ['slam', 'hook', 'charge', 'burst'] },
  { name: 'The Ringmaster', geo: 'bossE', sp: 2.8, dmg: 17, s: 2.6, big: 1, moves: ['hoops', 'spiral', 'charge', 'slam', 'summon'] },
];
const MINI_BOSSES = [
  { name: 'The Apprentice', geo: 'brute', sp: 2.6, dmg: 13, s: 2.4, moves: ['charge'] },
  { name: 'Beach Hound', geo: 'hound', sp: 3.4, dmg: 13, s: 3, moves: ['charge', 'charge', 'burst'] },
  { name: 'Snow Chief', geo: 'guard', sp: 2.5, dmg: 13, s: 2.4, moves: ['burst', 'charge'] },
  { name: 'Scrap Dog', geo: 'hound', sp: 3.7, dmg: 13, s: 3.4, moves: ['charge', 'slam'] },
  { name: 'The Understudy', geo: 'splitter', sp: 2.6, dmg: 13, s: 2.6, moves: ['spiral', 'slam', 'charge'] },
];
// Level each enemy first shows up on, and how common it is
const CAST = [['walker', 0, 5], ['runner', 1, 3], ['hound', 4, 2.5], ['spitter', 7, .7], ['brute', 9, .8], ['leaper', 10, .7], ['bomber', 12, 1.1], ['splitter', 17, 1], ['drummer', 20, .35], ['guard', 23, 1], ['digger', 30, .5], ['thrower', 40, .28]];
// Shown once, the first time each kind is on screen
const KIND_TIPS = {
  spitter: 'Spitters keep their distance. Sidestep the green blobs',
  brute: 'Brutes are slow and tough. Keep moving and wear them down',
  leaper: 'Jumpers crouch, then leap at the red circle. Step out of it',
  bomber: 'Bombers blow up next to you. Back away when they flash',
  splitter: 'Blobs split into two runners when they pop',
  drummer: 'Drummers heal and speed up zombies around them. Take them out first',
  guard: 'Guards cannot be pushed back. Give them room',
  digger: 'Diggers pop up at the red circle, then need a moment to catch their breath',
  thrower: 'Jam throwers aim at the red circle. The sticky puddle slows you down',
};
// Twists change the rules of one level. Every number multiplies the usual one.
const TWISTS = {
  fog:     { name: 'Thick fog', text: 'You can only see what is close', fog: 1 },
  rush:    { name: 'Sugar rush', text: 'Zombies are 25% faster, gems are worth half as much again', sp: 1.25, xp: 1.5 },
  giants:  { name: 'Big and slow', text: 'Fewer zombies, but they are huge', s: 1.4, hp: 1.7, sp: .72, n: .6, xp: 1.7 },
  tiny:    { name: 'Tiny terrors', text: 'Lots of little ones', s: .62, hp: .55, sp: 1.12, n: 1.35, xp: .8 },
  barrels: { name: 'Fireworks', text: 'Explosive barrels everywhere', barrels: 1 },
  payday:  { name: 'Payday', text: 'Four times the coins on this level', coins: 4, hp: .9 },
  night:   { name: 'Blackout', text: 'The street lights are out', night: 1 },
  glass:   { name: 'Glass bones', text: 'You and the zombies both take 60% more damage', dmg: 1.6, hp: .625 },
};
const TWIST_ORDER = ['rush', 'night', 'barrels', 'giants', 'payday', 'fog', 'tiny', 'glass'];
function levelInfo(L, goal = GOALS[L % 10]) {
  const w = Math.floor(L / 10), i = L % 10, q = { L, w, i, goal };
  if (goal === 'survive') q.need = 90 + i * 8 + w * 11;
  if (goal === 'race') q.need = 7 + w;
  if (goal === 'defend') q.need = 75 + w * 10;
  if (goal === 'kills') q.need = Math.round((200 + i * 25) * (1 + w * .6) / 10) * 10;
  if (goal === 'hunt') q.need = 3 + Math.ceil(w / 2);
  if (goal === 'collect') q.need = Math.min(9, 8 + w); // later crowds make each parcel harder already
  if (goal === 'mini') { q.boss = MINI_BOSSES[w]; q.at = 70 + w * 8; q.hp = 1900 * (1 + L * .3); }
  if (goal === 'boss') { q.boss = LEVEL_BOSSES[w]; q.at = 110 + w * 10; q.hp = 4500 * (1 + L * .3); }
  q.text = { race: 'Catch the bus', defend: 'Guard the ice cream van', survive: `Survive ${Math.floor((q.need || 0) / 60)}:${String((q.need || 0) % 60).padStart(2, '0')}`, kills: `Defeat ${q.need} zombies`, hunt: `Hunt ${q.need} elites`, collect: `Collect ${q.need} parcels`, mini: `Beat ${q.boss?.name}`, boss: `Beat ${q.boss?.name}` }[goal];
  const open = CAST.filter(c => c[1] <= L), mix = {};
  open.forEach(([k, at, f], n) => { if (n === 0 || n === open.length - 1 || (n * 5 + L * 3) % 7 < 4) mix[k] = f; });
  if (mix.runner && mix.hound && mix.bomber) delete mix.hound; // three fast kinds at once leaves no way out
  if (mix.hound && mix.runner && mix.leaper) delete mix.hound;
  if (mix.hound && mix.bomber && L >= 30) delete mix.bomber;
  const aim = ['spitter', 'leaper', 'drummer', 'digger', 'thrower'].filter(k => mix[k]); while (aim.length > 2) delete mix[aim.splice(L % (aim.length - 1), 1)[0]]; // at most two tricky kinds, always the newest
  q.mix = mix; q.hpx = 1.1 + L * .118; q.dmgx = 1.1 + L * .026;
  if (w === 4) q.hpx *= .9; // the last street mixes the most kinds
  q.pay = 60 + L * 9 + (goal === 'boss' ? 150 : goal === 'mini' ? 60 : 0);
  const slot = [1, 3, 6, 8].indexOf(i); q.twist = L >= 3 && slot >= 0 ? TWIST_ORDER[(w * 5 + slot) % TWIST_ORDER.length] : null;
  return q;
}
// What clearing a level gives you, by level number
const UNLOCKS = { 1: 'shot', 2: 'freeze', 3: 'bolt', 4: 'strike', 5: 'slot2', 6: 'rocket', 8: 'shield', 10: 'bowl', 12: 'rang', 14: 'decoy', 16: 'drone', 18: 'rage', 20: 'mine', 23: 'heal', 26: 'laser', 29: 'hole', 32: 'ice', 36: 'gas' };
// Abilities you trigger yourself. `p` is power at ability level 1 to 5.
const ABILITIES = {
  dash:   { name: 'Dash', cd: 5, p: [60, 90, 130, 180, 250], text: 'Rush forward and hit everything in your path', up: 'damage' },
  freeze: { name: 'Cold snap', cd: 22, p: [3, 3.6, 4.2, 4.8, 5.5], text: 'Freeze everyone on screen', up: 'seconds' },
  strike: { name: 'Air strike', cd: 24, p: [120, 180, 260, 370, 520], text: 'Bombs fall across the whole street', up: 'damage' },
  shield: { name: 'Bubble', cd: 22, p: [4, 4.7, 5.4, 6.1, 7], text: 'Nothing can hurt you, and enemies bounce off', up: 'seconds' },
  decoy:  { name: 'Decoy', cd: 20, p: [150, 230, 330, 460, 640], text: 'Zombies chase a balloon, then it explodes', up: 'damage' },
  rage:   { name: 'Hot sauce', cd: 25, p: [5, 5.8, 6.6, 7.4, 8.5], text: 'Weapons fire twice as fast and you run faster', up: 'seconds' },
  heal:   { name: 'Big lunch', cd: 34, p: [30, 37, 44, 52, 60], text: 'Get back some health', up: 'percent' },
  hole:   { name: 'Black hole', cd: 26, p: [22, 33, 48, 68, 95], text: 'Pulls zombies in and crushes them', up: 'damage' },
};
const MASTERY = 10, masteryCost = l => 60 + l * 45, abilityCost = l => 150 + l * 150;
const SHOP = {
  atk:   { name: 'Stronger arm', text: '+6% damage', max: 20, cost: 45 },
  hp:    { name: 'Thicker coat', text: '+10% health', max: 20, cost: 40 },
  armor: { name: 'Shin pads', text: '4% less damage taken', max: 10, cost: 70 },
  pick:  { name: 'Long reach', text: '+15% pickup range', max: 6, cost: 50 },
  coin:  { name: 'Deep pockets', text: '+15% coins', max: 8, cost: 80 },
  roll:  { name: 'Reroll', text: '+1 reroll each run', max: 4, cost: 100 },
  life:  { name: 'Second wind', text: 'Get back up once per run', max: 1, cost: 400 },
};
const ICONS = {};
const xpFor = l => Math.round(3 + l * 2.4 + Math.pow(l, 1.9) * 0.44);
const hpScale = t => 1 + t / 60 * .3 + Math.pow(t / 60, 2) * .1 + Math.pow(t / 60, 3) * .045;

// Heroes are earned with stars. `add` changes the same numbers passive items do.
const HEROES = {
  pip:   { name: 'Pip', stars: 0, text: 'Learns 10% faster', add: { xp: .1 } },
  chef:  { name: 'Chef Bo', stars: 12, text: 'Food heals twice as much, areas are 12% bigger', add: { area: .12 }, food: 2 },
  zip:   { name: 'Zip', stars: 28, text: '18% faster, but 15% less health', add: { speed: .18 }, hp: .85 },
  chief: { name: 'Chief Ember', stars: 48, text: 'Takes 12% less damage, and fire and explosions do 25% more', add: { armor: .12 }, boost: { fire: 1.25, rocket: 1.25, mine: 1.25, barrel: 1.25, strike: 1.25 } },
  nova:  { name: 'Nova', stars: 75, text: 'Abilities recharge 30% faster', add: {}, cool: .7 },
  box:   { name: 'Sir Cardboard', stars: 105, text: '30% more damage, but 20% less health', add: { atk: .3 }, hp: .8 },
};
// What makes each street different: scenery swaps, the thing on the ground, and the weather
const STREETS = [
  { swap: {}, shops: [0, 1, 1], air: ['#ff9a3d', '#ffc31f'] },
  { swap: { tree: 'palm', bench: 'umbrella' }, shops: [2, 0, 1], pad: 'boost', r: 1.3, tip: 'Teal pads give you a burst of speed', air: ['#ffffff'] },
  { swap: { tree: 'pine', bench: 'snowman' }, shops: [5, 5, 1], pad: 'ice', r: 3.1, tip: 'Ice is slippery for you, but slows zombies down', air: ['#ffffff'] },
  { swap: { tree: 'scrap', bench: 'tyres', planter: 'container' }, shops: [4, 4, 0], pad: 'oil', r: 2.6, tip: 'Oil slows everyone. An explosion sets it on fire', air: ['#ff8a1f', '#ffd23e'] },
  { swap: { tree: 'balloons', planter: 'stall' }, shops: [3, 2, 3], pad: 'spring', r: 1.15, tip: 'Trampolines throw you over the crowd', air: ['#ff6d92', '#4bd5f0', '#ffd23e'] },
];

// Light and dressing per street: sky light, ground bounce, their strength, sun height, lamp glow, birds, landing dust, landmark glow
const MOODS = [
  { sky: '#fff0e2', low: '#b0647c', hemi: 1.45, sun: 2.95, y: 23, lamp: '#ffb765', glow: .3, bird: '#b9b4cc', dust: '#ffd9b0' },
  { sky: '#f2fdff', low: '#c9a06a', hemi: 1.7, sun: 2.75, y: 34, lamp: '#fff0b8', glow: .16, bird: '#ffffff', dust: '#fff0c4' },
  { sky: '#dfe8ff', low: '#8d8fce', hemi: 1.6, sun: 2.2, y: 25, lamp: '#ff9a3a', glow: .15, bird: '#ff7a5c', dust: '#ffffff', steps: '#8f9bd0', bulbs: 1 },
  { sky: '#ffe2c8', low: '#7c4152', hemi: 1.4, sun: 2.7, y: 24, lamp: '#ff9a4a', glow: .38, bird: '#544a63', dust: '#d9a58a' },
  { sky: '#d3c8ff', low: '#6b3fa0', hemi: 1.45, sun: 1.85, y: 30, lamp: '#ff9adf', glow: .6, bird: '#ffd0ea', dust: '#cbb8ff', bulbs: 1 },
];

// Missions run in the background, three at a time: text, how many, reward weight
const MISSIONS = {
  kill:    ['Defeat # zombies', 800, 1],
  elite:   ['Defeat # elites', 5, 1.1],
  evolve:  ['Evolve # weapons', 2, 1.3],
  chest:   ['Open # chests', 5, 1],
  star:    ['Find # hidden stars', 3, 1.1],
  barrel:  ['Defeat # zombies with barrels', 40, 1],
  ability: ['Use abilities # times', 25, .9],
  streak:  ['Reach a 75 kill streak # times', 3, 1],
  clear:   ['Clear # levels', 4, 1.3],
  boss:    ['Beat # bosses', 2, 1.4],
  healthy: ['Clear # levels with half your health left', 3, 1.2],
};

// Pets join when you clear a level. `p` is their strength at pet level 1 to 5.
const PETS = {
  dog:    { name: 'Biscuit', level: 5, text: 'Runs off to fetch gems and coins', p: [6, 7, 8, 10, 12], up: 'metres of reach' },
  cat:    { name: 'Midnight', level: 10, text: 'Pounces on the nearest zombie', p: [22, 32, 45, 62, 85], up: 'damage' },
  turtle: { name: 'Bunker', level: 20, text: 'Blocks a hit for you, then rests', p: [14, 12, 10, 8.5, 7], up: 'seconds to rest' },
  owl:    { name: 'Hoot', level: 30, text: 'Freezes the nearest group every 7 seconds', p: [1.4, 1.8, 2.2, 2.7, 3.2], up: 'seconds frozen' },
  chick:  { name: 'Cinder', level: 40, text: 'Leaves burning footprints near zombies', p: [6, 9, 13, 18, 25], up: 'damage' },
};
const petCost = l => 200 + l * 200;
// Powers an elite can have from level 6 onwards
const AFFIXES = {
  swift:    { name: 'Swift', c: 'yellow', sp: 1.55, hp: .8 },
  iron:     { name: 'Iron', c: 'white', sp: .85, hp: 1.8 },
  volatile: { name: 'Volatile', c: 'orange', sp: 1, hp: 1 },
  leader:   { name: 'Pack leader', c: 'violet', sp: .9, hp: 1.1 },
  bubble:   { name: 'Bubble', c: 'blue', sp: 1, hp: .85 },
  stormy:   { name: 'Stormy', c: 'ice', sp: .85, hp: 1.05 },
};

// Nightmare mode: the same goals for a maxed-out hero, and every level has a twist
function nightmare(L) {
  const q = levelInfo(L); q.dark = true; q.twist ||= TWIST_ORDER[(L * 3 + 2) % TWIST_ORDER.length];
  q.hpx = 7 + L * .05; q.dmgx = 2.5 + L * .006; if (q.boss) q.hp = (q.goal === 'boss' ? 4500 : 1900) * (17 + L * .1); q.pay = 500 + L * 20;
  if (L < 20) { q.mix = { ...q.mix, spitter: q.mix.spitter || .1, brute: q.mix.brute || .06 }; }
  return q;
}

// Two weapons that do something extra together
const COMBOS = {
  hot:    { a: 'nail', b: 'fire', name: 'Hot nails', text: 'Zombies killed by nails can burst into flames' },
  mosh:   { a: 'saw', b: 'boom', name: 'Mosh pit', text: 'Every beat also blasts out from each blade' },
  shells: { a: 'shot', b: 'bolt', name: 'Shock shells', text: 'Pellets send sparks to another zombie' },
  leak:   { a: 'fire', b: 'gas', name: 'Gas leak', text: 'Clouds that touch fire explode' },
  chain:  { a: 'rocket', b: 'mine', name: 'Chain reaction', text: 'Every rocket leaves two mines where it lands' },
  bass:   { a: 'boom', b: 'bowl', name: 'Drop the bass', text: 'Bowling balls send out a shockwave when they bounce' },
  dance:  { a: 'saw', b: 'rang', name: 'Blade dance', text: 'Your blades throw boomerangs outwards' },
  curl:   { a: 'bowl', b: 'ice', name: 'Curling', text: 'Bowling balls freeze whatever they hit' },
  super:  { a: 'bolt', b: 'ice', name: 'Superconductor', text: 'Lightning freezes its target and jumps to two more' },
  orbit:  { a: 'drone', b: 'laser', name: 'Satellite', text: 'A beam from the sky hits the strongest zombie around' },
};
const HATS = {
  cone:   { name: 'Traffic cone', cost: 100 }, party: { name: 'Party hat', cost: 200 }, cap: { name: 'Propeller cap', cost: 350 }, cowboy: { name: 'Cowboy hat', cost: 500 },
  duck:   { name: 'Rubber duck', cost: 700 }, viking: { name: 'Viking helmet', cost: 1000 }, top: { name: 'Top hat', cost: 1500 }, pumpkin: { name: 'Pumpkin', cost: 2000 },
  halo:   { name: 'Halo', days: 3, text: 'Win the daily challenge 3 days in a row' }, crown: { name: 'Golden crown', level: 50, text: 'Clear level 50' },
};
// How high the top of each hero's head is
const HEAD = { pip: 1.8, chef: 2.28, zip: 1.88, chief: 1.9, nova: 1.88, box: 1.98 };
const SHOP_PIC = { atk: 'powder', hp: 'meat', armor: 'vest', pick: 'magnet', coin: 'coin', roll: 'clover', life: 'kit' };

// ---------- Things from the shed: four more weapons, two abilities, six combos ----------
Object.assign(WEAPONS, {
  hose:   { name: 'Garden hose', pair: 'mitt', evoName: 'Burst main', icon: 'hose', dmg: [4, 5, 6, 7, 9], n: [1, 1, 1, 1, 2], r: [6, 6.6, 7.2, 7.8, 8], evo: { dmg: 13, n: 3, r: 9.5 },
    text: ['A jet of water that shoves crowds away', 'More pressure, longer reach', 'More pressure, longer reach', 'More pressure, longer reach', 'A second jet behind you'], evoText: 'Three wide jets that also slow enemies' },
  wreck:  { name: 'Wrecking ball', pair: 'shoes', evoName: 'Demolition day', icon: 'wreck', dmg: [22, 27, 33, 38, 46], n: [1, 1, 1, 1, 1], r: [.75, .8, .9, .95, 1.05], evo: { dmg: 52, n: 2, r: 1.2 },
    text: ['Swings on a chain as you move. Faster hits harder', 'Heavier', 'Bigger and heavier', 'Heavier', 'Bigger and heavier'], evoText: 'Two balls, and every big hit shakes the ground' },
  pop:    { name: 'Fireworks', pair: 'fuel', evoName: 'Grand finale', icon: 'pop', dmg: [18, 20, 23, 28, 35], n: [1, 2, 2, 3, 4], cd: [2.4, 2.5, 2.3, 2.3, 2.2], r: [2.1, 2.2, 2.4, 2.5, 2.7], evo: { dmg: 40, n: 4, cd: 1.7, r: 2.9 },
    text: ['Bursts over the crowd and rains sparks', 'Two at a time', 'Bigger bursts', 'Three at a time', 'Four at a time'], evoText: 'Every burst splits into three more' },
  gnome:  { name: 'Garden gnome', pair: 'clover', evoName: 'Gnome uprising', icon: 'gnome', dmg: [17, 19, 23, 27, 33], n: [1, 1, 2, 2, 3], cd: [4, 3.4, 4, 3.6, 4], r: [1.1, 1.15, 1.2, 1.3, 1.4], evo: { dmg: 40, n: 4, cd: 3.6, r: 1.6 },
    text: ['Stands where you leave him and throws flower pots', 'Arrives more often', 'Two gnomes', 'Arrives more often, bigger pots', 'Three gnomes'], evoText: 'Four at a time, and they go out with a bang' },
});
Object.assign(ABILITIES, {
  flop:  { name: 'Belly flop', cd: 15, p: [90, 135, 195, 275, 385], text: 'Leap over the crowd and land hard', up: 'damage' },
  ducks: { name: 'Duck parade', cd: 24, p: [120, 180, 260, 370, 520], text: 'Giant rubber ducks sweep across the street', up: 'damage' },
});
Object.assign(UNLOCKS, { 7: 'hose', 17: 'wreck', 22: 'flop', 28: 'pop', 34: 'ducks', 41: 'gnome' });
Object.assign(COMBOS, {
  steam:  { a: 'hose', b: 'fire', name: 'Steam bath', text: 'Water that touches your fires bursts into steam' },
  live:   { a: 'hose', b: 'bolt', name: 'Live wire', text: 'Wet zombies pass electric shocks around' },
  opener: { a: 'wreck', b: 'saw', name: 'Can opener', text: 'Two extra blades circle the wrecking ball' },
  party:  { a: 'pop', b: 'rocket', name: 'Big night out', text: 'Every rocket sets off a firework where it lands' },
  lawn:   { a: 'gnome', b: 'mine', name: 'Keep off the grass', text: 'Each gnome arrives with three mines around him' },
  garden: { a: 'gnome', b: 'hose', name: 'Water feature', text: 'Gnomes spray everyone who comes too close' },
});
HEROES.chief.boost.pop = 1.25;
// Trophies pay out once. `of` names a lifetime counter, or a measure in trophyNow(); `pic` is a key in ICONS.
const TROPHIES = {
  Horde: {
    kill1:  { name: 'Street sweeper', text: 'Defeat 500 zombies', of: 'kills', need: 500, pay: 60, pic: 'walker' },
    kill2:  { name: 'Night shift', text: 'Defeat 5,000 zombies', of: 'kills', need: 5000, pay: 200, pic: 'runner' },
    kill3:  { name: 'Last one standing', text: 'Defeat 30,000 zombies', of: 'kills', need: 30000, pay: 700, pic: 'brute' },
    run1:   { name: 'On a roll', text: 'Reach a streak of 150', of: 'streak', need: 150, pay: 100, pic: 'shoes' },
    run2:   { name: 'No brakes', text: 'Reach a streak of 500', of: 'streak', need: 500, pay: 500, pic: 'rocket' },
    barrel: { name: 'Handle with care', text: 'Defeat 150 zombies with barrels', of: 'barrel', need: 150, pay: 150, pic: 'barrel' },
  },
  'Big game': {
    boss1:  { name: 'Told the boss', text: 'Beat your first boss', of: 'bosses', need: 1, pay: 80, pic: 'bossA' },
    boss2:  { name: 'Head hunter', text: 'Beat 25 bosses', of: 'bosses', need: 25, pay: 400, pic: 'bossB' },
    boss3:  { name: 'Know your enemy', text: 'Beat every different boss', of: 'bossKinds', pay: 600, pic: 'bossE' },
    rush1:  { name: 'Open house', text: 'Beat 4 bosses in one boss rush', of: 'rush', need: 4, pay: 150, pic: 'bossD' },
    rush2:  { name: 'Clean sweep', text: 'Beat all 10 bosses in one boss rush', of: 'rush', need: 10, pay: 600, pic: 'bossE' },
    elite:  { name: 'Elite company', text: 'Defeat 50 elites', of: 'elite', need: 50, pay: 200, pic: 'guard' },
    gold1:  { name: 'Finders keepers', text: 'Catch a golden zombie', of: 'gold', need: 1, pay: 60, pic: 'gold' },
    gold2:  { name: 'Gold rush', text: 'Catch 20 golden zombies', of: 'gold', need: 20, pay: 350, pic: 'gold' },
  },
  Arsenal: {
    evo1:   { name: 'Bright idea', text: 'Evolve a weapon', of: 'evolve', need: 1, pay: 80, pic: 'nail' },
    evo2:   { name: 'Mad scientist', text: 'Evolve 40 weapons', of: 'evolve', need: 40, pay: 400, pic: 'bolt' },
    combo1: { name: 'Better together', text: 'Find 3 weapon combos', of: 'combos', need: 3, pay: 120, pic: 'saw' },
    combo2: { name: 'Full cookbook', text: 'Find every weapon combo', of: 'combos', pay: 500, pic: 'book' },
    button: { name: 'Button masher', text: 'Use abilities 300 times', of: 'ability', need: 300, pay: 200, pic: 'dash' },
    master: { name: 'Old faithful', text: 'Bring one weapon to its top level in Gear', of: 'mastery', pay: 300, pic: 'clover' },
  },
  'Street life': {
    dare1:  { name: 'Go on then', text: 'Win 5 dares', of: 'dare', need: 5, pay: 100, pic: 'dare' },
    dare2:  { name: 'Never says no', text: 'Win 60 dares', of: 'dare', need: 60, pay: 450, pic: 'dare' },
    over:   { name: 'Overtime', text: 'Beat all three bosses of a long run', of: 'over', need: 1, pay: 300, pic: 'bossC' },
    help1:  { name: 'Good neighbour', text: 'Rescue 10 survivors', of: 'rescue', need: 10, pay: 100, pic: 'kit' },
    help2:  { name: 'Whole block', text: 'Rescue 75 survivors', of: 'rescue', need: 75, pay: 400, pic: 'pip' },
    clean:  { name: 'Not a scratch', text: 'Clear a level without losing any health', of: 'clean', need: 1, pay: 250, pic: 'shield' },
    street: { name: 'Spotless', text: 'Get all 30 stars on one street', of: 'street', need: 30, pay: 400, pic: 'star' },
    city:   { name: 'Key to the city', text: 'Clear all 50 levels', of: 'levels', need: 50, pay: 800, pic: 'truck' },
    merge1: { name: 'Two into one', text: 'Merge 10 pairs from your bag', of: 'merge', need: 10, pay: 120, pic: 'g_oven' },
    best:   { name: 'Best dressed', text: 'Own a legendary piece for every slot', of: 'dressed', need: 4, pay: 800, pic: 'c_medal' },
    hero:   { name: 'Local legend', text: 'Raise a hero to level 10', of: 'heroLevel', need: 10, pay: 500, pic: 'vest' },
  },
};
// Dares: optional tests of nerve with a prize. `time` is in seconds, `n` is what has to be done
const DARES = {
  sweep: { name: 'Street sweep', time: 20, text: n => `Defeat ${n} in 20 seconds` },
  dodge: { name: 'Untouchable', time: 15, n: 15, text: () => 'Do not get hit for 15 seconds' },
  grab:  { name: 'Loose change', time: 16, n: 8, text: n => `Grab ${n} coins in 16 seconds` },
  hold:  { name: 'Stand your ground', time: 20, n: 12, text: () => 'Spend 12 seconds in the ring' },
};
// ---------- The bag: clothes and trinkets found after levels. Two of the same kind and grade merge into the next grade ----------
const SLOTS = { gloves: 'Gloves', jacket: 'Jackets', boots: 'Boots', charm: 'Charms' };
const GRADES = [{ name: 'Plain', x: 1, c: '#c9bfb2' }, { name: 'Good', x: 1.8, c: '#5fb04c' }, { name: 'Fine', x: 2.8, c: '#3f95d6' }, { name: 'Rare', x: 4, c: '#8f6bff' }, { name: 'Legendary', x: 5.5, c: '#f2a11d' }];
const ITEMS = { // `add` is the stat it raises, `v` how much at the lowest grade
  g_work:  { slot: 'gloves', name: 'Work gloves', add: 'atk', v: .02, text: 'more damage' },
  g_oven:  { slot: 'gloves', name: 'Oven mitts', add: 'area', v: .02, text: 'bigger areas' },
  g_box:   { slot: 'gloves', name: 'Boxing gloves', add: 'crit', v: .012, text: 'more double hits' },
  j_rain:  { slot: 'jacket', name: 'Raincoat', add: 'hp', v: .03, text: 'more health' },
  j_vis:   { slot: 'jacket', name: 'Hi-vis vest', add: 'armor', v: .012, text: 'less damage taken' },
  j_team:  { slot: 'jacket', name: 'Team jacket', add: 'regen', v: .0008, text: 'of your health back every second' },
  b_skate: { slot: 'boots', name: 'Skate shoes', add: 'speed', v: .013, text: 'faster feet' },
  b_foot:  { slot: 'boots', name: 'Football boots', add: 'haste', v: .013, text: 'faster weapons' },
  b_rain:  { slot: 'boots', name: 'Rubber boots', add: 'pick', v: .05, text: 'longer reach for gems' },
  c_keys:  { slot: 'charm', name: 'House keys', add: 'coin', v: .04, text: 'more coins' },
  c_medal: { slot: 'charm', name: 'Old medal', add: 'xp', v: .02, text: 'faster learning' },
  c_dice:  { slot: 'charm', name: 'Fluffy dice', add: 'critx', v: .05, text: 'harder double hits' },
};
const BOX = 200; // coins for a mystery box
// Boss rush: all ten bosses back to back
const RUSH = MINI_BOSSES.flatMap((m, i) => [m, LEVEL_BOSSES[i]]);
const rushHp = n => 2400 * 1.82 ** n, rushDmg = n => 1.3 + n * .32;
// Zombie book. A kind that is missing here gets a line worked out from its numbers.
const BOOK = {
  walker:   ['Walker', 'Slow and never alone. Keep moving and let them line up.'],
  runner:   ['Runner', 'Quick but fragile. Turn back into them once they bunch up.'],
  hound:    ['Hound', 'Faster than you are. Use a wall or a car to break up the pack.'],
  spitter:  ['Spitter', 'Attacks from far away. Step sideways, then go and get it.'],
  brute:    ['Brute', 'Takes a lot of hits and hardly gets pushed back. Do not get cornered.'],
  bomber:   ['Bomber', 'Blows up when it reaches you. Defeat it at a distance.'],
  splitter: ['Splitter', 'Breaks into two runners. Save some room for the second round.'],
  guard:    ['Riot guard', 'Cannot be knocked back. Slowing and freezing work well.'],
  gold:     ['Golden zombie', 'Runs away and drops coins. Cut it off before its time is up.'],
  'The Foreman': [0, 'Charges in a straight line. Step aside at the last moment.'],
  'Tyre King': [0, 'Fires in every direction, then charges. Stand between the shots.'],
  'The Mayor': [0, 'Calls for help halfway through. Clear the crowd first.'],
  'Crane Boss': [0, 'Slams the ground. Leave the marked circles early.'],
  'The Ringmaster': [0, 'Shoots in spirals. Walk around with the gaps, not against them.'],
  'The Apprentice': [0, 'Learned to charge from the Foreman, but not to turn.'],
  'Beach Hound': [0, 'Charges twice in a row. Wait for the second one.'],
  'Snow Chief': [0, 'Mixes shots with charges. Keep your distance.'],
  'Scrap Dog': [0, 'Very fast, and slams where you stand. Do not stop.'],
  'The Understudy': [0, 'Copies the Ringmaster. A good place to practise spirals.'],
};
// Heroes learn by playing: +1% damage a level, and one of two perks at levels 5 and 10
const HERO_MAX = 10, heroNeed = l => 40 + l * 35;
const PERKS = [
  { at: 5, pick: [{ name: 'Quick hands', text: 'Reload 3% faster', add: { haste: .03 } }, { name: 'Packed lunch', text: '6% more health', hp: 1.06 }] },
  { at: 10, pick: [{ name: 'Sharp eye', text: '3% more double hits', add: { crit: .03 } }, { name: 'Light feet', text: 'Move 4% faster', add: { speed: .04 } }] },
];
