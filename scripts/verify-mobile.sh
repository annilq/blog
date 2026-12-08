#!/usr/bin/env bash
# 375px 移动端回归基线（direction A）
# ---------------------------------------------------------------
# 唯一接缝：headless Chrome CDP 的 Emulation.setDeviceMetricsOverride（真 375px，
# 不是 CLI --window-size 被夹到的 500px）。断言单列、五张卡片可扫读、触控目标
# ≥50px、无横向溢出、展品面板为底部 sheet。不做像素 diff。
# 127.0.0.1 only、dummy NEXTAUTH_SECRET、端口 3107、开跑前清 3102–3112。
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
PORT=3107
BASE="http://127.0.0.1:${PORT}"
DEV_LOG="/tmp/mobile-dev-${PORT}.log"
UDIR="$(mktemp -d /tmp/mobile-chrome.XXXXXX)"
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
  echo "[setup] NEXTAUTH_SECRET=mobile-harness-dummy-secret pnpm dev --port ${PORT} --hostname 127.0.0.1"
  (cd "$ROOT" && NEXTAUTH_SECRET=mobile-harness-dummy-secret pnpm dev --port "$PORT" --hostname 127.0.0.1) >"$DEV_LOG" 2>&1 &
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
const port = 9900 + (process.pid % 100);
const profile = `/tmp/mobile-cdp-${process.pid}`;
const proc = spawn(chrome, [
  '--headless', '--disable-gpu', '--no-sandbox', '--disable-dev-shm-usage', '--hide-scrollbars',
  `--remote-debugging-port=${port}`, `--user-data-dir=${profile}`, 'about:blank'
], { stdio: 'ignore' });
const sleep = ms => new Promise(r => setTimeout(r, ms));
let fail = 0;
const ok = label => console.log('PASS ' + label);
const bad = (label, detail) => { console.log('FAIL ' + label + (detail !== undefined ? ' :: ' + JSON.stringify(detail) : '')); fail = 1; };
const check = (cond, label, detail) => cond ? ok(label) : bad(label, detail);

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
  const goto = async url => { await send('Page.enable'); await send('Page.navigate', { url }); await sleep(5000); };

  await send('Runtime.enable');
  await send('Emulation.setDeviceMetricsOverride', { width: 375, height: 800, deviceScaleFactor: 1, mobile: true });
  await goto(`${base}/`);

  const m = JSON.parse(await evaluate(`(() => {
    const hero = document.querySelector('.pf-hero');
    const grid = document.querySelector('.pf-work-grid');
    const cards = Array.from(document.querySelectorAll('[data-portfolio-card]'));
    const tappable = Array.from(document.querySelectorAll('.pf-btn, .pf-topbar__link, a[href^="mailto:"], [data-portfolio-card], [data-contact-bubble]'));
    const rects = cards.map(e => { const r = e.getBoundingClientRect(); return { left: r.left, right: r.right, top: r.top, h: r.height, w: r.width }; });
    const tap = tappable.filter(e => e.getClientRects().length > 0)
      .map(e => { const r = e.getBoundingClientRect(); return { sel: e.getAttribute('data-contact-bubble') !== null ? 'bubble' : (e.className || e.tagName), h: r.height }; });
    const small = Array.from(document.querySelectorAll('[data-portfolio-home] *')).filter(e => {
      if (!e.getClientRects().length) return false;
      const hasText = Array.prototype.some.call(e.childNodes, n => n.nodeType === 3 && n.textContent.trim());
      if (!hasText) return false;
      const px = parseFloat(getComputedStyle(e).fontSize);
      return !isNaN(px) && px < 13;
    }).map(e => (e.className || e.tagName) + '=' + getComputedStyle(e).fontSize);
    return JSON.stringify({
      innerW: innerWidth, scrollW: document.documentElement.scrollWidth,
      heroCols: getComputedStyle(hero).gridTemplateColumns.split(' ').length,
      gridCols: getComputedStyle(grid).gridTemplateColumns.split(' ').length,
      avatarTop: document.querySelector('.pf-avatar').getBoundingClientRect().top,
      heroTextBottom: document.querySelector('.pf-hero h1').getBoundingClientRect().bottom,
      rects, tap, small,
      bubble: !!document.querySelector('[data-contact-bubble]'),
      bodyText: document.body.innerText
    });
  })()`));

  console.log('== 375px 布局 ==');
  check(m.innerW === 375, 'CDP 视口确为 375px', m.innerW);
  check(m.scrollW <= m.innerW + 1, '375px 无横向溢出', { scrollW: m.scrollW, innerW: m.innerW });
  check(m.heroCols === 1 && m.avatarTop >= m.heroTextBottom, 'Hero 单列：立绘在文字下方', { cols: m.heroCols, avatarTop: m.avatarTop, textBottom: m.heroTextBottom });
  check(m.gridCols === 1, '项目卡片单列', m.gridCols);
  check(m.rects.length === 5, '五张卡片全部在 DOM', m.rects.length);
  check(m.rects.every(r => r.left >= -1 && r.right <= m.innerW + 1 && r.w > 0),
    '五张卡片都在视口内、可读可扫', m.rects.map(r => [Math.round(r.left), Math.round(r.right)]));
  check(m.rects.every((r, i) => i === 0 || r.top > m.rects[i - 1].top), '五张卡片纵向依次排列', m.rects.map(r => Math.round(r.top)));
  check(m.small.length === 0, '首页可见文字计算字号 ≥ 13px', m.small.slice(0, 8));
  const short = m.tap.filter(t => t.h < 50);
  check(short.length === 0, '所有按钮 / 卡片 / 气泡触控目标 ≥ 50px', short.slice(0, 8));
  check(m.bubble === true, '375px 联系气泡常驻');
  check(!/商品|不单卖|不是展品/.test(m.bodyText), '375px 无禁用文案');

  // 首屏视图（点击卡片前）：用于人工查看 Hero 在 375px 的排版。
  const topShot = await send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false });
  fs.writeFileSync(`${root}/scripts/mobile-real375-top.png`, Buffer.from(topShot.result.data, 'base64'));

  console.log('== 375px 面板底部 sheet ==');
  await evaluate(`(() => { const c = document.querySelector('[data-portfolio-card]'); c.focus(); c.click(); })()`);
  let opened = false;
  for (let i = 0; i < 40; i++) { if (await evaluate(`!!document.querySelector('[data-exhibit-modal="true"]')`)) { opened = true; break; } await sleep(150); }
  check(opened, '点击卡片打开面板');
  if (opened) {
    // 面板有 0.32s 的 rise-in 动画，等动画落定再量几何，避免量到 translateY(100%) 的起始帧。
    await sleep(700);
    const sheet = JSON.parse(await evaluate(`(() => {
      const p = document.querySelector('.ex-modal__panel'); const r = p.getBoundingClientRect(); const cs = getComputedStyle(p);
      return JSON.stringify({ left: r.left, right: r.right, top: r.top, bottom: r.bottom, innerW: innerWidth, innerH: innerHeight, radius: cs.borderTopLeftRadius });
    })()`));
    check(Math.abs(sheet.left) < 2 && Math.abs(sheet.right - sheet.innerW) < 2 && Math.abs(sheet.bottom - sheet.innerH) < 2 && sheet.top > 0,
      '面板贴底、铺满宽度（底部 sheet）', sheet);
    check(parseFloat(sheet.radius) >= 18, 'sheet 顶部圆角保留', sheet.radius);
  }

  await evaluate(`document.dispatchEvent(new KeyboardEvent('keydown',{key:'Escape',bubbles:true}))`);
  for (let i = 0; i < 40; i++) { if (!(await evaluate(`!!document.querySelector('[data-exhibit-modal="true"]')`))) break; await sleep(150); }
  const shot = await send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false });
  fs.writeFileSync(`${root}/scripts/mobile-real375.png`, Buffer.from(shot.result.data, 'base64'));
  console.log('[setup] screenshot: scripts/mobile-real375.png');

  ws.close(); proc.kill();
  console.log(fail ? 'CDP_FAILURES=1' : 'CDP_FAILURES=0');
  process.exit(fail ? 1 : 0);
})().catch(e => { console.error('[cdp] ' + e.message); proc.kill(); process.exit(1); });
NODE
if [ $? -ne 0 ]; then echo "== 375px 移动端: FAIL =="; exit 1; fi
echo "== 375px 移动端: PASS =="
exit 0
