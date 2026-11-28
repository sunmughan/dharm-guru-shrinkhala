// Phase 17 browser QA probe. Headless Chromium via playwright-core.
// Loads one built web app, waits for boot, captures console, page
// errors, failed requests, HTTP errors, screenshots at 1280 and
// 390, and the body text. Optional clicks from a JSON file let a
// second pass drive the sign in gate by coordinates (CanvasKit
// draws text on canvas, so there are no DOM text selectors).
//
// Env: QA_BASE (http://127.0.0.1:PORT/), QA_OUT (output dir),
// QA_NODE_MODULES (dir with playwright-core, firebase,
// @fontsource/roboto), QA_CLICKS (path to clicks JSON, optional),
// QA_WAIT_MS (boot wait, default 12000).
const { chromium } = require('playwright-core');
const fs = require('fs');
const path = require('path');

const BASE = process.env.QA_BASE || 'http://127.0.0.1:8321/';
const OUT = process.env.QA_OUT || path.join(__dirname, 'run8-probe');
const NM = process.env.QA_NODE_MODULES ||
  '/home/hatch/workspace/dharm-guru-team/phase16-qa-admin-work/node_modules';
const EXE = '/home/hatch/.cache/ms-playwright/chromium-1248/chrome-linux64/chrome';
const WAIT = parseInt(process.env.QA_WAIT_MS || '12000', 10);
fs.mkdirSync(OUT, { recursive: true });

const log = [];
function note(kind, msg) {
  const line = `[${new Date().toISOString()}] ${kind}: ${msg}`;
  log.push(line);
  console.log(line);
}

(async () => {
  const browser = await chromium.launch({ executablePath: EXE, args: ['--no-sandbox'] });

  // Firebase JS SDK: same files and version as the CDN serves.
  // The npm firebase package at 11.9.1 is the source of the
  // gstatic files, and its own imports point at the same URLs.
  // No app code and no Firebase traffic is touched.
  async function addRoutes(context) {
    await context.route('https://www.gstatic.com/firebasejs/**', async (route) => {
      const url = route.request().url();
      const tail = url.split('/firebasejs/')[1].split('/').slice(1).join('/');
      const local = path.join(NM, 'firebase', tail);
      if (!fs.existsSync(local)) { note('fbmap.miss', url); return route.abort(); }
      note('fbmap.serve', url + ' -> ' + tail);
      return route.fulfill({ status: 200, contentType: 'text/javascript', body: fs.readFileSync(local) });
    });
    // Fonts: the engine fetches woff2 files from the public
    // font CDN, which the sandbox cannot reach. Serve one
    // local Roboto latin file for every font request so Latin
    // UI text becomes visible. Weight differences are lost,
    // text is not.
    await context.route('https://fonts.gstatic.com/**', async (route) => {
      note('fontmap.serve', route.request().url().slice(0, 110));
      return route.fulfill({ status: 200, contentType: 'font/woff2', body: fs.readFileSync(path.join(NM, '@fontsource', 'roboto', 'files', 'roboto-latin-400-normal.woff2')) });
    });
  }

  async function probe(viewport, tag) {
    const context = await browser.newContext({ viewport });
    await addRoutes(context);
    const page = await context.newPage();
    page.on('console', (m) => note('console.' + m.type(), m.text().slice(0, 500)));
    page.on('pageerror', (e) => note('pageerror', String(e).slice(0, 500)));
    page.on('requestfailed', (r) => note('requestfailed', r.url() + ' :: ' + (r.failure() || {}).errorText));
    page.on('response', (r) => {
      if (r.status() >= 400) note('http.' + r.status(), r.url());
    });
    await page.goto(BASE, { waitUntil: 'load', timeout: 60000 });
    await page.waitForTimeout(WAIT);
    const title = await page.title();
    note('title.' + tag, title);
    const bodyText = (await page.evaluate(() => document.body.innerText || '')).slice(0, 2000);
    note('bodytext.' + tag, JSON.stringify(bodyText));
    await page.screenshot({ path: path.join(OUT, tag + '-boot.png') });
    note('screenshot.' + tag, tag + '-boot.png');

    // Optional interaction steps from QA_CLICKS: a list of
    // {x, y, type, wait, shot, note} steps. Type "click" or
    // "type". Each step reloads nothing; coordinates are
    // read off the boot screenshot of the same viewport.
    const clicksPath = process.env.QA_CLICKS;
    if (clicksPath && fs.existsSync(clicksPath)) {
      const steps = JSON.parse(fs.readFileSync(clicksPath, 'utf8'));
      for (const step of steps) {
        if (step.viewport && step.viewport !== tag) continue;
        if (step.type === 'click') {
          await page.mouse.click(step.x, step.y);
        } else if (step.type === 'type') {
          await page.keyboard.type(step.text);
        } else if (step.type === 'reload') {
          await page.reload({ waitUntil: 'load', timeout: 60000 });
        }
        await page.waitForTimeout(step.wait || 2500);
        if (step.shot) {
          await page.screenshot({ path: path.join(OUT, step.shot) });
          note('screenshot.' + tag, step.shot);
        }
        if (step.note) note('step.' + tag, step.note);
      }
    }
    await context.close();
  }

  await probe({ width: 1280, height: 800 }, 'desktop-1280');
  await probe({ width: 390, height: 844 }, 'mobile-390');

  fs.writeFileSync(path.join(OUT, 'browser-log.txt'), log.join('\n') + '\n');
  await browser.close();
  console.log('DONE probe');
})().catch((e) => { console.error('SCRIPT FAILED: ' + e); process.exit(1); });
