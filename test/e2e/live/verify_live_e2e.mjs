#!/usr/bin/env node
import { spawn, spawnSync } from 'node:child_process';
import fs from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const REPO_ROOT = path.resolve(__dirname, '..', '..', '..');
const LIVE_DIR = __dirname;
const SCREENSHOTS_DIR = path.join(LIVE_DIR, 'screenshots');
const REPORT_PATH = path.join(LIVE_DIR, 'report.json');
const BACKEND_URL = 'http://localhost:8080';
const EXPECTED_SCREENSHOT_COUNT = 15;

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.wasm': 'application/wasm',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.svg': 'image/svg+xml',
  '.otf': 'font/otf',
  '.ttf': 'font/ttf',
  '.woff': 'font/woff',
  '.woff2': 'font/woff2',
};

function parseArgs(argv) {
  const opts = { skipBuild: false, webDir: null };
  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === '--skip-build') {
      opts.skipBuild = true;
    } else if (arg === '--web-dir' && argv[i + 1]) {
      opts.webDir = path.resolve(argv[i + 1]);
      i += 1;
    }
  }
  return opts;
}

function assert(cond, message) {
  if (!cond) {
    throw new Error(`Assertion failed: ${message}`);
  }
}

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

async function runBackendPreflight() {
  const results = {};

  const healthRes = await fetch(`${BACKEND_URL}/health`);
  assert(healthRes.status === 200, `/health expected 200, got ${healthRes.status}`);
  const healthJson = await healthRes.json();
  assert(healthJson.status === 'ok', `/health status !== ok`);
  results.health = { status: healthRes.status, service: healthJson.service };

  const eventsRes = await fetch(`${BACKEND_URL}/api/v1/events`);
  assert(eventsRes.status === 200, `/api/v1/events expected 200, got ${eventsRes.status}`);
  const eventsJson = await eventsRes.json();
  assert(
    Array.isArray(eventsJson.events) && eventsJson.events.length > 0,
    '/api/v1/events returned empty events array',
  );
  const firstEvent = eventsJson.events[0];
  assert(firstEvent.id && firstEvent.coverImageUrl, 'First event missing id or coverImageUrl');
  assert(
    typeof firstEvent.latitude === 'number' && typeof firstEvent.longitude === 'number',
    'First event missing latitude/longitude',
  );
  assert(firstEvent.icsPath, 'First event missing icsPath');
  results.events = { count: eventsJson.events.length, sampleId: firstEvent.id };

  const icsRes = await fetch(
    `${BACKEND_URL}/api/v1/events/evt_devfest_cbba_2026/calendar.ics`,
  );
  assert(icsRes.status === 200, `calendar.ics expected 200, got ${icsRes.status}`);
  const icsType = icsRes.headers.get('content-type') || '';
  assert(icsType.includes('text/calendar'), `calendar.ics bad content-type: ${icsType}`);
  const icsBody = await icsRes.text();
  assert(
    icsBody.includes('BEGIN:VCALENDAR') && icsBody.includes('BEGIN:VEVENT'),
    'calendar.ics missing VCALENDAR/VEVENT blocks',
  );
  results.calendarIcs = { status: icsRes.status, bytes: icsBody.length };

  let leaderToken = null;
  for (const email of ['lider@reamino.app', 'usuario@reamino.app']) {
    const loginRes = await fetch(`${BACKEND_URL}/api/v1/auth/login`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ email, password: 'ReAmino2026!' }),
    });
    assert(loginRes.status === 200, `Login failed for ${email}: ${loginRes.status}`);
    const loginJson = await loginRes.json();
    assert(loginJson.accessToken && loginJson.user?.id, `Missing token/user for ${email}`);
    if (email === 'lider@reamino.app') {
      leaderToken = loginJson.accessToken;
    }
  }
  results.demoLogins = { ok: true };

  const authHeaders = { authorization: `Bearer ${leaderToken}` };
  const commRes = await fetch(`${BACKEND_URL}/api/v1/communities`, {
    headers: authHeaders,
  });
  assert(commRes.status === 200, `/api/v1/communities expected 200, got ${commRes.status}`);
  const commJson = await commRes.json();
  assert(Array.isArray(commJson.communities), 'communities array missing');

  const storeRes = await fetch(`${BACKEND_URL}/api/v1/store/catalog`, {
    headers: authHeaders,
  });
  assert(storeRes.status === 200, `/api/v1/store/catalog expected 200, got ${storeRes.status}`);
  const storeJson = await storeRes.json();
  assert(Array.isArray(storeJson.items), 'store catalog items array missing');

  results.communitiesCount = commJson.communities.length;
  results.storeCatalogCount = storeJson.items.length;
  return results;
}

