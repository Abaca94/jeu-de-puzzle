// Usage : node dessiner.cjs <dossier de sortie> <largeur> [scène…]
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
(async () => {
  const [out, width, ...only] = process.argv.slice(2);
  const b = await chromium.launch(), p = await b.newPage();
  p.on('pageerror', e => console.error(e));
  await p.setContent('<body></body>');
  await p.addScriptTag({ path: path.join(__dirname, 'dessins.js') });
  const names = only.length ? only : await p.evaluate(() => Object.keys(scenes));
  for (const n of names) {
    const url = await p.evaluate(([n, w]) => paint(n, w).toDataURL('image/jpeg', 0.92), [n, +width]);
    fs.writeFileSync(path.join(out, `dessin-${n}.jpg`), Buffer.from(url.split(',')[1], 'base64'));
    console.log(n);
  }
  await b.close();
})();
