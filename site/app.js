// Buckshot Roulette NX - builds the Switch files from the player's own game copy, in the browser.
// Nothing is uploaded: the game file is read on this computer. The new pack refers to slices of that file (no copy in
// memory) and goes, with the Switch program (buckshot_roulette.nro from this site, given the game's own icon), into
// one uncompressed zip that unpacks onto the SD card. The port's files, the edits to the game's scripts and the icon's
// path come from manifest.json, which tools/make_switch_pck.py --manifest writes (the lists the Python builder uses).
"use strict";

const MAGIC = 0x43504447; // "GDPC" little-endian
const PACK_DIR_ENCRYPTED = 1;
const PACK_REL_FILEBASE = 2;
const HEADER_SIZE = 4 + 16 + 12 + 64;
const ALIGN = 16;
const OUT_DIR = "switch/buckshot_roulette/";
const ZIP_NAME = "BuckshotRouletteNX.zip";

const $ = (id) => document.getElementById(id);
const pad = (n, a) => (a - (n % a)) % a;
const MB = (n) => Math.round(n / 1048576).toLocaleString("en") + " MB";

async function readBytes(blob, start, length) {
  return new Uint8Array(await blob.slice(start, start + length).arrayBuffer());
}

// ---------------------------------------------------------------- reading the game's pack (as tools/pcklib.py)

async function findPack(file) {
  if (file.size < 16) throw new Error("This file is too small to be the game. Pick Buckshot Roulette.exe (or Buckshot Roulette.x86_64).");
  const head = await readBytes(file, 0, 4);
  if (new DataView(head.buffer).getUint32(0, true) === MAGIC) return 0;
  const tail = await readBytes(file, file.size - 12, 12);
  const dv = new DataView(tail.buffer);
  if (dv.getUint32(8, true) !== MAGIC) throw new Error("This file does not contain the game's data. Pick Buckshot Roulette.exe (or Buckshot Roulette.x86_64), not a shortcut or another file.");
  const size = Number(dv.getBigUint64(0, true));
  const start = file.size - 12 - size;
  const check = await readBytes(file, start, 4);
  if (new DataView(check.buffer).getUint32(0, true) !== MAGIC) throw new Error("The game data inside this file is damaged. Verify the game files in Steam and try again.");
  return start;
}

async function readPack(file) {
  const start = await findPack(file);
  let dirBytes = 1 << 20; // header + directory, read again larger if it does not fit
  for (;;) {
    const buf = await readBytes(file, start, Math.min(dirBytes, file.size - start));
    const dv = new DataView(buf.buffer);
    let o = 4;
    const version = [dv.getUint32(o, true), dv.getUint32(o + 4, true), dv.getUint32(o + 8, true), dv.getUint32(o + 12, true)];
    o += 16;
    let flags = 0, fileBase = 0;
    if (version[0] >= 2) {
      flags = dv.getUint32(o, true);
      fileBase = Number(dv.getBigUint64(o + 4, true));
      o += 12;
    }
    o += 64;
    if (flags & PACK_DIR_ENCRYPTED) throw new Error("This game data is encrypted; it cannot be used.");
    if (flags & PACK_REL_FILEBASE) fileBase += start;
    const count = dv.getUint32(o, true);
    o += 4;
    const entries = [];
    const dec = new TextDecoder();
    let complete = true;
    for (let i = 0; i < count; i++) {
      if (o + 4 > buf.length) { complete = false; break; }
      const plen = dv.getUint32(o, true);
      o += 4;
      if (o + plen + 36 > buf.length) { complete = false; break; }
      const path = dec.decode(buf.subarray(o, o + plen)).replace(/\0+$/, "");
      o += plen;
      const off = Number(dv.getBigUint64(o, true));
      const size = Number(dv.getBigUint64(o + 8, true));
      const md5 = buf.slice(o + 16, o + 32);
      o += 32;
      if (version[0] >= 2) o += 4; // file flags
      entries.push({ path, offset: fileBase + off, size, md5 });
    }
    if (complete) return { version, entries };
    if (dirBytes >= file.size - start) throw new Error("The game data directory is damaged. Verify the game files in Steam and try again.");
    dirBytes *= 4;
  }
}

// ---------------------------------------------------------------- MD5 (the pack lists one per file, as pcklib.py)

const MD5_S = [7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 5, 9, 14, 20, 5, 9, 14, 20, 5, 9, 14, 20,
  5, 9, 14, 20, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21,
  6, 10, 15, 21];