function buildFlutterWeb(outputDir) {
  console.log(`[live-e2e] Building Flutter Web into ${outputDir} ...`);
  const args = [
    'build',
    'web',
    '--no-web-resources-cdn',
    '--no-wasm-dry-run',
    '-o',
    outputDir,
  ];
  const res =
    process.platform === 'win32'
      ? spawnSync('cmd.exe', ['/c', 'flutter', ...args], {
          cwd: REPO_ROOT,
          stdio: 'inherit',
        })
      : spawnSync('flutter', args, {
          cwd: REPO_ROOT,
          stdio: 'inherit',
        });
  if (res.status !== 0) {
    throw new Error(`flutter build web failed with exit code ${res.status}`);
  }
}

function startStaticServer(rootDir) {
  return new Promise((resolve, reject) => {
    const server = http.createServer((req, res) => {
      const reqUrl = new URL(req.url || '/', 'http://127.0.0.1');
      let relPath = decodeURIComponent(reqUrl.pathname);
      if (relPath === '/') relPath = '/index.html';
      const candidate = path.normalize(path.join(rootDir, relPath));
      if (!candidate.startsWith(path.normalize(rootDir))) {
        res.writeHead(403);
        res.end('Forbidden');
        return;
      }
      let filePath = candidate;
      if (!fs.existsSync(filePath) || fs.statSync(filePath).isDirectory()) {
        filePath = path.join(rootDir, 'index.html');
      }
      const ext = path.extname(filePath).toLowerCase();
      res.writeHead(200, {
        'content-type': MIME_TYPES[ext] || 'application/octet-stream',
        'cache-control': 'no-store',
      });
      fs.createReadStream(filePath).pipe(res);
    });
    server.on('error', reject);
    server.listen(0, '127.0.0.1', () => {
      const addr = server.address();
      resolve({ server, url: `http://127.0.0.1:${addr.port}` });
    });
  });
}

function findBrowserExecutable() {
  const candidates =
    process.platform === 'win32'
      ? [
          'C:\\Program Files\\Google\\Chrome\\Application\\chrome.exe',
          'C:\\Program Files (x86)\\Google\\Chrome\\Application\\chrome.exe',
          'C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe',
          'C:\\Program Files\\Microsoft\\Edge\\Application\\msedge.exe',
        ]
      : ['google-chrome', 'chromium', 'chromium-browser', 'microsoft-edge'];
  for (const candidate of candidates) {
    if (process.platform !== 'win32' || fs.existsSync(candidate)) {
      return candidate;
    }
  }
  throw new Error('Could not locate Chrome or Edge executable.');
}

