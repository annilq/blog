#!/usr/bin/env bash
# 主题可读性回归基线（direction A）
# ---------------------------------------------------------------
# 作品集首页全靠语义 token 上色，深浅切换不应出现「半明半暗」接缝。
# 唯一接缝：headless Chrome CDP，真读计算样式并算 WCAG 对比度。不做像素 diff。
# 127.0.0.1 only、dummy NEXTAUTH_SECRET、端口 3106、开跑前清 3102–3112。
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
PORT=3106
BASE="http://127.0.0.1:${PORT}"
DEV_LOG="/tmp/dark-mode-dev-${PORT}.log"
UDIR="$(mktemp -d /tmp/dark-mode-chrome.XXXXXX)"
DEV_PID=""; STARTED=0

cleanup() {
  if [ "$STARTED" = "1" ] && [ -n "$DEV_PID" ]; then kill "$DEV_PID" 2>/dev/null || true; fi
  rm -rf "$UDIR"
}
trap cleanup EXIT

echo "== 清理共享 .next 的 harness dev server（3102–3112） =="
for p in 3102 3103 3104 3105 3106 3107 3112; do
  pids="$(lsof -nP -iTCP:"$p" -sTCP:LISTEN -t 2>/dev/null | tr '\n' ' ' || true)"
  if [ -n "$pids" ]; then echo "[setup] kill port $p: $pids"; kill $pids 2>/dev/null || true; fi
done
sleep 1

if ! curl -4 -fsS --max-time 3 "$BASE/" >/dev/null 2>&1; then
  echo "[setup] NEXTAUTH_SECRET=dark-mode-harness-dummy-secret pnpm dev --port ${PORT} --hostname 127.0.0.1"
  (cd "$ROOT" && NEXTAUTH_SECRET=dark-mode-harness-dummy-secret pnpm dev --port "$PORT" --hostname 127.0.0.1) >"$DEV_LOG" 2>&1 &
  DEV_PID=$!; STARTED=1
  ready=0
  for _ in $(seq 1 120); do
    if curl -4 -fsS --max-time 3 "$BASE/" >/dev/null 2>&1; then ready=1; break; fi
    sleep 1
  done
  if [ "$ready" != "1" ]; then echo "FAIL dev server did not become ready at ${BASE}"; tail -40 "$DEV_LOG" 2>/dev/null || true; exit 1; fi
fi
echo "[setup] dev server reachable at ${BASE}"

if [ ! -x "$CHROME" ]; then echo "FAIL headless Chrome not found at $CHROME"; exit 1; fi

node - "$BASE" "$CHROME" "$ROOT" <<'NODE'
const { spawn } = require('node:child_process');
const fs = require('node:fs');
const [base, chrome, root] = process.argv.slice(2);
const port = 9800 + (process.pid % 100);
const profile = `/tmp/dark-theme-cdp-${process.pid}`;
const proc = spawn(chrome, [
  '--headless', '--disable-gpu', '--no-sandbox', '--disable-dev-shm-usage', '--hide-scrollbars',
  `--remote-debugging-port=${port}`, `--user-data-dir=${profile}`, 'about:blank'
], { stdio: 'ignore' });
const sleep = ms => new Promise(r => setTimeout(r, ms));
let fail = 0;
const ok = label => console.log('PASS ' + label);
const bad = (label, detail) => { console.log('FAIL ' + label + (detail !== undefined ? ' :: ' + JSON.stringify(detail) : '')); fail = 1; };
const check = (cond, label, detail) => cond ? ok(label) : bad(label, detail);
const parse = css => {
  const v = (css || '').match(/[\d.]+/g) || [];
  return { r: Number(v[0]) || 0, g: Number(v[1]) || 0, b: Number(v[2]) || 0, a: v.length > 3 ? Number(v[3]) : 1 };
};
const lum = css => {
  const c = typeof css === 'string' ? parse(css) : css;
  if (!c) return null;
  const ch = [c.r, c.g, c.b].map(x => {
    x /= 255; return x <= 0.03928 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4);
  });
  return 0.2126 * ch[0] + 0.7152 * ch[1] + 0.0722 * ch[2];
};
const ratio = (fg, bg) => {
  const a = lum(fg), b = lum(bg);
  if (a === null || b === null) return null;
  return (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05);
};

