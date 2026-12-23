// Illustrations originales de la galerie, dessinées par le code.
// Chaque scène est d'abord dessinée en formes simples (repère 3000 × 2000),
// puis « repeinte » avec des milliers de coups de pinceau qui suivent ses contours.
const W = 3000, H = 2000;
let seed = 1;
const R = () => { seed = (seed + 0x6D2B79F5) | 0; let t = Math.imul(seed ^ seed >>> 15, 1 | seed);
  t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; };
const rr = (a, b) => a + (b - a) * R();
const pick = a => a[Math.floor(R() * a.length)];
const hex = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16));
const mix = (a, b, t) => { const p = hex(a), q = hex(b); return '#' + p.map((v, i) => Math.round(v + (q[i] - v) * Math.min(1, Math.max(0, t))).toString(16).padStart(2, '0')).join(''); };
const lat = new Float32Array(65536);
{ let s = 7; for (let i = 0; i < 65536; i++) { s = (s * 1103515245 + 12345) & 0x7fffffff; lat[i] = s / 0x7fffffff; } }
const at = (i, j) => lat[((i * 73 + j * 9176 + i * j * 13) & 65535)];
const noise = (x, y) => { const i = Math.floor(x), j = Math.floor(y), u = x - i, v = y - j, a = u * u * (3 - 2 * u), b = v * v * (3 - 2 * v);
  return (at(i, j) * (1 - a) + at(i + 1, j) * a) * (1 - b) + (at(i, j + 1) * (1 - a) + at(i + 1, j + 1) * a) * b; };
const fbm = (x, y, o = 5) => { let s = 0, a = .5; for (let k = 0; k < o; k++) { s += a * noise(x + k * 31, y + k * 17); x *= 2; y *= 2; a *= .5; } return s; };

let c;
const poly = (p, f) => { c.fillStyle = f; c.beginPath(); p.forEach((q, i) => i ? c.lineTo(...q) : c.moveTo(...q)); c.closePath(); c.fill(); };
const rect = (x, y, w, h, f) => { c.fillStyle = f; c.fillRect(x, y, w, h); };
const disc = (x, y, r, f, ry = r) => { c.fillStyle = f; c.beginPath(); c.ellipse(x, y, Math.max(r, .1), Math.max(ry, .1), 0, 0, 7); c.fill(); };
const line = (p, s, w) => { c.strokeStyle = s; c.lineWidth = w; c.beginPath(); p.forEach((q, i) => i ? c.lineTo(...q) : c.moveTo(...q)); c.stroke(); };
const grad = (y0, y1, stops) => { const g = c.createLinearGradient(0, y0, 0, y1); stops.forEach((s, i) => g.addColorStop(i / (stops.length - 1), s)); return g; };
const glow = (x, y, r, rgb, a) => { const g = c.createRadialGradient(x, y, 0, x, y, r); g.addColorStop(0, `rgba(${rgb},${a})`); g.addColorStop(1, `rgba(${rgb},0)`); c.fillStyle = g; c.fillRect(x - r, y - r, 2 * r, 2 * r); };
const cloud = (x, y, w, h, light, dark) => { for (let i = 0; i < 70; i++) { const u = rr(-1, 1), v = R(), k = Math.sqrt(1 - u * u);
  const r = h * rr(.18, .42) * (0.4 + k); disc(x + u * w, y - v * h * k + h * .2, r * 1.5, mix(dark, light, v * .9 + rr(-.1, .2)), r); } };
// Une ligne de crête, remplie jusqu'à `base`.
const ridge = (f, base, fill) => { const p = [[-20, base]]; for (let x = -20; x <= W + 20; x += 6) p.push([x, f(x)]); p.push([W + 20, base]); poly(p, fill); };
const fir = (x, y, h, col, snow) => { for (let k = 0; k < 9; k++) { const t = k / 9, w = h * .24 * (.12 + t), yy = y - h * (1 - t * .92);
  poly([[x, yy - h * .1], [x + w * rr(.8, 1.1), yy + h * .1], [x - w * rr(.8, 1.1), yy + h * .1]], mix(col, '#0a1f24', rr(0, .4)));
  poly([[x, yy - h * .1], [x + w * .9, yy + h * .09], [x + w * .2, yy + h * .06]], mix(col, snow || '#c9d27a', rr(.15, .4))); } };
const bush = (x, y, r, cols, n = 40) => { for (let i = 0; i < n; i++) { const a = rr(0, 7), d = r * Math.sqrt(R()); disc(x + d * Math.cos(a), y + d * Math.sin(a) * .8, r * rr(.12, .3), pick(cols)); } };
// Reflet : la scène au-dessus de y0, retournée et étirée en bandes ondulées.
const mirror = (y0, y1, amp, alpha, squash = 1) => { const s = c.canvas, k = s.width / W; c.save(); c.globalAlpha = alpha;
  for (let y = y0; y < y1; y += 4) { const sy = y0 - (y - y0) * squash - 4; if (sy < 0) break; const d = (y - y0) / (y1 - y0);
    c.drawImage(s, 0, sy * k, s.width, 4 * k, amp * (0.3 + d) * (Math.sin(y * .09 + 3 * noise(1, y * .02)) + rr(-.4, .4)), y, W, 4.6); } c.restore(); };
const house = (x, y, w, h, wall, roof, o = {}) => { const rh = h * (o.roof || .55);
  rect(x, y - h, w, h, wall); rect(x + w * .72, y - h, w * .28, h, mix(wall, '#3a3a66', .28));
  poly([[x - w * .06, y - h], [x + w * .5, y - h - rh], [x + w * 1.06, y - h]], roof);
  poly([[x + w * .5, y - h - rh], [x + w * 1.06, y - h], [x + w * .7, y - h]], mix(roof, '#1a1830', .3));
  const nx = Math.max(1, Math.round(w / 26)), ny = Math.max(1, Math.round(h / 34));
  for (let i = 0; i < nx; i++) for (let j = 0; j < ny; j++) { const ww = w / nx * .42, hh = h / ny * .5;
    rect(x + (i + .3) * w / nx, y - h + (j + .28) * h / ny, ww, hh, R() < (o.lit || .3) ? '#ffd98a' : '#39405e'); } };

