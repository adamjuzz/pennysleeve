// Numbers to tune live here. Level arrays read left to right, level 1 to 5; `evo` is the evolved form.
const CHAPTERS = [
  { name: 'Sunset Avenue', hp: 1, dmg: 1, sky: ['#ff8a5c', '#ffd08a'], fog: '#f7ab78', sun: '#ffe0b0', road: '#6d5a72', line: '#ffe2a8', walk: '#e0a584', slab: '#d29474', lawn: '#c9864f', leaf: '#ff9a3d' },
  { name: 'Palm Boardwalk', hp: 1.6, dmg: 1.35, sky: ['#3fb9c4', '#fbeec2'], fog: '#b6e0d4', sun: '#fff3cf', road: '#4e93a0', line: '#fff3cf', walk: '#f1dcae', slab: '#e4c98f', lawn: '#e9b96c', leaf: '#2fa58c' },
  { name: 'Whiteout Square', hp: 2.4, dmg: 1.75, sky: ['#7b7fc4', '#f4d9e6'], fog: '#cfc9e8', sun: '#fff0f2', road: '#7d83ad', line: '#ffffff', walk: '#e3e4f4', slab: '#cdd0ea', lawn: '#f6f4fb', leaf: '#ffffff' },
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
};
const ENEMIES = {
  walker:  { hp: 10, sp: 1.7, dmg: 6, r: .42, s: 1, xp: 1 },
  runner:  { hp: 9, sp: 3, dmg: 5, r: .38, s: .95, xp: 1 },
  hound:   { hp: 8, sp: 3.7, dmg: 5, r: .4, s: 1, xp: 1 },
  spitter: { hp: 22, sp: 1.6, dmg: 8, r: .45, s: 1.05, xp: 3 },
  brute:   { hp: 80, sp: 1.35, dmg: 13, r: .75, s: 1.45, xp: 6 },
  crate:   { hp: 1, sp: 0, dmg: 0, r: .55, s: 1, xp: 0 },
};
// from second, enemies on the street, mix of kinds
const WAVES = [
  [0, 20, { walker: 1 }], [35, 38, { walker: 5, runner: 1 }], [75, 58, { walker: 4, runner: 3 }],
  [120, 70, { walker: 4, hound: 3 }], [165, 95, { walker: 5, runner: 3, spitter: .6 }], [215, 120, { walker: 5, brute: .8, hound: 2 }],
  [260, 145, { runner: 4, walker: 5, spitter: 1 }], [310, 175, { walker: 6, brute: 1.2, runner: 3 }], [360, 205, { hound: 5, walker: 5, spitter: 1.2, brute: .8 }],
  [410, 240, { walker: 5, runner: 4, brute: 1.6, spitter: 1.2 }], [450, 270, { runner: 5, hound: 4, brute: 2, walker: 5 }],
];
const EVENTS = [
  [60, 'elite', 'walker'], [100, 'horde', 'walker', 34], [150, 'boss', 0], [195, 'elite', 'runner'], [235, 'horde', 'hound', 36],
  [270, 'elite', 'spitter'], [300, 'boss', 1], [345, 'horde', 'runner', 55], [375, 'elite', 'brute'], [430, 'elite', 'brute'], [440, 'horde', 'walker', 70], [480, 'boss', 2],
];
const BOSSES = [
  { name: 'The Foreman', geo: 'bossA', hp: 1600, sp: 2.5, dmg: 18, s: 2, moves: ['charge'] },
  { name: 'Tyre King', geo: 'bossB', hp: 13000, sp: 2.4, dmg: 20, s: 2.2, moves: ['burst', 'charge'] },
  { name: 'The Mayor', geo: 'bossC', hp: 70000, sp: 2.7, dmg: 24, s: 2.6, moves: ['charge', 'burst', 'summon', 'charge'] },
];
const SHOP = {
  atk:   { name: 'Stronger arm', text: '+6% damage', max: 8, cost: 60 },
  hp:    { name: 'Thicker coat', text: '+10% health', max: 8, cost: 50 },
  armor: { name: 'Shin pads', text: '4% less damage taken', max: 5, cost: 90 },
  pick:  { name: 'Long reach', text: '+15% pickup range', max: 5, cost: 50 },
  coin:  { name: 'Deep pockets', text: '+15% coins', max: 5, cost: 80 },
  roll:  { name: 'Reroll', text: '+1 reroll each run', max: 4, cost: 100 },
  life:  { name: 'Second wind', text: 'Get back up once per run', max: 1, cost: 400 },
};
const ICONS = {};
const xpFor = l => Math.round(3 + l * 2.4 + Math.pow(l, 1.9) * 0.44);
const hpScale = t => 1 + t / 60 * .3 + Math.pow(t / 60, 2) * .1 + Math.pow(t / 60, 3) * .045;
