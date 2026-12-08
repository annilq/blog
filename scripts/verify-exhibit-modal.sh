#!/usr/bin/env bash
# 作品优先首页 · 展品面板回归基线（direction A）
# ---------------------------------------------------------------
# 唯一接缝：headless Chrome CDP。真点五张卡片 → 同一个 ExhibitModal 五段面板；
# 三条关闭路径（头部关闭 / 遮罩 / Escape）；关闭后焦点回到原卡片。
# 127.0.0.1 only、dummy NEXTAUTH_SECRET、端口 3103、开跑前清 3102–3112。
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
PORT=3103
BASE="http://127.0.0.1:${PORT}"
DEV_LOG="/tmp/exhibit-modal-dev-${PORT}.log"
UDIR="$(mktemp -d /tmp/exhibit-modal-chrome.XXXXXX)"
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
  echo "[setup] NEXTAUTH_SECRET=exhibit-modal-harness-dummy-secret pnpm dev --port ${PORT} --hostname 127.0.0.1"
  (cd "$ROOT" && NEXTAUTH_SECRET=exhibit-modal-harness-dummy-secret pnpm dev --port "$PORT" --hostname 127.0.0.1) >"$DEV_LOG" 2>&1 &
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
const port = 9600 + (process.pid % 100);
const profile = `/tmp/exhibit-cdp-${process.pid}`;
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
  const metrics = (w, h, mobile) => send('Emulation.setDeviceMetricsOverride',
    { width: w, height: h, deviceScaleFactor: 1, mobile });
  const goto = async url => { await send('Page.enable'); await send('Page.navigate', { url }); await sleep(4500); };
  const modalOpen = () => evaluate(`!!document.querySelector('[data-exhibit-modal="true"]')`);
  const waitOpen = async () => { for (let i = 0; i < 40; i++) { if (await modalOpen()) return true; await sleep(150); } return false; };
  const waitClosed = async () => { for (let i = 0; i < 40; i++) { if (!(await modalOpen())) return true; await sleep(150); } return false; };

  await send('Runtime.enable');
  await metrics(1440, 1000, false);
  await goto(`${base}/`);
  check(await evaluate(`!!document.querySelector('[data-portfolio-home]')`), '首页作品集首屏渲染');

  const ids = ['card-market-nextjs', 'card-market', 'openedu', 'basketball-highlights', 'chat-ollama'];
  const wantSections = 'positioning,story,stack,shots,exit';
  const wantGroups = '前端,后端,基础设施';
  for (const exId of ids) {
    const clicked = await evaluate(`(() => {
      const card = document.querySelector('[data-portfolio-card][data-open-exhibit="${exId}"]');
      if (!card) return false;
      card.focus(); card.click(); return true;
    })()`);
    check(clicked === true, `卡片 ${exId} 存在且可点击`);
    const opened = await waitOpen();
    check(opened, `点击卡片 ${exId} 打开面板`);
    if (!opened) continue;
    // 面板挂载后焦点由 requestAnimationFrame 交给关闭按钮，等一拍再读，避免抢跑。
    for (let i = 0; i < 30; i++) {
      if (await evaluate(`document.activeElement?.getAttribute('data-exit') === 'close-head'`)) break;
      await sleep(100);
    }
    const m = JSON.parse(await evaluate(`(() => {
      const p = document.querySelector('[data-exhibit-modal="true"]');
      const sections = Array.from(p.querySelectorAll('[data-section]')).map(e => e.getAttribute('data-section')).join(',');
      const groups = Array.from(p.querySelectorAll('[data-stack-group]')).map(e => e.getAttribute('data-stack-group')).join(',');
      return JSON.stringify({
        bound: p.querySelector('[data-exhibit-id]')?.getAttribute('data-exhibit-id'),
        sections, groups,
        shots: !!p.querySelector('[data-shots-scroll="true"]'),
        forms: p.querySelectorAll('form').length,
        title: p.querySelector('#ex-modal-title')?.textContent || '',
        focus: document.activeElement?.getAttribute('data-exit') || '',
        term: /商品/.test(p.textContent)
      });
    })()`));
    check(m.bound === exId, `面板 ${exId} 绑定正确数据`, m.bound);
    check(m.sections === wantSections, `面板 ${exId} 恰好五段且段序一致`, m.sections);
    check(m.groups === wantGroups, `面板 ${exId} 技术栈分三组`, m.groups);
    check(m.shots === true, `面板 ${exId} 截图横滑容器存在`);
    check(m.forms === 0 && !m.term, `面板 ${exId} 无表单 / 无禁用术语`);
    check(m.title === exId, `面板 ${exId} 标题来自 exhibits.ts`, m.title);
    check(m.focus === 'close-head', `面板 ${exId} 打开后焦点到关闭按钮`, m.focus);

    // 三条关闭路径 + 焦点返回（在第一张卡片上逐条验证）
    if (exId === ids[0]) {
      const paths = [
        ['头部关闭按钮', `document.querySelector('[data-exit="close-head"]').click()`],
        ['遮罩点击', `document.querySelector('[data-ex-modal-backdrop]').click()`],
        ['Escape 键', `document.dispatchEvent(new KeyboardEvent('keydown',{key:'Escape',bubbles:true}))`],
      ];
      for (const [label, action] of paths) {
        // 重新打开（若上一条路径已关闭）
        if (!(await modalOpen())) {
          await evaluate(`(() => { const c = document.querySelector('[data-portfolio-card][data-open-exhibit="${exId}"]'); c.focus(); c.click(); })()`);
          await waitOpen();
        }
        await evaluate(action);
        const closed = await waitClosed();
        check(closed, `关闭路径：${label}`);
        const restored = await evaluate(`(() => {
          const c = document.querySelector('[data-portfolio-card][data-open-exhibit="${exId}"]');
          return document.activeElement === c;
        })()`);
        check(restored === true, `关闭路径：${label} 后焦点回到原卡片`);
      }
    } else {
      await evaluate(`document.dispatchEvent(new KeyboardEvent('keydown',{key:'Escape',bubbles:true}))`);
      await waitClosed();
    }
  }

  // 深链接缝：?exhibit=<id> 仍打开同一个组件
  await goto(`${base}/?exhibit=openedu`);
  const deep = await waitOpen();
  check(deep, '深链 ?exhibit=openedu 打开同一个面板');
  if (deep) {
    const bound = await evaluate(`document.querySelector('[data-exhibit-id]')?.getAttribute('data-exhibit-id')`);
    check(bound === 'openedu', '深链面板绑定 openedu', bound);
    await evaluate(`document.dispatchEvent(new KeyboardEvent('keydown',{key:'Escape',bubbles:true}))`);
    await waitClosed();
  }

  await goto(`${base}/`);
  const noneOpen = await modalOpen();
  check(noneOpen === false, '未点击时面板不渲染');

  // 截图：桌面 + 移动端底部 sheet（CDP 可给真 375px）
  await metrics(1440, 1000, false);
  await goto(`${base}/?exhibit=card-market-nextjs`);
  await waitOpen();
  let shot = await send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false });
  fs.writeFileSync(`${root}/scripts/exhibit-modal-desktop.png`, Buffer.from(shot.result.data, 'base64'));
  await metrics(375, 800, true);
  await goto(`${base}/?exhibit=card-market-nextjs`);
  await waitOpen();
  await sleep(700); // 等底部 sheet 的 rise-in 动画落定
  const sheet = JSON.parse(await evaluate(`(() => {
    const p = document.querySelector('.ex-modal__panel');
    const r = p.getBoundingClientRect();
    const cs = getComputedStyle(p);
    return JSON.stringify({ left: r.left, right: r.right, bottom: r.bottom, w: r.width,
      innerW: innerWidth, innerH: innerHeight, radius: cs.borderTopLeftRadius });
  })()`));
  check(Math.abs(sheet.left) < 2 && Math.abs(sheet.right - sheet.innerW) < 2 && Math.abs(sheet.bottom - sheet.innerH) < 2,
    '375px 面板为底部 sheet（铺满宽度贴底）', sheet);
  check(parseFloat(sheet.radius) >= 18, '375px sheet 顶部圆角保留', sheet.radius);
  shot = await send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false });
  fs.writeFileSync(`${root}/scripts/exhibit-modal-sheet.png`, Buffer.from(shot.result.data, 'base64'));
  console.log('[setup] screenshots: scripts/exhibit-modal-{desktop,sheet}.png');

  ws.close(); proc.kill();
  console.log(fail ? 'CDP_FAILURES=1' : 'CDP_FAILURES=0');
  process.exit(fail ? 1 : 0);
})().catch(e => { console.error('[cdp] ' + e.message); proc.kill(); process.exit(1); });
NODE
if [ $? -ne 0 ]; then echo "== 展品面板: FAIL =="; exit 1; fi
echo "== 展品面板: PASS =="
exit 0
