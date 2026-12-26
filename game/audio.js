// All sound is synthesised, so there are no audio files.
const Sound = (() => {
  let ac, master, noise, on = true, music = false, step = 0, next = 0;
  const last = {};
  function start() {
    if (!ac) {
      const AC = window.AudioContext || window.webkitAudioContext; if (!AC) return;
      ac = new AC(); master = ac.createGain(); master.gain.value = on ? .95 : 0;
      const c = ac.createDynamicsCompressor(); master.connect(c); c.connect(ac.destination);
      noise = ac.createBuffer(1, ac.sampleRate * .5, ac.sampleRate);
      const d = noise.getChannelData(0); for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
      setInterval(beat, 90);
    }
    ac.resume?.().catch?.(() => {});
  }
  function tone(f, f2, len, vol, type = 'square', at = ac.currentTime) {
    const o = ac.createOscillator(), g = ac.createGain();
    o.type = type; o.frequency.setValueAtTime(f, at); o.frequency.exponentialRampToValueAtTime(Math.max(20, f2), at + len);
    g.gain.setValueAtTime(vol, at); g.gain.exponentialRampToValueAtTime(.001, at + len);
    o.connect(g); g.connect(master); o.start(at); o.stop(at + len);
  }
  function hiss(len, vol, freq, at = ac.currentTime, type = 'lowpass') {
    const s = ac.createBufferSource(), g = ac.createGain(), f = ac.createBiquadFilter();
    s.buffer = noise; f.type = type; f.frequency.setValueAtTime(freq, at); if (type === 'lowpass') f.frequency.exponentialRampToValueAtTime(80, at + len);
    g.gain.setValueAtTime(vol, at); g.gain.exponentialRampToValueAtTime(.001, at + len);
    s.connect(f); f.connect(g); g.connect(master); s.start(at); s.stop(at + len);
  }
  const S = {
    nail: () => tone(900, 300, .06, .07), hit: () => hiss(.05, .1, 1800), die: () => { tone(220, 70, .12, .1, 'triangle'); hiss(.08, .12, 1200); },
    gem: () => tone(880 + Math.random() * 300, 1500, .07, .06, 'sine'), coin: () => { tone(990, 990, .07, .09); tone(1320, 1320, .16, .08, 'square', ac.currentTime + .06); },
    boom: () => { hiss(.45, .5, 900); tone(130, 35, .35, .35, 'sine'); }, zap: () => { hiss(.12, .16, 4000, undefined, 'highpass'); tone(1500, 200, .1, .05, 'sawtooth'); },
    hurt: () => tone(190, 80, .16, .22, 'sawtooth'), glass: () => hiss(.2, .16, 3000, undefined, 'highpass'),
    level: () => [523, 659, 784, 1047].forEach((f, i) => tone(f, f, .16, .12, 'triangle', ac.currentTime + i * .07)),
    evo: () => [392, 523, 659, 784, 1047, 1319].forEach((f, i) => tone(f, f, .3, .13, 'triangle', ac.currentTime + i * .08)),
    engine: () => tone(70, 110, .16, .12, 'sawtooth'), jump: () => tone(240, 900, .3, .16, 'sine'), warn: () => [0, .3, .6].forEach(d => tone(330, 240, .24, .2, 'sawtooth', ac.currentTime + d)),
    star: () => { tone(784, 784, .12, .14, 'triangle'); tone(1175, 1175, .3, .12, 'triangle', ac.currentTime + .09); },
    lose: () => [392, 330, 262, 196].forEach((f, i) => tone(f, f * .97, .35, .16, 'triangle', ac.currentTime + i * .2)), tap: () => tone(500, 700, .05, .08, 'triangle'),
  };
  const gap = { engine: .14, nail: .06, hit: .05, die: .06, gem: .05, boom: .1, zap: .1, hurt: .2, coin: .08 };
  function play(n) {
    if (!ac || !on) return;
    const t = ac.currentTime; if (t - (last[n] ?? -9) < (gap[n] || 0)) return;
    last[n] = t; S[n]();
  }
  const bass = [55, 0, 55, 82, 0, 55, 0, 98, 49, 0, 49, 73, 0, 49, 65, 73], lead = [440, 0, 523, 0, 659, 0, 523, 587, 0, 392, 0, 494, 587, 0, 494, 0];
  let key = 1, pace = .125, boss = false, tune = true;
  function beat() {
    if (!ac || !music || !tune || !on || ac.state !== 'running') { next = 0; return; }
    if (next < ac.currentTime) next = ac.currentTime + .05;
    while (next < ac.currentTime + .2) {
      const i = step % 16, bar = (step >> 4) % 4;
      if (bass[i]) tone(bass[i] * 2 * key, bass[i] * 2 * key, .15, .11, 'triangle', next);
      if (i % 8 === 0) tone(120, 40, .12, .25, 'sine', next);
      if (i % 8 === 4) hiss(.09, .08, 2500, next); else if (i % 2 === 0) hiss(.03, .03, 7000, next, 'highpass');
      const n = lead[(i + (key * 10 | 0)) % 16]; if ((bar > 1 || boss) && n) tone(n * key, n * key, .1, boss ? .04 : .025, boss ? 'sawtooth' : 'square', next); if (boss && i % 4 === 2) tone(110 * key, 104 * key, .1, .07, 'sawtooth', next);
      step++; next += boss ? pace * .86 : pace;
    }
  }
  return { start, play, music: v => { music = v; }, tune: v => { tune = v; }, hush: v => { if (ac) (v ? ac.suspend() : ac.resume()).catch(() => {}); }, street(w, b) { key = [1, 1.122, .891, .841, 1.189][w]; pace = [.125, .118, .136, .122, .114][w]; boss = b; }, set(v) { on = v; if (master) master.gain.value = v ? .95 : 0; }, get on() { return on; } };
})();