const MD5_K = Array.from({ length: 64 }, (_, i) => Math.floor(Math.abs(Math.sin(i + 1)) * 2 ** 32) >>> 0);

function md5(data) {
  const len = data.length;
  const total = (((len + 8) >> 6) + 1) * 64;
  const buf = new Uint8Array(total);
  buf.set(data);
  buf[len] = 0x80;
  const dv = new DataView(buf.buffer);
  dv.setUint32(total - 8, (len * 8) >>> 0, true);
  dv.setUint32(total - 4, Math.floor(len / 0x20000000), true);
  let a0 = 0x67452301, b0 = 0xefcdab89, c0 = 0x98badcfe, d0 = 0x10325476;
  const M = new Uint32Array(16);
  for (let off = 0; off < total; off += 64) {
    for (let i = 0; i < 16; i++) M[i] = dv.getUint32(off + i * 4, true);
    let a = a0, b = b0, c = c0, d = d0;
    for (let i = 0; i < 64; i++) {
      let f, g;
      if (i < 16) { f = (b & c) | (~b & d); g = i; }
      else if (i < 32) { f = (d & b) | (~d & c); g = (5 * i + 1) % 16; }
      else if (i < 48) { f = b ^ c ^ d; g = (3 * i + 5) % 16; }
      else { f = c ^ (b | ~d); g = (7 * i) % 16; }
      const t = d;
      d = c;
      c = b;
      const x = (a + f + MD5_K[i] + M[g]) >>> 0;
      b = (b + ((x << MD5_S[i]) | (x >>> (32 - MD5_S[i])))) >>> 0;
      a = t;
    }
    a0 = (a0 + a) >>> 0; b0 = (b0 + b) >>> 0; c0 = (c0 + c) >>> 0; d0 = (d0 + d) >>> 0;
  }
  const out = new Uint8Array(16);
  const o = new DataView(out.buffer);
  [a0, b0, c0, d0].forEach((v, i) => o.setUint32(i * 4, v, true));
  return out;
}

// ---------------------------------------------------------------- writing the Switch pack (as tools/pcklib.py)

function buildPack(file, version, items) {
  // items: {path, size, md5 (16 bytes or null), data: Uint8Array | {offset} (a slice of file)}
  const enc = new TextEncoder();
  const names = items.map((it) => {
    const b = enc.encode(it.path);
    const n = new Uint8Array(b.length + pad(b.length, 4));
    n.set(b);
    return n;
  });
  const dirSize = 4 + names.reduce((s, n) => s + 4 + n.length + 16 + 16 + 4, 0);
  let fileBase = HEADER_SIZE + dirSize;
  fileBase += pad(fileBase, ALIGN);
  const offsets = [];
  let cur = 0;
  for (const it of items) {
    offsets.push(cur);
    cur += it.size + pad(it.size, ALIGN);
  }
  const head = new Uint8Array(fileBase);
  const dv = new DataView(head.buffer);
  dv.setUint32(0, MAGIC, true);
  dv.setUint32(4, 2, true);
  dv.setUint32(8, version[1], true);
  dv.setUint32(12, version[2], true);
  dv.setUint32(16, version[3], true);
  dv.setUint32(20, 0, true); // flags
  dv.setBigUint64(24, BigInt(fileBase), true);
  let o = HEADER_SIZE;
  dv.setUint32(o, items.length, true);
  o += 4;
  items.forEach((it, i) => {
    dv.setUint32(o, names[i].length, true);
    o += 4;
    head.set(names[i], o);
    o += names[i].length;
    dv.setBigUint64(o, BigInt(offsets[i]), true);
    dv.setBigUint64(o + 8, BigInt(it.size), true);
    if (it.md5) head.set(it.md5, o + 16);
    o += 32;
    dv.setUint32(o, 0, true); // file flags
    o += 4;
  });
  const parts = [head];
  for (const it of items) {
    parts.push(it.data instanceof Uint8Array ? it.data : file.slice(it.data.offset, it.data.offset + it.size));
    const p = pad(it.size, ALIGN);
    if (p) parts.push(new Uint8Array(p));
  }
  return new Blob(parts);
}

// ---------------------------------------------------------------- the game's icon on the NRO (as tools/nro_icon.py)

async function iconJpeg(png) {
  const bmp = await createImageBitmap(new Blob([png], { type: "image/png" }));
  const c = document.createElement("canvas");
  c.width = c.height = 256;
  const g = c.getContext("2d");
  g.fillStyle = "#000";
  g.fillRect(0, 0, 256, 256);
  g.imageSmoothingEnabled = true;
  g.imageSmoothingQuality = "high";
  g.drawImage(bmp, 0, 0, 256, 256);
  const jpeg = await new Promise((res) => c.toBlob(res, "image/jpeg", 0.92));
  return { jpeg: new Uint8Array(await jpeg.arrayBuffer()), url: c.toDataURL("image/png") };
}

