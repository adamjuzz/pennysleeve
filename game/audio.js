// All sound is synthesised, so there are no audio files.
//
// How to read a tune
//   chords  one scale degree per bar (1 is the home chord)
//   tune    melody: scale degrees, 8 is the octave above 1. '.' is a rest, '-' holds the note
//   bass    the same, but counted from the root of the bar's chord
//   arp     chord tones by number: 1 2 3 are the triad, 4 is the root an octave up
//   chord   'x' plays the whole chord
//   A line's entries are bars and repeat; the marks in a bar share it evenly.
//   from    how intense the action must be (0 to 1) before that part joins in
//   drums   'x' hit, 'X' accent, 'o' soft
const SCALES = { major: [0, 2, 4, 5, 7, 9, 11], dorian: [0, 2, 3, 5, 7, 9, 10], lydian: [0, 2, 4, 6, 7, 9, 11], phrygian: [0, 1, 3, 5, 7, 8, 10], harmonic: [0, 2, 3, 5, 7, 8, 11] };
const SONGS = {
  // Sunset Avenue: warm, swung funk
  0: { bpm: 104, root: 45, scale: 'dorian', swing: .18, vol: 1, chords: '1 1 4 4 1 1 4 5 3 7 4 1 3 7 4 5',
    parts: [
      { play: 'bass', inst: 'round', vol: .3, oct: 0, bars: ['1 . . 1 . . 8 . 7 . 8 . 5 . 6 7', '1 . . 1 . . 8 . . 1 . 5 . 7 8 .'] },
      { play: 'chord', inst: 'keys', vol: .055, bars: ['x - - - - - - -'], pad: 1 },
      { play: 'chord', inst: 'clav', vol: .05, from: .12, bars: ['. . x . . . x . . x . . . . x .', '. . x . . x . . . . x . . x . .'], pan: -.3 },
      { play: 'arp', inst: 'pluck', vol: .055, from: .5, oct: 2, bars: ['1 . 2 3 . 4 . 3 1 . 2 3 . 5 4 3'], pan: .35, echo: 1 },
      { play: 'tune', inst: 'reed', vol: .1, oct: 2, echo: 1, bars: ['. . 5 7 8 - 7 5', '4 5 - . . . . .', '. . 4 5 6 - 8 6', '5 - 4 3 - . . .', '. . 5 7 8 - 10 8', '9 - 8 7 - 5 . .', '6 . 6 5 4 . 3 4', '5 - - - . . . .',
        '10 - - 9 10 - 12 -', '11 - 9 - 7 - . .', '8 - - 7 8 - 10 -', '9 8 - 5 - . . .', '10 . 10 9 7 . 5 7', '9 - - 7 4 - . .', '6 7 8 - 6 5 4 3', '5 - - 2 - - . .'] }],
    drums: { kick: ['x..x..x...x.....', 'x..x......x..x..'], snare: ['....X..o.o..X...', '....X..o.o..X..o'], hat: ['x.o.x.o.x.o.x.o.', .1], shaker: ['oxoxoxoxoxoxoxox', .45], open: ['..............x.', .3] }, fill: { snare: ['....X..o.oxoXxXX'], tom: ['........x.x..x.x'] } },
  // Palm Boardwalk: quick, bright surf guitar
  1: { bpm: 148, root: 50, scale: 'major', swing: 0, vol: 1, chords: '1 1 6 6 4 4 5 5 1 1 6 6 4 5 1 1',
    parts: [
      { play: 'bass', inst: 'round', vol: .27, oct: -1, bars: ['1 . 1 . 5 . 5 .', '1 . 3 . 5 . 6 .'] },
      { play: 'chord', inst: 'organ', vol: .034, bars: ['x - - - - - - -'], pad: 1 },
      { play: 'chord', inst: 'pluck', vol: .055, from: .15, bars: ['. . x . . . x .', '. . x . . x x .'], pan: -.35 },
      { play: 'arp', inst: 'twang', vol: .05, from: .55, oct: 1, bars: ['1 1 2 2 3 3 4 4 5 5 4 4 3 3 2 2'], pan: .4 },
      { play: 'tune', inst: 'twang', vol: .15, oct: 1, echo: 1, bars: ['5 . 5 6 5 . 3 .', '1 . 2 3 - - . .', '6 . 6 8 6 . 5 .', '3 - - 1 - . . .', '4 . 4 5 6 . 8 .', '9 . 8 6 - - . .', '7 . 7 8 9 . 7 .', '5 - - - . . . .',
        '10 - 9 8 . 5 . 8', '10 - 9 8 - . . .', '10 - 9 8 . 6 . 8', '10 - 12 10 - . . .', '11 . 10 . 8 . 6 .', '9 . 8 . 7 . 5 .', '8 - . 5 6 . 7 .', '8 - - - . . . .'] }],
    drums: { kick: ['x.......x.x.....', 'x.......x.....x.'], snare: ['....X.x.....X...'], hat: ['x.o.x.o.x.o.x.o.', .05], shaker: ['..x...x...x...x.', .35], tom: ['..............xx', .65] }, fill: { snare: ['X.x.X.x.XxxxXxxx'], tom: ['..x...x.........'] } },
  // Whiteout Square: slow, glassy bells
  2: { bpm: 90, root: 52, scale: 'lydian', swing: 0, vol: 1.1, chords: '1 1 2 2 6 6 5 5 1 1 2 2 3 6 2 5',
    parts: [
      { play: 'bass', inst: 'sub', vol: .24, oct: -1, bars: ['1 - - - . . 5 -', '1 - - 5 - - 8 -'] },
      { play: 'chord', inst: 'glass', vol: .06, bars: ['x - - - - - - -'], pad: 1 },
      { play: 'arp', inst: 'bell', vol: .04, from: .1, oct: 2, bars: ['1 2 3 4 3 2 5 3 1 2 3 4 6 5 4 3', '3 2 4 3 5 4 3 2 1 3 2 4 3 5 4 6'], pan: -.4, echo: 1 },
      { play: 'arp', inst: 'pluck', vol: .05, from: .55, oct: 1, bars: ['1 . 3 . 2 . 4 .'], pan: .4 },
      { play: 'tune', inst: 'bell', vol: .14, oct: 1, echo: 1, bars: ['5 - - - 8 - 7 -', '5 - - - . . . .', '6 - - - 9 - 8 -', '6 - 4 - . . . .', '10 - - 9 8 - - 7', '8 - 6 - - - . .', '7 - - - 9 - 12 -', '9 - - - - - . .',
        '12 - 11 - 10 - 8 -', '7 - 8 - 5 - . .', '11 - 9 - 8 - 6 -', '9 - - - . . . .', '10 - 7 - 5 - 7 -', '8 - - - 6 - . .', '4 - 6 - 9 - 11 -', '9 - - - - - . .'] }],
    drums: { kick: ['x.........x.....', 'x......x..x.....'], rim: ['........x.......', '........x.....o.'], shaker: ['x.oox.oox.oox.oo', .2], snare: ['....x.......x..o', .45], hat: ['oxoxoxoxoxoxoxox', .7] }, fill: { rim: ['....x..x..x.x.xx'] } },
  // Rust Yard: heavy machinery
  3: { bpm: 126, root: 38, scale: 'phrygian', swing: 0, vol: .95, chords: '1 1 1 2 1 1 1 7 6 6 7 7 1 1 2 2',
    parts: [
      { play: 'bass', inst: 'grit', vol: .15, oct: 0, bars: ['1 . 1 1 . 1 . 1 1 . 1 1 . 8 . 5', '1 . 1 1 . 1 . 1 1 . 8 . 5 . 3 1'] },
      { play: 'chord', inst: 'dark', vol: .06, bars: ['x - - - - - - -'], pad: 1 },
      { play: 'arp', inst: 'grit', vol: .035, from: .45, oct: 2, bars: ['1 . . 3 . . 2 . 1 . . 4 . . 3 .'], pan: .4, echo: 1 },
      { play: 'tune', inst: 'brass', vol: .085, oct: 2, echo: 1, bars: ['. . . . . . . .', '1 . 1 2 - 1 . .', '. . . . 5 - 4 -', '2 - - - 4 - . .', '. . 8 . 7 . 5 .', '6 - 5 - 4 - 2 -', '1 - - - . . . .', '7 - 4 - 2 - . .',
        '8 - - - 10 - 9 -', '8 - - - 6 - . .', '9 - - - 11 - 9 -', '7 - - - 4 - . .', '8 . 8 9 - 8 . .', '5 . 5 6 - 5 . .', '4 - 2 - 4 - 6 -', '9 - - - 6 - . .'] }],
    drums: { kick: ['X...x...x...x...', 'X...x...x..xx...'], clank: ['....x.......x..o', '....x..o....x...'], hat: ['..x...x...x...x.', .1], snare: ['....X.......X...', .3], shaker: ['oxoooxoooxoooxoo', .5] }, fill: { clank: ['x..x..x.x..xx.xx'], tom: ['x.x...x.x.x.xxxx'] } },
  // Midnight Fair: a waltz on a wobbly fairground organ
  4: { bpm: 172, beats: 3, root: 48, scale: 'harmonic', swing: .1, vol: 1, chords: '1 1 5 5 5 5 1 1 4 4 1 1 2 5 1 1',
    parts: [
      { play: 'bass', inst: 'tuba', vol: .27, oct: -1, bars: ['1 - . . . .', '5 - . . . .', '1 - . . . .', '5 - . . 3 .'] },
      { play: 'chord', inst: 'organ', vol: .05, bars: ['. . x . x .'], pan: -.25 },
      { play: 'chord', inst: 'dark', vol: .03, bars: ['x - - - - -'], pad: 1 },
      { play: 'arp', inst: 'bell', vol: .04, from: .4, oct: 2, bars: ['1 2 3 4 3 2', '4 3 2 1 2 3', '. 5 . 4 . 3'], pan: .4, echo: 1 },
      { play: 'tune', inst: 'pipe', vol: .11, oct: 1, echo: 1, bars: ['5 - 4 5 6 5', '8 - - - 5 -', '7 - 6 7 8 7', '9 - - - . .', '11 - 9 - 7 -', '6 - 5 - 4 -', '3 - 4 - 5 -', '3 - 1 - . .',
        '4 - 3 4 6 8', '11 - - - 8 -', '10 - 9 10 8 5', '3 - - - . .', '4 . 6 . 9 .', '7 . 5 . 2 .', '1 . 5 . 7 .', '8 - - - . .'] }],
    drums: { kick: ['x...........', 'x.........x.'], rim: ['....x...x...', '....x...x.o.'], shaker: ['x.o.x.o.x.o.', .2], snare: ['....o...X...', '......X...o.', .45], open: ['........x...', '............', .65] }, fill: { snare: ['x..x..x..xxx'], tom: ['..x..x..x...'] } },
  // Home screen: relaxed keys
  menu: { bpm: 84, root: 41, scale: 'major', swing: .2, vol: .75, chords: '1 6 4 5 1 3 4 5 1 6 4 5 4 3 2 5',
    parts: [
      { play: 'bass', inst: 'sub', vol: .26, oct: 0, bars: ['1 - - . . 5 8 -', '1 - - . 1 - 5 -'] },
      { play: 'chord', inst: 'keys', vol: .085, bars: ['x - - - - - x -', 'x - - x - - - -'], pad: 1 },
      { play: 'arp', inst: 'pluck', vol: .045, oct: 2, bars: ['. . . . . . . .', '. . . . . . . .', '1 . 2 3 . 4 . 3', '. 1 . 2 3 . 5 .'], pan: .35, echo: 1 },
      { play: 'tune', inst: 'bell', vol: .11, oct: 2, echo: 1, bars: ['3 - - 5 - - 8 -', '6 - - - 5 - . .', '4 - - 6 - - 8 -', '9 - - - . . . .', '10 - - 9 8 - 5 -', '7 - 5 - 3 - . .', '6 - - 5 4 - 6 -', '5 - - - . . . .',
        '. . . . 5 - 3 -', '. . . . . . . .', '. . . . 6 - 4 -', '. . . . . . . .', '8 - - 6 - - 4 -', '5 - - 3 - - . .', '4 - 5 - 6 - 8 -', '7 - - - . . . .'] }],
    drums: { kick: ['x.........x.....'], rim: ['....x.......x...'], shaker: ['o.oxo.oxo.oxo.ox'] } },
  // Any boss: played in the key of the street it is on
  boss: { bpm: 152, root: 45, scale: 'harmonic', swing: 0, vol: .95, chords: '1 1 6 5 1 1 4 5 6 6 4 4 1 6 5 5',
    parts: [
      { play: 'bass', inst: 'grit', vol: .14, oct: 0, bars: ['1 1 . 1 1 . 1 1 . 1 1 . 8 . 5 .', '1 1 . 1 1 . 1 1 . 1 8 . 5 . 3 .'] },
      { play: 'chord', inst: 'brass', vol: .045, bars: ['x . . x . . x -', 'x - - - . . . .'], pan: -.2 },
      { play: 'chord', inst: 'dark', vol: .05, bars: ['x - - - - - - -'], pad: 1 },
      { play: 'arp', inst: 'reed', vol: .04, oct: 2, bars: ['1 1 2 1 3 1 2 1 4 1 3 1 2 1 3 1'], pan: .35 },
      { play: 'tune', inst: 'brass', vol: .1, oct: 2, echo: 1, bars: ['1 . 1 . 3 . 5 .', '8 - 7 - 8 - 5 -', '6 - - 5 4 - 3 -', '5 - - - 7 - 9 -', '8 . 8 . 9 . 10 .', '8 - - - 5 - - -', '11 - 10 - 8 - 6 -', '7 - - - - - . .',
        '10 - - - 8 - 6 -', '10 - 9 - 8 - . .', '11 - - - 8 - 6 -', '11 - 12 - 13 - . .', '12 - 10 - 8 - 5 -', '6 - 8 - 10 - 8 -', '9 - - - 7 - - -', '5 . 5 . 7 . 9 .'] }],
    drums: { kick: ['X...x.x.X...x.x.', 'X...x.x.X.x.x...'], snare: ['....X.......X...', '....X.......X..x'], hat: ['x.x.x.x.x.x.x.x.'], tom: ['.......x......x.', '..x....x..x.....'], clank: ['..............x.', .6] }, fill: { snare: ['X...X...XxXxXXXX'], tom: ['..xx..xx........'] } },
};
// wave: strength of each harmonic. a, d: seconds to rise and to fade. s: level a held note settles at. cut: filter
const INSTRUMENTS = {
  round: { wave: [1, .45, .25, .1, .05], a: .005, d: .16, s: .45, cut: 900 }, sub: { wave: [1, .2, .06], a: .02, d: .5, s: .6 }, tuba: { wave: [1, .6, .4, .2, .1], a: .02, d: .25, s: .4, cut: 700 },
  grit: { wave: [1, .8, .7, .6, .5, .45, .4, .35, .3, .25, .2, .2], a: .003, d: .1, s: .5, cut: 1300 }, keys: { wave: [1, .1, .3, .05, .1], a: .01, d: .9, s: .35 }, clav: { wave: [.6, .7, .5, .6, .3, .4, .2, .2], a: .002, d: .07, s: .1, cut: 2600 },
  pluck: { wave: [1, .4, .25, .12, .06], a: .003, d: .11, s: .06 }, twang: { wave: [.8, .9, .5, .45, .3, .2, .15, .1], a: .003, d: .3, s: .25, cut: 3200, wob: [6, 7] }, reed: { wave: [1, .15, .5, .1, .3, .05, .12], a: .015, d: .3, s: .6, cut: 2600, wob: [5, 9] },
  bell: { wave: [1, 0, .12, .35, 0, 0, 0, .1, 0, .06], a: .002, d: .5, s: .12 }, glass: { wave: [1, .1, .35, 0, .15], a: .3, d: 1, s: .8 }, dark: { wave: [1, .6, .4, .3, .22, .16, .1], a: .2, d: 1, s: .8 },
  organ: { wave: [1, .7, .4, .5, 0, .2, 0, .25], a: .01, d: .3, s: .7 }, pipe: { wave: [1, .5, .15, .35, .05, .1], a: .02, d: .3, s: .75, wob: [6.5, 16] }, brass: { wave: [1, .8, .6, .45, .35, .25, .18, .12], a: .025, d: .3, s: .65, cut: 2100, wob: [5, 7] },
};
const DRUM_VOL = { kick: .42, snare: .2, hat: .05, open: .055, shaker: .045, rim: .13, clank: .12, tom: .22, crash: .11 };
// Effects and drums as layers: [kind, from, to, start, length, volume]. For tones from and to are Hz; for noise they are the filter.
const EFFECTS = {
  kick: [['sine', 150, 44, 0, .26, 1], ['noise', 3000, 400, 0, .02, .3]], snare: [['noise', 7000, 2500, 0, .17, .9], ['sine', 230, 160, 0, .09, .5]], hat: [['air', 6500, 6500, 0, .045, 1]], open: [['air', 6000, 6000, 0, .24, 1]], shaker: [['air', 4500, 5500, 0, .06, .8]],
  rim: [['tri', 1100, 800, 0, .035, .8], ['air', 2500, 2500, 0, .02, .5]], clank: [['metal', 410, 400, 0, .22, .8], ['air', 3000, 3000, 0, .04, .5]], tom: [['sine', 190, 85, 0, .22, 1], ['noise', 2000, 500, 0, .03, .2]], crash: [['air', 4000, 5000, 0, 1.1, .8]],
  nail: [['soft', 1250, 420, 0, .05, .7], ['air', 3500, 3500, 0, .02, .6]], shot: [['noise', 6000, 500, 0, .17, 1], ['sine', 210, 60, 0, .13, .8], ['tri', 700, 500, .13, .03, .15]], drone: [['soft', 1900, 1100, 0, .035, .6]],
  rocket: [['noise', 700, 3800, 0, .3, .8], ['saw', 130, 320, 0, .25, .3]], bolt: [['air', 1800, 5000, 0, .2, .9], ['saw', 1500, 160, 0, .14, .5], ['noise', 900, 150, .04, .28, .6]], laser: [['saw', 620, 600, 0, .2, .5], ['sine', 1240, 1210, 0, .2, .35]],
  rang: [['noise', 900, 2800, 0, .09, .7], ['noise', 2800, 900, .09, .11, .6]], mine: [['tri', 420, 420, 0, .035, .7], ['tri', 630, 630, .06, .04, .7]], toss: [['noise', 1200, 2600, 0, .16, .7]], gas: [['noise', 1600, 500, 0, .4, .7]], thump: [['sine', 105, 48, 0, .2, 1]],
  pin: [['tri', 1500, 900, 0, .04, .8], ['tri', 1150, 760, .025, .05, .7], ['noise', 3000, 900, 0, .05, .6]], splat: [['noise', 1100, 260, 0, .13, .9], ['sine', 320, 120, 0, .1, .6]], slip: [['sine', 520, 1700, 0, .15, .7]],
  coo: [['soft', 430, 540, 0, .08, .7], ['soft', 540, 400, .09, .16, .7]], cart: [['noise', 2400, 900, 0, .28, .6], ['metal', 900, 880, .02, .05, .4], ['metal', 940, 910, .13, .05, .4]], mow: [['saw', 92, 118, 0, .26, .6], ['noise', 700, 500, 0, .26, .5]],
  hit: [['noise', 2600, 700, 0, .045, .9], ['tri', 330, 180, 0, .04, .4]], die: [['tri', 260, 75, 0, .13, .8], ['noise', 1700, 300, .01, .1, .8], ['sine', 480, 900, .05, .05, .25]],
  gem: [['bell', 880, 880, 0, .22, .8]], coin: [['bell', 988, 988, 0, .08, .7], ['bell', 1319, 1319, .06, .3, .8]], zap: [['noise', 700, 5000, 0, .13, .6], ['saw', 260, 1300, 0, .14, .45]],
  boom: [['noise', 2600, 120, 0, .6, 1], ['sine', 120, 32, 0, .5, 1], ['air', 2500, 2500, 0, .05, .4]], hurt: [['saw', 240, 95, 0, .17, .8], ['noise', 1500, 300, 0, .09, .6]],
  glass: [['bell', 2300, 2250, 0, .14, .5], ['bell', 3100, 3050, .035, .16, .45], ['bell', 2700, 2650, .075, .13, .35], ['air', 5000, 5000, 0, .1, .5]], engine: [['saw', 72, 108, 0, .17, .8], ['noise', 500, 300, 0, .15, .5]],
  jump: [['sine', 240, 900, 0, .3, .8], ['noise', 700, 2500, 0, .2, .25]], warn: [['saw', 392, 370, 0, .22, .7], ['saw', 311, 294, .27, .22, .7], ['saw', 392, 370, .54, .3, .7], ['sine', 98, 92, 0, .8, .6]],
  star: [['bell', 784, 784, 0, .2, .7], ['bell', 1175, 1175, .08, .45, .8]], tap: [['tri', 620, 780, 0, .045, .8]], heart: [['sine', 78, 46, 0, .13, 1], ['sine', 68, 40, .2, .15, .75]],
  level: [['bell', 523, 523, 0, .3, .5], ['bell', 659, 659, .07, .3, .5], ['bell', 784, 784, .14, .3, .5], ['bell', 1047, 1047, .21, .55, .6]],
  evo: [['brass', 392, 392, 0, .16, .4], ['brass', 523, 523, .1, .16, .4], ['brass', 659, 659, .2, .16, .4], ['brass', 784, 784, .3, .6, .4], ['bell', 1047, 1047, .3, .7, .35], ['bell', 1319, 1319, .4, .7, .35], ['bell', 1568, 1568, .5, .7, .3]],
  win: [['brass', 392, 392, 0, .15, .5], ['brass', 392, 392, .16, .1, .4], ['brass', 392, 392, .27, .1, .4], ['brass', 523, 523, .38, .3, .5], ['brass', 440, 440, .7, .18, .4], ['brass', 494, 494, .88, .18, .4], ['brass', 523, 523, 1.06, 1, .45], ['brass', 659, 659, 1.06, 1, .35], ['brass', 784, 784, 1.06, 1, .35], ['sine', 131, 131, 1.06, .9, .5], ['bell', 1047, 1047, 1.06, .9, .3], ['bell', 1568, 1568, 1.2, .8, .25]],
  lose: [['brass', 392, 388, 0, .32, .5], ['brass', 370, 366, .3, .32, .5], ['brass', 349, 345, .6, .32, .5], ['brass', 330, 294, .9, .95, .5], ['sine', 98, 98, 0, .5, .4], ['sine', 82, 65, .9, .9, .6]],
};
// [volume, shortest gap between two, random pitch, 1 = always heard]
const MIX = {
  nail: [.15, .06, .08], shot: [.17, .1, .06], drone: [.14, .06, .1], rocket: [.3, .12, .08], bolt: [.22, .1, .12], laser: [.07, .17, .03], rang: [.3, .1, .08], mine: [.17, .1, .05], toss: [.3, .1, .1], gas: [.2, .3, .1], thump: [.2, .2, .04],
  pin: [.26, .07, .12], splat: [.2, .09, .1], slip: [.16, .09, .12], coo: [.14, .5, .12], cart: [.24, .2, .06], mow: [.1, .24, .05],
  hit: [.17, .05, .14], die: [.22, .055, .16], gem: [.19, .045, 0], coin: [.24, .07, .02], zap: [.32, .1, .08], boom: [.4, .1, .14, 1], hurt: [.4, .2, .08, 1], glass: [.28, .08, .1], engine: [.17, .14, .06], jump: [.22, 0, .05, 1], warn: [.24, .3, 0, 1],
  star: [.28, 0, 0, 1], tap: [.17, 0, .04, 1], heart: [.34, .3, 0, 1], level: [.32, .1, 0, 1], evo: [.34, .1, 0, 1], win: [.34, 1, 0, 1], lose: [.36, 1, 0, 1],
};