const scenes = {
  montSaintMichel: { seed: 11, flow: (x, y) => y > 1290 ? .03 * Math.sin(x / 90) : .5 * Math.sin(x / 420 + y / 260) - .15, draw() {
    rect(0, 0, W, 1300, grad(0, 1300, ['#2c3f7c', '#5a67a8', '#b685ac', '#f0a07c', '#ffd58c', '#ffe9b4']));
    glow(2180, 1130, 900, '255,236,170', .9); disc(2180, 1120, 74, '#fff6d6');
    for (let i = 0; i < 26; i++) { const y = rr(120, 1040), t = y / 1040; cloud(rr(-100, 3100), y, rr(160, 520), rr(26, 90) * (1.3 - t * .7), mix('#f7b9a8', '#fff0bd', t), mix('#51558f', '#e58d79', t)); }
    ridge(x => 1262 + 26 * fbm(x / 300, 4), 1310, '#8d7fa6');
    const cx = 1290, by = 1290;
    // Le rocher
    const rock = x => { const u = (x - cx) / 690; return by - 455 * Math.pow(Math.max(0, 1 - Math.abs(u) ** 1.7), 1.05) - 30 * fbm(x / 60, 2); };
    { const p = [[cx - 700, by]]; for (let x = cx - 690; x <= cx + 690; x += 8) p.push([x, rock(x)]); p.push([cx + 700, by]); poly(p, '#5e5a63'); }
    for (let i = 0; i < 900; i++) { const x = cx + rr(-660, 660), y = rr(rock(x), by); disc(x, y, rr(8, 26), pick(['#4d5a4a', '#64704f', '#7b7a58', '#6b6270', '#8f7c6c', '#3f4c45']), rr(6, 16)); }
    // Le village en terrasses
    for (let row = 0; row < 6; row++) { const y = by - 40 - row * 44, half = 600 - row * 62; for (let x = cx - half; x < cx + half; x += rr(34, 58)) { if (R() < .12) { bush(x, y - 20, 30, ['#4a5c3d', '#6d7a44', '#8a8a4a', '#33473a'], 16); continue; }
      const w = rr(34, 60), h = rr(36, 64); house(x, y + rr(-8, 8), w, h, pick(['#d9b894', '#e6c9a2', '#c7a083', '#b99684', '#efd8b2']), pick(['#59607e', '#6b6480', '#874f4c', '#4a5473', '#7c5a5c']), { lit: .4, roof: .7 }); } }
    // Les remparts
    for (let x = cx - 690; x < cx + 690; x += 30) { rect(x, by - 58, 30, 62, mix('#a98f7e', '#75677a', R())); rect(x + 3, by - 70, 16, 14, '#b39a86'); for (let k = 0; k < 4; k++) rect(x + rr(0, 20), by - 54 + k * 14, 12, 5, pick(['#8b7568', '#c4aa92', '#6b5d68'])); }
    for (const x of [-690, -430, -120, 190, 470, 660]) { rect(cx + x - 40, by - 112, 80, 116, '#b59b86'); rect(cx + x + 12, by - 112, 28, 116, '#7f6d79'); poly([[cx + x - 48, by - 110], [cx + x, by - 178], [cx + x + 48, by - 110]], '#4c5474'); rect(cx + x - 14, by - 82, 9, 26, '#33324a'); }
    // L'abbaye
    const st = '#cdb29a', sh = '#8d7b88';
    const block = (x, y, w, h) => { rect(cx + x, y - h, w, h, st); rect(cx + x + w * .75, y - h, w * .25, h, sh);
      for (let q = 14; q < w - 8; q += 34) { rect(cx + x + q, y - h, 8, h, '#e2cbb0'); c.fillStyle = '#3c3a58'; for (let z = 30; z < h - 40; z += 78) { c.beginPath(); c.arc(cx + x + q + 20, y - h + z, 7, Math.PI, 0); c.rect(cx + x + q + 13, y - h + z, 14, 34); c.fill(); } } };
    for (let i = 0; i < 130; i++) { const u = rr(-1, 1); bush(cx + u * 430, 930 + 110 * u * u + rr(-10, 90), rr(18, 34), ['#4a5c3d', '#6d7a44', '#8a8a4a', '#33473a', '#7c6c62'], 12); }
    block(-300, 960, 250, 170); block(-60, 940, 350, 130); block(-225, 850, 440, 115); for (const [x, y, h] of [[-312, 965, 215], [292, 950, 190], [-232, 850, 150], [222, 850, 160]]) { rect(cx + x - 20, y - h, 40, h, st); rect(cx + x + 6, y - h, 14, h, sh); poly([[cx + x - 26, y - h + 2], [cx + x, y - h - 74], [cx + x + 26, y - h + 2]], '#4c5679'); for (let z = 20; z < h - 30; z += 46) rect(cx + x - 8, y - h + z, 7, 20, '#3c3a58'); }
    poly([[cx - 300, 792], [cx - 285, 752], [cx - 225, 752], [cx - 225, 792]], '#566083');
    poly([[cx - 262, 742], [cx - 236, 690], [cx + 236, 690], [cx + 262, 742]], '#566083');
    block(-170, 700, 330, 110); poly([[cx - 182, 592], [cx - 160, 520], [cx + 150, 520], [cx + 172, 592]], '#4c5679');
    for (let x = -250; x <= 250; x += 50) { rect(cx + x - 6, 700, 12, 60, st); poly([[cx + x - 9, 702], [cx + x, 660], [cx + x + 9, 702]], '#e2cbb0'); }
    rect(cx - 48, 400, 96, 200, st); rect(cx + 18, 400, 30, 200, sh); for (const q of [-30, -4]) rect(cx + q, 430, 14, 90, '#35345a');
    for (const q of [-48, 40]) poly([[cx + q - 5, 402], [cx + q + 4, 340], [cx + q + 13, 402]], '#e2cbb0');
    poly([[cx - 44, 402], [cx, 130], [cx + 44, 402]], '#5d6b92'); poly([[cx, 130], [cx + 44, 402], [cx + 10, 402]], '#3b4468'); disc(cx, 122, 9, '#ffe08a'); line([[cx, 122], [cx, 84]], '#ffe08a', 6);
    // Le sable mouillé
    rect(0, 1290, W, 710, grad(1290, 2000, ['#ffdca0', '#e7a98a', '#a5809c', '#66629a', '#3e4679'])); mirror(1292, 2000, 16, .62, 1.55);
    for (let i = 0; i < 150; i++) { const y = 1300 + 700 * Math.pow(R(), .8), d = (y - 1290) / 710, x = rr(-200, W), w = rr(100, 600) * (.3 + d); disc(x, y, w, pick(['#d6a98a', '#b98d86', '#8d7590', '#c79c84', '#75688e']) + '88', 3 + 16 * d * R()); }
    for (let i = 0; i < 260; i++) { const y = rr(1300, 1990), d = (y - 1290) / 710; line([[2180 + rr(-1, 1) * (60 + 330 * d), y], [2180 + rr(-1, 1) * (60 + 330 * d), y + rr(-2, 2)]], '#fff0b8aa', 3 + 6 * d); }
    for (let i = 0; i < 46; i++) { const x = rr(100, 2900), y = rr(250, 950), s = rr(8, 24); line([[x - s, y - s * .4], [x - s * .4, y - s * .7], [x, y], [x + s * .4, y - s * .7], [x + s, y - s * .3]], '#fff3e0', 4); }
  } },

  fuji: { seed: 23, flow: (x, y) => y < 1150 ? (x - 1650) / 2400 + .25 * Math.sin(y / 110) : .05 * Math.sin(x / 80), draw() {
    rect(0, 0, W, 1300, grad(0, 1200, ['#2f6fb5', '#5e9fd3', '#a5cfe4', '#f3dcd8', '#fbc9c2']));
    for (let i = 0; i < 17; i++) cloud(rr(0, W), rr(90, 720), rr(200, 480), rr(30, 80), '#ffffff', '#b9c8e6');
    const px = 1650, top = 330, f = x => { const u = Math.abs(x - px); return top + (u < 130 ? 12 * Math.sin(x / 17) + u * .06 : 8 + 850 * (1 - Math.exp(-(u - 130) / 640))) + 14 * fbm(x / 40, 9); };
    ridge(f, 1300, grad(330, 1200, ['#5a6fa8', '#5672a6', '#6f86b4', '#9aa8c8']));
    for (let i = 0; i < 5200; i++) { const x = px + rr(-1500, 1500), y0 = f(x), y = y0 + rr(0, 1) ** 1.3 * 620; if (y > 1190) continue; const u = (x - px) / (y - 200), snow = y < 640 + 190 * fbm(x / 34, 3) - Math.abs(x - px) * .16;
      line([[x, y], [x + u * rr(40, 90), y + rr(40, 90)]], snow ? (u > .12 ? pick(['#c3d2ee', '#a9bce2', '#dbe5f7']) : pick(['#ffffff', '#fff4f1', '#e9f0fb'])) : pick(u > .1 ? ['#3f5790', '#4b649c', '#58709f'] : ['#6d86b8', '#7f94bd', '#8f8fb6']), rr(5, 13)); }
    for (let i = 0; i < 9; i++) cloud(rr(200, 2900), rr(860, 960), rr(200, 420), 34, '#ffffff', '#d3d6ea');
    ridge(x => 1080 + 90 * fbm(x / 260, 1) - 30, 1300, '#6f93a8'); ridge(x => 1130 + 90 * fbm(x / 170, 6) - 30, 1300, '#4f7f7c');
    for (let i = 0; i < 700; i++) { const x = rr(0, W); fir(x, rr(1180, 1235), rr(34, 74), pick(['#3f6f5f', '#4f8465', '#2f5f5b', '#6a955f'])); }
    for (let x = 1000; x < 2700; x += rr(50, 120)) house(x, 1238, rr(40, 70), rr(24, 38), pick(['#f3e6d0', '#e3d0b4', '#d9c2a6']), pick(['#54607a', '#6b5160', '#3f5068']), { roof: .8 });
    rect(0, 1236, W, 764, grad(1236, 2000, ['#a9cfe0', '#6fa6cd', '#3f77b1', '#2a5590'])); mirror(1238, 2000, 14, .6, 1.25);
    for (let i = 0; i < 700; i++) { const y = rr(1245, 2000), d = (y - 1236) / 764; disc(rr(0, W), y, rr(20, 120) * (.3 + d), pick(['#d9ecf5', '#8dbdde', '#3c70aa', '#f6cfd3', '#5b93c4']) + '99', 2 + 5 * d); }
    for (const [x, y, s] of [[1500, 1420, 1], [2250, 1330, .6], [1880, 1590, 1.4]]) { poly([[x - 90 * s, y - 16 * s], [x + 100 * s, y - 20 * s], [x + 70 * s, y + 16 * s], [x - 66 * s, y + 16 * s]], '#7a3f35'); line([[x, y - 14 * s], [x, y - 170 * s]], '#4a2f2c', 7 * s); poly([[x + 6 * s, y - 165 * s], [x + 84 * s, y - 50 * s], [x + 6 * s, y - 34 * s]], '#fff3dc'); poly([[x - 6 * s, y - 150 * s], [x - 62 * s, y - 44 * s], [x - 6 * s, y - 34 * s]], '#f2b8a0'); }
    // La pagode
    ridge(x => x < 1120 ? 1360 + Math.pow(Math.max(0, x - 250) / 900, 2) * 720 + 40 * fbm(x / 80, 5) : 2100, 2020, '#4c7a4a');
    for (let i = 0; i < 2600; i++) { const x = rr(0, 1000); disc(x, rr(1420 + Math.pow(Math.max(0, x - 250) / 900, 2) * 700, 2000), rr(8, 22), pick(['#5f9150', '#7fae5a', '#3d6a47', '#a5c46a', '#e8a7bb', '#2f5a44'])); }
    const gx = 520; for (let k = 0; k < 5; k++) { const y = 1420 - k * 172, w = 190 - k * 20; rect(gx - w, y - 112, 2 * w, 118, '#b5382f'); for (let i = -4; i <= 4; i++) { rect(gx + i * w / 4.4 - 7, y - 112, 14, 118, '#e0604a'); if (i < 4) rect(gx + i * w / 4.4 + 12, y - 84, w / 4.4 - 22, 60, i % 2 ? '#ffe2a6' : '#5a2430'); } rect(gx - w - 16, y - 28, 2 * w + 32, 10, '#f0a35c'); rect(gx - w - 16, y - 4, 2 * w + 32, 12, '#7d2a2a');
      const e = w + 120, t = y - 112; c.fillStyle = '#35516a'; c.beginPath(); c.moveTo(gx - e, t + 6); c.quadraticCurveTo(gx - w * .9, t - 20, gx - w * .7, t - 66); c.lineTo(gx + w * .7, t - 66); c.quadraticCurveTo(gx + w * .9, t - 20, gx + e, t + 6); c.lineTo(gx + w, t + 14); c.lineTo(gx - w, t + 14); c.fill();
      for (let i = -14; i <= 14; i++) line([[gx + i * w * .05, t - 64], [gx + i * (e - 14) / 14, t + 4]], i % 2 ? '#6f93a5' : '#24394f', 6); line([[gx - e, t + 6], [gx + e, t + 6]], '#f2b866', 6); }
    line([[gx, 560], [gx, 330]], '#e6b04e', 12); for (let k = 0; k < 7; k++) disc(gx, 380 + k * 24, 22, '#f0c767', 7);
    // Les cerisiers
    const br = (x, y, a, l, w) => { if (l < 78) bush(x, y, 34, ['#ffd9e2', '#f9b4c8', '#ffeef2', '#ee93b0', '#fff', '#f7c6d4', '#d97a9b'], 16); if (l < 26) return; const X = x + l * Math.cos(a), Y = y + l * Math.sin(a); line([[x, y], [X, Y]], mix('#3d2a33', '#6d4a4c', R()), w); for (let k = 0; k < 2 + (R() < .5); k++) br(X, Y, a + rr(-.62, .62), l * rr(.68, .82), w * .68); };
    br(3030, 640, 2.9, 200, 46); br(3040, 190, 2.95, 230, 44); br(2900, 2040, -1.7, 250, 74); br(-30, 60, .1, 150, 30); br(3040, 1240, 3.3, 150, 40);
    for (let i = 0; i < 520; i++) disc(rr(0, W), rr(200, 1990), rr(5, 10), pick(['#ffdfe7', '#f7a9c0', '#fff']), rr(3, 7));
  } },

  eiffel: { seed: 37, flow: (x, y) => y < 1000 ? .9 * Math.sin(x / 500 - y / 330) : (y > 1560 ? .04 : 1.1), draw() {
    rect(0, 1100, W, 900, '#8a7f7a'); rect(0, 0, W, 1200, grad(0, 1150, ['#3a5a94', '#6f8fbe', '#b9b6c9', '#f4c79a', '#ffe3ae'])); glow(700, 960, 900, '255,226,150', .85);
    for (let i = 0; i < 24; i++) { const y = rr(80, 900), t = y / 900; cloud(rr(0, W), y, rr(200, 560), rr(36, 110) * (1.2 - t * .6), mix('#fff6e6', '#ffe2a8', t), mix('#7c8ab4', '#e0a08c', t)); }
    const zinc = ['#7b8cab', '#8d9cb8', '#66779a', '#a1a9bd', '#5a6a8c'], stone = ['#f0dcba', '#e8cfa9', '#d9bd98', '#f6e7cc', '#cdb197'];
    // Les toits au loin
    for (let row = 0; row < 7; row++) for (let x = -40; x < W; x += rr(40, 80)) { const s = .5 + row * .11, y = 1030 + row * 46, h = rr(50, 100) * s, w = rr(50, 90) * s; const f = .55 - row * .08, wall = mix(pick(stone), '#c9b4c4', f), z = mix(pick(zinc), '#b3a9c4', f);
      rect(x, y - h, w, h + 60, wall); poly([[x - 2, y - h], [x + 7, y - h - 24 * s], [x + w - 7, y - h - 24 * s], [x + w + 2, y - h]], z); for (let i = 0; i < 3; i++) for (let j = 0; j < 3; j++) rect(x + (i + .3) * w / 3, y - h + 8 + j * 24 * s, w * .13, 13 * s, R() < .15 ? '#ffd98a' : mix('#4a5272', '#b3a9c4', f)); rect(x + rr(4, w - 12), y - h - 38 * s, 9 * s, 18 * s, '#b5654e'); }
    disc(2380, 960, 66, '#e2bd62', 74); rect(2310, 960, 140, 100, '#e7d0ad'); for (let i = 0; i < 8; i++) rect(2316 + i * 17, 975, 7, 80, '#b59c8c'); rect(2374, 830, 12, 60, '#f1d27a'); for (let i = -3; i <= 3; i++) line([[2380 + i * 6, 890], [2380 + i * 19, 960]], '#a98640', 4);
    // La tour
    const tx = 1500, b = 1450, t0 = 110, hw = y => { const u = (b - y) / (b - t0); return 26 + 400 * Math.pow(1 - u, 2.6) - 10 * u; }, iron = ['#6b4a3c', '#7d5945', '#8d6a50', '#59403c'];
    c.save(); c.beginPath(); for (let y = t0; y <= b; y += 8) c.lineTo(tx + hw(y), y); for (let y = b; y >= t0; y -= 8) c.lineTo(tx - hw(y), y); c.clip();
    rect(tx - 500, t0, 1000, b - t0, '#a98772'); for (let y = t0; y < b;) { const w = hw(y), s = Math.max(18, w * .3); for (const q of [-1, -.45, .45, 1]) line([[tx + q * w, y], [tx + q * hw(y + s), y + s]], pick(iron), 9 + w * .035);
      for (const [p, q] of [[-1, -.45], [.45, 1], [-.45, .45]]) { line([[tx + p * w, y], [tx + q * hw(y + s), y + s]], pick(iron), 5 + w * .012); line([[tx + q * w, y], [tx + p * hw(y + s), y + s]], pick(iron), 5 + w * .012); } line([[tx - w, y], [tx + w, y]], pick(iron), 7); y += s; } c.restore();
    const hole = (y0, y1, w0, w1, col) => { c.fillStyle = col; c.beginPath(); c.moveTo(tx - w0, y1); c.quadraticCurveTo(tx - w1, y0, tx, y0); c.quadraticCurveTo(tx + w1, y0, tx + w0, y1); c.fill(); };
    hole(1190, 1452, 232, 200, '#f3d3a4'); c.save(); c.clip(); for (let row = 0; row < 3; row++) for (let x = 1240; x < 1760; x += rr(34, 60)) { const y = 1390 + row * 40, h = rr(50, 90); rect(x, y - h, 48, h + 60, mix(pick(stone), '#c9b4c4', .4)); rect(x - 2, y - h - 18, 52, 20, pick(zinc)); for (let i = 0; i < 6; i++) rect(x + 6 + (i % 3) * 14, y - h + 10 + (i > 2) * 24, 7, 13, '#5d6382'); } c.restore(); hole(960, 1078, 58, 36, '#f6d6a2'); c.lineWidth = 16; c.strokeStyle = '#6b4a3c'; c.beginPath(); c.moveTo(tx - 236, 1452); c.quadraticCurveTo(tx - 204, 1182, tx, 1182); c.quadraticCurveTo(tx + 204, 1182, tx + 236, 1452); c.stroke();
    for (const [y, h, e] of [[1090, 62, 34], [880, 42, 22], [270, 26, 16]]) { const w = hw(y + h) + e; rect(tx - w, y, 2 * w, h, '#7d5945'); rect(tx - w - 8, y - 8, 2 * w + 16, 12, '#b48c68'); for (let x = tx - w + 8; x < tx + w - 8; x += 22) rect(x, y + h * .35, 11, h * .5, R() < .4 ? '#ffdf94' : '#4f3a38'); }
    rect(tx - 20, 90, 40, 60, '#7d5945'); disc(tx, 92, 22, '#8d6a50'); line([[tx, 90], [tx, 20]], '#59403c', 9);
    for (let i = 0; i < 150; i++) { const y = rr(130, 1440), w = hw(y); disc(tx + rr(-1, 1) * w, y, rr(3, 6), '#fff0b8'); }
    // Les arbres d'automne
    const fall = ['#d9772f', '#e89b3c', '#c2512c', '#f1bd55', '#a8432f', '#8c8a3e', '#5f7340', '#f5d27a'];
    for (let i = 0; i < 340; i++) { const x = rr(-30, W + 30), y = rr(1390, 1560); if (Math.abs(x - tx) < 210 && y < 1470) continue; const r = rr(30, 66), k = pick(fall), k2 = pick(fall); bush(x, y - r, r, [k, k, mix(k, '#3c2434', .4), mix(k, '#fff0b0', .4), k2], 26); }
    for (let i = 0; i < 40; i++) { const x = rr(0, W); line([[x, 1590], [x + rr(-6, 6), 1500]], '#46303a', 8); }
    // Le quai, la Seine
    rect(0, 1570, W, 66, '#cbb094'); for (let y = 0; y < 4; y++) for (let x = -(y % 2) * 26; x < W; x += 52) rect(x + 2, 1572 + y * 16, 48, 13, pick(['#d9c1a2', '#c3a78c', '#b3987f', '#e4d0b1', '#a98f82']));
    rect(0, 1636, W, 364, grad(1636, 2000, ['#d9b18a', '#8c93a8', '#4e6a92', '#33496f'])); mirror(1636, 2000, 20, .72, 2.6);
    for (let i = 0; i < 620; i++) { const y = rr(1642, 2000), d = (y - 1636) / 364; disc(rr(0, W), y, rr(20, 120) * (.4 + d), pick(['#f6cf94', '#6d86ac', '#3b547f', '#d98e55', '#a9b1c4', '#ffe7b5']) + '99', 2 + 6 * d); }
    for (const [x, y, s, k] of [[2440, 1735, .8, '#8c2f35'], [560, 1850, 1.15, '#2e5b6b']]) { poly([[x - 270 * s, y - 34 * s], [x + 290 * s, y - 40 * s], [x + 240 * s, y + 24 * s], [x - 240 * s, y + 24 * s]], k); rect(x - 200 * s, y - 86 * s, 380 * s, 50 * s, '#f3e3c6'); for (let i = 0; i < 9; i++) rect(x - 188 * s + i * 41 * s, y - 76 * s, 28 * s, 28 * s, i % 3 ? '#4f6f8c' : '#ffdc8c'); rect(x - 215 * s, y - 98 * s, 410 * s, 14 * s, mix(k, '#ffffff', .25)); line([[x - 260 * s, y - 20 * s], [x + 275 * s, y - 24 * s]], '#f7e7c4', 6 * s); }
  } },

  tajMahal: { seed: 41, flow: (x, y) => y < 1100 ? .35 * Math.sin(x / 360) * Math.cos(y / 240) : (Math.abs(x - 1500) < 330 + (y - 1200) * .3 ? 0 : 1.3), draw() {
    rect(0, 0, W, 1250, grad(0, 1200, ['#4a5fae', '#8a7fc4', '#dba0c0', '#ffbfa0', '#ffe0a8'])); glow(1500, 1050, 1300, '255,228,170', .7);
    for (let i = 0; i < 26; i++) { const y = rr(60, 900), t = y / 900; cloud(rr(0, W), y, rr(180, 560), rr(26, 80), mix('#ffd9d9', '#fff2c4', t), mix('#7a72b8', '#e69aa0', t)); }
    ridge(x => 1130 + 70 * fbm(x / 120, 2), 1260, '#8b7fa0');
    for (let i = 0; i < 420; i++) { const x = rr(0, W); bush(x, rr(1130, 1200), rr(20, 46), ['#4b7a63', '#668f62', '#3a6460', '#88a568', '#5b7f7c'], 14); }
    const m = '#fbeee2', s = '#c9a9bd', d = '#8d7aa6', X = 1500;
    const onion = (x, y, r, k = 1.25) => { const g = c.createLinearGradient(x - r, 0, x + r, 0); g.addColorStop(0, '#fff8ea'); g.addColorStop(.45, m); g.addColorStop(1, s); c.fillStyle = g; c.beginPath(); c.moveTo(x - r * .86, y); c.bezierCurveTo(x - r * 1.35, y - r * .75, x - r * .75, y - r * k, x, y - r * k * 1.32); c.bezierCurveTo(x + r * .75, y - r * k, x + r * 1.35, y - r * .75, x + r * .86, y); c.fill();
      for (let i = -3; i <= 3; i++) { c.strokeStyle = i > 0 ? '#b592b1' : '#ecd5cf'; c.lineWidth = r * .025; c.beginPath(); c.moveTo(x + i * r * .27, y); c.quadraticCurveTo(x + i * r * .4, y - r * .8, x, y - r * k * 1.3); c.stroke(); } line([[x, y - r * k * 1.3], [x, y - r * k * 1.3 - r * .42]], '#e9b64e', r * .05); disc(x, y - r * k * 1.42, r * .06, '#f4cc6a'); disc(x, y - r * k * 1.56, r * .04, '#f4cc6a'); };
    const arch = (x, y, w, h, fill) => { c.fillStyle = fill; c.beginPath(); c.moveTo(x - w, y); c.lineTo(x - w, y - h * .55); c.quadraticCurveTo(x - w * .9, y - h * .85, x, y - h); c.quadraticCurveTo(x + w * .9, y - h * .85, x + w, y - h * .55); c.lineTo(x + w, y); c.fill(); };
    const inlay = (x0, y0, x1, y1, n) => { for (let i = 0; i < n; i++) disc(rr(x0, x1), rr(y0, y1), rr(3, 6), pick(['#c9857f', '#8fa889', '#d9b36c', '#a48ab5'])); };
    // Mosquées de grès rouge
    for (const q of [-1, 1]) { const x = X + q * 1240; rect(x - 230, 1000, 460, 210, '#b85a45'); for (let i = -2; i <= 2; i++) { arch(x + i * 88, 1206, 32, 150, '#6b2f3a'); arch(x + i * 88, 1206, 22, 126, '#e39a72'); } rect(x - 238, 990, 476, 16, '#f0cdb0'); onion(x, 990, 84); onion(x - 150, 994, 52); onion(x + 150, 994, 52); }
    // Terrasse
    rect(X - 900, 1120, 1800, 96, '#efdcd2'); for (let i = 0; i < 40; i++) { arch(X - 878 + i * 45, 1206, 14, 62, '#bfa0b5'); } rect(X - 910, 1112, 1820, 14, '#fff6ea'); rect(X - 910, 1204, 1820, 14, '#c9a9bd');
    // Minarets
    for (const x of [-830, 830, -640, 640]) { const k = Math.abs(x) > 700 ? 1 : .84, h = 760 * k, y = 1116; poly([[X + x - 36 * k, y], [X + x - 25 * k, y - h], [X + x + 25 * k, y - h], [X + x + 36 * k, y]], m); poly([[X + x + 10, y], [X + x + 8, y - h], [X + x + 25 * k, y - h], [X + x + 36 * k, y]], s);
      for (let j = 0; j < 30; j++) line([[X + x - 30 * k, y - j * h / 30], [X + x + 30 * k, y - j * h / 30]], j % 2 ? '#e0c5c6' : '#fff8ec', 4); for (const v of [.34, .66, 1]) { rect(X + x - 46 * k, y - h * v, 92 * k, 14, '#fff6ea'); rect(X + x - 40 * k, y - h * v + 14, 80 * k, 10, d); } for (let i = -1; i <= 1; i++) rect(X + x + i * 18 * k - 4, y - h - 50 * k, 8, 50 * k, m); onion(X + x, y - h - 48 * k, 34 * k); }
    // Le mausolée
    const y0 = 1116; poly([[X - 480, y0], [X - 480, 700], [X - 400, 660], [X + 400, 660], [X + 480, 700], [X + 480, y0]], m); poly([[X + 400, 660], [X + 480, 700], [X + 480, y0], [X + 400, y0]], s); poly([[X - 480, 700], [X - 400, 660], [X - 400, y0], [X - 480, y0]], '#fff6e6');
    rect(X - 210, 560, 420, 160, mix(m, s, .25)); for (let i = 0; i < 13; i++) arch(X - 192 + i * 32, 690, 10, 84, '#b99ab4');
    for (const x of [-300, 300]) { rect(X + x - 76, 590, 152, 72, mix(m, s, .2)); for (let i = -2; i <= 2; i++) arch(X + x + i * 28, 660, 10, 56, d); onion(X + x, 592, 84); } onion(X, 566, 224);
    for (const x of [-405, 405, -165, 165]) { rect(X + x - 10, 610, 20, 506, '#fff8ec'); rect(X + x + 4, 610, 6, 506, s); disc(X + x, 604, 15, '#fff8ec', 20); line([[X + x, 590], [X + x, 560]], '#e9b64e', 5); }
    rect(X - 152, 610, 304, 506, '#fff6ea'); inlay(X - 142, 624, X + 142, 680, 70); arch(X, y0, 112, 410, '#d9bccb'); arch(X, y0, 92, 370, '#a78bb0'); arch(X, y0, 46, 210, '#4f416f'); for (let i = 0; i < 6; i++) for (let j = 0; j < 9; j++) rect(X - 74 + i * 26, 800 + j * 22, 14, 12, R() < .5 ? '#c6a4c0' : '#7f6a9c');
    inlay(X - 150, 690, X - 118, 1110, 60); inlay(X + 118, 690, X + 150, 1110, 60);
    for (const x of [-285, 285]) for (const y of [y0 - 6, y0 - 220]) { rect(X + x - 78, y - 192, 156, 186, '#fff3e6'); arch(X + x, y, 58, 172, '#cfafc3'); arch(X + x, y, 42, 140, '#8c74a3'); arch(X + x, y, 20, 84, '#4f416f'); inlay(X + x - 76, y - 190, X + x + 76, y - 172, 24); }
    for (const x of [-440, 440]) for (const y of [y0 - 6, y0 - 220]) { arch(X + x, y, 26, 160, '#c3a2ba'); arch(X + x, y, 16, 120, '#75618f'); } rect(X - 480, 690, 960, 8, s); inlay(X - 470, 700, X + 470, 716, 130);
    // Jardins et bassin
    rect(0, 1216, W, 784, grad(1216, 2000, ['#9fb56a', '#6f9a52', '#3f7446', '#2a5540']));
    for (let i = 0; i < 5200; i++) { const y = 1220 + 780 * Math.pow(R(), .75), k = (y - 1216) / 784; disc(rr(0, W), y, (6 + 22 * k) * rr(.6, 1.2), pick(['#7fae55', '#5c9150', '#a3c265', '#3c7048', '#c5d67d', '#2f5f45', '#8fb35a']), (3 + 10 * k)); }
    for (let i = 0; i < 1500; i++) { const y = 1300 + 700 * R(), k = (y - 1216) / 784, q = pick([-1, 1]), x = X + q * (470 + k * 760 + rr(-1, 1) * (30 + 130 * k)); disc(x, y, (5 + 12 * k), pick(['#e8506a', '#ff8fa0', '#ffd35c', '#fff', '#c94fa0', '#ff9a4a'])); }
    for (const q of [-1, 1]) poly([[X + q * 185, 1216], [X + q * 250, 1216], [X + q * 760, 2000], [X + q * 520, 2000]], '#ecc7a6'); for (let j = 0; j < 40; j++) { const k = (j / 40) ** 1.6, y = 1216 + 784 * k; for (const q of [-1, 1]) line([[X + q * (185 + 335 * k), y], [X + q * (250 + 510 * k), y]], '#b98a7a', 2 + 5 * k); }
    c.save(); c.beginPath(); c.moveTo(X - 175, 1220); c.lineTo(X + 175, 1220); c.lineTo(X + 505, 2000); c.lineTo(X - 505, 2000); c.clip(); rect(0, 1216, W, 784, '#8fa0d0'); mirror(1220, 2000, 9, .9, 1.35); for (let i = 0; i < 260; i++) { const y = rr(1230, 2000), k = (y - 1216) / 784; disc(rr(950, 2050), y, rr(20, 90) * (.3 + k), pick(['#ffe3c4', '#b7a4d6', '#7f8fd0', '#f7b9b4']) + '77', 1.5 + 4 * k); }
    for (let i = 0; i < 46; i++) { const y = rr(1560, 1990), k = (y - 1216) / 784, x = X + rr(-1, 1) * (150 + 330 * k); disc(x, y, 34 * k + 8, '#4f8f5c', 12 * k + 3); if (R() < .6) { disc(x, y - 10 * k, 13 * k + 3, '#ff9dbd'); disc(x, y - 13 * k, 6 * k + 2, '#ffe6ee'); } } c.restore();
    for (let j = 0; j < 7; j++) { const k = (j / 6.3) ** 1.7, y = 1236 + 730 * k, h = 90 + 400 * k; for (const q of [-1, 1]) { const x = X + q * (300 + 620 * k), w = 15 + 62 * k; for (let i = 0; i < 150; i++) { const v = R(), z = w * Math.sin(Math.PI * Math.min(1, .12 + v * .88)) ** .7; const u = rr(-1, 1); disc(x + u * z, y - h * (1 - v), w * .24, mix(u * -q > 0 ? '#5f9a58' : '#2c5a48', pick(['#a5c76a', '#1f4640', '#477f50']), rr(0, .6)), w * .34); } } }
  } },

  cervin: { seed: 53, flow: (x, y) => y < 1150 ? (x < 1560 ? -.85 : .8) + .4 * Math.sin(y / 90) : (y < 1500 ? 1.5 : .25 * Math.sin(x / 200)), draw() {
    rect(0, 0, W, 1300, grad(0, 1200, ['#1f58ab', '#3f84cc', '#86bbe4', '#d7ebf2', '#fff0d2']));
    for (let i = 0; i < 16; i++) cloud(rr(0, W), rr(120, 900), rr(180, 460), rr(40, 110), '#ffffff', '#a9bfe2');
    ridge(x => 760 + 330 * Math.abs(Math.sin(x / 330 + 1)) ** 1.3 * .7 + 130 * fbm(x / 70, 8), 1300, '#8fa9cf');
    for (let i = 0; i < 1500; i++) { const x = rr(0, W), y = rr(860, 1200), a = (Math.sin(x / 165 + 2) > 0 ? 1 : -1) * rr(.5, 1); line([[x, y], [x + a * 60, y + 50]], pick(['#dfe9f7', '#b9cbe6', '#7f9ac6', '#f5f8fd', '#9db3d8']), rr(6, 16)); }
    // Le sommet : deux faces, crochet vers la gauche
    const pk = [1530, 150], L = [[1530, 150], [1470, 210], [1440, 330], [1330, 470], [1270, 620], [1120, 790], [1010, 940], [820, 1080], [560, 1240]], Rr = [[1530, 150], [1600, 190], [1640, 300], [1760, 430], [1830, 590], [1990, 760], [2130, 930], [2380, 1090], [2640, 1240]], mid = [[1530, 150], [1550, 300], [1500, 460], [1570, 640], [1520, 820], [1600, 1010], [1540, 1240]];
    poly([...L, ...mid.slice().reverse()], '#d5a78c'); poly([...Rr, ...mid.slice().reverse()], '#46598f');
    const edge = (p, y) => { for (let i = 1; i < p.length; i++) if (y <= p[i][1]) { const a = p[i - 1], b = p[i]; return a[0] + (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]); } return p[p.length - 1][0]; };
    for (let i = 0; i < 6500; i++) { const y = 150 + 1080 * Math.sqrt(R()), xl = edge(L, y), xm = edge(mid, y), xr = edge(Rr, y), left = R() < (xm - xl) / (xr - xl), u = R(), x = left ? xl + (xm - xl) * u : xm + (xr - xm) * u, sn = fbm(x / 60 + 20, y / 38, 4) + (y > 900 ? .1 : 0) + (y - 700) / 5200;
      const k = left ? (sn > .52 ? ['#ffffff', '#fff1dc', '#ffe3c6'] : ['#c98e72', '#e2b18e', '#a86f62', '#8a5d5f', '#f0c9a2']) : (sn > .53 ? ['#c3d3f2', '#a5bbe6', '#dbe6fa'] : ['#34467c', '#4f649c', '#2a3766', '#6076aa', '#5b5684']); const a = left ? rr(1.9, 2.5) : rr(.65, 1.25), l = rr(16, 56); line([[x, y], [x + l * Math.cos(a), y + l * Math.sin(a)]], pick(k), rr(5, 15)); }
    for (const p of [L, Rr, mid]) line(p.map(q => [q[0] + rr(-4, 4), q[1]]), '#fff6e6', 9);
    cloud(1900, 420, 300, 60, '#ffffff', '#c5d4ee'); cloud(2150, 960, 420, 60, '#ffffff', '#bccdea'); cloud(760, 1090, 420, 54, '#ffffff', '#cbd6ec');
    // Forêts
    ridge(x => 1190 + 120 * fbm(x / 300, 3) - 40, 1500, '#4f7d74'); for (let i = 0; i < 900; i++) { const x = rr(0, W), d = R(); fir(x, 1220 + 130 * d + 60 * fbm(x / 300, 3), 50 + 70 * d, mix('#5f8f86', '#2f6350', d)); }
    // Alpage
    const g = x => 1400 + 60 * Math.sin(x / 520 + .6) + 30 * fbm(x / 200, 2); ridge(g, 2020, grad(1340, 2000, ['#a8c95e', '#7fb04e', '#4f8d45', '#356f40']));
    for (let i = 0; i < 5200; i++) { const x = rr(0, W), y = g(x) + (2000 - g(x)) * R() ** 1.2, k = (y - 1340) / 660; line([[x, y], [x + rr(-10, 10), y - (10 + 46 * k)]], pick(['#8fc257', '#b9d86a', '#5f9e4a', '#427f43', '#d4e283', '#2f6a40']), 3 + 6 * k); }
    // Un torrent
    { const pth = y => 1780 - 520 * Math.sin((y - 1420) / 190) * (y - 1390) / 900; for (let y = 1430; y < 2010; y += 5) { const k = (y - 1420) / 580; rect(pth(y) - 14 - 80 * k, y, 28 + 160 * k, 7, pick(['#6fb2d9', '#4f97c9', '#a9d6ea', '#3b7db5'])); if (R() < .6) disc(pth(y) + rr(-60, 60) * k, y, 14 + 26 * k, '#f3fbff', 4); } for (let i = 0; i < 170; i++) { const y = rr(1440, 2000), k = (y - 1420) / 580; const q = pick([-1, 1]), r = (8 + 26 * k) * rr(.6, 1.2), x = pth(y) + q * (18 + 90 * k + rr(0, 14)); disc(x, y, r, pick(['#8d8f9e', '#a9a5a6', '#6b7086']), r * .7); disc(x - r * .2, y - r * .25, r * .55, '#d5d3cf', r * .3); } }
    // Chalets
    const chalet = (x, y, s) => { rect(x, y - 60 * s, 210 * s, 60 * s, '#e9dcc8'); for (let i = 0; i < 9; i++) { rect(x + i * 24 * s, y - 56 * s + (i % 3) * 18 * s, 18 * s, 12 * s, pick(['#c9bba9', '#b5a898', '#f7efdf'])); } rect(x - 6 * s, y - 165 * s, 222 * s, 107 * s, '#8a4f2f'); for (let j = 0; j < 8; j++) rect(x - 6 * s, y - 165 * s + j * 13.4 * s, 222 * s, 4 * s, pick(['#5e321f', '#b3713f']));
      poly([[x - 6 * s, y - 163 * s], [x + 105 * s, y - 250 * s], [x + 216 * s, y - 163 * s]], '#9c5c36'); line([[x - 44 * s, y - 142 * s], [x + 105 * s, y - 262 * s], [x + 254 * s, y - 142 * s]], '#4f5568', 24 * s); line([[x - 44 * s, y - 154 * s], [x + 105 * s, y - 274 * s], [x + 254 * s, y - 154 * s]], '#9aa0ad', 9 * s);
      for (const [q, z] of [[24, 146], [90, 146], [156, 146], [90, 216], [30, 46], [150, 46]]) { rect(x + q * s - 5 * s, y - z * s - 4 * s, 42 * s, 40 * s, '#f6efe0'); rect(x + q * s, y - z * s, 32 * s, 32 * s, '#3d5573'); rect(x + q * s + 14 * s, y - z * s, 4 * s, 32 * s, '#f6efe0'); } rect(x - 12 * s, y - 92 * s, 234 * s, 12 * s, '#5e321f'); for (let i = 0; i < 46; i++) disc(x + rr(-10, 220) * s, y - rr(88, 106) * s, 6 * s, pick(['#e2354a', '#ff7a8a', '#d9264f', '#5f9e4a'])); rect(x + 160 * s, y - 300 * s, 24 * s, 70 * s, '#b7aea4'); };
    chalet(330, 1560, 1.15); chalet(700, 1500, .8); chalet(120, 1470, .62); chalet(2330, 1520, 1); chalet(2680, 1470, .7); chalet(1130, 1450, .5);
    for (const [x, y, h] of [[40, 1800, 520], [250, 1880, 420], [2900, 1760, 560], [2700, 1860, 430], [2580, 1640, 250], [960, 1560, 230]]) fir(x, y, h, '#2f6a50');
    for (let i = 0; i < 2300; i++) { const y = 1600 + 400 * R() ** .7, k = (y - 1340) / 660, x = rr(0, W); if (Math.abs(x - 1500) < 330 && R() < .5) continue; const r = (4 + 10 * k) * rr(.6, 1.2), f = pick(['#ffffff', '#ffd447', '#f0608a', '#8f6fe0', '#e53c46', '#5f8ff0', '#ff9b3d']); for (let a = 0; a < 5; a++) disc(x + r * Math.cos(a * 1.26), y + r * Math.sin(a * 1.26), r * .7, f); disc(x, y, r * .5, f === '#ffd447' ? '#b5651d' : '#ffe27a'); }
  } },

  grandCanyon: { seed: 67, flow: (x, y) => y < 560 ? .4 * Math.sin(x / 400 + y / 200) : .05 * Math.sin(x / 130), draw() {
    rect(0, 0, W, 800, grad(0, 760, ['#2c5fae', '#5f93cf', '#b3c3dc', '#ffcf9e', '#ffe9bd'])); glow(2350, 640, 900, '255,232,160', .8);
    for (let i = 0; i < 26; i++) { const y = rr(40, 560), t = y / 560; cloud(rr(0, W), y, rr(180, 560), rr(34, 100), mix('#ffffff', '#fff0c6', t), mix('#7f8fc4', '#f0a58a', t)); }
    const strata = ['#f2c48c', '#d9774a', '#b84f38', '#e79a62', '#8f3d3a', '#f0b577', '#c9603f', '#a5483c', '#eecb9b', '#7a3640'];
    // Buttes et mesas : falaises et éboulis en alternance, de plus en plus proches
    const hz = '#a9a5cf';
    const butte = (x, y, w, h, t) => { const n = 11, L = [], Q = []; let hw = w, yy = y; const pt = (hw, yy) => { L.push([x - hw * rr(.97, 1.03), yy]); Q.push([x + hw * rr(.97, 1.03), yy]); }; pt(hw, yy);
      for (let k = 0; k < n; k++) { const cliff = k % 3 !== 1, dh = h / n * (cliff ? 1.15 : .75), x0 = hw, y0 = yy; hw += cliff ? h * .012 : h * .13; yy += dh; pt(hw, yy); const [l0, l1, q0, q1] = [L[k], L[k + 1], Q[k], Q[k + 1]];
        const v = strata[(k * 3 + 1) % 10], lit = mix(hz, mix(v, '#ffd79a', cliff ? .3 : .12), .42 + .58 * t), dark = mix(hz, mix(v, '#43295e', .62), .5 + .5 * t), s0 = x + x0 * .28, s1 = x + hw * .3;
        poly([l0, [s0, y0], [s1, yy + 1], [l1[0], yy + 1]], lit); poly([[s0, y0], q0, [q1[0], yy + 1], [s1, yy + 1]], dark);
        const m = Math.round(hw / (cliff ? 9 : 16)); for (let i = 0; i < m; i++) { const u = rr(-.97, .97), px = x + u * x0, on = px < s0, c0 = on ? lit : dark; if (cliff) line([[px, y0 + rr(0, dh * .3)], [px + rr(-2, 2), yy]], mix(c0, R() < .5 ? '#ffe9bd' : '#3a2354', rr(.15, .5)), rr(2, 4 + 7 * t)); else line([[px, y0], [px + u * dh * .9, yy]], mix(c0, pick(['#8a9a5a', '#ffdf9e', '#5a3350']), rr(.1, .4)), rr(3, 5 + 8 * t)); }
        if (cliff) line([l0, [s0, y0]], mix(lit, '#fff0cc', .5), 2 + 4 * t); } };
    for (let l = 0; l < 7; l++) { const t = l / 6, y = 575 + 780 * t ** 1.25, h = 190 + 330 * t; const xs = []; for (let x = -100 - R() * 200; x < W + 200;) { const w = rr(70, 210) * (1 + .7 * t); xs.push([x + w, w]); x += 2 * w + h * rr(.35, .75); }
      rect(0, y + h * .55, W, 1500, mix(hz, '#9a5648', .4 + .5 * t));
      for (const [x, w] of xs) if (!(l > 3 && Math.abs(x - 1420) < 330 + w * .7)) butte(x, y + rr(-60, 50) * (1 + t), w, h * rr(.9, 1.15), t);
      if (l > 3) for (let i = 0; i < 260; i++) { const x = rr(0, W); bush(x, y + h * rr(.85, 1.15), 8 + 14 * t, ['#5f7a4a', '#7f9450', '#3d5a45', '#a3a65a'], 7); }
      const mist = c.createLinearGradient(0, y + h * .3, 0, y + h * 1.2); mist.addColorStop(0, 'rgba(190,175,220,0)'); mist.addColorStop(1, `rgba(190,175,220,${.55 * (1 - t)})`); c.fillStyle = mist; c.fillRect(0, y + h * .3, W, 1500); }
    // Le Colorado
    { const mid = y => 1330 + 330 * Math.sin((y - 1200) / 150) * (.3 + (y - 1200) / 700), wd = y => 16 + 130 * Math.pow((y - 1180) / 640, 1.5); for (let y = 1190; y < 1830; y += 4) { const w = wd(y), m = mid(y); rect(m - w * 1.35, y, w * 2.7, 5, mix('#e8b684', '#7f8a4c', noise(y / 30, 1))); } for (let y = 1190; y < 1830; y += 4) { const w = wd(y), m = mid(y); rect(m - w, y, 2 * w, 5, pick(['#3f9a9c', '#58b3ad', '#2f7f8f', '#7cc9bd'])); if (R() < .5) disc(m + rr(-.7, .7) * w, y, w * .35, '#e2f7ee', 3); } }
    // Le premier plan : rebord, pins et buissons
    const rim = x => 1690 + 200 * Math.sin(x / 560 + 2.4) * (x < 1700 ? 1 : .8) + 70 * fbm(x / 70, 5) + (x > 1000 && x < 1900 ? 130 : 0);
    for (let x = -4; x < W; x += 4) { let y = rim(x), k = 0; while (y < 2000) { const th = 16 + 26 * at(k, 3), n = noise(x / 26, k * 2); rect(x, y, 4.6, th + 1, mix(strata[(k * 7) % 10], n > .5 ? '#ffdf9e' : '#4a2440', Math.abs(n - .5) * 1.3)); y += th; k++; } }
    for (let i = 0; i < 260; i++) { const x = rr(0, W); bush(x, rim(x) + rr(-10, 260), rr(16, 40), ['#6d8a4a', '#94a552', '#3f6246', '#c0b45e', '#54734a'], 14); }
    for (const [x, h] of [[150, 760], [430, 420], [2820, 820], [2560, 430], [2270, 260]]) { const y = rim(x) + 30; line([[x, y], [x + h * .05, y - h * .5], [x - h * .02, y - h * .95]], '#5a3833', h * .045); line([[x - h * .008, y], [x + h * .04, y - h * .5]], '#c98352', h * .012); for (let k = 0; k < 15; k++) { const v = .3 + .7 * k / 14, q = k % 2 ? 1 : -1, bx = x + q * h * .34 * (1.12 - v) * rr(.7, 1.1), by = y - h * v; line([[x + h * .02, by + h * .04], [bx, by]], '#5a3833', h * .013); bush(bx, by, h * .085, ['#3b6a4a', '#5f8c4f', '#2a5145', '#8fae5a', '#47784f'], 36); bush((x + bx) / 2, by, h * .06, ['#3b6a4a', '#5f8c4f', '#2a5145'], 16); } }
    for (let i = 0; i < 900; i++) { const x = rr(0, W), y = rim(x) + rr(0, 330); disc(x, y, rr(4, 9), pick(['#ffd34f', '#ff8a5c', '#e94f64', '#fff1c4'])); }
    { const ex = 1500, ey = 330; for (const [dx, dy, s] of [[0, 0, 1], [260, 110, .55]]) { const x = ex + dx, y = ey + dy; poly([[x - 190 * s, y - 50 * s], [x - 80 * s, y - 44 * s], [x, y - 8 * s], [x + 80 * s, y - 44 * s], [x + 190 * s, y - 54 * s], [x + 90 * s, y + 4 * s], [x, y + 26 * s], [x - 90 * s, y + 4 * s]], '#3f2a35'); disc(x, y - 6 * s, 12 * s, '#fff', 15 * s); } }
  } },
};