function setNroIcon(nro, jpeg) {
  const dv = new DataView(nro.buffer, nro.byteOffset, nro.byteLength);
  if (dv.getUint32(0x10, true) !== 0x304f524e) throw new Error("The Switch program on this site is damaged. Reload the page and try again.");
  const end = dv.getUint32(0x18, true);
  let nacp = new Uint8Array(0), romfs = new Uint8Array(0);
  if (dv.getUint32(end, true) === 0x54455341) { // "ASET"
    const num = (o) => Number(dv.getBigUint64(end + o, true));
    nacp = nro.subarray(end + num(24), end + num(24) + num(32));
    romfs = nro.subarray(end + num(40), end + num(40) + num(48));
  }
  const hdr = new Uint8Array(0x38);
  const h = new DataView(hdr.buffer);
  h.setUint32(0, 0x54455341, true);
  h.setUint32(4, 0, true);
  h.setBigUint64(8, 0x38n, true);
  h.setBigUint64(16, BigInt(jpeg.length), true);
  h.setBigUint64(24, BigInt(0x38 + jpeg.length), true);
  h.setBigUint64(32, BigInt(nacp.length), true);
  h.setBigUint64(40, romfs.length ? BigInt(0x38 + jpeg.length + nacp.length) : 0n, true);
  h.setBigUint64(48, BigInt(romfs.length), true);
  return new Blob([nro.subarray(0, end), hdr, jpeg, nacp, romfs]);
}

// ---------------------------------------------------------------- zip (stored, no compression)

const CRC_TABLE = (() => {
  const t = new Uint32Array(256);
  for (let n = 0; n < 256; n++) {
    let c = n;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    t[n] = c >>> 0;
  }
  return t;
})();

async function crc32(blob, onProgress) {
  let crc = 0xffffffff;
  const CHUNK = 8 << 20;
  for (let pos = 0; pos < blob.size; pos += CHUNK) {
    const b = new Uint8Array(await blob.slice(pos, pos + CHUNK).arrayBuffer());
    for (let i = 0; i < b.length; i++) crc = CRC_TABLE[(crc ^ b[i]) & 0xff] ^ (crc >>> 8);
    onProgress(Math.min(1, (pos + CHUNK) / blob.size));
  }
  return (crc ^ 0xffffffff) >>> 0;
}

function zip(entries) {
  // entries: {name, blob, crc}; sizes stay below 4 GB (no zip64 needed)
  const enc = new TextEncoder();
  const parts = [];
  const central = [];
  let offset = 0;
  for (const e of entries) {
    const name = enc.encode(e.name);
    const lh = new Uint8Array(30 + name.length);
    const l = new DataView(lh.buffer);
    l.setUint32(0, 0x04034b50, true);
    l.setUint16(4, 20, true);
    l.setUint16(6, 0x0800, true); // UTF-8 names
    l.setUint16(8, 0, true); // stored
    l.setUint32(14, e.crc, true);
    l.setUint32(18, e.blob.size, true);
    l.setUint32(22, e.blob.size, true);
    l.setUint16(26, name.length, true);
    lh.set(name, 30);
    parts.push(lh, e.blob);
    const ch = new Uint8Array(46 + name.length);
    const c = new DataView(ch.buffer);
    c.setUint32(0, 0x02014b50, true);
    c.setUint16(4, 20, true);
    c.setUint16(6, 20, true);
    c.setUint16(8, 0x0800, true);
    c.setUint32(16, e.crc, true);
    c.setUint32(20, e.blob.size, true);
    c.setUint32(24, e.blob.size, true);
    c.setUint16(28, name.length, true);
    c.setUint32(42, offset, true);
    ch.set(name, 46);
    central.push(ch);
    offset += lh.length + e.blob.size;
  }
  const cdSize = central.reduce((s, c) => s + c.length, 0);
  const end = new Uint8Array(22);
  const d = new DataView(end.buffer);
  d.setUint32(0, 0x06054b50, true);
  d.setUint16(8, entries.length, true);
  d.setUint16(10, entries.length, true);
  d.setUint32(12, cdSize, true);
  d.setUint32(16, offset, true);
  return new Blob([...parts, ...central, end], { type: "application/zip" });
}

// ---------------------------------------------------------------- page state