const Sound = (() => {
  const RATE = 22050, LOOK = .25, VOICES = 14, buffers = {}, waves = {}, last = {}, ends = [];
  let ac, master, fx, duck, on = true, tune = true, scene = 'menu', world = 0, boss = false, heat = 0, want = 0, quiet = 0, sting = null, gems = 0;
  let cur = null, place = {}, compiled = {};

  function start() {
    if (!ac) {
      const AC = window.AudioContext || window.webkitAudioContext; if (!AC) return;
      ac = new AC(); master = ac.createGain(); master.gain.value = on ? 1 : 0; fx = ac.createGain(); duck = ac.createGain(); fx.connect(master); duck.connect(master);
      const c = ac.createDynamicsCompressor(), trim = ac.createGain(), lid = ac.createWaveShaper(), n = 1025, curve = new Float32Array(n);
      c.threshold.value = -16; c.ratio.value = 6; c.attack.value = .003; c.release.value = .16; trim.gain.value = .62;
      // straight up to .7, then bends so that nothing can pass .88
      for (let i = 0; i < n; i++) { const x = i / (n - 1) * 2 - 1, v = Math.abs(x); curve[i] = Math.sign(x) * (v < .7 ? v : .7 + .18 * Math.tanh((v - .7) / .18)); }
      lid.curve = curve; master.connect(c); c.connect(trim); trim.connect(lid); lid.connect(ac.destination);
      setInterval(beat, 90); warm(Object.keys(EFFECTS));
    }
    ac.resume?.().catch?.(() => {});
  }
  // Draw the effects a few at a time so that no single frame pays for them.
  function warm(list) { if (!list.length) return; buffer(list.shift()); setTimeout(() => warm(list), 25); }
  function buffer(name) {
    if (buffers[name]) return buffers[name];
    const parts = EFFECTS[name], size = Math.ceil((Math.max(...parts.map(p => p[3] + p[4])) + .01) * RATE), b = ac.createBuffer(1, size, RATE), out = b.getChannelData(0), { sin, tanh, min, random } = Math, T = Math.PI * 2;
    for (const [kind, f0, f1, at, len, vol] of parts) {
      const n = len * RATE | 0, o = at * RATE | 0, k = (f1 / f0) ** (1 / n); let f = f0, ph = 0, lp = 0, lp2 = 0;
      for (let i = 0; i < n; i++, f *= k) {
        const u = i / n, env = min(1, i / 40) * (kind === 'brass' ? min(1, u * 12) * (1 - u) ** .7 : (1 - u) * Math.exp(-3.2 * u)); let v; ph += f / RATE * T;
        if (kind === 'noise' || kind === 'air') { const w = random() * 2 - 1, q = min(.95, f / RATE * 4); lp += (w - lp) * q; lp2 += (lp - lp2) * q; v = kind === 'air' ? w - lp2 : lp2 * 1.6; }
        else if (kind === 'sine') v = sin(ph); else if (kind === 'tri') v = sin(ph) - sin(ph * 3) / 9; else if (kind === 'soft') v = tanh(sin(ph) * 2.5) * .8;
        else if (kind === 'saw') v = sin(ph + 1.1 * sin(ph)) * .8; else if (kind === 'brass') v = sin(ph + (1.3 - u) * sin(ph)) * .7;
        else if (kind === 'bell') v = sin(ph + .9 * (1 - u) ** 3 * sin(ph * 3)) * .8; else v = (sin(ph) + sin(ph * 1.51) + sin(ph * 2.37) + sin(ph * 3.83)) * .35;
        out[o + i] += v * env * vol;
      }
    }
    return buffers[name] = b;
  }
  function hitBuffer(name, vol, at, to, rate = 1) {
    const s = ac.createBufferSource(), g = ac.createGain(); s.buffer = buffer(name); s.playbackRate.value = rate; g.gain.value = vol; s.connect(g); g.connect(to); s.start(at); return [s, g];
  }

  // ---------- Effects ----------
  function play(n) {
    const m = MIX[n]; if (!m || !ac || !on || ac.state !== 'running') return;
    const t = ac.currentTime, since = t - (last[n] ?? -9); if (since < m[1]) return;
    let busy = 0; for (let i = ends.length - 1; i >= 0; i--) if (ends[i] <= t) { ends[i] = ends.at(-1); ends.pop(); } else busy++;
    if (!m[3] && busy >= VOICES) return;
    last[n] = t; let rate = 1 + (Math.random() * 2 - 1) * m[2];
    if (n === 'gem') { gems = since < .55 ? Math.min(gems + 1, 11) : 0; const s = song(), r = SONGS[world].root % 12; rate = 2 ** ((pitch(s, [1, 2, 3, 5, 6, 8, 9, 10, 12, 13, 15, 17][gems], 0) - s.root + r - (r > 6 ? 21 : 9)) / 12); } // climbs the scale of the tune that is playing
    // the more there is going on, the softer each small sound
    const h = hitBuffer(n, m[0] * (m[3] ? 1 : 1 - busy / VOICES * .5), t, fx, rate); ends.push(t + h[0].buffer.duration / rate);
    if (n === 'boom') dip(.45, .12, .3); else if (n === 'warn') dip(.6, .7, .3);
    if (n === 'level' || n === 'evo' || n === 'win' || n === 'lose') { // one fanfare at a time
      if (sting) sting.gain.setTargetAtTime(0, t, .03); sting = h[1]; dip(.5, .5, .4);
      if (n === 'win' || n === 'lose') { scene = 'off'; quiet = t + 2.6; beat(); }
    }
  }
  function dip(to, hold, back) { const g = duck.gain, t = ac.currentTime; g.cancelScheduledValues(t); g.setTargetAtTime(to, t, .02); g.setTargetAtTime(1, t + hold, back); }

  // ---------- Music ----------
  const song = () => SONGS[id()] || SONGS.menu, id = () => scene === 'level' ? boss ? 'boss' : world : 'menu';
  function pitch(s, degree, oct) { const sc = SCALES[s.scale], d = degree - 1; return s.root + 12 * (oct + Math.floor(d / 7)) + sc[(d % 7 + 7) % 7]; }
  // Turns the text of a tune into lists of notes per step, once.
  function compile(key) {
    if (compiled[key]) return compiled[key];
    const s = SONGS[key], steps = (s.beats || 4) * 4;
    const parts = s.parts.map(p => ({ ...p, bars: p.bars.map(line => { const marks = line.split(' '), w = steps / marks.length, out = []; marks.forEach((m, i) => { if (m === '.' || m === '-') return; let n = 1; while (marks[i + n] === '-') n++; out[i * w] = [m === 'x' ? 0 : +m, n * w]; }); return out; }) }));
    const lanes = d => Object.entries(d || {}).map(([k, v]) => ({ k, from: typeof v.at(-1) === 'number' ? v.at(-1) : 0, bars: v.filter(x => typeof x === 'string') }));
    return compiled[key] = { ...s, steps, parts, chords: s.chords.split(' ').map(Number), drums: lanes(s.drums), fill: lanes(s.fill), len: 60 / s.bpm / 4 };
  }
  function wave(name) {
    if (waves[name]) return waves[name]; const h = INSTRUMENTS[name].wave, im = new Float32Array(h.length + 1); h.forEach((v, i) => { im[i + 1] = v; });
    return waves[name] = ac.createPeriodicWave(new Float32Array(h.length + 1), im);
  }
  function open(key) {
    const s = compile(key), out = ac.createGain(), t = ac.currentTime; out.gain.value = 0; out.gain.setTargetAtTime(s.vol * .72, t, key === 'menu' ? .5 : .1); out.connect(duck);
    const echo = ac.createDelay(1), back = ac.createGain(), wet = ac.createGain(), soft = ac.createBiquadFilter(); echo.delayTime.value = Math.min(.9, s.len * 3); back.gain.value = .32; wet.gain.value = .28; soft.frequency.value = 2400; echo.connect(soft); soft.connect(back); back.connect(echo); soft.connect(wet); wet.connect(out);
    const nodes = [out, echo, back, wet, soft], shift = key === 'boss' ? (SONGS[world].root - s.root + 18) % 12 - 6 : 0;
    const ins = s.parts.map(p => {
      const I = INSTRUMENTS[p.inst], f = ac.createBiquadFilter(); f.frequency.value = p.pad ? 900 : I.cut || 6000; f.Q.value = .5; let end = f; nodes.push(f);
      if (p.pan && ac.createStereoPanner) { end = ac.createStereoPanner(); end.pan.value = p.pan; f.connect(end); nodes.push(end); }
      end.connect(out); if (p.echo) end.connect(echo); let wob = null; if (I.wob) { const o = ac.createOscillator(); wob = ac.createGain(); o.frequency.value = I.wob[0]; wob.gain.value = I.wob[1]; o.connect(wob); o.start(); nodes.push(wob); wob.osc = o; } return { f, wob };
    });
    return { key, s, out, ins, nodes, shift, next: t + .06, step: place[key] || 0 };
  }
  function close(c) {
    const t = ac.currentTime; c.out.gain.cancelScheduledValues(t); c.out.gain.setTargetAtTime(0, t, .18); place[c.key] = c.key === 'boss' ? 0 : c.step - c.step % c.s.steps;
    setTimeout(() => { for (const n of c.nodes) { n.osc?.stop(); n.disconnect(); } }, 2500);
  }
  function note(c, i, midi, at, len, vol) {
    const p = c.s.parts[i], I = INSTRUMENTS[p.inst], o = ac.createOscillator(), g = ac.createGain(), e = g.gain, a = Math.min(I.a, len * .5), off = at + len * .92, rel = p.pad ? .25 : .06;
    o.setPeriodicWave(wave(p.inst)); o.frequency.value = 440 * 2 ** ((midi + c.shift - 69) / 12); c.ins[i].wob?.connect(o.detune);
    e.setValueAtTime(0, at); e.linearRampToValueAtTime(vol, at + a); e.setTargetAtTime(vol * I.s, at + a, I.d); e.setTargetAtTime(0, off, rel / 3);
    o.connect(g); g.connect(c.ins[i].f); o.start(at); o.stop(off + rel * 1.7); o.onended = () => g.disconnect();
  }
  function beat() {
    if (!ac || ac.state !== 'running') return; const t = ac.currentTime;
    const key = !on || !tune || scene === 'off' || document.hidden || t < quiet && scene === 'menu' ? null : id();
    if (cur && cur.key !== key) { close(cur); cur = null; } if (key === null) return;
    if (!cur) cur = open(key);
    if (cur.next < t) cur.next = t + .03; // the page was held up: carry on from now
    while (cur.next < t + LOOK) { place16(cur); cur.step++; cur.next += cur.s.len; }
  }
  // Everything that sounds on one sixteenth
  function place16(c) {
    const s = c.s, i = c.step % s.steps, bar = c.step / s.steps | 0, at = c.next + (i % 2 ? s.swing * s.len : 0), root = s.chords[bar % s.chords.length];
    heat += (want - heat) * .06; const level = c.key === 'menu' ? 0 : c.key === 'boss' ? Math.max(.65, heat) : heat, enter = from => from ? Math.min(1, Math.max(0, (level - from) * 6)) : 1;
    if (!i && bar) c.out.gain.setTargetAtTime(s.vol * (.72 + .2 * level), at, .5); // swells a little with the crowd
    for (let k = 0; k < s.parts.length; k++) {
      const p = s.parts[k], n = p.bars[bar % p.bars.length][i];
      if (p.pad && !i) c.ins[k].f.frequency.setTargetAtTime(750 + 450 * Math.sin(bar * .8) + 900 * level, at, .8);
      const e = n ? enter(p.from) : 0; if (e < .05) continue; const len = n[1] * s.len, v = p.vol * e * (i % 4 ? .85 : 1), oct = p.oct || 0;
      if (p.play === 'tune') note(c, k, pitch(s, n[0], oct), at, len, v);
      else if (p.play === 'bass') note(c, k, pitch(s, root + n[0] - 1, oct - (root > 4 ? 1 : 0)), at, len, v);
      else if (p.play === 'arp') note(c, k, pitch(s, root + [0, 2, 4][(n[0] - 1) % 3], oct + ((n[0] - 1) / 3 | 0) - (root > 4 ? 1 : 0)), at, len, v);
      else for (const d of [0, 2, 4]) { let m = pitch(s, root + d, 0); while (m < 55) m += 12; while (m > 66) m -= 12; note(c, k, m, at, len, v); } // keeps every chord in one hand position
    }
    const fill = s.fill.length && bar % 4 === 3 && (bar % 8 === 7 || level > .4) && i >= s.steps / 2;
    for (const l of s.drums) if (!fill || !s.fill.some(f => f.k === l.k)) drum(c, l, bar, i, at, enter(l.from)); if (fill) for (const l of s.fill) drum(c, l, 0, i, at, .85);
    if (!i && bar && bar % 8 === 0 && s.fill.length) hitBuffer('crash', DRUM_VOL.crash * (.4 + .6 * level), at, c.out);
  }
  function drum(c, l, bar, i, at, e) { const h = l.bars[bar % l.bars.length][i]; if (h === '.' || e < .05) return; hitBuffer(l.k, DRUM_VOL[l.k] * e * (h === 'X' ? 1.15 : h === 'o' ? .45 : .9), at, c.out, l.k === 'tom' ? 1.25 - i / c.s.steps * .5 : 1); }

  return {
    start, play, tune(v) { tune = v; beat(); },
    // music(true) is a run in progress; music(false) holds it so that it can carry on from the same bar
    music(v) { if (v && scene === 'menu') { place = {}; want = heat = 0; } if (v) quiet = 0; if (v || scene !== 'menu') scene = v ? 'level' : 'off'; beat(); },
    // home screen and results: the menu theme, once any fanfare has finished
    menu() { if (scene !== 'menu') { scene = 'menu'; place = {}; boss = false; } beat(); },
    street(w, b) { world = w; boss = !!b; },
    intensity(v) { want = v < 0 ? 0 : v > 1 ? 1 : v; },
    // share of health left: a heartbeat below 28%, quicker as it drops
    danger(v) { if (v > 0 && v < .28 && ac && ac.currentTime - (last.heart ?? -9) > .62 + v * 1.6) play('heart'); },
    hush(v) { if (ac) (v ? ac.suspend() : ac.resume()).catch(() => {}); },
    set(v) { on = v; if (master) master.gain.setTargetAtTime(v ? 1 : 0, ac.currentTime, .015); beat(); }, get on() { return on; },
  };
})();