// Coups de pinceau : couleur prise dans l'esquisse, direction donnée par ses contours.
function paint(name, width) {
  const k = width / W, sc = scenes[name]; seed = sc.seed;
  const base = new OffscreenCanvas(width, Math.round(width * 2 / 3)); c = base.getContext('2d', { willReadFrequently: true }); c.scale(k, k); c.lineCap = c.lineJoin = 'round'; sc.draw();
  const w = 1500, h = 1000, sm = new OffscreenCanvas(w, h), sx = sm.getContext('2d', { willReadFrequently: true }); sx.imageSmoothingQuality = 'high'; sx.filter = 'blur(0.8px)'; sx.drawImage(base, 0, 0, w, h);
  const px = sx.getImageData(0, 0, w, h).data, L = new Float32Array(w * h); for (let i = 0; i < w * h; i++) L[i] = .3 * px[4 * i] + .59 * px[4 * i + 1] + .11 * px[4 * i + 2];
  const cv = document.createElement('canvas'); cv.width = base.width; cv.height = base.height; const o = cv.getContext('2d'); o.drawImage(base, 0, 0); o.scale(k, k); o.lineCap = 'round';
  const pass = (step, len, wid, min, alpha) => { const pts = []; for (let y = 0; y < H; y += step) for (let x = 0; x < W; x += step) pts.push([x + rr(-.6, .6) * step, y + rr(-.6, .6) * step]); for (let i = pts.length - 1; i > 0; i--) { const j = Math.floor(R() * (i + 1)); [pts[i], pts[j]] = [pts[j], pts[i]]; }
    for (const [x, y] of pts) { const i = Math.min(w - 3, Math.max(2, x >> 1)), j = Math.min(h - 3, Math.max(2, y >> 1)), q = j * w + i; let gx = L[q + 2] - L[q - 2], gy = L[q + 2 * w] - L[q - 2 * w]; const m = Math.hypot(gx, gy); if (m < min[0] || m > min[1]) continue;
      const a = m > 26 ? Math.atan2(gy, gx) + Math.PI / 2 : sc.flow(x, y) + rr(-.25, .25), l = len * rr(.6, 1.3) * (m > 26 ? .7 : 1), v = rr(-15, 15), t = rr(-7, 7); o.strokeStyle = `rgba(${px[4 * q] + v + t | 0},${px[4 * q + 1] + v | 0},${px[4 * q + 2] + v - t | 0},${alpha})`; o.lineWidth = wid * rr(.6, 1.25);
      const ux = Math.cos(a) * l / 2, uy = Math.sin(a) * l / 2, b = rr(-.2, .2) * l; o.beginPath(); o.moveTo(x - ux, y - uy); o.quadraticCurveTo(x - Math.sin(a) * b, y + Math.cos(a) * b, x + ux, y + uy); o.stroke(); } };
  pass(13, 54, 15, [0, 22], .85); pass(8, 30, 8, [0, 60], .7); pass(5, 15, 4.2, [14, 999], .8); pass(9, 26, 2.2, [0, 40], .55);
  return cv;
}