(async () => {
  let target;
  for (let i = 0; i < 60; i++) {
    try {
      const r = await fetch(`http://127.0.0.1:${port}/json/new?about:blank`, { method: 'PUT' });
      if (r.ok) { target = await r.json(); break; }
    } catch (e) {}
    await sleep(200);
  }
  if (!target) throw new Error('CDP target unavailable');
  const ws = new WebSocket(target.webSocketDebuggerUrl);
  let id = 0; const pending = new Map();
  ws.onmessage = ev => {
    const m = JSON.parse(ev.data);
    if (m.id && pending.has(m.id)) { pending.get(m.id)(m); pending.delete(m.id); }
  };
  await new Promise(r => ws.onopen = r);
  const send = (method, params = {}) => new Promise(res => {
    const i = ++id; pending.set(i, res); ws.send(JSON.stringify({ id: i, method, params }));
  });
  const evaluate = async expr => {
    const r = await send('Runtime.evaluate', { expression: expr, returnByValue: true, awaitPromise: true });
    if (r.result && r.result.exceptionDetails) throw new Error(r.result.exceptionDetails.text);
    return r.result && r.result.result ? r.result.result.value : undefined;
  };
  const setTheme = async theme => {
    await send('Page.enable');
    await send('Page.navigate', { url: `${base}/` });
    await sleep(3500);
    await evaluate(`localStorage.setItem('theme','${theme}')`);
    await send('Page.reload', { ignoreCache: true });
    await sleep(4500);
  };
  await send('Runtime.enable');
  await send('Emulation.setDeviceMetricsOverride', { width: 1440, height: 1000, deviceScaleFactor: 1, mobile: false });

  const metricsExpr = `(() => {
    const parseCss = css => {
      const v = (css || '').match(/[\\d.]+/g) || [];
      return { r: Number(v[0]) || 0, g: Number(v[1]) || 0, b: Number(v[2]) || 0, a: v.length > 3 ? Number(v[3]) : 1 };
    };
    const rootBg = () => {
      const h = getComputedStyle(document.documentElement).backgroundColor;
      if (h !== 'rgba(0, 0, 0, 0)' && h !== 'transparent') return parseCss(h);
      return parseCss(getComputedStyle(document.body).backgroundColor);
    };
    const bgOf = el => {
      const cs = getComputedStyle(el);
      const own = cs.backgroundColor;
      const parent = el.parentElement ? bgOf(el.parentElement) : rootBg();
      if (own === 'rgba(0, 0, 0, 0)' || own === 'transparent') return parent;
      const c = parseCss(own);
      if (c.a >= 1) return c;
      return { r: c.r * c.a + parent.r * (1 - c.a),
               g: c.g * c.a + parent.g * (1 - c.a),
               b: c.b * c.a + parent.b * (1 - c.a), a: 1 };
    };
    const str = c => 'rgb(' + Math.round(c.r) + ', ' + Math.round(c.g) + ', ' + Math.round(c.b) + ')';
    const c = sel => { const e = document.querySelector(sel); return e ? getComputedStyle(e).color : null; };
    const b = sel => { const e = document.querySelector(sel); return e ? str(bgOf(e)) : null; };
    const htmlBg = getComputedStyle(document.documentElement).backgroundColor;
    const bodyBg = getComputedStyle(document.body).backgroundColor;
    const whiteSections = Array.from(document.querySelectorAll('[data-portfolio-home] section, [data-portfolio-home] > header'))
      .filter(e => /rgba\\(255, 255, 255|rgb\\(255, 255, 255/.test(getComputedStyle(e).backgroundColor)).length;
    return JSON.stringify({
      theme: document.documentElement.getAttribute('data-joy-color-scheme'),
      htmlBg, bodyBg, whiteSections,
      bubble: !!document.querySelector('[data-contact-bubble]'),
      bubbleColor: c('[data-contact-bubble]'),
      heroTitle: { fg: c('.pf-hero h1'), bg: b('.pf-hero') },
      heroLead: { fg: c('.pf-lead'), bg: b('.pf-hero') },
      heroEm: { fg: c('.pf-hero h1 em'), bg: b('.pf-hero') },
      cardName: { fg: c('.pf-card__name'), bg: b('.pf-card') },
      cardDesc: { fg: c('.pf-card__desc'), bg: b('.pf-card') },
      featured: { fg: c('.pf-card--featured .pf-card__name'), bg: b('.pf-card--featured') },
      capTag: { fg: c('.pf-cap .pf-tag'), bg: b('.pf-cap .pf-tag') },
      contactTitle: { fg: c('.pf-contact__title'), bg: b('.pf-contact') },
      contactMeta: { fg: c('.pf-contact__meta'), bg: b('.pf-contact') },
      btn: { fg: c('.pf-btn--primary'), bg: b('.pf-btn--primary') },
      cards: document.querySelectorAll('[data-portfolio-card]').length,
      bodyText: document.body.innerText
    });
  })()`;

  for (const theme of ['light', 'dark']) {
    console.log(`== ${theme} 主题：可读性 / 无接缝 ==`);
    await setTheme(theme);
    const m = JSON.parse(await evaluate(metricsExpr));
    check(m.theme === theme, `${theme} 主题属性写在 <html>`, m.theme);
    check(m.htmlBg === m.bodyBg || m.htmlBg === 'rgba(0, 0, 0, 0)', `[${theme}] body 与 html 同底色（无半明半暗接缝）`, { html: m.htmlBg, body: m.bodyBg });
    check(m.whiteSections === 0, `[${theme}] 首页各区无写死白底`, m.whiteSections);
    check(m.cards === 5 && !/商品|不单卖|不是展品/.test(m.bodyText), `[${theme}] 五张卡片且无禁用文案`);
    check(m.bubble === true, `[${theme}] 联系气泡常驻`);
    const targets = [
      ['Hero 标题', m.heroTitle], ['Hero 正文', m.heroLead], ['Hero 强调', m.heroEm],
      ['卡片标题', m.cardName], ['卡片描述', m.cardDesc], ['精选卡标题', m.featured],
      ['能力标签', m.capTag], ['联系条标题', m.contactTitle], ['联系条说明', m.contactMeta],
      ['主按钮', m.btn],
    ];
    for (const [label, pair] of targets) {
      const r = ratio(pair.fg, pair.bg);
      check(r !== null && r >= 4.5, `[${theme}] ${label} 对比度 ≥ 4.5:1`, { fg: pair.fg, bg: pair.bg, ratio: r && Number(r.toFixed(2)) });
    }
    const bub = ratio(m.bubbleColor, m.bodyBg);
    check(bub !== null && bub >= 3, `[${theme}] 气泡图标对比度 ≥ 3:1`, { fg: m.bubbleColor, bg: m.bodyBg, ratio: bub && Number(bub.toFixed(2)) });
    const shot = await send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false });
    fs.writeFileSync(`${root}/scripts/dark-mode-${theme}.png`, Buffer.from(shot.result.data, 'base64'));
  }
  console.log('[setup] screenshots: scripts/dark-mode-{light,dark}.png');

  ws.close(); proc.kill();
  console.log(fail ? 'CDP_FAILURES=1' : 'CDP_FAILURES=0');
  process.exit(fail ? 1 : 0);
})().catch(e => { console.error('[cdp] ' + e.message); proc.kill(); process.exit(1); });
NODE
if [ $? -ne 0 ]; then echo "== 主题可读性: FAIL =="; exit 1; fi
echo "== 主题可读性: PASS =="
exit 0
