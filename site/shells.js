// Tumbling shotgun shells in the dark, like the game's main menu: drawn in code (no game art). One hard light from
// the upper left (a thin bright line along each hull, the rest in deep shadow), grimy dull colours, drawn at a low
// resolution, cut down to a few colour levels with ordered dithering and scaled up without smoothing.
(() => {
  "use strict";
  const cv = document.getElementById("shells");
  const ctx = cv.getContext("2d");
  const low = document.createElement("canvas");
  const g = low.getContext("2d", { willReadFrequently: true });
  const PIX = 2;                 // one low-res pixel = 2 screen pixels
  const LEVELS = 12;             // colour levels per channel (posterised)
  const LIGHT = -2.3;            // light direction (radians, screen space): from the upper left
  const BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5].map((v) => (v / 16 - 0.5));
  let W = 0, H = 0, shells = [], running = true, last = 0, grime = null;
  const reduce = matchMedia("(prefers-reduced-motion: reduce)");
  const rnd = (a, b) => a + Math.random() * (b - a);

  // grime: blotchy noise laid over every shell (it moves with the shell)
  function makeGrime() {
    const n = document.createElement("canvas");
    n.width = n.height = 96;
    const q = n.getContext("2d");
    const im = q.createImageData(96, 96);
    const coarse = Array.from({ length: 13 * 13 }, () => Math.random());
    for (let y = 0; y < 96; y++) for (let x = 0; x < 96; x++) {
      const cx = x / 8, cy = y / 8, ix = Math.floor(cx), iy = Math.floor(cy), fx = cx - ix, fy = cy - iy;
      const c = (i, j) => coarse[((iy + j) % 12) * 13 + ((ix + i) % 12)];
      const v = (c(0, 0) * (1 - fx) + c(1, 0) * fx) * (1 - fy) + (c(0, 1) * (1 - fx) + c(1, 1) * fx) * fy;
      const k = Math.round(255 * Math.min(1, 0.72 + 0.28 * v + (Math.random() - 0.5) * 0.14));
      const i = (y * 96 + x) * 4;
      im.data[i] = k; im.data[i + 1] = Math.round(k * 0.96); im.data[i + 2] = Math.round(k * 0.9); im.data[i + 3] = 255;
    }
    q.putImageData(im, 0, 0);
    return g.createPattern(n, "repeat");
  }

  function make(anywhere) {
    const z = rnd(0.7, 2.1) ** 1.2; // depth: few big near shells, more small far ones
    const u = Math.min(W, H) / 270;
    const len = 46 * z * u;
    return {
      x: rnd(-0.1, 1.1) * W, y: anywhere ? rnd(-0.1, 1.1) * H : -rnd(0.2, 0.6) * H,
      z, len, wid: len / 4.3,
      a: rnd(0, Math.PI * 2), va: rnd(-0.14, 0.14),
      t: rnd(0, Math.PI * 2), vt: rnd(-0.35, 0.35),
      vx: rnd(-1.5, 1.5) * z * u, vy: rnd(2.5, 6) * z * u,
      blank: Math.random() < 0.45,
      tone: rnd(0.8, 1.05),
    };
  }
  function resize() {
    W = Math.ceil(innerWidth / PIX); H = Math.ceil(innerHeight / PIX);
    low.width = W; low.height = H;
    cv.width = W * PIX; cv.height = H * PIX;
    ctx.imageSmoothingEnabled = false;
    grime = makeGrime();
    const n = Math.round(Math.min(48, Math.max(20, W * H / 7000)));
    shells = Array.from({ length: n }, () => make(true)).sort((p, q) => p.z - q.z);
  }

  // colours: oxblood hull (live) or dull steel blue (blank), rusty copper head
  const hull = (s, l) => s.blank ? `hsl(212 20% ${l}%)` : `hsl(352 34% ${l}%)`;
  const brass = (l) => `hsl(16 30% ${l}%)`;

  // a band shaded across the width, lit on the side that faces the light
  function band(s, lit, colour, peak) {
    const w = s.wid;
    const gr = g.createLinearGradient(0, -w / 2, 0, w / 2);
    const k = s.tone * (0.72 + 0.28 * Math.min(1, s.z));  // far shells are darker
    const hi = lit ? 0.22 : 0.78;                         // where the highlight line sits
    gr.addColorStop(0, colour(peak * 0.12 * k));
    gr.addColorStop(Math.max(0, hi - 0.18), colour(peak * 0.55 * k));
    gr.addColorStop(hi, colour(peak * k));
    gr.addColorStop(Math.min(1, hi + 0.12), colour(peak * 0.6 * k));
    gr.addColorStop(lit ? 0.78 : 0.24, colour(peak * 0.26 * k));
    gr.addColorStop(1, colour(peak * 0.08 * k));
    return gr;
  }

  function shell(s) {
    const ct = Math.cos(s.t), st = Math.sin(s.t);
    const shown = Math.max(0.14, Math.abs(ct)), cap = Math.max(0.14, Math.abs(st));
    const L = s.len * shown, w = s.wid, half = L / 2, head = s.len * 0.24 * shown;
    const lit = Math.sin(LIGHT - s.a) < 0;                // which long side faces the light
    const base = ct >= 0 ? 1 : -1;                         // the brass end: +x or -x in shell space
    g.save();
    g.translate(s.x, s.y);
    g.rotate(s.a);
    // hull
    g.fillStyle = band(s, lit, (l) => hull(s, l), s.blank ? 40 : 42);
    g.fillRect(base > 0 ? -half : -half + head, -w / 2, L - head, w);
    // brass head and rim
    g.fillStyle = band(s, lit, brass, 66);
    g.fillRect(base > 0 ? half - head : -half, -w / 2, head, w);
    const rimX = base > 0 ? half - head * 0.18 : -half;
    g.fillRect(rimX, -w * 0.56, head * 0.18, w * 1.12);
    // the end turned towards us
    const endX = base > 0 ? half : -half;
    const k = s.tone * (0.72 + 0.28 * Math.min(1, s.z));
    if ((st >= 0) === (base > 0)) {
      // primer end: brass disc, rings, primer cup
      g.fillStyle = brass(46 * k);
      g.beginPath(); g.ellipse(endX, 0, w * 0.56 * cap, w * 0.56, 0, 0, Math.PI * 2); g.fill();
      g.strokeStyle = brass(24 * k); g.lineWidth = Math.max(0.5, w * 0.05);
      g.beginPath(); g.ellipse(endX, 0, w * 0.42 * cap, w * 0.42, 0, 0, Math.PI * 2); g.stroke();
      g.beginPath(); g.ellipse(endX, 0, w * 0.3 * cap, w * 0.3, 0, 0, Math.PI * 2); g.stroke();
      g.fillStyle = brass(60 * k);
      g.beginPath(); g.ellipse(endX, 0, w * 0.14 * cap, w * 0.14, 0, 0, Math.PI * 2); g.fill();
    } else {
      // crimped end of the hull
      const ex = base > 0 ? -half : half;
      g.fillStyle = hull(s, 22 * k);
      g.beginPath(); g.ellipse(ex, 0, w * 0.5 * cap, w * 0.5, 0, 0, Math.PI * 2); g.fill();
      g.strokeStyle = hull(s, 9 * k); g.lineWidth = Math.max(0.5, w * 0.05);
      for (let i = 0; i < 6; i++) {
        const an = i * Math.PI / 3 + 0.3;
        g.beginPath(); g.moveTo(ex, 0); g.lineTo(ex + Math.cos(an) * w * 0.5 * cap, Math.sin(an) * w * 0.5); g.stroke();
      }
    }
    // grime over all of it
    g.globalCompositeOperation = "multiply";
    g.fillStyle = grime;
    g.fillRect(-half - w, -w * 0.6, L + 2 * w, w * 1.2);
    g.globalCompositeOperation = "source-over";
    g.restore();
  }

  function posterise() {
    const img = g.getImageData(0, 0, W, H), d = img.data, step = 255 / (LEVELS - 1);
    for (let y = 0; y < H; y++) {
      for (let x = 0; x < W; x++) {
        const i = (y * W + x) * 4;
        if (d[i] + d[i + 1] + d[i + 2] < 18) { d[i] = d[i + 1] = d[i + 2] = 0; continue; }
        // a slightly warm, faded grade, then the levels with ordered dithering
        const t = BAYER[(y & 3) * 4 + (x & 3)] * step * 0.8;
        const r = d[i] * 1.04 + 4, gg = d[i + 1] * 0.97 + 2, b = d[i + 2] * 0.92 + 3;
        d[i] = Math.round((r + t) / step) * step;
        d[i + 1] = Math.round((gg + t) / step) * step;
        d[i + 2] = Math.round((b + t) / step) * step;
      }
    }
    g.putImageData(img, 0, 0);
  }

  function frame(now) {
    const dt = Math.min(0.05, (now - last) / 1000 || 0);
    last = now;
    g.fillStyle = "#000";
    g.fillRect(0, 0, W, H);
    for (let k = 0; k < shells.length; k++) {
      const s = shells[k];
      s.x += s.vx * dt; s.y += s.vy * dt; s.a += s.va * dt; s.t += s.vt * dt;
      if (s.y - s.len > H || s.x < -s.len * 2 || s.x > W + s.len * 2) {
        shells[k] = Object.assign(make(false), { z: s.z, len: s.len, wid: s.wid, vx: s.vx, vy: s.vy });
      }
      shell(shells[k]);
    }
    posterise();
    ctx.drawImage(low, 0, 0, W * PIX, H * PIX);
    if (running) requestAnimationFrame(frame);
  }

  const btn = document.getElementById("motion");
  function setRunning(on) {
    running = on;
    btn.textContent = on ? "Pause background" : "Play background";
    if (on) { last = performance.now(); requestAnimationFrame(frame); }
  }
  btn.addEventListener("click", () => setRunning(!running));
  addEventListener("resize", () => { resize(); if (!running) frame(performance.now()); });
  document.addEventListener("visibilitychange", () => { if (document.hidden) running = false; else if (btn.textContent.startsWith("Pause")) setRunning(true); });
  resize();
  if (reduce.matches) { frame(performance.now()); setRunning(false); } else setRunning(true);
})();
