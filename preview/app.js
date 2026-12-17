(() => {
  const W = 640, H = 480;
  const CX = 320, CY = 240, R_SCOPE = 216;
  const LENS = 432;
  const M_PER_YD = 0.9144;

  const UI = {
    bg: "#132525",
    panel: "#1f3534",
    line: "#3d574f",
    ink: "#fff5d4",
    muted: "#b8cfc4",
    dark: "#0f2624",
    gold: "#ffc961",
    mint: "#8ce0b8",
    danger: "#ffa67a",
  };

  // Exact venue profiles, undulations, crowns, and targets from src/data.lua & src/range_art.lua
  const VENUES = {
    prairie: {
      name: "Prairie Flats",
      row: 0,
      crown: 0.010,
      tile: 13,
      skyOffset: 365,
      rockCol: [0.54, 0.48, 0.38],
      grass: [0.55, 0.60, 0.32],
      far: [0.55, 0.62, 0.70],
      undulate: 1.5,
      mirage: 0.65,
      strata: false,
      snowline: null,
      profile: [[0, -0.35], [150, -1], [500, 2], [900, -2], [1300, 4], [1700, 8], [2200, 15], [4000, 40]],
      targets: [
        { n: 1, d: 300, a: -0.2, size: 18, h: 30, kind: "ipsc" },
        { n: 2, d: 450, a: 1.1, size: 16, kind: "bull" },
        { n: 3, d: 600, a: -1.1, size: 18, h: 24, kind: "popper" },
        { n: 4, d: 800, a: 1.8, size: 24, kind: "gong" },
        { n: 5, d: 1000, a: -1.9, size: 22, h: 22, kind: "plate" },
      ],
      defaultYaw: 0.0,
      defaultPitch: -0.001,
      bgFile: "/src/art/prairie.png",
      groundFile: "/src/art/ground-prairie.png",
    },
    canyon: {
      name: "Red Canyon",
      row: 1,
      crown: 0.118,
      tile: 28,
      skyOffset: 440,
      rockCol: [0.68, 0.31, 0.20],
      grass: [0.66, 0.42, 0.28],
      far: [0.78, 0.56, 0.45],
      undulate: 6.0,
      mirage: 0.55,
      strata: true,
      snowline: null,
      profile: [[0, -0.35], [5, -0.5], [40, -3], [120, -8], [300, -25], [420, -32], [600, -10], [800, 40], [1000, 90], [1250, 130], [1500, 160], [2200, 260], [4000, 420]],
      targets: [
        { n: 1, d: 350, a: -1.4, size: 18, h: 30, kind: "ipsc" },
        { n: 2, d: 780, a: -0.8, size: 18, kind: "bull" },
        { n: 3, d: 920, a: 0.5, size: 20, h: 28, kind: "popper" },
        { n: 4, d: 1080, a: 1.5, size: 24, h: 24, kind: "plate" },
        { n: 5, d: 1220, a: -1.5, size: 28, kind: "gong" },
      ],
      defaultYaw: 0.0,
      defaultPitch: 0.104,
      bgFile: "/src/art/canyon.png",
      groundFile: "/src/art/ground-canyon.png",
    },
    desert: {
      name: "Mojave Range",
      row: 2,
      crown: 0.013,
      tile: 16,
      skyOffset: 480,
      rockCol: [0.66, 0.52, 0.40],
      grass: [0.78, 0.68, 0.50],
      far: [0.80, 0.74, 0.70],
      undulate: 0.85,
      mirage: 1.0,
      strata: false,
      snowline: null,
      profile: [[0, -0.35], [300, -1], [800, 1], [1400, 3], [2000, 6], [2800, 12], [4500, 60]],
      targets: [
        { n: 1, d: 420, a: 0.7, size: 18, kind: "gong" },
        { n: 2, d: 680, a: -0.9, size: 20, h: 34, kind: "ipsc" },
        { n: 3, d: 920, a: 1.5, size: 22, h: 28, kind: "popper" },
        { n: 4, d: 1180, a: -1.6, size: 26, h: 26, kind: "plate" },
      ],
      defaultYaw: 0.0,
      defaultPitch: 0.001,
      bgFile: "/src/art/desert.png",
      groundFile: "/src/art/ground-desert.png",
    },
    alpine: {
      name: "Alpine Ridge",
      row: 3,
      crown: 0.18,
      tile: 33,
      skyOffset: 460,
      rockCol: [0.45, 0.49, 0.54],
      grass: [0.42, 0.52, 0.36],
      far: [0.70, 0.76, 0.86],
      undulate: 8.0,
      mirage: 0.25,
      strata: false,
      snowline: 150,
      profile: [[0, -0.35], [5, -0.6], [20, -4], [60, -12], [250, -50], [500, -110], [750, -150], [1000, -170], [1250, -150], [1500, -90], [2000, 20], [3000, 250], [5000, 900]],
      targets: [
        { n: 1, d: 420, a: 0.6, size: 18, h: 30, kind: "ipsc" },
        { n: 2, d: 680, a: -1.1, size: 18, kind: "bull" },
        { n: 3, d: 900, a: 0.4, size: 22, h: 28, kind: "popper" },
        { n: 4, d: 1350, a: -1.5, size: 32, kind: "gong" },
      ],
      defaultYaw: 0.0,
      defaultPitch: -0.175,
      bgFile: "/src/art/alpine.png",
      groundFile: "/src/art/ground-alpine.png",
    },
  };

  // Exact sky/atmosphere profiles from src/atmosphere.lua
  const WEATHERS = {
    clear:    { sky: 1, cap: [40, 119, 173],  light: [1.0, 0.99, 0.98], haze: [0.67, 0.78, 0.82], mist: 0.06, grade: [1.03, 1.01, 0.98], rain: 0, snow: 0, dust: 0, illum: false, cloudA: 0.42 },
    overcast: { sky: 4, cap: [82, 105, 129],  light: [0.82, 0.88, 0.96], haze: [0.65, 0.74, 0.79], mist: 0.24, grade: [0.96, 0.99, 1.03], rain: 0, snow: 0, dust: 0, illum: true,  cloudA: 0.68 },
    dusk:     { sky: 3, cap: [67, 82, 138],   light: [1.0, 0.77, 0.60],  haze: [0.94, 0.56, 0.42], mist: 0.16, grade: [1.09, 0.98, 0.90], rain: 0, snow: 0, dust: 0, illum: true,  cloudA: 0.48 },
    rain:     { sky: 4, cap: [82, 105, 129],  light: [0.72, 0.81, 0.88], haze: [0.56, 0.68, 0.74], mist: 0.34, grade: [0.93, 0.97, 1.04], rain: 1, snow: 0, dust: 0, illum: true,  cloudA: 0.74 },
    snow:     { sky: 4, cap: [82, 105, 129],  light: [0.86, 0.93, 1.0],  haze: [0.78, 0.87, 0.94], mist: 0.36, grade: [0.95, 0.99, 1.06], rain: 0, snow: 1, dust: 0, illum: true,  cloudA: 0.72 },
    gust:     { sky: 1, cap: [40, 119, 173],  light: [1.0, 0.92, 0.80],  haze: [0.86, 0.78, 0.64], mist: 0.22, grade: [1.05, 1.00, 0.93], rain: 0, snow: 0, dust: 1, illum: false, cloudA: 0.52 },
  };

  const PRESET_SPECS = {
    "65cm":    { name: "6.5 Creedmoor",   bullet: "140 gr ELD Match", stock: "chas",  barrel: "m24",  action: "cus", trigger: "mat", muzzle: "brake", optic: "tac525", sight: 1.75, dia: 0.264, mass: 140, mv: 2710, bc: "0.326 G7" },
    "6dasher": { name: "6mm Dasher",      bullet: "105 gr Hybrid",    stock: "bench", barrel: "hv26", action: "bnc", trigger: "two", muzzle: "none",  optic: "cmp432", sight: 1.75, dia: 0.243, mass: 105, mv: 2950, bc: "0.275 G7" },
    "308":     { name: ".308 Winchester", bullet: "175 gr SMK",       stock: "sport", barrel: "sp22", action: "std", trigger: "tun", muzzle: "none",  optic: "hun318", sight: 1.60, dia: 0.308, mass: 175, mv: 2600, bc: "0.243 G7" },
    "300wm":   { name: ".300 Win Mag",    bullet: "215 gr Hybrid",    stock: "sport", barrel: "hv26", action: "std", trigger: "tun", muzzle: "brake", optic: "tac525", sight: 1.90, dia: 0.308, mass: 215, mv: 2850, bc: "0.354 G7" },
    "338lm":   { name: ".338 Lapua Mag",  bullet: "300 gr OTM",       stock: "chas",  barrel: "hv26", action: "cus", trigger: "mat", muzzle: "brake", optic: "cmp432", sight: 2.00, dia: 0.338, mass: 300, mv: 2725, bc: "0.381 G7" },
    "50bmg":   { name: ".50 BMG",         bullet: "750 gr A-MAX",     stock: "chas",  barrel: "hv30", action: "cus", trigger: "mat", muzzle: "brake", optic: "hi840",  sight: 2.50, dia: 0.510, mass: 750, mv: 2820, bc: "1.050 G1" },
    "22lr":    { name: ".22 LR",          bullet: "40 gr Lead RN",    stock: "hunt",  barrel: "lt20", action: "bud", trigger: "fac", muzzle: "none",  optic: "bud39",  sight: 1.50, dia: 0.223, mass: 40,  mv: 1070, bc: "0.138 G1" },
  };

  const BARREL_LEN = { lt20: 20, sp22: 22, m24: 24, hv26: 26, hv30: 30, cf24: 24 };
  const OPTIC_MAX = { sh16: 6, bud39: 9, hun318: 18, tac525: 25, cmp432: 32, hi840: 40 };
  const FACE_KIND = { ipsc: 0, walker: 0, popper: 1, plate: 2, gong: 4, bull: 5 };

  // Exact distance bands matching src/scope.lua make_bands(1.064) from 2.5 m to 5800 m
  const BANDS = [];
  for (let d = 2.5; d < 5800; d *= 1.064) {
    BANDS.push(d);
  }

  // Smooth value noise matching src/util.lua U.noise
  function uNoise(x, seed) {
    const i = Math.floor(x);
    const f = x - i;
    const t = f * f * (3 - 2 * f);
    const h = (n) => {
      const s = Math.sin(n * 127.1 + seed * 311.7) * 43758.5453;
      return (s - Math.floor(s)) * 2 - 1;
    };
    return h(i) * (1 - t) + h(i + 1) * t;
  }

  function profileHeight(profile, x) {
    if (x <= profile[0][0]) return profile[0][1];
    for (let i = 1; i < profile.length; i++) {
      if (x <= profile[i][0]) {
        const [x0, y0] = profile[i - 1];
        const [x1, y1] = profile[i];
        const t = (x - x0) / (x1 - x0);
        const s = t * t * (3 - 2 * t);
        return y0 + (y1 - y0) * s;
      }
    }
    return profile[profile.length - 1][1];
  }

  // Exact world:base_ground + shooting-lane clearing from src/world.lua
  function makeWorld(venueKey) {
    const v = VENUES[venueKey];
    const baseGround = (x, z) => {
      let h = profileHeight(v.profile, x);
      const u = v.undulate || 0;
      if (u > 0) {
        h += u * (uNoise(x / 180 + z / 90, 3) * 0.6 + uNoise(z / 60 - x / 400, 7) * 0.4);
        h += u * 0.3 * uNoise(z / 25 + x / 50, 11);
      }
      const near = Math.hypot(x, z);
      if (near < 6) {
        const k = near / 6;
        h = profileHeight(v.profile, x) * (1 - k) + h * k;
      }
      return h;
    };

    const targets = v.targets.map((t) => {
      const d = t.d * M_PER_YD;
      const a = (t.a * Math.PI) / 180;
      const x = d * Math.cos(a), z = d * Math.sin(a);
      const w = t.size * 0.0254;
      const h = (t.h || t.size) * 0.0254;
      const round = !t.h && (t.kind === "plate" || t.kind === "gong" || t.kind === "bull");
      const yoff = t.kind === "ipsc" ? 0.32 : (t.kind === "popper" ? 0.22 : 1.0);
      const y = baseGround(x, z) + yoff + h * 0.5;
      return { ...t, x, y, z, w, h, round, bearing: a, dist: Math.hypot(x, y, z), swing: 0, swingV: 0, flash: 0, marks: [] };
    });

    const lanes = targets.map((tg) => {
      const dh = Math.hypot(tg.x, tg.z);
      return { bx: tg.x / dh, bz: tg.z / dh, dist: dh, y: tg.y - tg.h * 0.5 };
    });

    const ground = (x, z) => {
      let h = baseGround(x, z);
      for (const ln of lanes) {
        const along = x * ln.bx + z * ln.bz;
        if (along > 1.5 && along < ln.dist * 0.985) {
          const lat = Math.abs(z * ln.bx - x * ln.bz);
          const width = 3 + along * 0.03;
          if (lat < width) {
            const cap = (ln.y * along) / ln.dist - Math.min(1.0, 0.1 + along * 0.02);
            if (h > cap) {
              let k = 1 - lat / width;
              k = k * k * (3 - 2 * k);
              h -= (h - cap) * k;
            }
          }
        }
      }
      return h;
    };

    // Re-seat targets on final lane-cleared ground
    for (const tg of targets) {
      const yoff = tg.kind === "ipsc" ? 0.32 : (tg.kind === "popper" ? 0.22 : 1.0);
      tg.y = ground(tg.x, tg.z) + yoff + tg.h * 0.5;
      tg.dist = Math.hypot(tg.x, tg.y, tg.z);
    }

    // Deterministic flora scatter matching src/range_art.lua (avoids blocking targets)
    let seed = venueKey.charCodeAt(0) * 131 + 3743;
    const rand = () => {
      seed = (seed * 1664525 + 1013904223) >>> 0;
      return seed / 4294967296;
    };
    const flora = [];
    for (let i = 0; i < 360; i++) {
      const az = (rand() - 0.5) * 0.28;
      const d = 48 * Math.exp(rand() * 3.65);
      let col;
      if (i % 5 === 0 && d > 280) col = rand() < 0.5 ? 5 : 6; // trees / mesas / joshua / pines
      else {
        const p = rand();
        col = p < 0.34 ? 0 : (p < 0.56 ? 1 : (p < 0.72 ? 2 : (p < 0.85 ? 3 : 4)));
      }
      const size = col >= 5 ? (3.8 + rand() * 5.2) : (0.85 + rand() * 1.45);
      const x = d * Math.cos(az), z = d * Math.sin(az);
      const gy = ground(x, z);
      // Skip if blocking target sightline
      let blocked = false;
      for (const tg of targets) {
        if (Math.abs(az - tg.bearing) < (size / d) * 0.7 + (tg.w * 1.4) / tg.dist && d < tg.dist + 35) {
          blocked = true;
          break;
        }
      }
      if (blocked) continue;
      const organic = col < 2 || col === 4 || (col >= 5 && venueKey !== "canyon");
      flora.push({
        d, az, x, z, gy, size, col, row: v.row,
        sway: organic ? (col < 2 ? 0.068 : 0.026) : 0,
        height: col >= 5 ? 0.86 : 0.44,
        light: 0.84 + rand() * 0.16,
        phase: rand() * 6.28,
      });
    }

    // Wind flags along the range (visible in default 7x scope view)
    const flags = [
      { d: 185, az: -0.015 },
      { d: 440, az: 0.017 },
      { d: 760, az: -0.008 },
    ].map(({ d, az }, idx) => {
      const x = d * Math.cos(az), z = d * Math.sin(az);
      return { d, x, z, y: ground(x, z), phase: idx * 2.1 };
    });

    // Authentic range yardage boards (200-1000 yd) & venue landmarks outside target lanes
    const props = [];
    for (const yd of [200, 400, 600, 800, 1000]) {
      const d = yd * M_PER_YD;
      const side = (yd / 200) % 2 === 0 ? 1 : -1;
      const az = side * (0.022 + (yd % 300) * 0.00003);
      const x = d * Math.cos(az), z = d * Math.sin(az);
      props.push({ d, az, x, z, y: ground(x, z), kind: "yardage", label: String(yd), size: 1.65 });
    }
    for (let i = 0; i < 6; i++) {
      const side = i % 2 === 0 ? 1 : -1;
      const d = 175 + i * 145;
      const az = side * (0.032 + rand() * 0.045);
      const x = d * Math.cos(az), z = d * Math.sin(az);
      const pk = venueKey === "prairie" ? "fence"
        : (venueKey === "alpine" ? (i % 3 === 0 ? "cairn" : "snowfence")
        : (venueKey === "desert" ? (i % 2 === 0 ? "barrel" : "fence") : "cairn"));
      props.push({ d, az, x, z, y: ground(x, z), kind: pk, size: pk === "barrel" ? 1.8 : 2.8 });
    }

    // Pre-bake polar terrain height + cast sun shadow cache (exact scope_fx.lua technique!)
    const AZ_HALF = 0.28, AZ_COLS = 112;
    const sunDirX = 0.42, sunDirZ = -0.82, sunEl = 0.34;
    const cache = BANDS.map((d) => {
      const rowH = new Float32Array(AZ_COLS + 1);
      const rowS = new Float32Array(AZ_COLS + 1);
      for (let i = 0; i <= AZ_COLS; i++) {
        const az = -AZ_HALF + (2 * AZ_HALF * i) / AZ_COLS;
        const x = d * Math.cos(az), z = d * Math.sin(az);
        const h0 = ground(x, z);
        rowH[i] = h0;
        let sh = 1.0;
        for (const step of [36, 95, 220, 460]) {
          const hs = ground(x + sunDirX * step, z + sunDirZ * step);
          if (hs > h0 + step * sunEl) {
            sh = Math.min(sh, 0.62);
          }
        }
        rowS[i] = sh;
      }
      return { h: rowH, s: rowS };
    });

    const sampleBand = (b, az) => {
      const u = ((az + AZ_HALF) / (2 * AZ_HALF)) * AZ_COLS;
      const i = Math.max(0, Math.min(AZ_COLS - 1, Math.floor(u)));
      const f = Math.max(0, Math.min(1, u - i));
      const c = cache[b];
      return [
        c.h[i] + (c.h[i + 1] - c.h[i]) * f,
        c.s[i] + (c.s[i + 1] - c.s[i]) * f,
      ];
    };

    return { venue: v, key: venueKey, ground, targets, flora, flags, props, sampleBand };
  }

  const WORLDS = {
    prairie: makeWorld("prairie"),
    canyon: makeWorld("canyon"),
    desert: makeWorld("desert"),
    alpine: makeWorld("alpine"),
  };

  const state = {
    tab: "scope",
    upgraded: true,
    venue: "prairie",
    weather: "clear",
    mag: 7,
    wind: 8,
    mirage: 0.65,
    elevMil: 4.2,
    windMil: 1.1,
    soundOn: true,
    yaw: VENUES.prairie.defaultYaw,
    pitch: VENUES.prairie.defaultPitch,
    recoilY: 0,
    recoilVY: 0,
    recoilX: 0,
    recoilVX: 0,
    smoke: 0,
    dust: [],
    traces: [],
    sparks: [],
    time: 0,
    rifle: { ...PRESET_SPECS["65cm"], wear: 0.1 },
    benchShots: [],
    benchMOA: 0.45,
    benchFiring: 0,
    benchTimer: 0,
  };

  // Tactile Web Audio FX synthesizer (mechanical turret clicks, rifle report, steel ping)
  let audioCtx = null;
  function getAudio() {
    if (!state.soundOn) return null;
    if (!audioCtx && (window.AudioContext || window.webkitAudioContext)) {
      audioCtx = new (window.AudioContext || window.webkitAudioContext)();
    }
    if (audioCtx && audioCtx.state === "suspended") audioCtx.resume().catch(() => {});
    return audioCtx;
  }
  function playClick() {
    const ac = getAudio();
    if (!ac) return;
    const now = ac.currentTime;
    const osc = ac.createOscillator();
    const g = ac.createGain();
    osc.type = "triangle";
    osc.frequency.setValueAtTime(1650, now);
    osc.frequency.exponentialRampToValueAtTime(320, now + 0.022);
    g.gain.setValueAtTime(0.11, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + 0.024);
    osc.connect(g); g.connect(ac.destination);
    osc.start(now); osc.stop(now + 0.026);
  }
  function playShotSound() {
    const ac = getAudio();
    if (!ac) return;
    const now = ac.currentTime;
    const len = Math.floor(ac.sampleRate * 0.24);
    const buf = ac.createBuffer(1, len, ac.sampleRate);
    const ch = buf.getChannelData(0);
    for (let i = 0; i < len; i++) {
      const env = Math.exp(-i / (ac.sampleRate * 0.045));
      ch[i] = (Math.random() * 2 - 1) * env;
    }
    const src = ac.createBufferSource();
    src.buffer = buf;
    const filt = ac.createBiquadFilter();
    filt.type = "lowpass";
    filt.frequency.setValueAtTime(2200, now);
    filt.frequency.exponentialRampToValueAtTime(240, now + 0.22);
    const g = ac.createGain();
    g.gain.setValueAtTime(0.32, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + 0.23);
    src.connect(filt); filt.connect(g); g.connect(ac.destination);
    src.start(now);
  }
  function playSteelPing(distM) {
    const ac = getAudio();
    if (!ac) return;
    const now = ac.currentTime;
    const base = 1120 + Math.random() * 140;
    const vol = Math.max(0.05, Math.min(0.16, 85 / Math.max(180, distM)));
    for (const [ratio, amp, dur] of [[1.0, 1.0, 0.42], [1.62, 0.48, 0.28], [2.41, 0.24, 0.18]]) {
      const osc = ac.createOscillator();
      const g = ac.createGain();
      osc.type = "sine";
      osc.frequency.setValueAtTime(base * ratio, now);
      g.gain.setValueAtTime(vol * amp, now);
      g.gain.exponentialRampToValueAtTime(0.0008, now + dur);
      osc.connect(g); g.connect(ac.destination);
      osc.start(now); osc.stop(now + dur + 0.02);
    }
  }

  // Load ALL real game PNG sheets + oiled-walnut workbench art (cache-busted for photorealistic assets)
  const ART_V = "?v=5";
  const imgs = {};
  const loadImg = (name, src) => {
    const im = new Image();
    im.src = src + ART_V;
    imgs[name] = im;
    return im;
  };
  loadImg("atmosphere", "/src/art/atmosphere.png");
  loadImg("flora", "/src/art/flora.png");
  loadImg("faces", "/src/art/faces.png");
  loadImg("workbench", "/src/art/workbench.png");
  for (const [k, v] of Object.entries(VENUES)) {
    loadImg(k + "_bg", v.bgFile);
    loadImg(k + "_ground", v.groundFile);
  }

  // Main 640x480 canvas + 432x432 lens canvas
  const mainCanvas = document.getElementById("viewport");
  const ctx = mainCanvas.getContext("2d");

  const lensCanvas = document.createElement("canvas");
  lensCanvas.width = LENS;
  lensCanvas.height = LENS;
  const lctx = lensCanvas.getContext("2d");

  // -------------------------------------------------------------------------
  // WebGL Context #1: True 3D Polar Terrain Shader (exact port of scope_fx.lua TERRAIN_GLSL)
  // -------------------------------------------------------------------------
  const terrainCanvas = document.createElement("canvas");
  terrainCanvas.width = LENS;
  terrainCanvas.height = LENS;
  const tgl = terrainCanvas.getContext("webgl", { alpha: true, premultipliedAlpha: false, antialias: false });
  let tProg = null, tVbo = null, tIbo = null, tLocs = {};
  const groundTex = {};
  const GRID_N = 32;
  const STRIDE_FLOATS = 8; // x, y, u, v, r, g, b, haze
  const vertBuf = new Float32Array(BANDS.length * (GRID_N + 1) * STRIDE_FLOATS);
  const idxBuf = new Uint16Array((BANDS.length - 1) * GRID_N * 6);

  // Build far-to-near index buffer matching src/scope.lua
  {
    let k = 0;
    const stride = GRID_N + 1;
    for (let b = BANDS.length - 1; b >= 1; b--) {
      for (let i = 0; i < GRID_N; i++) {
        const a = b * stride + i;
        const c = (b - 1) * stride + i;
        idxBuf[k++] = a; idxBuf[k++] = a + 1; idxBuf[k++] = c;
        idxBuf[k++] = a + 1; idxBuf[k++] = c + 1; idxBuf[k++] = c;
      }
    }
  }

  function initTerrainGL() {
    if (!tgl) return;
    const vs = `
      attribute vec2 a_pos;
      attribute vec2 a_uv;
      attribute vec4 a_col;
      varying vec2 v_uv;
      varying vec4 v_col;
      void main() {
        v_uv = a_uv;
        v_col = a_col;
        vec2 ndc = vec2((a_pos.x / 432.0) * 2.0 - 1.0, 1.0 - (a_pos.y / 432.0) * 2.0);
        gl_Position = vec4(ndc, 0.0, 1.0);
      }
    `;
    const fs = `
      #ifdef GL_FRAGMENT_PRECISION_HIGH
      precision highp float;
      #else
      precision mediump float;
      #endif
      uniform sampler2D u_tex;
      uniform vec3 u_haze;
      uniform vec3 u_rock;
      uniform float u_time;
      uniform float u_cloud;
      uniform float u_strata;
      uniform float u_warm;
      uniform float u_fog;
      uniform float u_upgraded;
      varying vec2 v_uv;
      varying vec4 v_col;
      void main() {
        vec3 base = texture2D(u_tex, v_uv).rgb;
        vec3 col;
        if (u_upgraded > 0.5) {
          // Low-frequency rotated/offset macro tap breaks up long-range hillside tiling
          vec3 farMacro = texture2D(u_tex, v_uv * 0.37 + vec2(0.19, 0.53)).rgb;
          vec3 baseCol = mix(base, farMacro, 0.22);

          // Balanced per-pixel tangent micro-normals calibrated for 512x512 photo terrain tiles
          vec2 muv = v_uv * 4.15 + vec2(0.37, 0.71);
          vec3 detail = texture2D(u_tex, muv).rgb;
          float h0 = dot(detail, vec3(0.30, 0.59, 0.11));
          float h = clamp(v_col.a, 0.0, 1.0);
          float nearW = 1.0 - h * 0.65;

          float hx = dot(texture2D(u_tex, muv + vec2(0.0065, 0.0)).rgb, vec3(0.30, 0.59, 0.11));
          float hy = dot(texture2D(u_tex, muv + vec2(0.0, 0.0065)).rgb, vec3(0.30, 0.59, 0.11));
          vec3 nrm = normalize(vec3((h0 - hx) * 1.9, (h0 - hy) * 1.9, 1.0));
          float rake = clamp(dot(nrm, normalize(vec3(-0.52, 0.48, 0.70))), 0.78, 1.18);
          float sp = max(0.0, dot(nrm, normalize(vec3(-0.34, 0.42, 0.84))));
          float sp2 = sp * sp;
          float sp4 = sp2 * sp2;
          float sheen = (sp4 * sp4) * 0.09 * nearW;

          // Haze-attenuated photographic albedo modulation (100% fp16-safe; no synthetic hash overflow)
          vec3 surf = baseCol * mix(1.0, 0.86 + 0.28 * h0, nearW);

          // Tri-material natural splatting: turf/soil + steep-slope shale/sandstone + gravel wash
          float lumIn = clamp(dot(v_col.rgb, vec3(0.30, 0.59, 0.11)), 0.0, 1.25);
          float rockMask = smoothstep(0.68, 0.38, lumIn) * (0.34 + 0.38 * u_strata);
          float screePat = smoothstep(0.42, 0.78, h0) * 0.20;
          if (u_strata > 0.5) {
            vec2 suv = fract(v_uv * 0.5) * 6.283185;
            float band = 0.90 + 0.10 * sin(suv.x * 4.0 + suv.y * 2.0 + h0 * 4.8);
            surf = mix(surf, u_rock * (0.82 + 0.32 * h0), clamp(rockMask + screePat * 0.5, 0.0, 0.85)) * band;
          } else {
            float gravel = smoothstep(0.62, 0.88, dot(baseCol, vec3(0.33))) * 0.18;
            surf = mix(surf, u_rock * (0.86 + 0.28 * h0), clamp(rockMask * 0.68 + gravel, 0.0, 0.72));
          }

          // Drifting multi-octave cloud shadows across the valley floor
          float c1 = sin(v_uv.x * 0.24 - u_time * 0.14 + v_uv.y * 0.15);
          float c2 = cos(v_uv.x * 0.13 + v_uv.y * 0.20 - u_time * 0.09);
          float cloudShadow = 1.0 - u_cloud * 0.92 * smoothstep(0.12, 0.82, c1 * 0.5 + c2 * 0.5 + 0.35);

          // Cool sky bounce in shadows + balanced raking relief + sunlit dry-grass crest sheen
          vec3 lit = v_col.rgb * mix(1.0, rake, 0.70 * nearW) * cloudShadow;
          float lum = clamp(dot(lit, vec3(0.299, 0.587, 0.114)), 0.0, 1.0);
          vec3 bounce = mix(vec3(0.86, 0.93, 1.10), vec3(1.02, 1.01, 0.98), lum);
          col = surf * lit * bounce + vec3(1.0, 0.93, 0.78) * sheen * lum * cloudShadow;

          float hollowFog = (1.0 - lum) * smoothstep(0.12, 0.62, h) * (1.0 - smoothstep(0.75, 1.0, h)) * u_fog;
          vec3 horizon = mix(u_haze, u_haze * vec3(1.14, 0.97, 0.84), u_warm * h);
          col = mix(col, horizon, clamp(h + hollowFog * 0.42, 0.0, 0.96));
        } else {
          col = mix(base * v_col.rgb, u_haze, clamp(v_col.a * 0.72, 0.0, 0.75));
        }
        gl_FragColor = vec4(col, 1.0);
      }
    `;
    const comp = (type, src) => {
      const s = tgl.createShader(type);
      tgl.shaderSource(s, src);
      tgl.compileShader(s);
      if (!tgl.getShaderParameter(s, tgl.COMPILE_STATUS)) {
        console.error("Terrain shader error:", tgl.getShaderInfoLog(s));
      }
      return s;
    };
    tProg = tgl.createProgram();
    tgl.attachShader(tProg, comp(tgl.VERTEX_SHADER, vs));
    tgl.attachShader(tProg, comp(tgl.FRAGMENT_SHADER, fs));
    tgl.linkProgram(tProg);
    if (!tgl.getProgramParameter(tProg, tgl.LINK_STATUS)) {
      console.error("Terrain program link error:", tgl.getProgramInfoLog(tProg));
      tProg = null;
      return;
    }

    tVbo = tgl.createBuffer();
    tIbo = tgl.createBuffer();
    tgl.bindBuffer(tgl.ELEMENT_ARRAY_BUFFER, tIbo);
    tgl.bufferData(tgl.ELEMENT_ARRAY_BUFFER, idxBuf, tgl.STATIC_DRAW);

    tLocs = {
      a_pos: tgl.getAttribLocation(tProg, "a_pos"),
      a_uv: tgl.getAttribLocation(tProg, "a_uv"),
      a_col: tgl.getAttribLocation(tProg, "a_col"),
      u_tex: tgl.getUniformLocation(tProg, "u_tex"),
      u_haze: tgl.getUniformLocation(tProg, "u_haze"),
      u_rock: tgl.getUniformLocation(tProg, "u_rock"),
      u_time: tgl.getUniformLocation(tProg, "u_time"),
      u_cloud: tgl.getUniformLocation(tProg, "u_cloud"),
      u_strata: tgl.getUniformLocation(tProg, "u_strata"),
      u_warm: tgl.getUniformLocation(tProg, "u_warm"),
      u_fog: tgl.getUniformLocation(tProg, "u_fog"),
      u_upgraded: tgl.getUniformLocation(tProg, "u_upgraded"),
    };
  }
  initTerrainGL();

  function getGroundTex(venueKey) {
    if (!tgl) return null;
    if (groundTex[venueKey]) return groundTex[venueKey];
    const im = imgs[venueKey + "_ground"];
    if (!im || !im.complete || !im.naturalWidth) return null;
    const tex = tgl.createTexture();
    tgl.bindTexture(tgl.TEXTURE_2D, tex);
    tgl.texImage2D(tgl.TEXTURE_2D, 0, tgl.RGBA, tgl.RGBA, tgl.UNSIGNED_BYTE, im);
    tgl.texParameteri(tgl.TEXTURE_2D, tgl.TEXTURE_WRAP_S, tgl.REPEAT);
    tgl.texParameteri(tgl.TEXTURE_2D, tgl.TEXTURE_WRAP_T, tgl.REPEAT);
    tgl.texParameteri(tgl.TEXTURE_2D, tgl.TEXTURE_MIN_FILTER, tgl.LINEAR_MIPMAP_LINEAR);
    tgl.texParameteri(tgl.TEXTURE_2D, tgl.TEXTURE_MAG_FILTER, tgl.LINEAR);
    tgl.generateMipmap(tgl.TEXTURE_2D);
    groundTex[venueKey] = tex;
    return tex;
  }

  // -------------------------------------------------------------------------
  // WebGL Context #2: Single-Pass Scope Optics & Refractive Heat Mirage Shader
  // -------------------------------------------------------------------------
  const opticsCanvas = document.createElement("canvas");
  opticsCanvas.width = LENS;
  opticsCanvas.height = LENS;
  const ogl = opticsCanvas.getContext("webgl", { alpha: true, premultipliedAlpha: false });
  let oProg = null, oTex = null, oLocs = {};

  function initOpticsGL() {
    if (!ogl) return;
    const vs = `
      attribute vec2 a_pos;
      varying vec2 v_uv;
      void main() {
        v_uv = vec2(a_pos.x * 0.5 + 0.5, 0.5 - a_pos.y * 0.5);
        gl_Position = vec4(a_pos, 0.0, 1.0);
      }
    `;
    const fs = `
      #ifdef GL_FRAGMENT_PRECISION_HIGH
      precision highp float;
      #else
      precision mediump float;
      #endif
      uniform sampler2D u_tex;
      uniform float u_time;
      uniform float u_mirage;
      uniform float u_wind;
      uniform vec2 u_eye;
      uniform vec3 u_grade;
      uniform float u_upgraded;
      varying vec2 v_uv;
      void main() {
        vec2 p = v_uv * 2.0 - 1.0;
        float r2 = dot(p, p);
        float r = sqrt(r2);
        if (r > 1.006) discard;

        if (u_upgraded < 0.5) {
          vec4 raw = texture2D(u_tex, v_uv);
          float alpha = 1.0 - smoothstep(0.994, 1.004, r);
          gl_FragColor = vec4(raw.rgb, alpha);
          return;
        }

        // Optical barrel warp
        vec2 d = p * (1.0 + 0.048 * r2);
        vec2 uv = d * 0.5 + 0.5;

        // Refractive heat mirage waves leaning with crosswind
        float mir = u_mirage * smoothstep(0.28, 0.92, uv.y) * (1.0 - 0.30 * r2);
        if (mir > 0.001) {
          float w1 = sin(uv.y * 44.0 - u_time * 8.2 + uv.x * 8.5 * u_wind);
          float w2 = sin(uv.y * 21.0 + uv.x * 26.0 - u_time * (5.0 + abs(u_wind) * 3.6));
          uv.x += (w1 * 0.55 + w2 * 0.45) * mir * 0.0044;
          uv.y += (w2 * 0.65 - w1 * 0.35) * mir * 0.0032;
        }

        // Subtle peripheral chromatic aberration
        float ca = r2 * 0.0036;
        vec2 dir = (r > 0.001) ? (p / r) * ca : vec2(0.0);
        float cr = texture2D(u_tex, clamp(uv + dir, 0.002, 0.998)).r;
        float cg = texture2D(u_tex, clamp(uv, 0.002, 0.998)).g;
        float cb = texture2D(u_tex, clamp(uv - dir, 0.002, 0.998)).b;
        // Grounded DSLR ACES-filmic natural tone curve + weather color grade
        vec3 col = vec3(cr, cg, cb) * u_grade;
        vec3 x = col * 1.06;
        vec3 film = clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0);
        col = mix(col, film, 0.42);

        // Dynamic eye-box shadow + optical vignetting
        vec2 ep = p - u_eye;
        float er = length(ep);
        float eyebox = 1.0 - smoothstep(0.77, 1.03, er) * 0.62;
        float vig = 1.0 - r2 * 0.14;
        col *= eyebox * vig;

        // Anti-aliased optical bezel ring & top-rim glass glint
        float bezel = smoothstep(0.948, 0.988, r);
        col = mix(col, vec3(0.025, 0.032, 0.036), bezel * 0.94);
        float glint = smoothstep(0.954, 0.969, r) * (1.0 - smoothstep(0.969, 0.984, r));
        col += vec3(0.075, 0.11, 0.12) * glint * max(0.0, -p.y * 0.6 + 0.5);

        float alpha = 1.0 - smoothstep(0.993, 1.005, r);
        gl_FragColor = vec4(col, alpha);
      }
    `;
    const comp = (type, src) => {
      const s = ogl.createShader(type);
      ogl.shaderSource(s, src);
      ogl.compileShader(s);
      return s;
    };
    oProg = ogl.createProgram();
    ogl.attachShader(oProg, comp(ogl.VERTEX_SHADER, vs));
    ogl.attachShader(oProg, comp(ogl.FRAGMENT_SHADER, fs));
    ogl.linkProgram(oProg);
    ogl.useProgram(oProg);

    const buf = ogl.createBuffer();
    ogl.bindBuffer(ogl.ARRAY_BUFFER, buf);
    ogl.bufferData(ogl.ARRAY_BUFFER, new Float32Array([-1, -1, 1, -1, -1, 1, 1, 1]), ogl.STATIC_DRAW);
    const posLoc = ogl.getAttribLocation(oProg, "a_pos");
    ogl.enableVertexAttribArray(posLoc);
    ogl.vertexAttribPointer(posLoc, 2, ogl.FLOAT, false, 0, 0);

    oTex = ogl.createTexture();
    ogl.bindTexture(ogl.TEXTURE_2D, oTex);
    ogl.texParameteri(ogl.TEXTURE_2D, ogl.TEXTURE_MIN_FILTER, ogl.LINEAR);
    ogl.texParameteri(ogl.TEXTURE_2D, ogl.TEXTURE_MAG_FILTER, ogl.LINEAR);
    ogl.texParameteri(ogl.TEXTURE_2D, ogl.TEXTURE_WRAP_S, ogl.CLAMP_TO_EDGE);
    ogl.texParameteri(ogl.TEXTURE_2D, ogl.TEXTURE_WRAP_T, ogl.CLAMP_TO_EDGE);

    for (const u of ["u_tex", "u_time", "u_mirage", "u_wind", "u_eye", "u_grade", "u_upgraded"]) {
      oLocs[u] = ogl.getUniformLocation(oProg, u);
    }
  }
  initOpticsGL();

  // Helper for rounded rects
  function roundRect(c, x, y, w, h, r, fill, stroke) {
    c.beginPath();
    c.roundRect(x, y, w, h, r);
    if (fill) c.fill();
    if (stroke) c.stroke();
  }

  // -------------------------------------------------------------------------
  // 1) TRUE 3D SCOPE RENDERER (Real atmosphere.png, <venue>.png, WebGL 3D Terrain, flora.png, faces.png)
  // -------------------------------------------------------------------------
  function renderScopeFrame(dt) {
    const world = WORLDS[state.venue];
    const v = world.venue;
    const air = WEATHERS[state.weather];
    const up = state.upgraded;
    const t = state.time;

    // Exact camera math from src/scope.lua: half_fov(mag) = (185 / mag) / 1000
    const yaw = state.yaw + state.recoilX * 0.015;
    const pitch = state.pitch + state.recoilY * 0.015;
    const hfov = (185 / state.mag) / 1000;
    const ppr = R_SCOPE / hfov;
    const lx = LENS / 2, ly = LENS / 2;

    const proj = (x, y, z) => {
      const hd = Math.hypot(x, z);
      const az = Math.atan2(z, x);
      const el = Math.atan2(y, hd);
      return [lx + (az - yaw) * ppr, ly - (el - pitch) * ppr, hd];
    };

    // Update target swing & flash physics
    for (const tg of world.targets) {
      tg.swingV += (-tg.swing * 22 - tg.swingV * 2.5) * dt;
      tg.swing += tg.swingV * dt;
      if (tg.flash > 0) tg.flash = Math.max(0, tg.flash - dt);
    }

    // 1A) Sky gradient + Sun + Dual-Layer Parallax Clouds from REAL src/art/atmosphere.png
    lctx.clearRect(0, 0, LENS, LENS);
    const atm = imgs.atmosphere;
    const scale = ppr / 9600;
    const base = ly + (pitch - v.crown) * ppr;
    const cap = base - 340 * scale;

    lctx.fillStyle = `rgb(${air.cap[0]},${air.cap[1]},${air.cap[2]})`;
    lctx.fillRect(0, 0, LENS, LENS);
    if (atm && atm.complete && atm.naturalWidth) {
      const sx = (air.sky - 1) * 32 + 4;
      lctx.drawImage(atm, sx, 0, 24, 254, 0, cap, LENS, 400 * scale);
      // Warm sunset/dusk sun glow or crisp afternoon solar aureole
      const sunX = lx + (-0.022 - yaw) * ppr;
      const sunY = base - (air.sky === 1 ? 210 : 158) * scale;
      if (air.sky === 2 || air.sky === 3) {
        lctx.drawImage(atm, 128, 0, 256, 254, sunX - 64 * scale, sunY, 128 * scale, 127 * scale);
      } else if (air.sky === 1 && up) {
        lctx.save();
        lctx.globalAlpha = 0.42;
        lctx.drawImage(atm, 128, 0, 256, 254, sunX - 74 * scale, sunY - 20 * scale, 148 * scale, 146 * scale);
        lctx.restore();
      }
      // Secondary high-altitude wispy photographic cloud deck (Upgraded)
      if (up) {
        const fscale = scale * 0.38;
        const fwidth = fscale * 1024;
        let fx = -(((yaw * ppr * 0.72 - R_SCOPE - t * scale * (2.2 + Math.abs(state.wind) * 0.55)) % fwidth + fwidth) % fwidth);
        const fy = base - scale * 270;
        lctx.save();
        lctx.globalAlpha = air.cloudA * 0.65;
        while (fx < LENS) {
          lctx.drawImage(atm, 0, 256, 1024, 256, fx, fy, fwidth, 256 * fscale);
          fx += fwidth;
        }
        lctx.restore();
      }
      // Primary volumetric cumulus cloud deck
      const cscale = scale * 0.54;
      const cwidth = cscale * 1024;
      let cxp = -(((yaw * ppr - R_SCOPE - t * scale * (3.5 + Math.abs(state.wind) * 0.9)) % cwidth + cwidth) % cwidth);
      const cyp = base - scale * 228;
      lctx.save();
      lctx.globalAlpha = Math.min(0.88, air.cloudA * 1.25);
      while (cxp < LENS) {
        lctx.drawImage(atm, 0, 256, 1024, 256, cxp, cyp, cwidth, 256 * cscale);
        cxp += cwidth;
      }
      lctx.restore();

      // Soft feathered additive crepuscular sunbeams (axial gradient + 3 nested widths)
      if (up && (air.sky === 1 || air.sky === 2 || air.sky === 3)) {
        const rsx = lx + (-0.03 - yaw) * ppr * 0.45;
        const rsy = base - 215 * scale;
        const str = air.sky === 3 ? 0.056 : (air.sky === 2 ? 0.048 : 0.026);
        const colRGB = air.sky === 3 ? "255,204,142" : "252,240,210";
        lctx.save();
        lctx.globalCompositeOperation = "lighter";
        for (let k = -2; k <= 2; k++) {
          const drift = Math.sin(t * 0.14 + k * 1.3) * 0.035;
          const ang = 0.24 * k + drift + 0.18;
          const w0 = 10 + Math.abs(k) * 3.5;
          const w1 = 76 + (k % 2 === 0 ? 20 : 0);
          const len = R_SCOPE * 2.15;
          const dx = Math.sin(ang), dy = Math.cos(ang);
          const px = dy, py = -dx;
          const ex = rsx + dx * len, ey = rsy + dy * len;
          const baseA = str * (1 - Math.abs(k) * 0.16);
          for (const [wm, lm] of [[1.48, 0.28], [0.92, 0.36], [0.46, 0.36]]) {
            const g = lctx.createLinearGradient(rsx, rsy, ex, ey);
            g.addColorStop(0.0, `rgba(${colRGB},${(baseA * lm).toFixed(4)})`);
            g.addColorStop(0.45, `rgba(${colRGB},${(baseA * lm * 0.58).toFixed(4)})`);
            g.addColorStop(0.85, `rgba(${colRGB},${(baseA * lm * 0.14).toFixed(4)})`);
            g.addColorStop(1.0, `rgba(${colRGB},0)`);
            lctx.fillStyle = g;
            lctx.beginPath();
            lctx.moveTo(rsx - px * w0 * wm, rsy - py * w0 * wm);
            lctx.lineTo(rsx + px * w0 * wm, rsy + py * w0 * wm);
            lctx.lineTo(ex + px * w1 * wm, ey + py * w1 * wm);
            lctx.lineTo(ex - px * w1 * wm, ey - py * w1 * wm);
            lctx.closePath();
            lctx.fill();
          }
        }
        lctx.restore();
      }
    }

    // 1B) Hand-Painted Firewatch-Style Horizon Panorama (src/art/<venue>.png)
    const bgImg = imgs[state.venue + "_bg"];
    if (bgImg && bgImg.complete && bgImg.naturalWidth) {
      const py = ly + (pitch - v.crown) * ppr - 203 * scale;
      const period = 1024 * scale;
      let px = -(((yaw * ppr + (v.skyOffset || 512) * scale - R_SCOPE) % period + period) % period);
      lctx.save();
      lctx.imageSmoothingEnabled = up;
      lctx.globalAlpha = 1 - air.mist * 0.42;
      while (px < LENS) {
        lctx.drawImage(bgImg, px, py, period, 256 * scale);
        px += period;
      }
      lctx.imageSmoothingEnabled = true;
      lctx.restore();

      // Soft horizon mist veil along lower seam (Upgraded)
      if (up) {
        const baseY = py + 186 * scale;
        const veilH = Math.max(12, 50 * scale);
        const hr = Math.round(air.haze[0] * 255);
        const hg = Math.round(air.haze[1] * 255);
        const hb = Math.round(air.haze[2] * 255);
        const mg = lctx.createLinearGradient(0, baseY - 8, 0, baseY + veilH);
        mg.addColorStop(0, `rgba(${hr},${hg},${hb},0)`);
        mg.addColorStop(0.55, `rgba(${hr},${hg},${hb},${(0.18 + air.mist * 0.35).toFixed(2)})`);
        mg.addColorStop(1, `rgba(${hr},${hg},${hb},0)`);
        lctx.fillStyle = mg;
        lctx.fillRect(0, baseY - 8, LENS, veilH + 8);
      }
    }

    // Subtle soaring hawks gliding on valley thermals above the ridgeline (Upgraded)
    if (up && !air.rain && !air.snow) {
      lctx.strokeStyle = "rgba(28, 34, 42, 0.56)";
      lctx.lineWidth = 1.2;
      for (let b = 1; b <= 3; b++) {
        const baz = Math.sin(t * (0.045 + b * 0.012) + b * 2.1) * 0.065 + (b - 2) * 0.018;
        const bel = v.crown + 0.013 + b * 0.006 + Math.sin(t * 0.42 + b * 1.7) * 0.0022;
        const bx = lx + (baz - yaw) * ppr;
        const by = ly - (bel - pitch) * ppr;
        if (bx > 10 && bx < LENS - 10 && by > 10 && by < LENS - 10) {
          const span = Math.max(2.6, Math.min(9.5, ppr * (0.00052 + b * 0.00012)));
          const flap = Math.sin(t * (3.6 + b * 0.7) + b * 1.9) * span * 0.30;
          lctx.beginPath();
          lctx.moveTo(bx - span, by - flap);
          lctx.lineTo(bx - span * 0.32, by - span * 0.24);
          lctx.lineTo(bx, by);
          lctx.lineTo(bx + span * 0.32, by - span * 0.24);
          lctx.lineTo(bx + span, by - flap);
          lctx.stroke();
        }
      }
    }

    // 1C) Build 3D Polar Terrain Vertex Buffer (EXACT src/scope.lua math!)
    const span = hfov * 1.12;
    const azs = new Float32Array(GRID_N + 1);
    const czs = new Float32Array(GRID_N + 1);
    const szs = new Float32Array(GRID_N + 1);
    for (let i = 0; i <= GRID_N; i++) {
      const az = yaw - span + (2 * span * i) / GRID_N;
      azs[i] = az;
      czs[i] = Math.cos(az);
      szs[i] = Math.sin(az);
    }

    const tileScale = v.tile || 20.0;
    const hazeFactor = 1.0 + air.mist * 1.15;
    let vi = 0;
    for (let b = 0; b < BANDS.length; b++) {
      const d = BANDS[b];
      const baseHaze = Math.min(0.86, Math.pow(d / 3200, 1.35) * 0.72 * hazeFactor + air.mist * 0.20);
      const edgeFade = up && b >= BANDS.length - 4 ? (b - (BANDS.length - 5)) / 4 : 0;
      const haze = Math.min(0.95, baseHaze + (0.94 - baseHaze) * edgeFade * edgeFade);
      for (let i = 0; i <= GRID_N; i++) {
        const az = azs[i];
        const [h, castSh] = world.sampleBand(b, az);
        // Slope normal estimate from neighbor columns
        const [hL] = world.sampleBand(b, az - 0.004);
        const [hR] = world.sampleBand(b, az + 0.004);
        const [hF] = world.sampleBand(Math.min(BANDS.length - 1, b + 1), az);
        const latSlope = (hR - hL) / Math.max(0.25, d * 0.008);
        const fwdSlope = (hF - h) / Math.max(0.5, (BANDS[Math.min(BANDS.length - 1, b + 1)] - d) || 20);
        const slopeLit = Math.max(0.58, Math.min(1.24, 0.92 - latSlope * 0.45 + fwdSlope * 0.24));
        const shadowK = up ? castSh : 1.0;
        const shade = slopeLit * shadowK;

        const sx = lx + (az - yaw) * ppr;
        const sy = ly - (Math.atan2(h, d) - pitch) * ppr;

        // World-space planar UVs (zero zebra stretching on canyon cliffs!)
        const u = (d * czs[i]) / tileScale;
        const vCoord = (d * szs[i]) / tileScale;

        let snowK = 0;
        if (v.snowline !== null) {
          const frost = h - v.snowline;
          if (frost > 0) snowK = Math.min(0.88, 0.42 + frost / 200);
          if (state.weather === "snow") snowK = Math.max(snowK, 0.32);
        }

        const lr = Math.min(1.18, air.light[0] * shade * (1 + snowK * 0.44));
        const lg = Math.min(1.20, air.light[1] * shade * (1 + snowK * 0.48));
        const lb = Math.min(1.26, air.light[2] * shade * (1 + snowK * 0.56));

        vertBuf[vi++] = sx;
        vertBuf[vi++] = sy;
        vertBuf[vi++] = u;
        vertBuf[vi++] = vCoord;
        vertBuf[vi++] = lr;
        vertBuf[vi++] = lg;
        vertBuf[vi++] = lb;
        vertBuf[vi++] = haze;
      }
    }

    // Upload terrain vertices once per frame
    const gTex = getGroundTex(state.venue);
    const drawTerrainSlice = (firstBand, lastBand) => {
      if (!tgl || !tProg || !gTex || firstBand < lastBand) return;
      tgl.viewport(0, 0, LENS, LENS);
      tgl.clearColor(0, 0, 0, 0);
      tgl.clear(tgl.COLOR_BUFFER_BIT);
      tgl.useProgram(tProg);
      tgl.bindBuffer(tgl.ARRAY_BUFFER, tVbo);
      tgl.bindBuffer(tgl.ELEMENT_ARRAY_BUFFER, tIbo);
      const strideBytes = STRIDE_FLOATS * 4;
      tgl.enableVertexAttribArray(tLocs.a_pos);
      tgl.vertexAttribPointer(tLocs.a_pos, 2, tgl.FLOAT, false, strideBytes, 0);
      tgl.enableVertexAttribArray(tLocs.a_uv);
      tgl.vertexAttribPointer(tLocs.a_uv, 2, tgl.FLOAT, false, strideBytes, 8);
      tgl.enableVertexAttribArray(tLocs.a_col);
      tgl.vertexAttribPointer(tLocs.a_col, 4, tgl.FLOAT, false, strideBytes, 16);

      tgl.activeTexture(tgl.TEXTURE0);
      tgl.bindTexture(tgl.TEXTURE_2D, gTex);
      tgl.uniform1i(tLocs.u_tex, 0);
      tgl.uniform3f(tLocs.u_haze, air.haze[0], air.haze[1], air.haze[2]);
      tgl.uniform3f(tLocs.u_rock, v.rockCol[0], v.rockCol[1], v.rockCol[2]);
      tgl.uniform1f(tLocs.u_time, t * (0.6 + Math.abs(state.wind) * 0.08));
      tgl.uniform1f(tLocs.u_cloud, up ? (air.cloudA * 0.34) : 0.0);
      tgl.uniform1f(tLocs.u_strata, v.strata ? 1.0 : 0.0);
      tgl.uniform1f(tLocs.u_warm, state.weather === "dusk" ? 1.0 : 0.0);
      const fogAmt = state.weather === "dusk" ? 0.54 : (state.weather === "snow" || state.weather === "rain" ? 0.62 : (state.venue === "alpine" ? 0.46 : 0.28));
      tgl.uniform1f(tLocs.u_fog, up ? fogAmt : 0.0);
      tgl.uniform1f(tLocs.u_upgraded, up ? 1.0 : 0.0);

      const stripTris = GRID_N * 6;
      const startIdx = (BANDS.length - 1 - firstBand) * stripTris;
      const count = (firstBand - lastBand + 1) * stripTris;
      tgl.drawElements(tgl.TRIANGLES, count, tgl.UNSIGNED_SHORT, startIdx * 2);
      lctx.drawImage(terrainCanvas, 0, 0);
    };

    if (tgl && tProg) {
      tgl.bindBuffer(tgl.ARRAY_BUFFER, tVbo);
      tgl.bufferData(tgl.ARRAY_BUFFER, vertBuf, tgl.DYNAMIC_DRAW);
    }

    // 1D) Depth-interleaved Painter's Algorithm (EXACT src/scope.lua architecture!)
    // Collect visible flora, landmarks, targets, and wind flags, sort far-to-near, and interleave with terrain bands!
    const items = [];
    for (const fl of world.flora) {
      if (Math.abs(fl.az - yaw) > span * 1.15) continue;
      items.push({ kind: "flora", d: fl.d, ref: fl });
    }
    for (const pr of world.props || []) {
      if (Math.abs(pr.az - yaw) > span * 1.2) continue;
      items.push({ kind: "prop", d: pr.d, ref: pr });
    }
    for (const tg of world.targets) {
      if (Math.abs(tg.bearing - yaw) > span * 1.25) continue;
      items.push({ kind: "target", d: tg.dist, ref: tg });
    }
    for (const f of world.flags) {
      items.push({ kind: "flag", d: f.d, ref: f });
    }
    items.sort((a, b) => b.d - a.d);

    const floraImg = imgs.flora;
    const facesImg = imgs.faces;
    const windNorm = state.wind / 14;
    const gust = 1 + 0.32 * Math.sin(t * 2.1);
    const bermCols = {
      prairie: [104, 86, 60],
      canyon:  [136, 78, 52],
      desert:  [146, 124, 94],
      alpine:  [98, 102, 96],
    };

    let nextBand = BANDS.length - 1;
    let fogDrawn = false;
    for (const it of items) {
      // Paint all terrain strips behind and supporting this object first so it stands cleanly
      // on top of its own ground strip while strictly nearer ridges still occlude it.
      if (nextBand >= 1 && it.d <= BANDS[nextBand]) {
        let stop = nextBand;
        while (stop > 1 && BANDS[stop - 1] >= it.d) stop--;
        drawTerrainSlice(nextBand, stop);
        nextBand = stop - 1;
      }
      // Soft vertically-feathered valley ground-fog ribbon pooling around mid-far range (~1150m)
      if (up && !fogDrawn && it.d < 1150) {
        fogDrawn = true;
        const [, fogY] = proj(1150 * Math.cos(yaw), world.ground(1150 * Math.cos(yaw), 1150 * Math.sin(yaw)) + 4, 1150 * Math.sin(yaw));
        const hr = Math.round(air.haze[0] * 255), hg = Math.round(air.haze[1] * 255), hb = Math.round(air.haze[2] * 255);
        const fAmt = (state.weather === "dusk" || state.weather === "snow" || state.weather === "rain") ? 0.16 : (0.065 + air.mist * 0.15);
        const fh = Math.max(26, R_SCOPE * 0.25);
        const fy0 = fogY - fh * 0.48;
        const fg = lctx.createLinearGradient(0, fy0, 0, fy0 + fh);
        fg.addColorStop(0.0, `rgba(${hr},${hg},${hb},0)`);
        fg.addColorStop(0.32, `rgba(${hr},${hg},${hb},${(fAmt * 0.68).toFixed(3)})`);
        fg.addColorStop(0.54, `rgba(${hr},${hg},${hb},${fAmt.toFixed(3)})`);
        fg.addColorStop(0.78, `rgba(${hr},${hg},${hb},${(fAmt * 0.52).toFixed(3)})`);
        fg.addColorStop(1.0, `rgba(${hr},${hg},${hb},0)`);
        lctx.fillStyle = fg;
        lctx.fillRect(0, fy0, LENS, fh);
      }

      if (it.kind === "flora" && floraImg && floraImg.complete && floraImg.naturalWidth) {
        const fl = it.ref;
        const [sx, sy, d] = proj(fl.x, fl.gy, fl.z);
        const hPx = (fl.size / d) * ppr;
        if (hPx < 2.2 || sx < -64 || sx > LENS + 64 || sy < -64 || sy > LENS + 90) continue;

        // Soft cast ground shadow from 1024x512 flora.png column 7 (128x128 cell)
        lctx.save();
        lctx.globalAlpha = 0.44 * (1 - Math.min(0.65, d / 2600));
        lctx.drawImage(floraImg, 7 * 128, fl.row * 128, 128, 128, sx - hPx * 0.55, sy - hPx * 0.22, hPx * 1.15, hPx * 0.42);
        lctx.restore();

        // Wind-reactive flora skew bending + distance atmospheric fade
        const bend = up && fl.sway > 0
          ? (windNorm * fl.sway * 1.9 * gust + Math.sin(t * (2.6 + Math.abs(state.wind) * 0.16) + fl.phase) * fl.sway * (0.28 + Math.abs(windNorm) * 0.65))
          : 0;
        const fade = Math.min(0.60, d / 3200 + air.mist * 0.35);

        lctx.save();
        lctx.translate(sx, sy);
        if (Math.abs(bend) > 0.001) lctx.transform(1, 0, -bend, 1, 0, 0);
        lctx.imageSmoothingEnabled = true;
        lctx.globalAlpha = Math.max(0.32, 1 - fade * 0.55);
        lctx.drawImage(floraImg, fl.col * 128, fl.row * 128, 128, 128, -hPx * 0.5, -hPx * 0.88, hPx, hPx);
        lctx.restore();

      } else if (it.kind === "prop" && up) {
        const pr = it.ref;
        const [sx, sy, d] = proj(pr.x, pr.y, pr.z);
        const sz = (pr.size / d) * ppr;
        if (sz < 4 || sz > 140 || sx < -40 || sx > LENS + 40) continue;
        const fade = Math.min(0.55, d / 3000 + air.mist * 0.35);
        lctx.save();
        lctx.globalAlpha = 1 - fade * 0.55;
        lctx.fillStyle = "rgba(18,20,24,0.36)";
        lctx.beginPath();
        lctx.ellipse(sx + sz * 0.14, sy, sz * 0.52, Math.max(1.2, sz * 0.1), 0, 0, Math.PI * 2);
        lctx.fill();
        if (pr.kind === "yardage") {
          const pw = Math.max(1.5, sz * 0.09), ph = sz * 0.92;
          lctx.fillStyle = "#523d2a";
          lctx.fillRect(sx - pw * 0.5, sy - ph, pw, ph);
          const bw = sz * 0.72, bh = sz * 0.36;
          const bx = sx - bw * 0.5, by = sy - ph - bh * 0.22;
          lctx.fillStyle = "#2b2c2e";
          lctx.fillRect(bx - 1, by - 1, bw + 2, bh + 2);
          lctx.fillStyle = "#dfd9cb";
          lctx.fillRect(bx, by, bw, bh);
          if (sz >= 15) {
            lctx.fillStyle = "#1c1d20";
            lctx.font = `bold ${Math.max(7, Math.min(11, Math.round(bh * 0.72)))}px ui-monospace, monospace`;
            lctx.textAlign = "center";
            lctx.textBaseline = "middle";
            lctx.fillText(pr.label, sx, by + bh * 0.52);
            lctx.textAlign = "left";
            lctx.textBaseline = "alphabetic";
          }
        } else if (pr.kind === "fence" || pr.kind === "snowfence") {
          const spanW = sz * 1.45, fh = sz * 0.52, pw = Math.max(1.2, sz * 0.06);
          lctx.fillStyle = "#5d4936";
          lctx.fillRect(sx - spanW * 0.5, sy - fh, pw, fh);
          lctx.fillRect(sx + spanW * 0.5 - pw, sy - fh, pw, fh);
          lctx.fillStyle = "#705944";
          if (pr.kind === "snowfence") {
            lctx.fillRect(sx - pw * 0.5, sy - fh, pw, fh);
            for (let k = 1; k <= 3; k++) lctx.fillRect(sx - spanW * 0.52, sy - fh * (0.28 + k * 0.22), spanW * 1.04, Math.max(1, sz * 0.055));
          } else {
            lctx.fillRect(sx - spanW * 0.54, sy - fh * 0.82, spanW * 1.08, Math.max(1, sz * 0.055));
            lctx.fillRect(sx - spanW * 0.54, sy - fh * 0.44, spanW * 1.08, Math.max(1, sz * 0.055));
          }
        } else if (pr.kind === "barrel") {
          const bw = sz * 0.44, bh = sz * 0.62;
          lctx.fillStyle = "#6c422e";
          lctx.fillRect(sx - bw * 0.5, sy - bh, bw, bh);
          lctx.fillStyle = "#8e5c3e";
          lctx.fillRect(sx - bw * 0.5, sy - bh, bw * 0.34, bh);
          lctx.fillStyle = "#3c261c";
          lctx.fillRect(sx - bw * 0.52, sy - bh * 0.68, bw * 1.04, Math.max(1, bh * 0.07));
          lctx.fillRect(sx - bw * 0.52, sy - bh * 0.34, bw * 1.04, Math.max(1, bh * 0.07));
        } else {
          lctx.fillStyle = "#796f65";
          lctx.beginPath(); lctx.ellipse(sx, sy - sz * 0.14, sz * 0.30, sz * 0.14, 0, 0, Math.PI * 2); lctx.fill();
          lctx.fillStyle = "#8f857b";
          lctx.beginPath(); lctx.ellipse(sx - sz * 0.03, sy - sz * 0.31, sz * 0.21, sz * 0.11, 0, 0, Math.PI * 2); lctx.fill();
          lctx.fillStyle = "#a2988e";
          lctx.beginPath(); lctx.ellipse(sx + sz * 0.02, sy - sz * 0.44, sz * 0.12, sz * 0.08, 0, 0, Math.PI * 2); lctx.fill();
        }
        lctx.restore();

      } else if (it.kind === "flag") {
        const f = it.ref;
        const [sx, sy, d] = proj(f.x, f.y, f.z);
        const k = ppr / d;
        const poleH = 2.8 * k;
        if (poleH < 4 || sx < -20 || sx > LENS + 20) continue;
        // Ground shadow + cast mast shadow
        if (up) {
          lctx.strokeStyle = "rgba(18,20,24,0.34)";
          lctx.lineWidth = Math.max(1, 0.05 * k);
          lctx.beginPath(); lctx.moveTo(sx, sy); lctx.lineTo(sx + poleH * 0.45, sy + Math.max(1, 0.22 * k)); lctx.stroke();
        }
        // Brushed galvanized mast
        lctx.strokeStyle = "rgba(74,76,78,0.92)";
        lctx.lineWidth = Math.max(1.2, 0.05 * k);
        lctx.beginPath(); lctx.moveTo(sx, sy); lctx.lineTo(sx, sy - poleH); lctx.stroke();
        // Tapered surveyor-orange windsock with reflective white wind bands
        const dir = state.wind >= 0 ? 1 : -1;
        const lift = Math.min(1, Math.abs(state.wind) / 14);
        const flen = 0.88 * k * (0.25 + 0.75 * lift);
        const droop = 0.62 * k * (1 - lift * 0.88);
        const segs = 6;
        let px0 = sx, py0 = sy - poleH, pb0 = sy - poleH + 0.26 * k;
        for (let s = 1; s <= segs; s++) {
          const frac = s / segs;
          const taper = 1 - 0.54 * frac;
          const flut = Math.sin(t * (6.2 + Math.abs(state.wind) * 0.65) + f.phase - frac * 4.5) * 0.14 * k * lift * frac;
          const px1 = sx + dir * flen * frac;
          const py1 = sy - poleH + droop * frac + flut;
          const pb1 = py1 + 0.26 * k * taper;
          const shade = 0.82 + 0.18 * Math.cos(t * 6.2 + f.phase - frac * 5.0);
          const whiteBand = up && (s === 2 || s === 5);
          lctx.fillStyle = whiteBand
            ? `rgb(${Math.round(235*shade)},${Math.round(232*shade)},${Math.round(220*shade)})`
            : `rgb(${Math.round(240*shade)},${Math.round(98*shade)},${Math.round(34*shade)})`;
          lctx.beginPath();
          lctx.moveTo(px0, py0); lctx.lineTo(px1, py1); lctx.lineTo(px1, pb1); lctx.lineTo(px0, pb0);
          lctx.closePath(); lctx.fill();
          px0 = px1; py0 = py1; pb0 = pb1;
        }

      } else if (it.kind === "target") {
        const tg = it.ref;
        const [tx, ty, d] = proj(tg.x, tg.y, tg.z);
        const [gx, gyRaw] = proj(tg.x, world.ground(tg.x, tg.z), tg.z);
        const k = ppr / d;
        const tw = Math.max(2, tg.w * k);
        const th = Math.max(2, tg.h * k);
        const post = Math.max(1, 0.08 * k);
        const maxLeg = up ? Math.max(th * 1.65, 1.65 * k) : th * 3.8;
        const gy = Math.min(gyRaw, ty + th * 0.5 + maxLeg);
        if (tx < -40 || tx > LENS + 40 || ty < -40 || ty > LENS + 40) continue;

        // Organic feathered earthen backstop mound behind static target positions (Upgraded)
        if (up && tw > 3.5) {
          const bc = bermCols[state.venue] || bermCols.prairie;
          const hf = Math.min(0.64, d / 3200 + air.mist * 0.32);
          const br = Math.round(bc[0] * air.light[0] * (1 - hf) + air.haze[0] * 255 * hf);
          const bg = Math.round(bc[1] * air.light[1] * (1 - hf) + air.haze[1] * 255 * hf);
          const bb = Math.round(bc[2] * air.light[2] * (1 - hf) + air.haze[2] * 255 * hf);
          const bw = Math.max(tw * 2.6, th * 2.2), bh = Math.max(th * 1.12, tw * 0.92);
          const by0 = gy + Math.max(1.5, bh * 0.16);
          const sd = tg.n * 1.73;
          const traceMound = (xm, ym, yoff) => {
            lctx.beginPath();
            lctx.moveTo(gx - bw * 1.02 * xm, by0 + yoff);
            lctx.lineTo(gx - bw * 0.78 * xm, by0 - bh * (0.42 + 0.06 * Math.sin(sd + 1.1)) * ym + yoff);
            lctx.lineTo(gx - bw * 0.48 * xm, by0 - bh * (0.90 + 0.07 * Math.sin(sd + 2.3)) * ym + yoff);
            lctx.lineTo(gx - bw * 0.16 * xm, by0 - bh * (0.99 + 0.05 * Math.cos(sd + 0.7)) * ym + yoff);
            lctx.lineTo(gx + bw * 0.18 * xm, by0 - bh * (0.96 + 0.06 * Math.sin(sd + 3.4)) * ym + yoff);
            lctx.lineTo(gx + bw * 0.50 * xm, by0 - bh * (0.86 + 0.07 * Math.cos(sd + 1.9)) * ym + yoff);
            lctx.lineTo(gx + bw * 0.80 * xm, by0 - bh * (0.38 + 0.06 * Math.sin(sd + 4.2)) * ym + yoff);
            lctx.lineTo(gx + bw * 1.02 * xm, by0 + yoff);
            lctx.closePath();
          };
          // Soft outer feathered soil transition
          lctx.fillStyle = `rgba(${Math.round(br*0.78)},${Math.round(bg*0.76)},${Math.round(bb*0.73)},0.34)`;
          traceMound(1.08, 1.06, 0.8); lctx.fill();
          // Main graded earth mound with top-to-bottom natural sunlight gradient
          const mg = lctx.createLinearGradient(0, by0 - bh, 0, by0);
          mg.addColorStop(0.0, `rgba(${Math.min(255,Math.round(br*1.08))},${Math.min(255,Math.round(bg*1.06))},${Math.min(255,Math.round(bb*1.02))},0.82)`);
          mg.addColorStop(0.35, `rgba(${Math.round(br*0.80)},${Math.round(bg*0.78)},${Math.round(bb*0.75)},0.82)`);
          mg.addColorStop(1.0, `rgba(${Math.round(br*0.62)},${Math.round(bg*0.60)},${Math.round(bb*0.56)},0.74)`);
          lctx.fillStyle = mg;
          traceMound(0.98, 0.98, 0); lctx.fill();
          // Layered soft impact-scarred soil pocket behind the target
          lctx.fillStyle = `rgba(${Math.round(br*0.50)},${Math.round(bg*0.47)},${Math.round(bb*0.44)},0.28)`;
          lctx.beginPath(); lctx.ellipse(gx, by0 - bh * 0.36, bw * 0.48, bh * 0.34, 0, 0, Math.PI * 2); lctx.fill();
          lctx.fillStyle = `rgba(${Math.round(br*0.42)},${Math.round(bg*0.39)},${Math.round(bb*0.36)},0.22)`;
          lctx.beginPath(); lctx.ellipse(gx, by0 - bh * 0.34, bw * 0.30, bh * 0.22, 0, 0, Math.PI * 2); lctx.fill();
          // Grounded base skirt blending berm toe smoothly into terrain
          lctx.fillStyle = `rgba(${Math.round(br*0.58)},${Math.round(bg*0.56)},${Math.round(bb*0.50)},0.28)`;
          lctx.beginPath(); lctx.ellipse(gx, by0, bw * 0.96, Math.max(1.5, bh * 0.16), 0, 0, Math.PI * 2); lctx.fill();
        }

        // Ground contact shadow
        lctx.fillStyle = "rgba(16,15,18,0.44)";
        lctx.beginPath();
        lctx.ellipse(gx, gy, Math.max(2, tw * 0.92), Math.max(1, tw * 0.11), 0, 0, Math.PI * 2);
        lctx.fill();

        const sw = tg.swing * tg.h * k * (tg.kind === "gong" ? 2.4 : 1.6);
        const px = tx + sw, py = ty - Math.abs(sw) * 0.16;

        // Angled heavy steel A-frame stand + articulated hanging chain links
        if (tg.kind === "ipsc") {
          lctx.fillStyle = "#483728";
          lctx.fillRect(gx - post * 0.5, py + th * 0.48, post, Math.max(1, gy - (py + th * 0.48)));
        } else if (tg.kind === "popper") {
          lctx.fillStyle = "#2b2523";
          lctx.fillRect(gx - post * 0.75, py + th * 0.5, post * 1.5, Math.max(1, gy - (py + th * 0.5)));
          lctx.fillRect(gx - tw * 0.42, py + th * 0.5, tw * 0.84, Math.max(1, post * 0.8));
        } else {
          const top = ty - th * 0.5 - Math.max(1.5, 0.18 * k);
          const spanW = tw * 0.54 + post * 0.75;
          const splay = Math.max(post * 1.4, tw * 0.22);
          lctx.lineWidth = Math.max(1.2, post * 0.92);
          for (const side of [-1, 1]) {
            const xTop = gx + side * spanW;
            const xOut = xTop + side * splay;
            const xIn = xTop - side * splay * 0.28;
            lctx.strokeStyle = "#2a2829";
            lctx.beginPath(); lctx.moveTo(xTop, top); lctx.lineTo(xOut, gy); lctx.stroke();
            lctx.strokeStyle = "#3c3735";
            lctx.beginPath(); lctx.moveTo(xTop, top); lctx.lineTo(xIn, gy - post * 0.35); lctx.stroke();
          }
          // Galvanized crossbar + rusty orange brackets
          lctx.fillStyle = "#2b2d30";
          lctx.fillRect(gx - spanW - post * 1.1, top - post * 0.55, 2 * (spanW + post * 1.1), post * 1.05);
          if (post >= 2) {
            lctx.fillStyle = "#8a8d8a";
            lctx.fillRect(gx - spanW - post * 1.1, top - post * 0.55, 2 * (spanW + post * 1.1), Math.max(1, post * 0.28));
            lctx.fillStyle = "#ad572e";
            lctx.fillRect(gx - spanW - post * 0.55, top + post * 0.3, post * 1.1, post * 0.65);
            lctx.fillRect(gx + spanW - post * 0.55, top + post * 0.3, post * 1.1, post * 0.65);
          }
          // Articulated hanging chain links
          if (tw > 5) {
            for (const side of [-1, 1]) {
              const x0 = gx + side * tw * 0.25, y0 = top + post * 0.2;
              const x1 = px + side * tw * 0.25, y1 = py - th * (tg.kind === "gong" ? 0.38 : 0.34);
              lctx.strokeStyle = "#363331";
              lctx.lineWidth = Math.max(1, post * 0.42);
              lctx.beginPath(); lctx.moveTo(x0, y0); lctx.lineTo(x1, y1); lctx.stroke();
              if (up && tw > 18) {
                const lr = Math.max(1.0, post * 0.35);
                for (let li = 1; li <= 5; li++) {
                  const tl = li / 6;
                  lctx.strokeStyle = li % 2 === 0 ? "#70665c" : "#2f2c2a";
                  lctx.beginPath();
                  lctx.ellipse(x0 + (x1 - x0) * tl, y0 + (y1 - y0) * tl, lr * 0.72, lr * 1.15, 0, 0, Math.PI * 2);
                  lctx.stroke();
                }
              }
            }
          }
        }

        // 3D AR500 Steel thickness shadow ONLY behind steel plates/gongs (never behind shaped IPSC/popper!)
        if (up && tw > 7 && tg.kind !== "ipsc" && tg.kind !== "popper") {
          const bev = Math.max(1.2, Math.min(3.2, tw * 0.056));
          lctx.fillStyle = "rgba(16,18,22,0.72)";
          if (tg.round) {
            lctx.beginPath(); lctx.arc(px + bev, py + (tg.kind === "gong" ? th * 0.03 : 0) + bev * 0.85, tw * (tg.kind === "gong" ? 0.42 : 0.45), 0, Math.PI * 2); lctx.fill();
          } else {
            lctx.fillRect(px - tw * 0.44 + bev, py - th * 0.44 + bev * 0.85, tw * 0.88, th * 0.88);
          }
        }

        // REAL high-res 1152x384 weathered steel target sprite from src/art/faces.png!
        if (facesImg && facesImg.complete && facesImg.naturalWidth) {
          let fi = tg.kind === "plate" && tg.round ? 3 : (FACE_KIND[tg.kind] || 2);
          if (tw < 20) fi += 6;
          const fx = (fi % 6) * 192, fy = Math.floor(fi / 6) * 192;
          lctx.drawImage(facesImg, fx, fy, 192, 192, px - tw * 0.5, py - th * 0.5, tw, th);
        }

        // Persistent multi-layer paint-chip & metallic lead-splash marks on hit steel
        for (const m of tg.marks) {
          const mx = px + m.u * tw, my = py + m.v * th;
          const mr = Math.max(1.4, 0.055 * k);
          if (up) {
            lctx.fillStyle = "rgba(116,110,104,0.86)";
            lctx.beginPath(); lctx.arc(mx, my, mr * 1.85, 0, Math.PI * 2); lctx.fill();
            lctx.fillStyle = "rgba(212,218,224,0.92)";
            lctx.beginPath(); lctx.arc(mx, my, mr * 1.32, 0, Math.PI * 2); lctx.fill();
            lctx.fillStyle = "rgba(42,46,52,0.96)";
            lctx.beginPath(); lctx.arc(mx, my, mr * 0.68, 0, Math.PI * 2); lctx.fill();
          } else {
            lctx.fillStyle = "rgba(32,32,32,0.85)";
            lctx.beginPath(); lctx.arc(mx, my, mr, 0, Math.PI * 2); lctx.fill();
          }
        }

        // Impact ring flash + directional hot AR500 steel splash sparks
        if (tg.flash > 0) {
          const f = tg.flash / 0.14;
          lctx.strokeStyle = `rgba(255,246,195,${(f * 0.85).toFixed(2)})`;
          lctx.lineWidth = 1.6;
          lctx.beginPath();
          lctx.arc(px, py, Math.max(tw, th) * (0.7 + (1 - f) * 1.4), 0, Math.PI * 2);
          lctx.stroke();
          if (up && tg.kind !== "ipsc") {
            const spread = Math.max(tw, th) * (0.5 + (1 - f) * 2.1);
            lctx.lineWidth = 1.4;
            for (let s = 0; s < 9; s++) {
              const ang = s * 0.72 + tg.n * 1.3;
              const r0 = spread * (0.38 + (s % 3) * 0.14);
              const r1 = spread * (0.85 + (s % 2) * 0.28);
              lctx.strokeStyle = `rgba(255,${218 - (s % 3) * 26},105,${(f * 0.92).toFixed(2)})`;
              lctx.beginPath();
              lctx.moveTo(px + Math.cos(ang) * r0, py + Math.sin(ang) * r0);
              lctx.lineTo(px + Math.cos(ang) * r1, py + Math.sin(ang) * r1);
              lctx.stroke();
            }
          }
        }

        // Silhouette-matched aerial haze glaze on far targets (zero rectangular box around IPSC/popper)
        if (up && d > 380 && tw > 3) {
          const hf = Math.min(0.38, (d - 380) / 3400 + air.mist * 0.30);
          lctx.fillStyle = `rgba(${Math.round(air.haze[0]*255)},${Math.round(air.haze[1]*255)},${Math.round(air.haze[2]*255)},${(hf*0.54).toFixed(2)})`;
          if (tg.round) {
            lctx.beginPath(); lctx.arc(px, py + (tg.kind === "gong" ? th * 0.03 : 0), tw * (tg.kind === "gong" ? 0.42 : 0.45), 0, Math.PI * 2); lctx.fill();
          } else if (tg.kind === "ipsc") {
            lctx.fillRect(px - tw * 0.115, py - th * 0.475, tw * 0.23, th * 0.19);
            lctx.beginPath();
            lctx.moveTo(px - tw * 0.19, py - th * 0.285); lctx.lineTo(px + tw * 0.19, py - th * 0.285);
            lctx.lineTo(px + tw * 0.33, py - th * 0.14);  lctx.lineTo(px + tw * 0.33, py + th * 0.34);
            lctx.lineTo(px + tw * 0.20, py + th * 0.47);  lctx.lineTo(px - tw * 0.20, py + th * 0.47);
            lctx.lineTo(px - tw * 0.33, py + th * 0.34);  lctx.lineTo(px - tw * 0.33, py - th * 0.14);
            lctx.closePath(); lctx.fill();
          } else if (tg.kind === "popper") {
            lctx.beginPath(); lctx.arc(px, py - th * 0.32, tw * 0.145, 0, Math.PI * 2); lctx.fill();
            lctx.beginPath();
            lctx.moveTo(px - tw * 0.10, py - th * 0.28); lctx.lineTo(px + tw * 0.10, py - th * 0.28);
            lctx.lineTo(px + tw * 0.21, py + th * 0.47); lctx.lineTo(px - tw * 0.21, py + th * 0.47);
            lctx.closePath(); lctx.fill();
          } else {
            lctx.fillRect(px - tw * 0.44, py - th * 0.44, tw * 0.88, th * 0.88);
          }
        }

        // Crisp target badge (T1..T5) matching Open Range HUD
        const labelY = Math.max(18, py - th * 0.5 - 14);
        const tag = `T${tg.n}`;
        lctx.font = "bold 10px ui-monospace, monospace";
        const tagW = lctx.measureText(tag).width + 8;
        lctx.fillStyle = "rgba(18, 28, 30, 0.84)";
        roundRect(lctx, px - tagW * 0.5, labelY - 7, tagW, 13, 3, true, false);
        lctx.strokeStyle = "rgba(190, 212, 204, 0.55)";
        lctx.lineWidth = 0.8;
        roundRect(lctx, px - tagW * 0.5, labelY - 7, tagW, 13, 3, false, true);
        lctx.fillStyle = "#fff5d4";
        lctx.fillText(tag, px - tagW * 0.5 + 4, labelY + 3);
      }
    }

    // Flush all remaining foreground terrain bands down to band 1!
    if (nextBand >= 1) drawTerrainSlice(nextBand, 1);

    // 1E) Supersonic bullet trace swirls & billowing soil-tinted multi-puff impact plumes
    for (let i = state.traces.length - 1; i >= 0; i--) {
      const tr = state.traces[i];
      tr.t += dt;
      if (tr.t > tr.life) { state.traces.splice(i, 1); continue; }
      const p = tr.t / tr.life;
      const d = 120 + (tr.dist - 120) * p;
      const yArc = tr.ty + Math.sin(p * Math.PI) * 1.8;
      const [sx, sy] = proj(tr.tx * (d / tr.dist), yArc, tr.tz * (d / tr.dist));
      const rad = Math.max(3, (0.35 + p * 0.5) * (ppr / d));
      const a = Math.sin(p * Math.PI) * 0.55;
      lctx.strokeStyle = `rgba(255,255,244,${a.toFixed(2)})`;
      lctx.lineWidth = 1.5;
      lctx.beginPath(); lctx.arc(sx, sy, rad, 0, Math.PI * 2); lctx.stroke();
    }

    const drawSoftPuff = (cx, cy, rx, ry, r, g, b, alpha) => {
      if (alpha <= 0.004 || rx <= 0.5 || ry <= 0.5) return;
      lctx.save();
      lctx.translate(cx, cy);
      lctx.scale(1, ry / rx);
      const gr = lctx.createRadialGradient(0, 0, rx * 0.06, 0, 0, rx);
      gr.addColorStop(0.0, `rgba(${r},${g},${b},${alpha.toFixed(3)})`);
      gr.addColorStop(0.45, `rgba(${r},${g},${b},${(alpha * 0.48).toFixed(3)})`);
      gr.addColorStop(0.78, `rgba(${r},${g},${b},${(alpha * 0.12).toFixed(3)})`);
      gr.addColorStop(1.0, `rgba(${r},${g},${b},0)`);
      lctx.fillStyle = gr;
      lctx.beginPath();
      lctx.arc(0, 0, rx, 0, Math.PI * 2);
      lctx.fill();
      lctx.restore();
    };

    for (let i = state.dust.length - 1; i >= 0; i--) {
      const dp = state.dust[i];
      dp.t += dt;
      if (dp.t > dp.life) { state.dust.splice(i, 1); continue; }
      const p = dp.t / dp.life;
      const [sx, sy, d] = proj(dp.x, dp.y + p * 1.8, dp.z + state.wind * 0.22 * p);
      const rad = Math.max(4, (0.50 + p * 1.85) * (ppr / d));
      const a = (1 - p) * (1 - 0.25 * p) * 0.72;
      const bc = bermCols[state.venue] || bermCols.prairie;
      if (up) {
        drawSoftPuff(sx, sy + rad * 0.36, rad * 1.55, rad * 0.74,
          Math.round(bc[0] * 0.68), Math.round(bc[1] * 0.64), Math.round(bc[2] * 0.60), a * 0.58);
        drawSoftPuff(sx + rad * 0.30, sy + rad * 0.06, rad * 1.32, rad * 1.12,
          Math.min(255, Math.round(bc[0] * 1.25)), Math.min(255, Math.round(bc[1] * 1.20)), Math.min(255, Math.round(bc[2] * 1.15)), a * 0.78);
        drawSoftPuff(sx - rad * 0.20, sy - rad * 0.20, rad * 1.12, rad * 1.02,
          Math.min(255, Math.round(bc[0] * 1.58)), Math.min(255, Math.round(bc[1] * 1.54)), Math.min(255, Math.round(bc[2] * 1.48)), a * 0.90);
        drawSoftPuff(sx + rad * 0.06, sy - rad * (0.42 + p * 0.45), rad * 0.96, rad * 0.86,
          Math.min(255, Math.round(bc[0] * 1.65)), Math.min(255, Math.round(bc[1] * 1.60)), Math.min(255, Math.round(bc[2] * 1.54)), a * 0.58);
        if (p < 0.45 && rad > 3) {
          lctx.fillStyle = `rgba(${Math.round(bc[0]*0.55)},${Math.round(bc[1]*0.50)},${Math.round(bc[2]*0.45)},${((1 - p / 0.45) * 0.82).toFixed(2)})`;
          for (let c = -2; c <= 2; c++) {
            lctx.beginPath();
            lctx.arc(sx + c * rad * (0.36 + p * 0.9), sy - rad * (0.35 + (2.5 - Math.abs(c)) * 0.42 * (0.5 + p)), Math.max(1, rad * 0.12), 0, Math.PI * 2);
            lctx.fill();
          }
        }
      } else {
        lctx.fillStyle = `rgba(195,180,150,${a.toFixed(2)})`;
        lctx.beginPath(); lctx.arc(sx, sy, rad, 0, Math.PI * 2); lctx.fill();
      }
    }

    // 1F) Wind-driven Rain / Snow / Dust / Sunlit Pollen Motes
    const hash = (n) => { const s = Math.sin(n * 127.1 + 311.7) * 43758.5453; return s - Math.floor(s); };
    if (air.rain) {
      lctx.strokeStyle = "rgba(210,228,245,0.44)";
      lctx.lineWidth = 1;
      for (let i = 0; i < 65; i++) {
        const rx = ((hash(i + 2) * LENS + t * (state.wind * 18 + 30)) % LENS + LENS) % LENS;
        const ry = ((hash(i + 99) * LENS + t * 440) % LENS + LENS) % LENS;
        lctx.beginPath(); lctx.moveTo(rx, ry); lctx.lineTo(rx - state.wind * 0.8, ry - 14); lctx.stroke();
      }
    } else if (air.snow) {
      lctx.fillStyle = "rgba(245,250,255,0.74)";
      for (let i = 0; i < 60; i++) {
        const rx = ((hash(i + 5) * LENS + t * (state.wind * 9 + Math.sin(t + i) * 14)) % LENS + LENS) % LENS;
        const ry = ((hash(i + 77) * LENS + t * (45 + hash(i) * 35)) % LENS + LENS) % LENS;
        lctx.beginPath(); lctx.arc(rx, ry, 1.3 + hash(i) * 1.4, 0, Math.PI * 2); lctx.fill();
      }
    } else if (up && (air.dust || Math.abs(state.wind) >= 4)) {
      lctx.fillStyle = air.dust ? "rgba(235,204,158,0.42)" : "rgba(255,244,205,0.32)";
      for (let i = 0; i < 26; i++) {
        const rx = ((hash(i + 31) * LENS + t * state.wind * 13) % LENS + LENS) % LENS;
        const ry = ((hash(i + 61) * LENS + Math.sin(t * 2 + i) * 18) % LENS + LENS) % LENS;
        lctx.fillRect(rx, ry, air.dust ? 3.5 : 2, 1.5);
      }
    }

    // 1G) Post-shot feathered muzzle smoke wisps rising lazily across the bottom of the glass
    if (up && state.smoke > 0.01) {
      for (let i = 0; i < 5; i++) {
        const lift = (1 - state.smoke) * 115 + i * 16;
        const sx = lx + (i - 2) * 30 + state.wind * (1 - state.smoke) * 14 + Math.sin(t * 2.1 + i * 1.7) * 10;
        const sy = LENS - 10 - lift;
        const rad = 42 + (1 - state.smoke) * 58 + (i % 2) * 12;
        drawSoftPuff(sx, sy, rad * 1.18, rad * 0.92, 222, 228, 232, state.smoke * 0.22);
      }
    }

    // 1H) Composite through Single-Pass Optical Lens & Mirage Shader onto 640x480 screen!
    ctx.fillStyle = "#080f0f";
    ctx.fillRect(0, 0, W, H);

    const eyeX = up ? Math.max(-0.055, Math.min(0.055, Math.sin(t * 1.1) * 0.014 + state.recoilX * 0.08)) : 0;
    const eyeY = up ? Math.max(-0.055, Math.min(0.055, Math.cos(t * 0.9) * 0.014 - state.recoilY * 0.09)) : 0;

    if (ogl && oProg) {
      ogl.viewport(0, 0, LENS, LENS);
      ogl.clearColor(0, 0, 0, 0);
      ogl.clear(ogl.COLOR_BUFFER_BIT);
      ogl.useProgram(oProg);
      ogl.activeTexture(ogl.TEXTURE0);
      ogl.bindTexture(ogl.TEXTURE_2D, oTex);
      ogl.texImage2D(ogl.TEXTURE_2D, 0, ogl.RGBA, ogl.RGBA, ogl.UNSIGNED_BYTE, lensCanvas);
      ogl.uniform1i(oLocs.u_tex, 0);
      ogl.uniform1f(oLocs.u_time, t);
      ogl.uniform1f(oLocs.u_mirage, state.mirage * v.mirage * Math.min(1.3, state.mag / 14));
      ogl.uniform1f(oLocs.u_wind, state.wind / 10);
      ogl.uniform2f(oLocs.u_eye, eyeX, eyeY);
      ogl.uniform3f(oLocs.u_grade, air.grade[0], air.grade[1], air.grade[2]);
      ogl.uniform1f(oLocs.u_upgraded, up ? 1.0 : 0.0);
      ogl.drawArrays(ogl.TRIANGLE_STRIP, 0, 4);
      ctx.drawImage(opticsCanvas, CX - R_SCOPE, CY - R_SCOPE);
    } else {
      ctx.save();
      ctx.beginPath(); ctx.arc(CX, CY, R_SCOPE, 0, Math.PI * 2); ctx.clip();
      ctx.drawImage(lensCanvas, CX - R_SCOPE, CY - R_SCOPE);
      ctx.restore();
    }

    // 1I) Crisp native-res FFP Christmas-tree reticle (exact mil scale: ppr * 0.001)
    ctx.save();
    ctx.beginPath(); ctx.arc(CX, CY, R_SCOPE - 4, 0, Math.PI * 2); ctx.clip();
    const milPx = ppr * 0.001;
    ctx.strokeStyle = "rgba(14, 18, 18, 0.90)";
    ctx.lineWidth = 1.0;
    ctx.beginPath();
    ctx.moveTo(CX - R_SCOPE, CY); ctx.lineTo(CX + R_SCOPE, CY);
    ctx.moveTo(CX, CY - R_SCOPE); ctx.lineTo(CX, CY + R_SCOPE);
    ctx.stroke();

    ctx.lineWidth = 3.2;
    ctx.beginPath();
    ctx.moveTo(CX - R_SCOPE, CY); ctx.lineTo(CX - milPx * 8, CY);
    ctx.moveTo(CX + R_SCOPE, CY); ctx.lineTo(CX + milPx * 8, CY);
    ctx.moveTo(CX, CY + R_SCOPE); ctx.lineTo(CX, CY + milPx * 8);
    ctx.moveTo(CX, CY - R_SCOPE); ctx.lineTo(CX, CY - milPx * 6);
    ctx.stroke();

    ctx.lineWidth = 1.0;
    for (let m = 1; m <= 8; m++) {
      const d = m * milPx;
      const tick = m % 2 === 0 ? 5 : 3.2;
      ctx.beginPath();
      ctx.moveTo(CX - d, CY - tick); ctx.lineTo(CX - d, CY + tick);
      ctx.moveTo(CX + d, CY - tick); ctx.lineTo(CX + d, CY + tick);
      ctx.moveTo(CX - tick, CY + d); ctx.lineTo(CX + tick, CY + d);
      if (m <= 5) {
        ctx.moveTo(CX - 3.2, CY - d); ctx.lineTo(CX + 3.2, CY - d);
      }
      ctx.stroke();
      if (m <= 6) {
        for (let wx = 1; wx <= Math.min(m, 5); wx++) {
          ctx.fillStyle = "rgba(14, 18, 18, 0.85)";
          ctx.fillRect(CX - wx * milPx - 0.8, CY + d - 0.8, 1.6, 1.6);
          ctx.fillRect(CX + wx * milPx - 0.8, CY + d - 0.8, 1.6, 1.6);
        }
      }
    }

    if (up && air.illum) {
      ctx.fillStyle = "rgba(255, 64, 46, 0.34)";
      ctx.beginPath(); ctx.arc(CX, CY, 5.5, 0, Math.PI * 2); ctx.fill();
      ctx.fillStyle = "#ff3c28";
      ctx.beginPath(); ctx.arc(CX, CY, 1.8, 0, Math.PI * 2); ctx.fill();
    }
    ctx.restore();

    // 1J) Machined Anodized Scope Bezel + Live Rotating Elevation & Windage MIL Turrets!
    if (up) {
      ctx.save();
      // Subtle matte machined outer ring + top-left metallic sheen arc
      ctx.strokeStyle = "#262d31";
      ctx.lineWidth = 3.2;
      ctx.beginPath(); ctx.arc(CX, CY, R_SCOPE + 1.5, 0, Math.PI * 2); ctx.stroke();
      ctx.strokeStyle = "rgba(118, 134, 142, 0.50)";
      ctx.lineWidth = 1.2;
      ctx.beginPath(); ctx.arc(CX, CY, R_SCOPE + 3.4, -2.55, -0.58); ctx.stroke();

      // Top Elevation Turret Crown (knurled grooves visibly shift with state.elevMil!)
      const etW = 48, etH = 12, etX = CX - etW / 2, etY = CY - R_SCOPE - etH - 1;
      ctx.fillStyle = "#161b1e";
      roundRect(ctx, etX, etY, etW, etH, 2.5, true, false);
      ctx.strokeStyle = "#3f4a50"; ctx.lineWidth = 1;
      roundRect(ctx, etX, etY, etW, etH, 2.5, false, true);
      const elevShift = ((state.elevMil * 15) % 6 + 6) % 6;
      ctx.strokeStyle = "rgba(155, 170, 178, 0.72)";
      for (let gx = etX + 3 + elevShift; gx < etX + etW - 3; gx += 6) {
        ctx.beginPath(); ctx.moveTo(gx, etY + 2); ctx.lineTo(gx, etY + etH - 2); ctx.stroke();
      }
      // Center white zero-index triangle
      ctx.fillStyle = UI.gold;
      ctx.beginPath(); ctx.moveTo(CX, etY + etH + 2); ctx.lineTo(CX - 3, etY + etH - 2); ctx.lineTo(CX + 3, etY + etH - 2); ctx.fill();

      // Right Windage Turret Crown (knurled grooves visibly shift with state.windMil!)
      const wtW = 12, wtH = 44, wtX = CX + R_SCOPE + 1, wtY = CY - wtH / 2;
      ctx.fillStyle = "#161b1e";
      roundRect(ctx, wtX, wtY, wtW, wtH, 2.5, true, false);
      ctx.strokeStyle = "#3f4a50";
      roundRect(ctx, wtX, wtY, wtW, wtH, 2.5, false, true);
      const windShift = ((state.windMil * 15) % 6 + 6) % 6;
      ctx.strokeStyle = "rgba(155, 170, 178, 0.72)";
      for (let gy = wtY + 3 + windShift; gy < wtY + wtH - 3; gy += 6) {
        ctx.beginPath(); ctx.moveTo(wtX + 2, gy); ctx.lineTo(wtX + wtW - 2, gy); ctx.stroke();
      }
      ctx.fillStyle = UI.gold;
      ctx.beginPath(); ctx.moveTo(wtX - 2, CY); ctx.lineTo(wtX + 2, CY - 3); ctx.lineTo(wtX + 2, CY + 3); ctx.fill();
      ctx.restore();
    }

    // 1K) Cohesive Handheld HUD flanking the scope
    ctx.fillStyle = UI.muted; ctx.font = "bold 11px ui-monospace, monospace";
    ctx.fillText("ELEV", 14, 42);
    ctx.fillStyle = UI.ink; ctx.font = "bold 20px ui-monospace, monospace";
    const eSign = state.elevMil >= 0 ? "U" : "D";
    ctx.fillText(`${eSign} ${Math.abs(state.elevMil).toFixed(1)}`, 14, 64);

    ctx.fillStyle = UI.muted; ctx.font = "bold 11px ui-monospace, monospace";
    ctx.fillText("WIND", 14, 102);
    ctx.fillStyle = UI.ink; ctx.font = "bold 20px ui-monospace, monospace";
    const wDir = state.windMil >= 0 ? "L" : "R";
    ctx.fillText(`${wDir} ${Math.abs(state.windMil).toFixed(1)}`, 14, 124);

    ctx.fillStyle = UI.muted; ctx.font = "bold 11px ui-monospace, monospace";
    ctx.fillText("POWER", 14, 162);
    ctx.fillStyle = UI.gold; ctx.font = "bold 20px ui-monospace, monospace";
    ctx.fillText(`${state.mag}x`, 14, 184);

    // Closest lased target near crosshair
    let nearest = world.targets[0], bestAng = 9;
    for (const tg of world.targets) {
      const da = Math.abs(tg.bearing - yaw);
      if (da < bestAng) { bestAng = da; nearest = tg; }
    }
    const yd = Math.round(nearest.dist / M_PER_YD);
    ctx.fillStyle = UI.muted; ctx.font = "bold 11px ui-monospace, monospace";
    ctx.fillText("RANGE", 554, 42);
    ctx.fillStyle = UI.ink; ctx.font = "bold 20px ui-monospace, monospace";
    ctx.fillText(`${yd}`, 554, 64);
    ctx.fillStyle = UI.gold; ctx.font = "bold 11px ui-monospace, monospace";
    ctx.fillText(`on T${nearest.n}`, 554, 82);

    const hintEl = document.getElementById("readout-hint");
    if (hintEl) hintEl.textContent = `${state.mag}× · ${yd} yd (T${nearest.n})`;

    ctx.fillStyle = UI.gold; ctx.font = "bold 11px ui-monospace, monospace";
    ctx.fillText(v.name.toUpperCase(), 14, 456);
    ctx.fillStyle = UI.mint;
    ctx.fillText(up ? "FULL OVERHAUL" : "BEFORE (LEGACY)", 522, 456);

    // Bubble level
    ctx.fillStyle = "rgba(15, 38, 36, 0.80)";
    roundRect(ctx, CX - 48, 434, 96, 14, 7, true, false);
    ctx.strokeStyle = UI.line;
    roundRect(ctx, CX - 48, 434, 96, 14, 7, false, true);
    ctx.fillStyle = UI.mint;
    ctx.beginPath(); ctx.arc(CX + Math.sin(t * 0.9) * 3, 441, 4.5, 0, Math.PI * 2); ctx.fill();
  }

  // -------------------------------------------------------------------------
  // 2) SHADED 3D CYLINDRICAL RIFLE STUDIO (exact match to upgraded src/rifle_art.lua!)
  // -------------------------------------------------------------------------
  function drawCylinder(x0, x1, cy, r0, r1, dark, mid, spec, bounce) {
    const poly = (ya0, ya1, yb1, yb0, col) => {
      ctx.fillStyle = col;
      ctx.beginPath();
      ctx.moveTo(x0, ya0); ctx.lineTo(x1, ya1);
      ctx.lineTo(x1, yb1); ctx.lineTo(x0, yb0);
      ctx.closePath(); ctx.fill();
    };
    poly(cy - r0 - 0.9, cy - r1 - 0.9, cy + r1 + 0.9, cy + r0 + 0.9, "#0c1113");
    poly(cy - r0, cy - r1, cy + r1, cy + r0, mid);
    poly(cy + r0 * 0.12, cy + r1 * 0.12, cy + r1, cy + r0, dark);
    poly(cy + r0 * 0.72, cy + r1 * 0.72, cy + r1 * 0.94, cy + r0 * 0.94, bounce);
    poly(cy - r0 * 0.66, cy - r1 * 0.66, cy - r1 * 0.24, cy - r0 * 0.24, spec);
    ctx.strokeStyle = "rgba(255,255,255,0.45)";
    ctx.beginPath(); ctx.moveTo(x0, cy - r0 * 0.48); ctx.lineTo(x1, cy - r1 * 0.48); ctx.stroke();
  }

  function drawRifleArt(r, x, y, w, h) {
    // Real oiled-walnut & matte charcoal gunsmith workbench mat (src/art/workbench.png)
    const wb = imgs.workbench;
    if (wb && wb.complete && wb.naturalWidth) {
      ctx.save();
      ctx.beginPath(); ctx.roundRect(x, y, w, h, 6); ctx.clip();
      ctx.drawImage(wb, x, y, w, h);
      ctx.fillStyle = "rgba(8, 12, 14, 0.22)";
      ctx.fillRect(x, y, w, h);
      ctx.restore();
      ctx.strokeStyle = UI.line;
      roundRect(ctx, x + 0.5, y + 0.5, w - 1, h - 1, 6, false, true);
    } else {
      ctx.fillStyle = "#0d1a1b";
      roundRect(ctx, x, y, w, h, 6, true, false);
      ctx.strokeStyle = UI.line;
      roundRect(ctx, x + 0.5, y + 0.5, w - 1, h - 1, 6, false, true);
    }

    const blen = BARREL_LEN[r.barrel] || 24;
    const heavy = r.barrel === "hv26" || r.barrel === "hv30" || r.dia >= 0.45;
    const stainless = r.barrel === "m24" || r.barrel === "hv26" || r.barrel === "hv30";
    const carbon = r.barrel === "cf24";
    const bigBore = (r.dia || 0.308) >= 0.45;
    const rimfire = (r.dia || 0.308) <= 0.23 && (r.mass || 140) <= 60;
    const bipod = (r.stock === "chas" || heavy || bigBore) && !rimfire && r.stock !== "light" && r.stock !== "hunt";
    const mm = OPTIC_MAX[r.optic] || 25;

    const sc = Math.min((w - 28) / 248, (h - 20) / 72);
    const bx = x + w * 0.45;
    const by = y + h * 0.58;

    // Soft two-layer shadow
    ctx.fillStyle = "rgba(0,0,0,0.24)";
    ctx.beginPath(); ctx.ellipse(x + w * 0.5, y + h - 13, w * 0.42, 6, 0, 0, Math.PI * 2); ctx.fill();
    ctx.fillStyle = "rgba(0,0,0,0.36)";
    ctx.beginPath(); ctx.ellipse(x + w * 0.5, y + h - 13, w * 0.33, 3, 0, 0, Math.PI * 2); ctx.fill();

    // 1) Bipod with coil spring & lit front leg
    if (bipod) {
      const px = bx + 44 * sc, py = by + 7 * sc;
      ctx.fillStyle = "#24292b";
      ctx.fillRect(px - 4.5 * sc, py, 9 * sc, 4.5 * sc);
      ctx.strokeStyle = "#1d2224";
      ctx.lineWidth = Math.max(2, 2.2 * sc);
      ctx.beginPath(); ctx.moveTo(px + 2 * sc, py + 3 * sc); ctx.lineTo(px + 18.5 * sc, py + 15.5 * sc); ctx.stroke();
      ctx.strokeStyle = "#3e484c";
      ctx.beginPath(); ctx.moveTo(px - sc, py + 3 * sc); ctx.lineTo(px + 14.5 * sc, py + 17.5 * sc); ctx.stroke();
      ctx.lineWidth = 1;
      ctx.strokeStyle = "#7a868a";
      ctx.beginPath(); ctx.moveTo(px - 1.5 * sc, py + 2.5 * sc); ctx.lineTo(px + 11 * sc, py + 13.5 * sc); ctx.stroke();
      ctx.strokeStyle = "#626d70";
      ctx.beginPath(); ctx.moveTo(px - 3 * sc, py + 3.5 * sc); ctx.lineTo(px + 5 * sc, py + 10.5 * sc); ctx.stroke();
      ctx.fillStyle = "#141618";
      ctx.beginPath();
      ctx.arc(px + 14.8 * sc, py + 17.8 * sc, 2.4 * sc, 0, Math.PI * 2);
      ctx.arc(px + 18.8 * sc, py + 15.8 * sc, 2.1 * sc, 0, Math.PI * 2);
      ctx.fill();
    }

    // 2) 3D Cylindrical Barrel
    const blenPx = (58 + (blen - 20) * 4.4) * sc;
    const bthick = (bigBore ? 7.4 : (heavy ? 5.8 : (rimfire ? 3.6 : 4.5))) * sc;
    const btipT = (heavy || bigBore) ? bthick * 0.86 : bthick * 0.68;
    const bx0 = bx + 2 * sc, bx1 = bx0 + blenPx, bcy = by - 5.5 * sc;

    if (stainless) {
      drawCylinder(bx0, bx1, bcy, bthick * 0.5, btipT * 0.5, "#667078", "#adb8bf", "#e8eff2", "#848f96");
    } else if (carbon) {
      drawCylinder(bx0, bx1, bcy, bthick * 0.5, btipT * 0.5, "#1a1f21", "#33383d", "#6b757d", "#292e33");
      ctx.strokeStyle = "rgba(95,105,112,0.7)";
      for (let cx = bx0 + 6 * sc; cx < bx1 - 6 * sc; cx += 4.5 * sc) {
        ctx.beginPath(); ctx.moveTo(cx, bcy - bthick * 0.36); ctx.lineTo(cx + 2.8 * sc, bcy + bthick * 0.36); ctx.stroke();
      }
      drawCylinder(bx1 - 5 * sc, bx1, bcy, btipT * 0.52, btipT * 0.52, "#6b757d", "#b8c2c7", "#ebf0f5", "#8c969c");
    } else {
      drawCylinder(bx0, bx1, bcy, bthick * 0.5, btipT * 0.5, "#212930", "#404a54", "#808f9e", "#333d45");
    }
    // Recoil lug collar
    ctx.fillStyle = "#485259";
    ctx.fillRect(bx0, bcy - bthick * 0.62, 2.6 * sc, bthick * 1.24);
    if ((r.wear || 0) > 0.40) {
      const wa = Math.min(0.45, (r.wear - 0.40) * 0.58);
      ctx.fillStyle = `rgba(194,122,56,${wa.toFixed(2)})`;
      ctx.fillRect(bx0 + 2.6 * sc, bcy - bthick * 0.44, 18 * sc, bthick * 0.88);
    }

    // 3) Muzzle Device
    if (r.muzzle === "brake") {
      const ml = (bigBore ? 19 : 13.5) * sc, mh = bigBore ? 11 * sc : btipT + 2.8 * sc;
      drawCylinder(bx1, bx1 + ml, bcy, mh * 0.5, mh * 0.5, "#1c2126", "#384047", "#75808a", "#2e3338");
      ctx.fillStyle = "#525c64";
      ctx.fillRect(bx1, bcy - mh * 0.46, 2.2 * sc, mh * 0.92);
      for (let k = 0; k < 3; k++) {
        const vx = bx1 + 3.2 * sc + k * (ml - 4.8 * sc) / 3;
        ctx.fillStyle = "#0a0f12";
        ctx.fillRect(vx, bcy - mh * 0.32, 2.3 * sc, mh * 0.64);
        ctx.strokeStyle = "rgba(110,120,130,0.65)";
        ctx.beginPath(); ctx.moveTo(vx + 2.3 * sc, bcy - mh * 0.28); ctx.lineTo(vx + 2.3 * sc, bcy + mh * 0.28); ctx.stroke();
      }
    } else if (r.muzzle === "supp") {
      const sl = 27 * sc, sh = Math.max(btipT + 4.4 * sc, 8.8 * sc);
      drawCylinder(bx1 - 2 * sc, bx1 - 2 * sc + sl, bcy, sh * 0.5, sh * 0.5, "#1a1f21", "#333b40", "#66737a", "#292e33");
      ctx.strokeStyle = "rgba(18,22,25,0.85)";
      for (let k = 1; k <= 4; k++) {
        const rx = bx1 + k * (sl * 0.19);
        ctx.beginPath(); ctx.moveTo(rx, bcy - sh * 0.48); ctx.lineTo(rx, bcy + sh * 0.48); ctx.stroke();
      }
    } else if (r.muzzle === "flash") {
      const fl = 9.5 * sc, fh = btipT + 1.8 * sc;
      drawCylinder(bx1, bx1 + fl, bcy, fh * 0.5, fh * 0.5, "#1c2126", "#384047", "#707a85", "#2e3338");
      ctx.fillStyle = "#0a0f12";
      ctx.fillRect(bx1 + 2.5 * sc, bcy - fh * 0.24, fl - 4.5 * sc, fh * 0.48);
    }

    // 4) Sculpted Shaded Stock
    if (r.stock === "chas") {
      ctx.fillStyle = "#141719";
      roundRect(ctx, bx - 105 * sc, by - 4.5 * sc, 6 * sc, 26 * sc, 2, true, false);
      ctx.fillStyle = "#3d4a47";
      ctx.fillRect(bx - 99 * sc, by - 2.5 * sc, 45 * sc, 6 * sc);
      ctx.fillRect(bx - 78 * sc, by + 2.5 * sc, 5.5 * sc, 15 * sc);
      ctx.beginPath();
      ctx.moveTo(bx - 99 * sc, by + 16 * sc); ctx.lineTo(bx - 56 * sc, by + 10 * sc);
      ctx.lineTo(bx - 56 * sc, by + 15.5 * sc); ctx.lineTo(bx - 99 * sc, by + 20.5 * sc);
      ctx.fill();
      ctx.strokeStyle = "#6b7d78";
      ctx.beginPath(); ctx.moveTo(bx - 98 * sc, by - 2 * sc); ctx.lineTo(bx - 55 * sc, by - 2 * sc); ctx.stroke();
      ctx.fillStyle = "#292e30";
      ctx.beginPath(); ctx.arc(bx - 75.5 * sc, by + 9.5 * sc, 3.2 * sc, 0, Math.PI * 2); ctx.fill();
      ctx.strokeStyle = "#6b757a"; ctx.stroke();
      // Cheek riser + guide posts
      ctx.fillStyle = "#7a858a";
      ctx.fillRect(bx - 84 * sc, by - 5 * sc, 2 * sc, 4 * sc);
      ctx.fillRect(bx - 72 * sc, by - 5 * sc, 2 * sc, 4 * sc);
      ctx.fillStyle = "#24292b";
      roundRect(ctx, bx - 91 * sc, by - 10 * sc, 26 * sc, 6.5 * sc, 2.5, true, false);
      ctx.strokeStyle = "#525c5e";
      ctx.beginPath(); ctx.moveTo(bx - 89 * sc, by - 9 * sc); ctx.lineTo(bx - 67 * sc, by - 9 * sc); ctx.stroke();
      // Main chassis block + bevels
      ctx.fillStyle = "#0f1414"; roundRect(ctx, bx - 57 * sc, by - 4 * sc, 60 * sc, 14 * sc, 2, true, false);
      ctx.fillStyle = "#3d4a47"; roundRect(ctx, bx - 56 * sc, by - 3 * sc, 58 * sc, 12 * sc, 2, true, false);
      ctx.fillStyle = "#6b7d78"; ctx.fillRect(bx - 55 * sc, by - 2.6 * sc, 56 * sc, 2.2 * sc);
      ctx.fillStyle = "#212929"; ctx.fillRect(bx - 55 * sc, by + 6.2 * sc, 56 * sc, 2.6 * sc);
      // Tactical vertical grip
      ctx.fillStyle = "#1f2426";
      ctx.beginPath();
      ctx.moveTo(bx - 52 * sc, by + 8 * sc); ctx.lineTo(bx - 41.5 * sc, by + 8 * sc);
      ctx.lineTo(bx - 45.5 * sc, by + 27 * sc); ctx.lineTo(bx - 56.5 * sc, by + 24.5 * sc);
      ctx.fill();
      // M-LOK handguard
      const flen = (bigBore ? 66 : 58) * sc;
      ctx.fillStyle = "#0f1414"; ctx.fillRect(bx + sc, by - 3 * sc, flen + 1.5 * sc, 12 * sc);
      ctx.fillStyle = "#3d4a47"; ctx.fillRect(bx + 2 * sc, by - 2 * sc, flen, 10 * sc);
      ctx.fillStyle = "#6b7d78"; ctx.fillRect(bx + 2 * sc, by - 1.8 * sc, flen, 2 * sc);
      ctx.fillStyle = "#212929"; ctx.fillRect(bx + 2 * sc, by + 5.8 * sc, flen, 2.2 * sc);
      for (let k = 0; k < 4; k++) {
        const mx = bx + (8 + k * 13) * sc;
        ctx.fillStyle = "#0f1416"; roundRect(ctx, mx, by + 1.2 * sc, 8.5 * sc, 3 * sc, 1, true, false);
      }
      // AICS steel box magazine
      const mw = (bigBore ? 19 : 14.5) * sc, mh = (bigBore ? 16.5 : 14.5) * sc;
      ctx.fillStyle = "#1c2124";
      ctx.beginPath();
      ctx.moveTo(bx - 21 * sc, by + 9 * sc); ctx.lineTo(bx - 21 * sc + mw, by + 9 * sc);
      ctx.lineTo(bx - 19 * sc + mw, by + 9 * sc + mh); ctx.lineTo(bx - 20 * sc, by + 8.5 * sc + mh);
      ctx.fill();
      ctx.strokeStyle = "#485257";
      ctx.beginPath();
      ctx.moveTo(bx - 18.5 * sc, by + 11 * sc); ctx.lineTo(bx - 17.8 * sc, by + 7 * sc + mh);
      ctx.moveTo(bx - 14.5 * sc, by + 11 * sc); ctx.lineTo(bx - 13.8 * sc, by + 7 * sc + mh);
      ctx.stroke();
      ctx.fillStyle = "#2e3638";
      ctx.fillRect(bx - 20.8 * sc, by + 7.5 * sc + mh, mw + 2.4 * sc, 2.5 * sc);
    } else if (r.stock === "bench") {
      ctx.fillStyle = "#171a1c"; ctx.fillRect(bx - 103 * sc, by - 4.5 * sc, 5 * sc, 25 * sc);
      ctx.fillStyle = "#24292e";
      ctx.beginPath();
      ctx.moveTo(bx - 99 * sc, by - 6 * sc); ctx.lineTo(bx - 64 * sc, by - 6 * sc);
      ctx.lineTo(bx - 52 * sc, by - 2.8 * sc); ctx.lineTo(bx + 55 * sc, by - 1.8 * sc);
      ctx.lineTo(bx + 55 * sc, by + 12 * sc); ctx.lineTo(bx - 22 * sc, by + 12 * sc);
      ctx.lineTo(bx - 36 * sc, by + 24 * sc); ctx.lineTo(bx - 49 * sc, by + 23 * sc);
      ctx.lineTo(bx - 49 * sc, by + 13 * sc); ctx.lineTo(bx - 99 * sc, by + 20 * sc);
      ctx.closePath(); ctx.fill();
      ctx.fillStyle = "#576169";
      ctx.beginPath();
      ctx.moveTo(bx - 98 * sc, by - 5 * sc); ctx.lineTo(bx - 64 * sc, by - 5 * sc);
      ctx.lineTo(bx - 52 * sc, by - 2 * sc); ctx.lineTo(bx + 54 * sc, by - 1 * sc);
      ctx.lineTo(bx + 54 * sc, by + 11 * sc); ctx.lineTo(bx - 22 * sc, by + 11 * sc);
      ctx.lineTo(bx - 36 * sc, by + 23 * sc); ctx.lineTo(bx - 48 * sc, by + 22 * sc);
      ctx.lineTo(bx - 48 * sc, by + 12 * sc); ctx.lineTo(bx - 98 * sc, by + 19 * sc);
      ctx.closePath(); ctx.fill();
      ctx.fillStyle = "rgba(145,155,163,0.65)";
      ctx.beginPath();
      ctx.moveTo(bx - 97 * sc, by - 4.8 * sc); ctx.lineTo(bx - 64 * sc, by - 4.8 * sc);
      ctx.lineTo(bx - 52 * sc, by - 1.8 * sc); ctx.lineTo(bx + 53 * sc, by - 0.8 * sc);
      ctx.lineTo(bx + 53 * sc, by + 1.4 * sc); ctx.lineTo(bx - 97 * sc, by - 1.2 * sc);
      ctx.closePath(); ctx.fill();
      ctx.strokeStyle = "rgba(50,58,66,0.72)";
      ctx.beginPath();
      ctx.moveTo(bx - 95 * sc, by + 2 * sc); ctx.lineTo(bx + 52 * sc, by + 2 * sc);
      ctx.moveTo(bx - 95 * sc, by + 6.5 * sc); ctx.lineTo(bx + 52 * sc, by + 6.5 * sc);
      ctx.stroke();
    } else {
      const base = r.stock === "hunt" ? "#75401f" : (r.stock === "light" ? "#30363b" : "#424f3d");
      const hi   = r.stock === "hunt" ? "#b36b36" : (r.stock === "light" ? "#667078" : "#708066");
      const shd  = r.stock === "hunt" ? "#42210f" : (r.stock === "light" ? "#1a1c1f" : "#242b21");
      const flen = (r.stock === "light" ? 45 : 52) * sc;
      ctx.fillStyle = "#19191c"; ctx.fillRect(bx - 103 * sc, by - 2.5 * sc, 5 * sc, 21.5 * sc);
      if (r.stock === "hunt") {
        ctx.strokeStyle = "rgba(224,214,184,0.85)";
        ctx.beginPath(); ctx.moveTo(bx - 98 * sc, by - 2 * sc); ctx.lineTo(bx - 98 * sc, by + 18 * sc); ctx.stroke();
      }
      ctx.fillStyle = base;
      ctx.beginPath();
      ctx.moveTo(bx - 98 * sc, by - 2 * sc); ctx.lineTo(bx - 64 * sc, by - 4.2 * sc);
      ctx.lineTo(bx - 52 * sc, by + sc); ctx.lineTo(bx - 42 * sc, by - sc);
      ctx.lineTo(bx + flen, by); ctx.lineTo(bx + flen - 3 * sc, by + 8.2 * sc);
      ctx.lineTo(bx - 20 * sc, by + 9.2 * sc); ctx.lineTo(bx - 34 * sc, by + 11.2 * sc);
      ctx.lineTo(bx - 44 * sc, by + 21.2 * sc); ctx.lineTo(bx - 52 * sc, by + 19.2 * sc);
      ctx.lineTo(bx - 56 * sc, by + 10.2 * sc); ctx.lineTo(bx - 98 * sc, by + 18 * sc);
      ctx.closePath(); ctx.fill();
      ctx.fillStyle = hi;
      ctx.beginPath();
      ctx.moveTo(bx - 96 * sc, by - 1.8 * sc); ctx.lineTo(bx - 64 * sc, by - 3.9 * sc);
      ctx.lineTo(bx - 54 * sc, by + 0.5 * sc); ctx.lineTo(bx - 64 * sc, by - 0.8 * sc);
      ctx.lineTo(bx - 96 * sc, by + 1.2 * sc); ctx.closePath(); ctx.fill();
      ctx.fillStyle = shd;
      ctx.beginPath();
      ctx.moveTo(bx - 97 * sc, by + 13.5 * sc); ctx.lineTo(bx - 56 * sc, by + 7.8 * sc);
      ctx.lineTo(bx - 56 * sc, by + 10 * sc); ctx.lineTo(bx - 97 * sc, by + 17.8 * sc);
      ctx.closePath(); ctx.fill();
    }

    // 5) Receiver, Fluted Stainless Bolt & Oversized Knob
    const rx0 = bx - 36 * sc, rw = 40 * sc, rh = (bigBore ? 10.8 : 8.8) * sc;
    if (r.action === "bnc") drawCylinder(rx0, rx0 + rw, bcy, rh * 0.52, rh * 0.52, "#6b757d", "#b3bdc4", "#f0f5fa", "#8a949c");
    else if (r.action === "cus") drawCylinder(rx0, rx0 + rw, bcy, rh * 0.52, rh * 0.52, "#1a1f24", "#363d45", "#75858f", "#293036");
    else drawCylinder(rx0, rx0 + rw, bcy, rh * 0.52, rh * 0.52, "#24292e", "#454d54", "#7a858f", "#363d42");

    ctx.fillStyle = "#0d1214";
    roundRect(ctx, rx0 + 13.5 * sc, bcy - rh * 0.30, 17 * sc, rh * 0.54, 1.5, true, false);
    drawCylinder(rx0 + 14.5 * sc, rx0 + 29.5 * sc, bcy - rh * 0.03, rh * 0.18, rh * 0.18, "#7a858c", "#c7d1d9", "#f5faff", "#99a3ab");
    if (r.action === "cus" || r.action === "bnc") {
      ctx.strokeStyle = "rgba(68,78,86,0.85)";
      for (let fx = 16; fx <= 27; fx += 3.2) {
        ctx.beginPath(); ctx.moveTo(rx0 + fx * sc, bcy - rh * 0.16); ctx.lineTo(rx0 + (fx + 2) * sc, bcy + rh * 0.12); ctx.stroke();
      }
    }
    ctx.strokeStyle = "#9ea8b2"; ctx.lineWidth = Math.max(1.5, 2 * sc);
    ctx.beginPath(); ctx.moveTo(rx0 + 9.5 * sc, bcy + 0.5 * sc); ctx.lineTo(rx0 + 5.5 * sc, bcy + 7.2 * sc); ctx.stroke();
    ctx.lineWidth = 1;
    const kr = (r.action === "cus" || r.action === "bnc") ? 2.9 * sc : 2.2 * sc;
    ctx.fillStyle = "#1c2124"; ctx.beginPath(); ctx.arc(rx0 + 5.2 * sc, bcy + 7.8 * sc, kr, 0, Math.PI * 2); ctx.fill();
    ctx.fillStyle = "#6b757d"; ctx.beginPath(); ctx.arc(rx0 + 4.5 * sc, bcy + 7.1 * sc, kr * 0.42, 0, Math.PI * 2); ctx.fill();

    // 6) Picatinny Rail with teeth, Tactical Rings, Knurled Turrets & Shaded 3D Scope
    const railY = bcy - rh * 0.54 - 2.4 * sc;
    ctx.fillStyle = "#24292e"; ctx.fillRect(rx0 + sc, railY, rw - 2 * sc, 2.6 * sc);
    ctx.fillStyle = "#5c666e";
    for (let px = rx0 + 2 * sc; px < rx0 + rw - 3 * sc; px += 3.6 * sc) {
      ctx.fillRect(px, railY - 0.8 * sc, 2 * sc, sc);
    }

    const sightLift = (4.8 + (r.sight - 1.3) * 5.2) * sc;
    const sy = railY - sightLift;
    const lpvo = mm <= 7, longScope = mm >= 30;
    const tubeR = (mm >= 18 ? 3.2 : 2.5) * sc;
    const objR = (lpvo ? 3.5 : (mm <= 10 ? 4.9 : (mm <= 20 ? 6.0 : (longScope ? 7.4 : 6.6)))) * sc;
    const ocR = (lpvo ? 4.0 : 4.8) * sc;
    const sxRear = rx0 - (longScope ? 14 : 10) * sc;
    const sxFront = rx0 + (lpvo ? 42 : (mm <= 10 ? 46 : (mm <= 20 ? 54 : (longScope ? 69 : 60)))) * sc;
    const taperX = sxFront - (longScope ? 25 : 16.5) * sc;
    const bellX = sxFront - (longScope ? 16.5 : 10.5) * sc;

    drawCylinder(sxRear, sxRear + 14.5 * sc, sy, ocR, ocR * 0.96, "#14191c", "#293036", "#616e75", "#21262b");
    ctx.fillStyle = "#3d474f"; ctx.fillRect(sxRear + 12.5 * sc, sy - ocR * 1.06, 3.2 * sc, ocR * 2.12);
    if (mm >= 18 || lpvo) {
      ctx.fillStyle = "#525c64"; ctx.fillRect(sxRear + 13.4 * sc, sy - ocR * 1.48, 1.5 * sc, ocR * 0.48);
    }
    drawCylinder(sxRear + 15.5 * sc, taperX, sy, tubeR, tubeR, "#14191c", "#293036", "#616e75", "#21262b");
    drawCylinder(taperX, bellX, sy, tubeR, objR, "#14191c", "#293036", "#616e75", "#21262b");
    drawCylinder(bellX, sxFront, sy, objR, objR, "#14191c", "#293036", "#616e75", "#21262b");

    const r1 = rx0 + 6 * sc, r2 = rx0 + 28 * sc;
    for (const rx of [r1, r2]) {
      ctx.fillStyle = "#1c2126"; roundRect(ctx, rx, sy - tubeR - 1.5 * sc, 4.8 * sc, (railY - sy) + tubeR + 1.8 * sc, 1, true, false);
      ctx.fillStyle = "#57646b"; ctx.fillRect(rx + 0.6 * sc, sy - tubeR - 1.2 * sc, 3.6 * sc, 1.4 * sc);
      ctx.fillStyle = "#8f99a1"; ctx.beginPath(); ctx.arc(rx + 2.4 * sc, railY - 1.8 * sc, 1.1 * sc, 0, Math.PI * 2); ctx.fill();
    }

    const tx = (r1 + r2) * 0.5 + 1.5 * sc, th = (mm >= 18 ? 5.2 : 3.0) * sc;
    ctx.fillStyle = "#24292e"; roundRect(ctx, tx - 3.8 * sc, sy - tubeR - th, 7.6 * sc, th + 1.2 * sc, 1, true, false);
    ctx.fillStyle = "#616e75"; ctx.fillRect(tx - 3.2 * sc, sy - tubeR - th, 6.4 * sc, 1.6 * sc);
    if (mm >= 18) {
      ctx.strokeStyle = "rgba(224,230,224,0.8)";
      for (let k = -2; k <= 2; k++) {
        ctx.beginPath(); ctx.moveTo(tx + k * 1.4 * sc, sy - tubeR - sc); ctx.lineTo(tx + k * 1.4 * sc, sy - tubeR - 2.3 * sc); ctx.stroke();
      }
    }
    const pr = (longScope ? 3.6 : 2.6) * sc;
    ctx.fillStyle = "#1f2429"; ctx.beginPath(); ctx.arc(tx, sy, pr + 0.6 * sc, 0, Math.PI * 2); ctx.fill();
    ctx.fillStyle = "#424d54"; ctx.beginPath(); ctx.arc(tx, sy, pr, 0, Math.PI * 2); ctx.fill();
    ctx.strokeStyle = "#7a878f"; ctx.beginPath(); ctx.arc(tx, sy, pr * 0.62, 0, Math.PI * 2); ctx.stroke();

    ctx.fillStyle = "rgba(72, 210, 188, 0.90)";
    ctx.fillRect(sxFront - 1.6 * sc, sy - objR * 0.84, 1.6 * sc, objR * 1.68);
    ctx.fillStyle = "rgba(205, 250, 242, 0.65)";
    ctx.fillRect(sxFront - 1.6 * sc, sy - objR * 0.65, 1.2 * sc, objR * 0.38);
    ctx.fillStyle = "rgba(108, 214, 245, 0.78)";
    ctx.fillRect(sxRear, sy - ocR * 0.78, 1.4 * sc, ocR * 1.56);
  }

  function renderRifleStudio() {
    const r = state.rifle;
    ctx.fillStyle = UI.bg; ctx.fillRect(0, 0, W, H);
    ctx.fillStyle = UI.panel; roundRect(ctx, 20, 20, 600, 440, 8, true, false);
    ctx.strokeStyle = UI.line; roundRect(ctx, 20.5, 20.5, 599, 439, 8, false, true);

    ctx.fillStyle = UI.gold; ctx.font = "bold 24px ui-sans-serif, system-ui, sans-serif";
    ctx.fillText(r.name, 40, 56);
    ctx.fillStyle = UI.muted; ctx.font = "14px ui-sans-serif, system-ui, sans-serif";
    ctx.fillText(`${r.bullet}  ·  BC ${r.bc}  ·  ${r.mv} fps`, 40, 78);

    drawRifleArt(r, 40, 96, 560, 178);

    const specs = [
      ["STOCK", document.querySelector(`#sel-stock option[value="${r.stock}"]`)?.textContent || r.stock],
      ["BARREL", document.querySelector(`#sel-barrel option[value="${r.barrel}"]`)?.textContent || r.barrel],
      ["MUZZLE", document.querySelector(`#sel-muzzle option[value="${r.muzzle}"]`)?.textContent || r.muzzle],
      ["OPTIC", document.querySelector(`#sel-optic option[value="${r.optic}"]`)?.textContent || r.optic],
      ["SIGHT HEIGHT", `${r.sight.toFixed(2)} in over bore`],
      ["BARREL WEAR", `${Math.round((r.wear || 0) * 100)}% throat wear`],
    ];
    specs.forEach(([k, val], i) => {
      const col = i % 2, row = Math.floor(i / 2);
      const sx = 40 + col * 288, sy = 294 + row * 48;
      ctx.fillStyle = "rgba(15, 38, 36, 0.72)";
      roundRect(ctx, sx, sy, 272, 40, 5, true, false);
      ctx.strokeStyle = UI.line;
      roundRect(ctx, sx + 0.5, sy + 0.5, 271, 39, 5, false, true);
      ctx.fillStyle = UI.muted; ctx.font = "bold 10px ui-monospace, monospace";
      ctx.fillText(k, sx + 10, sy + 15);
      ctx.fillStyle = UI.ink; ctx.font = "bold 13px ui-sans-serif, system-ui, sans-serif";
      ctx.fillText(val, sx + 10, sy + 32);
    });
  }

  // -------------------------------------------------------------------------
  // 3) 100 YD LOAD BENCH
  // -------------------------------------------------------------------------
  function renderBenchFrame(dt) {
    if (state.benchFiring > 0) {
      state.benchTimer -= dt;
      if (state.benchTimer <= 0) {
        state.benchFiring--;
        state.benchTimer = 0.28;
        const g = () => (Math.random() + Math.random() + Math.random() - 1.5) * 0.9;
        const spread = state.benchMOA * 0.52;
        state.benchShots.push({ x: g() * spread, y: g() * spread, v: Math.round(2710 + g() * 8) });
      }
    }

    ctx.fillStyle = UI.bg; ctx.fillRect(0, 0, W, H);
    ctx.fillStyle = UI.gold; ctx.font = "bold 22px ui-sans-serif, system-ui, sans-serif";
    ctx.fillText("Bench", 20, 28);
    ctx.fillStyle = UI.ink; ctx.font = "14px ui-sans-serif, system-ui, sans-serif";
    ctx.fillText("6.5 Creedmoor · 100 yd", 96, 27);

    const x = 20, y = 52, w = 304, h = 304, ppi = 48;
    ctx.fillStyle = "rgba(8,18,18,0.6)"; roundRect(ctx, x + 3, y + 3, w, h, 3, true, false);
    ctx.fillStyle = "#e6dcc2"; roundRect(ctx, x, y, w, h, 3, true, false);
    ctx.fillStyle = "rgba(205,194,168,0.45)";
    for (let gy = y + 6; gy < y + h - 4; gy += 14) ctx.fillRect(x + 2, gy, w - 4, 2);

    const cx = x + w / 2, cy = y + h / 2;
    ctx.fillStyle = "rgba(155,148,128,0.32)";
    for (let i = -12; i <= 12; i++) {
      if (i % 2 !== 0) {
        const gx = cx + i * ppi * 0.5, gy = cy + i * ppi * 0.5;
        if (gx > x + 2 && gx < x + w - 2) ctx.fillRect(gx, y + 2, 1, h - 4);
        if (gy > y + 2 && gy < y + h - 2) ctx.fillRect(x + 2, gy, w - 4, 1);
      }
    }
    ctx.fillStyle = "rgba(138,130,112,0.68)";
    for (let i = -6; i <= 6; i++) {
      const gx = cx + i * ppi, gy = cy + i * ppi;
      if (gx > x + 1 && gx < x + w - 1) ctx.fillRect(gx, y + 1, 1, h - 2);
      if (gy > y + 1 && gy < y + h - 1) ctx.fillRect(x + 1, gy, w - 2, 1);
    }
    ctx.strokeStyle = "rgba(130,120,100,0.65)";
    ctx.beginPath(); ctx.arc(cx, cy, ppi * 0.52, 0, Math.PI * 2); ctx.stroke();
    ctx.beginPath(); ctx.arc(cx, cy, ppi * 1.04, 0, Math.PI * 2); ctx.stroke();

    ctx.fillStyle = "#d13824";
    ctx.beginPath();
    ctx.moveTo(cx, cy - 10); ctx.lineTo(cx + 10, cy); ctx.lineTo(cx, cy + 10); ctx.lineTo(cx - 10, cy);
    ctx.closePath(); ctx.fill();
    ctx.fillStyle = "#e6dcc2";
    ctx.beginPath(); ctx.arc(cx, cy, 2.8, 0, Math.PI * 2); ctx.fill();

    ctx.fillStyle = "#75787d";
    ctx.fillRect(x + 6, y + 6, 8, 2); ctx.fillRect(x + w - 14, y + 6, 8, 2);
    ctx.fillRect(x + 6, y + h - 8, 8, 2); ctx.fillRect(x + w - 14, y + h - 8, 8, 2);

    let maxD = 0, pairA = null, pairB = null;
    for (let i = 0; i < state.benchShots.length; i++) {
      for (let j = i + 1; j < state.benchShots.length; j++) {
        const a = state.benchShots[i], b = state.benchShots[j];
        const d = Math.hypot(a.x - b.x, a.y - b.y);
        if (d > maxD) { maxD = d; pairA = a; pairB = b; }
      }
    }
    if (pairA && pairB) {
      ctx.strokeStyle = "rgba(45, 118, 224, 0.85)"; ctx.lineWidth = 1.4;
      ctx.beginPath();
      ctx.moveTo(cx + pairA.x * ppi, cy - pairA.y * ppi);
      ctx.lineTo(cx + pairB.x * ppi, cy - pairB.y * ppi);
      ctx.stroke(); ctx.lineWidth = 1;
    }
    state.benchShots.forEach((s, idx) => {
      const px = cx + s.x * ppi, py = cy - s.y * ppi, rad = 5.5;
      ctx.fillStyle = "rgba(82, 72, 56, 0.55)"; ctx.beginPath(); ctx.arc(px, py, rad + 2.2, 0, Math.PI * 2); ctx.fill();
      ctx.strokeStyle = "rgba(175, 165, 138, 0.85)"; ctx.beginPath(); ctx.arc(px, py, rad + 1.1, 0, Math.PI * 2); ctx.stroke();
      ctx.fillStyle = "#141416"; ctx.beginPath(); ctx.arc(px, py, rad, 0, Math.PI * 2); ctx.fill();
      ctx.fillStyle = "#3f3830"; ctx.font = "10px ui-monospace, monospace";
      ctx.fillText(String(idx + 1), px + 7, py - 5);
    });

    ctx.fillStyle = UI.panel; roundRect(ctx, 338, 52, 282, 304, 6, true, false);
    ctx.strokeStyle = UI.line; roundRect(ctx, 338.5, 52.5, 281, 303, 6, false, true);
    ctx.fillStyle = UI.muted; ctx.font = "bold 11px ui-monospace, monospace";
    ctx.fillText("THIS SHEET", 352, 76);
    ctx.fillStyle = UI.ink; ctx.fillText(`${state.benchShots.length} of 5 rounds`, 442, 76);

    if (state.benchShots.length >= 2) {
      const avgV = state.benchShots.reduce((a, b) => a + b.v, 0) / state.benchShots.length;
      const sd = Math.sqrt(state.benchShots.reduce((a, b) => a + (b.v - avgV) ** 2, 0) / Math.max(1, state.benchShots.length - 1));
      const es = Math.max(...state.benchShots.map((s) => s.v)) - Math.min(...state.benchShots.map((s) => s.v));
      ctx.fillStyle = UI.muted; ctx.fillText("GROUP", 352, 114);
      ctx.fillStyle = UI.gold; ctx.font = "bold 24px ui-monospace, monospace";
      ctx.fillText(`${maxD.toFixed(2)} in`, 432, 118);
      ctx.font = "bold 15px ui-monospace, monospace";
      ctx.fillText(`${(maxD / 1.047).toFixed(2)} MOA`, 432, 140);

      ctx.fillStyle = UI.muted; ctx.font = "12px ui-monospace, monospace";
      ctx.fillText("AVG VELOCITY", 352, 174); ctx.fillStyle = UI.ink; ctx.fillText(`${Math.round(avgV)} fps`, 452, 174);
      ctx.fillStyle = UI.muted; ctx.fillText("VELOCITY SD", 352, 196); ctx.fillStyle = UI.ink; ctx.fillText(`${sd.toFixed(1)} fps`, 452, 196);
      ctx.fillStyle = UI.muted; ctx.fillText("MAX SPREAD", 352, 218); ctx.fillStyle = UI.ink; ctx.fillText(`${es} fps`, 452, 218);
    }

    ctx.fillStyle = "#14291f"; roundRect(ctx, 350, 294, 258, 48, 4, true, false);
    ctx.strokeStyle = "#478561"; roundRect(ctx, 350.5, 294.5, 257, 47, 4, false, true);
    ctx.fillStyle = UI.mint; ctx.font = "bold 10px ui-monospace, monospace";
    ctx.fillText("CHRONOGRAPH (FPS)", 358, 308);
    ctx.fillStyle = "#b8fabd"; ctx.font = "bold 14px ui-monospace, monospace";
    state.benchShots.forEach((s, i) => ctx.fillText(String(s.v), 358 + i * 50, 330));
  }

  function fireShot() {
    const world = WORLDS[state.venue];
    playShotSound();
    state.recoilVY += 3.8;
    state.recoilVX += (Math.random() - 0.5) * 0.9;
    state.smoke = 1.0;

    let tg = world.targets[0], best = 9;
    for (const c of world.targets) {
      const da = Math.abs(c.bearing - state.yaw);
      if (da < best) { best = da; tg = c; }
    }
    const flightMs = Math.max(180, Math.min(720, Math.round(tg.dist * 0.72)));
    state.traces.push({ t: 0, life: flightMs / 1000, tx: tg.x, ty: tg.y, tz: tg.z, dist: tg.dist });
    setTimeout(() => {
      if (tg.kind !== "ipsc") playSteelPing(tg.dist);
      tg.swingV += 1.6;
      tg.flash = 0.14;
      tg.marks.push({ u: (Math.random() - 0.5) * 0.52, v: (Math.random() - 0.5) * 0.52 });
      if (tg.marks.length > 14) tg.marks.shift();
      for (let i = 0; i < 4; i++) {
        state.dust.push({
          t: 0,
          life: 0.9 + Math.random() * 0.4,
          x: tg.x + 8,
          y: world.ground(tg.x, tg.z) + 0.4,
          z: tg.z + (Math.random() - 0.5) * 2.2,
        });
      }
    }, flightMs);
  }

  // Main animation loop
  let last = performance.now();
  function tick(now) {
    const dt = Math.min(0.05, (now - last) / 1000);
    last = now;
    state.time += dt;

    state.recoilVY += (-state.recoilY * 55 - state.recoilVY * 10) * dt;
    state.recoilY += state.recoilVY * dt;
    state.recoilVX += (-state.recoilX * 55 - state.recoilVX * 10) * dt;
    state.recoilX += state.recoilVX * dt;
    if (state.smoke > 0) state.smoke = Math.max(0, state.smoke - dt * 0.72);

    if (state.tab === "scope") renderScopeFrame(dt);
    else if (state.tab === "rifle") renderRifleStudio();
    else renderBenchFrame(dt);

    requestAnimationFrame(tick);
  }

  // UI Wiring
  document.getElementById("rng-mag").value = String(state.mag);
  document.getElementById("lbl-mag").textContent = `${state.mag}×`;

  document.querySelectorAll(".tabs .btn").forEach((b) => {
    b.addEventListener("click", () => {
      document.querySelectorAll(".tabs .btn").forEach((x) => x.classList.remove("active"));
      b.classList.add("active");
      state.tab = b.dataset.tab;
      document.querySelectorAll(".ctrl-section").forEach((s) => s.classList.add("hidden"));
      document.getElementById("ctrl-" + state.tab).classList.remove("hidden");
      const labels = {
        scope: "640×480 IPS · 3D WEBGL TERRAIN + REAL SPRITES + GLSL OPTICS",
        rifle: "640×480 IPS · 3D-SHADED PROCEDURAL RIFLE ART (SRC/RIFLE_ART.LUA)",
        bench: "640×480 IPS · 100 YD LOAD BENCH (SRC/BENCH.LUA)",
      };
      document.getElementById("screen-label").textContent = labels[state.tab];
    });
  });

  document.getElementById("btn-upgraded").addEventListener("click", () => {
    state.upgraded = true;
    document.getElementById("btn-upgraded").classList.add("active");
    document.getElementById("btn-legacy").classList.remove("active");
    document.getElementById("lbl-mode").textContent = "Upgraded";
    document.getElementById("screen-mode").textContent = "UPGRADED SHADER";
  });
  document.getElementById("btn-legacy").addEventListener("click", () => {
    state.upgraded = false;
    document.getElementById("btn-legacy").classList.add("active");
    document.getElementById("btn-upgraded").classList.remove("active");
    document.getElementById("lbl-mode").textContent = "Before";
    document.getElementById("screen-mode").textContent = "BEFORE (LEGACY)";
  });

  document.querySelectorAll("#venue-buttons .btn").forEach((b) => {
    b.addEventListener("click", () => {
      document.querySelectorAll("#venue-buttons .btn").forEach((x) => x.classList.remove("active"));
      b.classList.add("active");
      state.venue = b.dataset.venue;
      state.yaw = VENUES[state.venue].defaultYaw;
      state.pitch = VENUES[state.venue].defaultPitch;
    });
  });

  document.querySelectorAll("#weather-buttons .btn").forEach((b) => {
    b.addEventListener("click", () => {
      document.querySelectorAll("#weather-buttons .btn").forEach((x) => x.classList.remove("active"));
      b.classList.add("active");
      state.weather = b.dataset.weather;
      if (state.weather === "gust") {
        state.wind = 16;
        document.getElementById("rng-wind").value = "16";
        document.getElementById("lbl-wind").textContent = "+16 mph";
      }
    });
  });

  document.getElementById("rng-mag").addEventListener("input", (e) => {
    state.mag = Number(e.target.value);
    document.getElementById("lbl-mag").textContent = `${state.mag}×`;
  });
  document.getElementById("rng-wind").addEventListener("input", (e) => {
    state.wind = Number(e.target.value);
    document.getElementById("lbl-wind").textContent = `${state.wind >= 0 ? "+" : ""}${state.wind} mph`;
  });
  document.getElementById("rng-mirage").addEventListener("input", (e) => {
    state.mirage = Number(e.target.value) / 100;
    document.getElementById("lbl-mirage").textContent = `${e.target.value}%`;
  });
  document.getElementById("btn-fire").addEventListener("click", fireShot);

  // Live Elevation & Windage MIL Turret dialing with mechanical clicks
  const syncTurrets = () => {
    const elLbl = document.getElementById("lbl-elev");
    const wiLbl = document.getElementById("lbl-wind-mil");
    if (elLbl) elLbl.textContent = `${state.elevMil >= 0 ? "U" : "D"} ${Math.abs(state.elevMil).toFixed(1)} MIL`;
    if (wiLbl) wiLbl.textContent = `${state.windMil >= 0 ? "L" : "R"} ${Math.abs(state.windMil).toFixed(1)} MIL`;
  };
  document.getElementById("btn-elev-up")?.addEventListener("click", () => {
    state.elevMil = Math.round((state.elevMil + 0.2) * 10) / 10;
    state.pitch = Math.min(0.24, state.pitch + 0.0008);
    playClick(); syncTurrets();
  });
  document.getElementById("btn-elev-dn")?.addEventListener("click", () => {
    state.elevMil = Math.round((state.elevMil - 0.2) * 10) / 10;
    state.pitch = Math.max(-0.26, state.pitch - 0.0008);
    playClick(); syncTurrets();
  });
  document.getElementById("btn-wind-l")?.addEventListener("click", () => {
    state.windMil = Math.round((state.windMil + 0.2) * 10) / 10;
    state.yaw = Math.max(-0.22, state.yaw - 0.0008);
    playClick(); syncTurrets();
  });
  document.getElementById("btn-wind-r")?.addEventListener("click", () => {
    state.windMil = Math.round((state.windMil - 0.2) * 10) / 10;
    state.yaw = Math.min(0.22, state.yaw + 0.0008);
    playClick(); syncTurrets();
  });
  syncTurrets();

  // Drag & wheel to aim/zoom naturally in radians
  let dragging = false, lastX = 0, lastY = 0;
  mainCanvas.addEventListener("pointerdown", (e) => {
    if (state.tab !== "scope") return;
    dragging = true; lastX = e.clientX; lastY = e.clientY;
    mainCanvas.setPointerCapture(e.pointerId);
  });
  mainCanvas.addEventListener("pointermove", (e) => {
    if (!dragging || state.tab !== "scope") return;
    const hfov = (185 / state.mag) / 1000;
    const scale = hfov / R_SCOPE;
    state.yaw = Math.max(-0.22, Math.min(0.22, state.yaw - (e.clientX - lastX) * scale * 1.2));
    state.pitch = Math.max(-0.26, Math.min(0.24, state.pitch + (e.clientY - lastY) * scale * 1.2));
    lastX = e.clientX; lastY = e.clientY;
  });
  mainCanvas.addEventListener("pointerup", () => { dragging = false; });
  mainCanvas.addEventListener("wheel", (e) => {
    if (state.tab !== "scope") return;
    e.preventDefault();
    state.mag = Math.max(5, Math.min(40, state.mag + (e.deltaY < 0 ? 1 : -1)));
    document.getElementById("rng-mag").value = String(state.mag);
    document.getElementById("lbl-mag").textContent = `${state.mag}×`;
  }, { passive: false });

  window.addEventListener("keydown", (e) => {
    if (state.tab !== "scope") return;
    if (e.code === "Space") { e.preventDefault(); fireShot(); }
    const step = 0.012 / (state.mag / 7);
    if (e.code === "ArrowLeft") state.yaw = Math.max(-0.22, state.yaw - step);
    if (e.code === "ArrowRight") state.yaw = Math.min(0.22, state.yaw + step);
    if (e.code === "ArrowUp") state.pitch = Math.min(0.24, state.pitch + step);
    if (e.code === "ArrowDown") state.pitch = Math.max(-0.26, state.pitch - step);
  });

  // Rifle Studio controls
  function syncRifleInputs() {
    const r = state.rifle;
    document.getElementById("sel-stock").value = r.stock;
    document.getElementById("sel-barrel").value = r.barrel;
    document.getElementById("sel-muzzle").value = r.muzzle;
    document.getElementById("sel-optic").value = r.optic;
    document.getElementById("rng-sight").value = String(r.sight);
    document.getElementById("lbl-sight").textContent = `${r.sight.toFixed(2)} in`;
  }
  document.getElementById("sel-preset").addEventListener("change", (e) => {
    const key = e.target.value;
    if (PRESET_SPECS[key]) {
      state.rifle = { ...PRESET_SPECS[key], wear: state.rifle.wear };
      syncRifleInputs();
    }
  });
  for (const [id, field] of [["sel-stock", "stock"], ["sel-barrel", "barrel"], ["sel-muzzle", "muzzle"], ["sel-optic", "optic"]]) {
    document.getElementById(id).addEventListener("change", (e) => {
      state.rifle[field] = e.target.value;
      state.rifle.name = "Custom Build";
      document.getElementById("sel-preset").value = "custom";
    });
  }
  document.getElementById("rng-sight").addEventListener("input", (e) => {
    state.rifle.sight = Number(e.target.value);
    document.getElementById("lbl-sight").textContent = `${state.rifle.sight.toFixed(2)} in`;
  });
  document.getElementById("rng-wear").addEventListener("input", (e) => {
    state.rifle.wear = Number(e.target.value) / 100;
    document.getElementById("lbl-wear").textContent = `${e.target.value}%`;
  });

  // Bench controls
  document.getElementById("btn-bench-fire").addEventListener("click", () => {
    state.benchShots = [];
    state.benchFiring = 5;
    state.benchTimer = 0.08;
  });
  document.getElementById("btn-bench-clear").addEventListener("click", () => {
    state.benchShots = [];
    state.benchFiring = 0;
  });
  document.getElementById("rng-moa").addEventListener("input", (e) => {
    state.benchMOA = Number(e.target.value);
    document.getElementById("lbl-moa").textContent = `${state.benchMOA.toFixed(2)} MOA`;
  });

  // Seed initial 5-shot bench group
  for (let i = 0; i < 5; i++) {
    const g = () => (Math.random() + Math.random() + Math.random() - 1.5) * 0.85;
    state.benchShots.push({ x: g() * 0.24, y: g() * 0.24, v: Math.round(2710 + g() * 7) });
  }

  requestAnimationFrame(tick);
})();
