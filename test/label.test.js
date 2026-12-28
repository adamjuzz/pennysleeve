'use strict';
const test = require('node:test'), assert = require('node:assert'), fs = require('fs'), path = require('path');
const file = path.join(__dirname, '..', '.catalog.json');
// What PSA, CGC and Beckett print on real labels, with the reader's usual slips in a few
const LABELS = [
  ['1999 POKEMON GAME #4\nCHARIZARD-HOLO NM-MT\n8\n12345678', 'Charizard', '4', 'Base Set'],
  ['1999 POKEMON GAME #4 CHARIZARD-HOLO GEM MT 1ST EDITION 10', 'Charizard', '4', 'Base Set'],
  ['2021 POKEMON SWSH #215\nFA/UMBREON VMAX GEM MT\nEVOLVING SKIES 10\nALTERNATE ART SECRET 61234567', 'Umbreon VMAX', '215', 'Evolving Skies'],
  ['2023 POKEMON MEW EN #199\nCHARIZARD ex GEM MT\nSPECIAL ILLUSTRATION RARE 10', 'Charizard ex', '199', '151'],
  ['2022 POKEMON SWSH #186 FA/GIRATINA V MINT LOST ORIGIN 9', 'Giratina V', '186', 'Lost Origin'],
  ['2000 POKEMON NEO GENESIS #9 LUGIA-HOLO MINT 9', 'Lugia', '9', 'Neo Genesis'],
  ['1999 P0KEMON JUNGLE #4 J0LTEON-HOLO NM 7', 'Jolteon', '4', 'Jungle'],
  ['Mewtwo\nBase Set (1999)\n10/102 Pokemon\n1234567001 MINT 9', 'Mewtwo', '10', 'Base Set'],
  ['2016 POKEMON XY EVOLUTIONS #11 CHARIZARD-HOLO GEM MT 10', 'Charizard', '11', 'Evolutions'],
  ['2002 POKEMON LEGENDARY COLL. #3 CHARIZARD-REVERSE FOIL MINT 9', 'Charizard', '3', 'Legendary Collection'],
  ['2023 POKEMON JAPANESE SV2a #201\nCHARIZARD ex GEM MT\nPOKEMON 151 10\nSPECIAL ART RARE', 'Charizard ex', '201', '151 (Japanese)'],
  ['2021 POKEMON JAPANESE SWORD & SHIELD EEVEE HEROES #095\nUMBREON VMAX MINT 9', 'Umbreon VMAX', '95', 'Eevee Heroes (Japanese)'],
  // shortened names, just as PSA prints them
  ['2019 P.M. SM BLACK STAR #SM193\nFA/GARCH. & GIRAT.GX MINT\nPROMO-PWR.PRTNRSHP.TINS 9\n120905307', 'Garchomp & Giratina GX', 'SM193', 'SM Promos'],
  ['2019 P.M. SUN & MOON #165\nFA/GNGR. & MIMIKYU GX MINT\nTEAM UP 9', 'Gengar & Mimikyu GX', '165', 'Team Up'],
  ['2023 POKEMON SVP EN #085 PIKACHU WITH GREY FELT HAT GEM MT 10', 'Pikachu with Grey Felt Hat', '85', 'Promo'],
];
test('a graded label finds its card without the picture', { skip: !fs.existsSync(file) && 'needs the downloaded card list' }, () => {
  const c = require('../lib/catalog')({ file, fetch: null }), wrong = [];
  for (const [label, name, number, set] of LABELS) {
    const r = c.match({ label }), top = r.cards[0] || {};
    if (!(String(top.name).startsWith(name) && String(top.number).replace(/^0+/, '') === number && String(top.setName).includes(set))) wrong.push([label, r.sure, r.cards.slice(0, 3).map((x) => [x.name, x.number, x.setName].join(' '))]);
  }
  assert.deepStrictEqual(wrong, []);
});