let manifest = null;
let picked = null; // {file, version, entries, gameVersion, icon}
let lastZip = null;

function setStep(n, built) {
  ["step1", "step2", "step3"].forEach((id, i) => {
    const s = $(id);
    s.classList.toggle("active", i === n);
    s.classList.toggle("finished", i < n || (built && i === 2));
    s.classList.toggle("locked", i > n);
  });
  const loaded = n + (built ? 1 : 0);
  ["s1", "s2", "s3"].forEach((id, i) => $(id).classList.toggle("done", i < loaded));
  $("rackText").textContent = loaded + " of 3 loaded";
}

function showError(where, err) {
  const el = $(where);
  el.textContent = err ? (err.message || String(err)) : "";
  el.hidden = !err;
}

function logStep(key, state, note = "") {
  const li = document.querySelector(`#log li[data-k="${key}"]`);
  li.className = state;
  li.querySelector(".m").textContent = state === "ok" ? "✓" : state === "doing" ? "›" : state === "bad" ? "✗" : "·";
  li.querySelector(".n").textContent = note;
}

async function loadManifest() {
  if (manifest) return manifest;
  const r = await fetch("manifest.json", { cache: "no-cache" });
  if (!r.ok) throw new Error("This site is missing its build list (manifest.json). Try again later.");
  manifest = await r.json();
  if (manifest.port_version) $("portVersion").textContent = manifest.port_version;
  return manifest;
}

async function pick(file) {
  showError("err1", null);
  showError("err2", null);
  $("picked").hidden = true;
  $("build").disabled = true;
  setStep(0);
  try {
    const m = await loadManifest();
    const { version, entries } = await readPack(file);
    const byPath = new Map(entries.map((e) => [e.path, e]));
    if (!byPath.has(m.check)) throw new Error("This is not Buckshot Roulette's game data.");
    let gameVersion = "unknown";
    const gv = byPath.get("res://scripts/GlobalVariables.gd");
    if (gv) {
      const code = new TextDecoder().decode(await readBytes(file, gv.offset, gv.size));
      const nr = code.match(/currentVersion_nr\s*=\s*"([^"]+)"/);
      const hf = code.match(/currentVersion_hotfix\s*=\s*(\d+)/);
      if (nr) gameVersion = nr[1] + (hf ? "." + hf[1] : "");
    }
    let icon = null;
    const ie = byPath.get(m.icon);
    if (ie) {
      try { icon = await iconJpeg(await readBytes(file, ie.offset, ie.size)); } catch (_) { icon = null; }
    }
    picked = { file, version, entries, gameVersion, icon };
    $("pFile").textContent = file.name;
    $("pGame").textContent = gameVersion + (/\.exe$/i.test(file.name) ? " (Windows build)" : /x86_64$/i.test(file.name) ? " (Linux build)" : "");
    $("pSize").textContent = MB(file.size);
    $("pIcon").textContent = icon ? "the game's own, 256 × 256" : "not found: the program keeps the default icon";
    const iconBox = $("gameIcon");
    iconBox.textContent = "";
    if (icon) {
      const img = new Image();
      img.alt = "The game's icon";
      img.src = icon.url;
      iconBox.appendChild(img);
    } else {
      iconBox.textContent = "no icon";
    }
    $("picked").hidden = false;
    $("drop").hidden = true;
    $("repickRow").hidden = false;
    $("build").disabled = false;
    ["read", "port", "icon", "zip"].forEach((k) => logStep(k, ""));
    $("bar").value = 0;
    $("saveText").textContent = "";
    setStep(1);
  } catch (err) {
    picked = null;
    showError("err1", err);
  }
}

