// Buckshot Roulette NX - builds the Switch files from the player's own game copy, in the browser.
// Nothing is uploaded: the game file is read on this computer. The new pack refers to slices of that file (no copy in
// memory) and goes, with the Switch program (buckshot_roulette.nro, from this site), into one uncompressed zip that
// unpacks onto the SD card. The port's own files and the edits to the game's scripts come from manifest.json, which
// tools/make_switch_pck.py writes (the same lists the Python builder uses).
"use strict";

const MAGIC = 0x43504447; // "GDPC" little-endian
const PACK_DIR_ENCRYPTED = 1;
const PACK_REL_FILEBASE = 2;
const HEADER_SIZE = 4 + 16 + 12 + 64;
const ALIGN = 16;
const OUT_DIR = "switch/buckshot_roulette/";

const $ = (id) => document.getElementById(id);
const pad = (n, a) => (a - (n % a)) % a;

function status(text, kind = "") {
  const el = $("status");
  el.textContent = text;
  el.className = "status " + kind;
}

function progress(fraction) {
  const bar = $("bar");
  bar.hidden = fraction == null;
  if (fraction != null) bar.value = fraction;
}

async function readBytes(blob, start, length) {
  return new Uint8Array(await blob.slice(start, start + length).arrayBuffer());
}

// ---------------------------------------------------------------- reading the game's pack (as tools/pcklib.py)

async function findPack(file) {
  const head = await readBytes(file, 0, 4);
  if (new DataView(head.buffer).getUint32(0, true) === MAGIC) return 0;
  const tail = await readBytes(file, file.size - 12, 12);
  const dv = new DataView(tail.buffer);
  if (dv.getUint32(8, true) !== MAGIC) throw new Error("This file does not contain Godot game data. Pick Buckshot Roulette.exe (or Buckshot Roulette.x86_64).");
  const size = Number(dv.getBigUint64(0, true));
  const start = file.size - 12 - size;
  const check = await readBytes(file, start, 4);
  if (new DataView(check.buffer).getUint32(0, true) !== MAGIC) throw new Error("The game data inside this file is damaged.");
  return start;
}

async function readPack(file) {
  const start = await findPack(file);
  // header + generously sized directory read (grown if needed)
  let dirBytes = 1 << 20;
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
    if (dirBytes >= file.size - start) throw new Error("The game data directory is damaged.");
    dirBytes *= 4;
  }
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
  // entries: {name, blob, crc}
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

// ---------------------------------------------------------------- the whole job

async function build(file) {
  status("Reading the game data...");
  progress(0);
  const manifest = await (await fetch("manifest.json", { cache: "no-cache" })).json();
  const { version, entries } = await readPack(file);
  if (!entries.some((e) => e.path === manifest.check)) throw new Error("This is not Buckshot Roulette's game data.");

  const enc = new TextEncoder();
  const dec = new TextDecoder();
  const extra = new Map();
  for (const [path, url] of Object.entries(manifest.extra)) {
    const r = await fetch(url, { cache: "no-cache" });
    if (!r.ok) throw new Error("Could not load " + url + " from this site.");
    extra.set(path, new Uint8Array(await r.arrayBuffer()));
  }
  for (const [path, pairs] of Object.entries(manifest.edits)) {
    const e = entries.find((x) => x.path === path);
    if (!e) throw new Error("Unexpected game version: " + path + " is missing.");
    let code = dec.decode(await readBytes(file, e.offset, e.size));
    for (const [a, b] of pairs) {
      if (!code.includes(a)) throw new Error("Unexpected game version: " + path + " has changed. Use the build script from the release instead.");
      code = code.split(a).join(b);
    }
    extra.set(path, enc.encode(code));
  }
  const items = entries
    .filter((e) => !extra.has(e.path))
    .map((e) => ({ path: e.path, size: e.size, md5: e.md5, data: { offset: e.offset } }));
  for (const [path, data] of extra) items.push({ path, size: data.length, md5: null, data });
  const pck = buildPack(file, version, items);

  status("Getting the Switch program...");
  const nroResp = await fetch("files/buckshot_roulette.nro", { cache: "no-cache" });
  if (!nroResp.ok) throw new Error("Could not load the Switch program from this site.");
  const nro = await nroResp.blob();

  status("Checking the files (a minute for the 700 MB of game data)...");
  const pckCrc = await crc32(pck, (f) => progress(f * 0.95));
  const nroCrc = await crc32(nro, (f) => progress(0.95 + f * 0.05));
  const out = zip([
    { name: OUT_DIR + "buckshot_roulette.pck", blob: pck, crc: pckCrc },
    { name: OUT_DIR + "buckshot_roulette.nro", blob: nro, crc: nroCrc },
  ]);
  progress(null);

  const a = document.createElement("a");
  a.href = URL.createObjectURL(out);
  a.download = "BuckshotRouletteNX-switch.zip";
  document.body.appendChild(a);
  a.click();
  a.remove();
  status("Done: BuckshotRouletteNX-switch.zip (" + Math.round(out.size / 1048576) + " MB). Unpack it onto the root of your SD card.", "ok");
}

window.addEventListener("DOMContentLoaded", () => {
  const input = $("game");
  input.addEventListener("change", async () => {
    const file = input.files && input.files[0];
    if (!file) return;
    input.disabled = true;
    try {
      await build(file);
    } catch (err) {
      progress(null);
      status(err.message || String(err), "error");
    } finally {
      input.disabled = false;
      input.value = "";
    }
  });
});
