'use strict';
// node production/cosmos/skyline.cjs [output.png]
// Coordinates and fixed atlas placement match VioletHorizon.WINDOWS.
const fs = require('node:fs');
const path = require('node:path');
const http = require('node:http');
const zlib = require('node:zlib');
const {createHash} = require('node:crypto');
const {chromium} = require('playwright');
const region = process.argv[3];
const windows = region ? require('../../godot/chapter/horizons.json')[region] : require('./skyline.json');
if (region) {
  let y = 0;
  for (const key of Object.keys(windows).sort()) {
    const window = windows[key];
    window.rect = [0, 0, 1280, window.horizon];
    window.offset = [0, y];
    y += window.horizon + 2;
  }
}
const output = process.argv[2] || path.resolve(__dirname, '../../build/cosmos/skyline.png');

// Draw a full-width mask before cropping. Divide by the filtered white
// rectangle so the antialiasing kernel does not add a rim along the frame.
function raster({open, holes = [], cut = [], horizon}) {
  const width = 1280, height = horizon;
  const canvas = () => Object.assign(document.createElement('canvas'), {width, height})
    .getContext('2d', {willReadFrequently: true});
  const mask = canvas(), blurred = canvas();
  for (const d of open) mask.fill(new Path2D(d));
  mask.globalCompositeOperation = 'destination-out';
  for (const d of holes) mask.fill(new Path2D(d));
  mask.lineCap = mask.lineJoin = 'round';
  for (const [weight, d] of cut) {
    mask.lineWidth = weight;
    mask.stroke(new Path2D(d));
  }
  function filter() {
    blurred.clearRect(0, 0, width, height);
    blurred.filter = 'blur(.88px)';
    blurred.drawImage(mask.canvas, 0, 0);
    return blurred.getImageData(0, 0, width, height).data;
  }
  const a = filter();
  mask.globalCompositeOperation = 'source-over';
  mask.fillRect(0, 0, width, height);
  const b = filter();
  const rows = [];
  for (let y = 0; y < height; y++) {
    const row = new Uint8Array(width);
    for (let x = 0; x < width; x++) {
      const i = 4 * (y * width + x) + 3;
      row[x] = Math.round(255 * a[i] / b[i]);
    }
    rows.push(String.fromCharCode(...row));
  }
  return btoa(rows.join(''));
}

// Single-channel PNG, 8 bits per pixel, scanline filter 0.
function uint(n) {
  const b = Buffer.alloc(4);
  b.writeUInt32BE(n);
  return b;
}
function chunk(name, data = Buffer.alloc(0)) {
  const body = Buffer.concat([Buffer.from(name), data]);
  return Buffer.concat([uint(data.length), body, uint(zlib.crc32(body))]);
}
function png(w, h, lines) {
  const header = Buffer.concat([uint(w), uint(h), Buffer.from([8, 0, 0, 0, 0])]);
  return Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'), chunk('IHDR', header),
    chunk('IDAT', zlib.deflateSync(lines, {level: 9})), chunk('IEND')]);
}

async function build(page) {
  const width = 1280;
  const height = Math.max(...Object.values(windows).map(({rect, offset}) =>
    rect[1] + offset[1] + rect[3] + 2));
  const lines = Buffer.alloc((width + 1) * height);
  for (const [id, area] of Object.entries(windows)) {
    const {rect: [x, y, w, h], offset: [dx, dy]} = area;
    const shape = area.sameAs ? windows[area.sameAs] : area;
    const src = Buffer.from(await page.evaluate(raster, shape), 'base64');
    if (src.length !== width * area.horizon || x + dx < 0 || y + dy < 0 || x + dx + w > width)
      throw Error('Invalid window: ' + id);
    for (let j = y; j < y + h; j++) {
      const from = j * width + x;
      src.copy(lines, (j + dy) * (width + 1) + 1 + x + dx, from, from + w);
    }
  }
  return png(width, height, lines);
}

async function main() {
  const server = http.createServer((req, res) =>
    res.writeHead(200, {'Content-Type':'text/html'}).end('<!doctype html>'));
  await new Promise((ok, fail) => server.once('error', fail).listen(0, '127.0.0.1', ok));
  server.unref();
  let browser;
  try {
    browser = await chromium.launch(process.env.CHROME_PATH
      ? {executablePath: process.env.CHROME_PATH} : {channel: 'chrome'});
    const page = await browser.newPage();
    await page.goto('http://127.0.0.1:' + server.address().port + '/');
    const data = await build(page);
    fs.mkdirSync(path.dirname(output), {recursive: true});
    fs.writeFileSync(output, data);
    console.log(output, createHash('sha256').update(data).digest('hex'));
  } finally {
    server.close();
    if (browser) await browser.close();
  }
}
main().catch(e => { console.error(e); process.exitCode = 1; });
