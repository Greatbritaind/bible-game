// Pictures for the live Wolves map on the teacher's page (public/wolfmap/<id>.webp, half size, 16px tiles).
// Serve the editor export on :8111, run `node tools/mapeditor/wolf_livemap_pics.js 137 138 ... 144` in /home/claude/work,
// then shrink wmap/<id>.png to half size as webp. Redo when a Wolves map changes.
const { chromium } = require('playwright');
const fs = require('fs');
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
(async () => {
  const b = await chromium.launch(); const p = await b.newPage({ viewport: { width: 1600, height: 1200 } });
  p.on('pageerror', (e) => console.log('ERR', e.message));
  for (const id of process.argv.slice(2)) {
    await p.goto('http://localhost:8111/index.html');
    await p.evaluate((id) => { localStorage.clear(); localStorage.setItem('me.lastMap', JSON.stringify(id)); localStorage.setItem('me.dim2', 'false'); localStorage.setItem('me.grid', 'false'); }, id);
    await p.reload(); await sleep(6000);
    const url = await p.evaluate(() => { const v = document.getElementById('view'); return [v.width, v.height, v.toDataURL('image/png')]; });
    fs.writeFileSync(`wmap/${id}.png`, Buffer.from(url[2].split(',')[1], 'base64'));
    console.log(id, url[0], url[1]);
  }
  await b.close();
})();