async function launchBrowser(executablePath, userDataDir) {
  const proc = spawn(
    executablePath,
    [
      '--headless=new',
      '--remote-debugging-port=0',
      `--user-data-dir=${userDataDir}`,
      '--no-first-run',
      '--no-default-browser-check',
      '--disable-background-networking',
      '--disable-popup-blocking',
      '--window-size=390,844',
      'about:blank',
    ],
    { stdio: ['ignore', 'pipe', 'pipe'] },
  );

  const port = await new Promise((resolve, reject) => {
    let stderrBuf = '';
    const timeout = setTimeout(() => {
      reject(new Error(`Timed out waiting for DevTools port. stderr:\n${stderrBuf}`));
    }, 15000);

    proc.stderr.on('data', (chunk) => {
      stderrBuf += chunk.toString();
      const match = stderrBuf.match(/DevTools listening on ws:\/\/[^:]+:(\d+)\//);
      if (match) {
        clearTimeout(timeout);
        resolve(Number(match[1]));
      }
    });
    proc.on('exit', (code) => {
      clearTimeout(timeout);
      reject(new Error(`Browser exited prematurely (${code}). stderr:\n${stderrBuf}`));
    });
  });

  // Resolve the page target's WebSocket URL
  let pageWsUrl = null;
  for (let i = 0; i < 20; i += 1) {
    const targetsRes = await fetch(`http://127.0.0.1:${port}/json/list`);
    const targets = await targetsRes.json();
    const pageTarget = targets.find((t) => t.type === 'page' && t.webSocketDebuggerUrl);
    if (pageTarget) {
      pageWsUrl = pageTarget.webSocketDebuggerUrl;
      break;
    }
    await sleep(200);
  }
  assert(pageWsUrl, 'Failed to find CDP page target WebSocket URL');
  return { proc, pageWsUrl };
}

class CdpClient {
  constructor(wsUrl) {
    this.wsUrl = wsUrl;
    this.ws = null;
    this.nextId = 1;
    this.pending = new Map();
    this.events = [];
  }

  async connect() {
    this.ws = new WebSocket(this.wsUrl);
    await new Promise((resolve, reject) => {
      this.ws.addEventListener('open', resolve, { once: true });
      this.ws.addEventListener('error', reject, { once: true });
    });
    this.ws.addEventListener('message', (event) => {
      const msg = JSON.parse(event.data.toString());
      if (msg.id && this.pending.has(msg.id)) {
        const { resolve, reject } = this.pending.get(msg.id);
        this.pending.delete(msg.id);
        if (msg.error) {
          reject(new Error(`CDP error ${msg.error.code}: ${msg.error.message}`));
        } else {
          resolve(msg.result);
        }
      } else if (msg.method) {
        this.events.push(msg);
      }
    });
  }

  send(method, params = {}) {
    const id = this.nextId++;
    return new Promise((resolve, reject) => {
      this.pending.set(id, { resolve, reject });
      this.ws.send(JSON.stringify({ id, method, params }));
    });
  }

  async evaluate(expression) {
    const res = await this.send('Runtime.evaluate', {
      expression,
      returnByValue: true,
      awaitPromise: true,
    });
    if (res.exceptionDetails) {
      throw new Error(
        `Page eval exception: ${res.exceptionDetails.text || JSON.stringify(res.exceptionDetails)}`,
      );
    }
    return res.result?.value;
  }

  close() {
    try {
      this.ws?.close();
    } catch (_) {}
  }
}

async function enableFlutterSemantics(cdp) {
  for (let i = 0; i < 40; i += 1) {
    const ready = await cdp.evaluate(`(() => {
      const ph = document.querySelector('flt-semantics-placeholder');
      if (ph) { ph.click(); }
      const nodes = document.querySelectorAll('flt-semantics');
      return nodes.length > 0;
    })()`);
    if (ready) return;
    await sleep(350);
  }
  throw new Error('Flutter semantics tree did not activate in time');
}

async function listLeafSemantics(cdp) {
  return cdp.evaluate(`(() => {
    const all = Array.from(document.querySelectorAll('flt-semantics'));
    return all
      .filter((el) => el.querySelectorAll('flt-semantics').length === 0)
      .map((el) => {
        const r = el.getBoundingClientRect();
        const aria = (el.getAttribute('aria-label') || '').trim();
        const txt = (el.textContent || '').trim();
        return {
          label: aria || txt,
          aria,
          txt,
          role: el.getAttribute('role') || '',
          x: r.left,
          y: r.top,
          w: r.width,
          h: r.height,
        };
      })
      .filter((n) => n.label.length > 0 && n.w > 0 && n.h > 0);
  })()`);
}

async function waitForLabel(cdp, pattern, timeoutMs = 10000) {
  const deadline = Date.now() + timeoutMs;
  const regex = typeof pattern === 'string' ? null : pattern;
  while (Date.now() < deadline) {
    const leaves = await listLeafSemantics(cdp);
    const hit = leaves.find((n) =>
      regex ? regex.test(n.label) : n.label.includes(pattern),
    );
    if (hit) return hit;
    await sleep(250);
  }
  throw new Error(`Timed out waiting for semantic label: ${pattern}`);
}

async function scrollDownToLabel(cdp, pattern, maxSwipes = 6) {
  const regex = typeof pattern === 'string' ? null : pattern;
  for (let i = 0; i < maxSwipes; i += 1) {
    const leaves = await listLeafSemantics(cdp);
    const hit = leaves.find((n) => {
      const matches = regex ? regex.test(n.label) : n.label.includes(pattern);
      return matches && n.y >= 60 && n.y + n.h <= 760;
    });
    if (hit) return hit;

    // Swipe up to scroll ListView down
    await cdp.send('Input.dispatchMouseEvent', {
      type: 'mouseMoved',
      x: 195,
      y: 660,
    });
    await cdp.send('Input.dispatchMouseEvent', {
      type: 'mousePressed',
      x: 195,
      y: 660,
      button: 'left',
      clickCount: 1,
    });
    for (const stepY of [560, 460, 360, 260, 200]) {
      await cdp.send('Input.dispatchMouseEvent', {
        type: 'mouseMoved',
        x: 195,
        y: stepY,
      });
      await sleep(35);
    }
    await cdp.send('Input.dispatchMouseEvent', {
      type: 'mouseReleased',
      x: 195,
      y: 200,
      button: 'left',
      clickCount: 1,
    });
    await sleep(450);
  }
  throw new Error(`Timed out scrolling to visible semantic label: ${pattern}`);
}

async function clickLeafByLabel(cdp, pattern, { exact = false, optional = false } = {}) {
  const regexSrc = pattern instanceof RegExp ? pattern.source : null;
  const regexFlags = pattern instanceof RegExp ? pattern.flags : '';
  const target = await cdp.evaluate(`(() => {
    const exact = ${JSON.stringify(exact)};
    const strPattern = ${JSON.stringify(typeof pattern === 'string' ? pattern : null)};
    const rx = ${regexSrc ? `new RegExp(${JSON.stringify(regexSrc)}, ${JSON.stringify(regexFlags)})` : 'null'};

    const matches = (label) => {
      if (rx) return rx.test(label);
      return exact ? label === strPattern : label.includes(strPattern);
    };

    const all = Array.from(document.querySelectorAll('flt-semantics'));
    const leaves = all
      .filter((el) => el.querySelectorAll('flt-semantics').length === 0)
      .map((el) => {
        const r = el.getBoundingClientRect();
        const aria = (el.getAttribute('aria-label') || '').trim();
        const txt = (el.textContent || '').trim();
        const label = aria || txt;
        return { el, label, r, area: r.width * r.height };
      })
      .filter((item) => item.r.width > 0 && item.r.height > 0 && matches(item.label));

    if (leaves.length === 0) return null;
    leaves.sort((a, b) => {
      const aExact = strPattern && a.label === strPattern ? 0 : 1;
      const bExact = strPattern && b.label === strPattern ? 0 : 1;
      if (aExact !== bExact) return aExact - bExact;
      return a.area - b.area;
    });

    const chosen = leaves[0];
    if (chosen.r.top < 0 || chosen.r.bottom > 844) {
      chosen.el.scrollIntoView({ block: 'center' });
    }
    const r = chosen.el.getBoundingClientRect();
    return {
      label: chosen.label,
      cx: r.left + r.width / 2,
      cy: r.top + r.height / 2,
    };
  })()`);

  if (!target) {
    if (optional) return false;
    const leaves = await listLeafSemantics(cdp);
    throw new Error(
      `Semantic target not found (${pattern}). Visible leaves: ${leaves.map((l) => l.label).join(' | ')}`,
    );
  }

  const { cx, cy } = target;
  await cdp.send('Input.dispatchMouseEvent', {
    type: 'mouseMoved',
    x: cx,
    y: cy,
  });
  await cdp.send('Input.dispatchMouseEvent', {
    type: 'mousePressed',
    x: cx,
    y: cy,
    button: 'left',
    clickCount: 1,
  });
  await cdp.send('Input.dispatchMouseEvent', {
    type: 'mouseReleased',
    x: cx,
    y: cy,
    button: 'left',
    clickCount: 1,
  });
  await sleep(650);
  return true;
}

async function capturePng(cdp, filename, recordedList) {
  await sleep(500);
  const { data } = await cdp.send('Page.captureScreenshot', { format: 'png' });
  const buf = Buffer.from(data, 'base64');
  const outPath = path.join(SCREENSHOTS_DIR, filename);
  fs.writeFileSync(outPath, buf);
  recordedList.push({
    file: path.relative(REPO_ROOT, outPath).replace(/\\/g, '/'),
    bytes: buf.length,
  });
  console.log(`[live-e2e] Captured ${filename} (${buf.length} bytes)`);
}

async function goBack(cdp) {
  const clicked = await clickLeafByLabel(cdp, /^(Atrás|Back)$/i, { optional: true });
  if (!clicked) {
    await cdp.send('Input.dispatchMouseEvent', {
      type: 'mousePressed',
      x: 28,
      y: 28,
      button: 'left',
      clickCount: 1,
    });
    await cdp.send('Input.dispatchMouseEvent', {
      type: 'mouseReleased',
      x: 28,
      y: 28,
      button: 'left',
      clickCount: 1,
    });
    await sleep(600);
  }
}

async function main() {
  const opts = parseArgs(process.argv.slice(2));
  fs.mkdirSync(SCREENSHOTS_DIR, { recursive: true });

  let tempWebDir = null;
  let tempProfileDir = null;
  let staticServer = null;
  let browserProc = null;
  let cdp = null;

  try {
    console.log('[live-e2e] Stage 1: Backend preflight against http://localhost:8080 ...');
    const preflight = await runBackendPreflight();

    let webRoot = opts.webDir;
    if (!webRoot) {
      tempWebDir = path.join(os.tmpdir(), `reamino_live_web_${process.pid}`);
      if (!opts.skipBuild) {
        buildFlutterWeb(tempWebDir);
      }
      webRoot = tempWebDir;
    }
    assert(
      fs.existsSync(path.join(webRoot, 'index.html')),
      `Web build missing index.html at ${webRoot}`,
    );

    console.log('[live-e2e] Stage 2: Starting ephemeral static server ...');
    staticServer = await startStaticServer(webRoot);

    tempProfileDir = fs.mkdtempSync(path.join(os.tmpdir(), 'reamino_chrome_'));
    const browserExe = findBrowserExecutable();
    console.log(`[live-e2e] Stage 3: Launching headless browser (${browserExe}) at about:blank ...`);
    const launched = await launchBrowser(browserExe, tempProfileDir);
    browserProc = launched.proc;

    // Attach CDP & enable domains BEFORE navigating so zero startup errors/requests are missed
    cdp = new CdpClient(launched.pageWsUrl);
    await cdp.connect();
    await cdp.send('Page.enable');
    await cdp.send('Runtime.enable');
    await cdp.send('Network.enable');
    await cdp.send('Emulation.setDeviceMetricsOverride', {
      width: 390,
      height: 844,
      deviceScaleFactor: 2,
      mobile: true,
    });
    await cdp.send('Page.navigate', { url: staticServer.url });

    const consoleErrors = [];
    const pageErrors = [];
    const http5xx = [];
    const apiErrors = [];
    const networkErrors = [];

    console.log('[live-e2e] Stage 4: Activating Flutter semantics & traversing views ...');
    await enableFlutterSemantics(cdp);
    await waitForLabel(cdp, 'Entrar a Nexus', 15000);

    const screenshots = [];

    // 1. Auth Dark & Light
    await capturePng(cdp, '01_auth_dark.png', screenshots);
    await clickLeafByLabel(cdp, 'Tema claro / oscuro');
    await capturePng(cdp, '02_auth_light.png', screenshots);
    await clickLeafByLabel(cdp, 'Tema claro / oscuro');

    // 2. Demo login -> Welcome -> Espacios Dark
    await clickLeafByLabel(cdp, 'Líder (ACM)');
    await sleep(1600);
    await clickLeafByLabel(cdp, /Bienvenido/i, { optional: true });
    await waitForLabel(cdp, 'Eventos', 12000);
    await capturePng(cdp, '03_home_espacios_dark.png', screenshots);

    // 3. Eventos Hub -> Event Detail + Scrolled OsmVenueMap -> Calendar Sync Sheet
    await clickLeafByLabel(cdp, 'Eventos', { exact: true });
    await waitForLabel(cdp, /Eventos, Anime|Publicar/, 10000);
    await capturePng(cdp, '04_events_hub_dark.png', screenshots);

    await clickLeafByLabel(cdp, /DevFest Cochabamba 2026/i);
    await waitForLabel(cdp, /Acerca del evento|Ubicación/i, 10000);
    await capturePng(cdp, '05_event_detail_map_dark.png', screenshots);

    await scrollDownToLabel(cdp, /^Mapa$/i);
    await waitForLabel(cdp, /OpenStreetMap/i, 5000);
    await sleep(900);
    await capturePng(cdp, '05b_event_detail_osm_map_dark.png', screenshots);

    await clickLeafByLabel(cdp, /Sincronizar calendario|Sincronizar/i);
    await waitForLabel(cdp, /Sincronizar evento/i, 8000);
    await waitForLabel(cdp, /Google Calendar/i, 5000);
    await capturePng(cdp, '06_calendar_sync_dark.png', screenshots);
    // Dismiss bottom sheet
    await cdp.send('Input.dispatchMouseEvent', {
      type: 'mousePressed',
      x: 195,
      y: 80,
      button: 'left',
      clickCount: 1,
    });
    await cdp.send('Input.dispatchMouseEvent', {
      type: 'mouseReleased',
      x: 195,
      y: 80,
      button: 'left',
      clickCount: 1,
    });
    await sleep(400);
    await goBack(cdp);
    await waitForLabel(cdp, 'Explorar', 8000);

    // 4. Explorar -> Community Feed
    await clickLeafByLabel(cdp, 'Explorar', { exact: true });
    await sleep(500);
    await capturePng(cdp, '07_explore_dark.png', screenshots);

    await clickLeafByLabel(cdp, /Anime & Manga/i);
    await waitForLabel(cdp, /Inicio|Chats|Wiki/i, 10000);
    await capturePng(cdp, '08_community_feed_dark.png', screenshots);
    // CommunityShellScreen uses a Drawer instead of BackButton; open Drawer & tap 'Cambiar de comunidad'
    await cdp.send('Input.dispatchMouseEvent', {
      type: 'mousePressed',
      x: 28,
      y: 28,
      button: 'left',
      clickCount: 1,
    });
    await cdp.send('Input.dispatchMouseEvent', {
      type: 'mouseReleased',
      x: 28,
      y: 28,
      button: 'left',
      clickCount: 1,
    });
    await waitForLabel(cdp, /Cambiar de comunidad/i, 8000);
    await clickLeafByLabel(cdp, /Cambiar de comunidad/i);
    await waitForLabel(cdp, 'Cuenta', 8000);

    // 5. Cuenta -> Store -> Checkout
    await clickLeafByLabel(cdp, 'Cuenta', { exact: true });
    await waitForLabel(cdp, 'Tienda y recompensas', 8000);
    await capturePng(cdp, '09_account_dark.png', screenshots);

    await clickLeafByLabel(cdp, 'Tienda y recompensas');
    await waitForLabel(cdp, /RE:AMINO REWARDS|Misiones diarias/i, 10000);
    await capturePng(cdp, '10_store_dark.png', screenshots);
    await goBack(cdp);
    await waitForLabel(cdp, 'Nexus Plus', 8000);

    await clickLeafByLabel(cdp, 'Nexus Plus');
    await waitForLabel(cdp, /1\. Elige tu plan/i, 10000);
    await capturePng(cdp, '11_checkout_dark.png', screenshots);
    await goBack(cdp);
    await waitForLabel(cdp, 'Más opciones', 8000);

    // 6. Light mode sweep on Cuenta, Eventos, Espacios
    await clickLeafByLabel(cdp, 'Más opciones');
    await waitForLabel(cdp, /Tema claro/i, 5000);
    await clickLeafByLabel(cdp, /Tema claro/i);
    await capturePng(cdp, '12_account_light.png', screenshots);
    await clickLeafByLabel(cdp, 'Eventos', { exact: true });
    await capturePng(cdp, '13_events_hub_light.png', screenshots);
    await clickLeafByLabel(cdp, 'Espacios', { exact: true });
    await capturePng(cdp, '14_home_espacios_light.png', screenshots);

    // Inspect recorded CDP events
    const requestUrls = new Map();
    for (const ev of cdp.events) {
      if (ev.method === 'Network.requestWillBeSent') {
        const reqId = ev.params?.requestId;
        const url = ev.params?.request?.url;
        if (reqId && url) requestUrls.set(reqId, url);
      } else if (ev.method === 'Runtime.consoleAPICalled' && ev.params?.type === 'error') {
        consoleErrors.push(
          (ev.params.args || []).map((a) => a.value ?? a.description ?? '').join(' '),
        );
      } else if (ev.method === 'Runtime.exceptionThrown') {
        pageErrors.push(ev.params?.exceptionDetails?.text || 'Uncaught exception');
      } else if (ev.method === 'Network.responseReceived') {
        const resp = ev.params?.response;
        if (!resp) continue;
        if (resp.status >= 500) {
          http5xx.push({ url: resp.url, status: resp.status });
        }
        if (resp.url.startsWith(BACKEND_URL) && resp.status >= 400) {
          apiErrors.push({ url: resp.url, status: resp.status });
        }
      } else if (ev.method === 'Network.loadingFailed') {
        const reqId = ev.params?.requestId;
        const url = (reqId && requestUrls.get(reqId)) || '';
        if (url.startsWith(BACKEND_URL) || url.startsWith(staticServer.url)) {
          networkErrors.push({
            url,
            errorText: ev.params?.errorText || 'loadingFailed',
            type: ev.params?.type || 'unknown',
          });
        }
      }
    }

    const report = {
      timestamp: new Date().toISOString(),
      viewport: { width: 390, height: 844, deviceScaleFactor: 2 },
      preflight,
      screenshots,
      consoleErrors,
      pageErrors,
      http5xx,
      apiErrors,
      networkErrors,
      passed:
        consoleErrors.length === 0 &&
        pageErrors.length === 0 &&
        http5xx.length === 0 &&
        apiErrors.length === 0 &&
        networkErrors.length === 0 &&
        screenshots.length === EXPECTED_SCREENSHOT_COUNT,
    };

    fs.writeFileSync(REPORT_PATH, `${JSON.stringify(report, null, 2)}\n`);
    console.log(`[live-e2e] Wrote ${REPORT_PATH}`);

    assert(report.passed, `Live E2E reported errors: ${JSON.stringify(report, null, 2)}`);
    console.log(
      `[live-e2e] PASS (${screenshots.length}/${EXPECTED_SCREENSHOT_COUNT} screenshots captured, 0 errors).`,
    );
  } finally {
    cdp?.close();
    if (browserProc && !browserProc.killed) {
      try {
        if (process.platform === 'win32' && browserProc.pid) {
          spawnSync('taskkill', ['/T', '/F', '/PID', String(browserProc.pid)], {
            stdio: 'ignore',
          });
        } else {
          browserProc.kill('SIGKILL');
        }
      } catch (_) {}
      await sleep(400);
    }
    if (staticServer?.server) {
      await new Promise((resolve) => staticServer.server.close(resolve));
    }
    for (const dir of [tempProfileDir, tempWebDir]) {
      if (dir && fs.existsSync(dir)) {
        try {
          fs.rmSync(dir, {
            recursive: true,
            force: true,
            maxRetries: 6,
            retryDelay: 200,
          });
        } catch (_) {}
      }
    }
  }
}

main().catch((err) => {
  console.error('[live-e2e] FAILED:', err);
  process.exit(1);
});
