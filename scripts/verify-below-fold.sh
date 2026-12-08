#!/usr/bin/env bash
# 44rem 纪律回归基线（direction A）
# ---------------------------------------------------------------
# 旧首页：整宽店铺首屏 + 紧随其后的 44rem 下方内容区。新首页：作品集自己的
# 1120px 容器，main 内不再有 44rem 正文容器；内页仍保持 44rem 文本纪律。
# 唯一接缝：headless Chrome CDP（计算样式 + DOM + 横向溢出）。不做像素 diff。
# 127.0.0.1 only、dummy NEXTAUTH_SECRET、端口 3105、开跑前清 3102–3112。
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
PORT=3105
BASE="http://127.0.0.1:${PORT}"
DEV_LOG="/tmp/below-fold-dev-${PORT}.log"
UDIR="$(mktemp -d /tmp/below-fold-chrome.XXXXXX)"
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
  echo "[setup] NEXTAUTH_SECRET=below-fold-harness-dummy-secret pnpm dev --port ${PORT} --hostname 127.0.0.1"
  (cd "$ROOT" && NEXTAUTH_SECRET=below-fold-harness-dummy-secret pnpm dev --port "$PORT" --hostname 127.0.0.1) >"$DEV_LOG" 2>&1 &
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
const port = 9700 + (process.pid % 100);
const profile = `/tmp/below-fold-cdp-${process.pid}`;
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
  const goto = async url => { await send('Page.enable'); await send('Page.navigate', { url }); await sleep(4500); };

  await send('Runtime.enable');
  await send('Emulation.setDeviceMetricsOverride', { width: 1440, height: 900, deviceScaleFactor: 1, mobile: false });

  console.log('== 首页：44rem 纪律已撤下 ==');
  await goto(`${base}/`);
  const home = JSON.parse(await evaluate(`(() => {
    const wrap = document.querySelector('[data-portfolio-home]');
    const cs = getComputedStyle(wrap);
    return JSON.stringify({
      hasHome: !!wrap,
      maxWidth: cs.maxWidth,
      mainTextContainers: document.querySelectorAll('main .max-w-content, main [class*="max-w-content"]').length,
      cards: document.querySelectorAll('[data-portfolio-card]').length,
      shopStage: !!document.querySelector('[data-shop-stage]'),
      belowFold: !!document.querySelector('[data-below-fold]'),
      scrollW: document.documentElement.scrollWidth, innerW: innerWidth,
      sections: ['work','contact'].every(id => !!document.getElementById(id))
    });
  })()`));
  check(home.hasHome, '首页渲染作品集容器');
  check(home.maxWidth === '1120px', '首页容器为 1120px，不是 44rem', home.maxWidth);
  check(home.mainTextContainers === 0, 'main 内没有 44rem 正文容器', home.mainTextContainers);
  check(home.cards === 5 && home.sections, '五张卡片与两个锚点区齐全');
  check(!home.shopStage && !home.belowFold, '旧舞台与下方 DOM 区均已移除');
  check(home.scrollW <= home.innerW + 1, '首页无横向溢出', { scrollW: home.scrollW, innerW: home.innerW });

  console.log('== 内页：44rem 纪律仍在 ==');
  for (const route of ['/post', '/thoughts', '/book', '/profile']) {
    await goto(`${base}${route}`);
    const inner = JSON.parse(await evaluate(`(() => {
      const el = document.querySelector('.max-w-content');
      return JSON.stringify({
        present: !!el,
        maxWidth: el ? getComputedStyle(el).maxWidth : '',
        shopStage: !!document.querySelector('[data-shop-stage]'),
        belowFold: !!document.querySelector('[data-below-fold]'),
        scrollW: document.documentElement.scrollWidth, innerW: innerWidth
      });
    })()`));
    check(inner.present && inner.maxWidth === '704px', `${route} 仍用 44rem 正文容器`, inner);
    check(!inner.shopStage && !inner.belowFold, `${route} 没有旧店铺结构（零改动）`);
    check(inner.scrollW <= inner.innerW + 1, `${route} 无横向溢出`, { scrollW: inner.scrollW, innerW: inner.innerW });
  }

  await goto(`${base}/`);
  const shot = await send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false });
  fs.writeFileSync(`${root}/scripts/below-fold-home.png`, Buffer.from(shot.result.data, 'base64'));
  console.log('[setup] screenshot: scripts/below-fold-home.png');

  ws.close(); proc.kill();
  console.log(fail ? 'CDP_FAILURES=1' : 'CDP_FAILURES=0');
  process.exit(fail ? 1 : 0);
})().catch(e => { console.error('[cdp] ' + e.message); proc.kill(); process.exit(1); });
NODE
if [ $? -ne 0 ]; then echo "== 44rem 纪律: FAIL =="; exit 1; fi
echo "== 44rem 纪律: PASS =="
exit 0