async function build() {
  const { file, version, entries, icon } = picked;
  const m = await loadManifest();
  const enc = new TextEncoder();
  const dec = new TextDecoder();
  const bar = $("bar");

  logStep("read", "doing");
  const byPath = new Map(entries.map((e) => [e.path, e]));
  const edited = new Map();
  // the game's scripts: the specific edits first, then the ones made in every script (same order as make_switch_pck.py)
  const all = m.edit_all;
  for (const e of entries) {
    const specific = m.edits[e.path];
    const general = all && e.path.endsWith(all.suffix) && all.prefixes.some((p) => e.path.startsWith(p));
    if (!specific && !general) continue;
    const before = dec.decode(await readBytes(file, e.offset, e.size));
    let code = before;
    for (const [a, b] of specific || []) {
      if (!code.includes(a)) throw new Error("This game version is not supported yet: " + e.path + " has changed. Use the build script from the release, or wait for an update of this site.");
      code = code.split(a).join(b);
    }
    if (general) for (const [a, b] of all.pairs) code = code.split(a).join(b);
    if (code !== before) edited.set(e.path, enc.encode(code));
  }
  for (const path of Object.keys(m.edits)) {
    if (!byPath.has(path)) throw new Error("This game version is not supported yet: " + path + " is missing.");
  }
  logStep("read", "ok", entries.length.toLocaleString("en") + " files");
  bar.value = 0.05;

  logStep("port", "doing");
  const extra = new Map(); // the port's files first, then the edited scripts: the same order as make_switch_pck.py
  for (const [path, url] of Object.entries(m.extra)) {
    const r = await fetch(url, { cache: "no-cache" });
    if (!r.ok) throw new Error("Could not load " + url + " from this site. Check your connection and try again.");
    extra.set(path, new Uint8Array(await r.arrayBuffer()));
  }
  for (const [path, data] of edited) if (!extra.has(path)) extra.set(path, data);
  const items = entries
    .filter((e) => !extra.has(e.path))
    .map((e) => ({ path: e.path, size: e.size, md5: e.md5, data: { offset: e.offset } }));
  for (const [path, data] of extra) items.push({ path, size: data.length, md5: md5(data), data });
  const pck = buildPack(file, version, items);
  logStep("port", "ok", Object.keys(m.extra).length + " files, " + edited.size + " edited scripts");
  bar.value = 0.08;

  logStep("icon", "doing");
  const r = await fetch("files/buckshot_roulette.nro", { cache: "no-cache" });
  if (!r.ok) throw new Error("Could not load the Switch program from this site. Check your connection and try again.");
  let nro = new Uint8Array(await r.arrayBuffer());
  const nroBlob = icon ? setNroIcon(nro, icon.jpeg) : new Blob([nro]);
  nro = null;
  logStep("icon", "ok", icon ? "256 × 256" : "default icon");
  bar.value = 0.12;

  logStep("zip", "doing", "0%");
  const pckCrc = await crc32(pck, (f) => { bar.value = 0.12 + f * 0.84; logStep("zip", "doing", Math.round(f * 100) + "%"); });
  const nroCrc = await crc32(nroBlob, (f) => { bar.value = 0.96 + f * 0.04; });
  const out = zip([
    { name: OUT_DIR + "buckshot_roulette.nro", blob: nroBlob, crc: nroCrc },
    { name: OUT_DIR + "buckshot_roulette.pck", blob: pck, crc: pckCrc },
  ]);
  bar.value = 1;
  logStep("zip", "ok", MB(out.size));
  return out;
}

function save(blob) {
  if (lastZip) URL.revokeObjectURL(lastZip);
  lastZip = URL.createObjectURL(blob);
  const a = document.createElement("a");
  a.href = lastZip;
  a.download = ZIP_NAME;
  document.body.appendChild(a);
  a.click();
  a.remove();
  const again = $("again");
  again.href = lastZip;
  again.download = ZIP_NAME;
  again.hidden = false;
}

window.addEventListener("DOMContentLoaded", () => {
  const input = $("game");
  $("pick").addEventListener("click", () => input.click());
  $("repick").addEventListener("click", () => input.click());
  input.addEventListener("change", () => {
    const f = input.files && input.files[0];
    input.value = "";
    if (f) pick(f);
  });
  const drop = $("drop");
  ["dragenter", "dragover"].forEach((t) => drop.addEventListener(t, (ev) => { ev.preventDefault(); drop.classList.add("over"); }));
  ["dragleave", "drop"].forEach((t) => drop.addEventListener(t, (ev) => {
    ev.preventDefault();
    drop.classList.remove("over");
    if (t === "drop" && ev.dataTransfer.files.length) pick(ev.dataTransfer.files[0]);
  }));
  $("build").addEventListener("click", async () => {
    if (!picked) return;
    $("build").disabled = true;
    $("repick").disabled = true;
    showError("err2", null);
    $("saveText").textContent = "Keep this tab open.";
    try {
      const out = await build();
      save(out);
      $("saveText").textContent = "Saved " + ZIP_NAME + " (" + MB(out.size) + ") to your downloads.";
      setStep(2, true);
    } catch (err) {
      const doing = document.querySelector("#log li.doing");
      if (doing) logStep(doing.dataset.k, "bad");
      $("saveText").textContent = "";
      showError("err2", err);
    } finally {
      $("build").disabled = false;
      $("repick").disabled = false;
    }
  });
  setStep(0);
  loadManifest().catch(() => {});
});
