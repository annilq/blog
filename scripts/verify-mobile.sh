#!/usr/bin/env bash
# 工单 07 · 移动端 375px 适配回归基线
# ---------------------------------------------------------------
# 红→绿都跑同一条命令：先起（或复用）3107 上的 pnpm dev，再用系统 Chrome
# 的 --dump-dom 做计算样式 / 几何断言，--screenshot 留视觉证据。
# · file:// fixture：用固定 375×800 容器把几何钉死（CLI 视口被夹到 500px，
#   仍在 640px 断点内，媒体查询与真机一致），断言柜台 47%、双列货架、气泡、
#   触控目标、无横向溢出、底部 sheet、减弱动效、下方 44rem 两列。
# · 线上 /：断言真实组件里五件展品 / 导航物件 / 气泡 / 店员招手标记存在。
# 不引入测试框架，不做像素 diff。
# 注意：不能开 pipefail —— grep -q 命中即退出会让 printf 收到 SIGPIPE。
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
PORT=3107
BASE="http://127.0.0.1:${PORT}"
FIXTURE="file://${ROOT}/scripts/mobile-fixture.html"
DEV_LOG=/tmp/mobile-dev-${PORT}.log
STARTED=0
DEV_PID=""
UDIR="$(mktemp -d /tmp/mobile-chrome.XXXXXX)"
CHROME_FLAGS=(--headless --disable-gpu --no-sandbox --disable-dev-shm-usage --hide-scrollbars --user-data-dir="$UDIR" --virtual-time-budget=8000)

cleanup() {
  if [ "$STARTED" = "1" ] && [ -n "$DEV_PID" ]; then
    kill "$DEV_PID" 2>/dev/null || true
  fi
  rm -rf "$UDIR"
}
trap cleanup EXIT

chrome_dump() { "${CHROME}" "${CHROME_FLAGS[@]}" --window-size=500,800 --dump-dom "$1" 2>/dev/null; }
chrome_shot() { "${CHROME}" "${CHROME_FLAGS[@]}" --screenshot="$1" --window-size="$2" "$3" 2>/dev/null; }

fail=0
ok()   { echo "PASS $1"; }
bad()  { echo "FAIL $1"; fail=1; }
need() { if printf '%s' "$1" | grep -q "$2"; then ok "$3"; else bad "$3"; fi; }
fixture_lines() {
  local lines mode="$1"
  lines="$(chrome_dump "$FIXTURE" \
    | grep -E '^[[:space:]]*(PASS|FAIL) ' | sed 's/^[[:space:]]*//; s#</pre>##' || true)"
  if [ -z "$lines" ]; then
    bad "fixture(${mode}) 未产出 PASS/FAIL 行"
    return
  fi
  printf '%s\n' "$lines"
  if printf '%s\n' "$lines" | grep -q '^FAIL '; then fail=1; fi
}

if [ ! -x "$CHROME" ]; then
  echo "FAIL headless Chrome not found at $CHROME"
  exit 1
fi

if ! curl -4 -fsS --max-time 3 "${BASE}/" >/dev/null 2>&1; then
  echo "[setup] starting: NEXTAUTH_SECRET=mobile-harness-dummy-secret pnpm dev --port ${PORT} --hostname 127.0.0.1"
  ( cd "$ROOT" && NEXTAUTH_SECRET=mobile-harness-dummy-secret pnpm dev --port "$PORT" --hostname 127.0.0.1 ) >"$DEV_LOG" 2>&1 &
  DEV_PID=$!
  STARTED=1
  ready=0
  for _ in $(seq 1 120); do
    if curl -4 -fsS --max-time 3 "${BASE}/" >/dev/null 2>&1; then ready=1; break; fi
    sleep 1
  done
  if [ "$ready" != "1" ]; then
    echo "FAIL dev server did not become ready at ${BASE}"
    tail -40 "$DEV_LOG" 2>/dev/null || true
    exit 1
  fi
fi
echo "[setup] dev server reachable at ${BASE}"

echo "== 夹具：375px 计算样式 / 几何（file://，视口 500×800 触发移动断点） =="
fixture_lines normal

echo "== 夹具：prefers-reduced-motion: reduce =="
REDUCED_FLAGS=("${CHROME_FLAGS[@]}" --force-prefers-reduced-motion=reduce)
SAVED_FLAGS=("${CHROME_FLAGS[@]}")
CHROME_FLAGS=("${REDUCED_FLAGS[@]}")
reduced="$(chrome_dump "$FIXTURE" | grep -E '^[[:space:]]*(PASS|FAIL) ' | sed 's/^[[:space:]]*//; s#</pre>##' || true)"
CHROME_FLAGS=("${SAVED_FLAGS[@]}")
if [ -z "$reduced" ]; then
  bad "fixture(reduced) 未产出 PASS/FAIL 行"
else
  printf '%s\n' "$reduced" | grep -E '减弱动效|FAIL ' || true
  if printf '%s\n' "$reduced" | grep -q '^FAIL '; then fail=1; fi
  if ! printf '%s\n' "$reduced" | grep -q '^PASS 减弱动效下店员保持静态'; then
    bad "减弱动效断言未运行"
  fi
fi

echo "== 线上真实组件（/ @ 3107） =="
dom="$(chrome_dump "${BASE}/")"
tries=0
while ! printf '%s' "$dom" | grep -q 'data-shop-stage="true"' && [ "$tries" -lt 3 ]; do
  sleep 1
  dom="$(chrome_dump "${BASE}/")"
  tries=$((tries + 1))
done

need "$dom" 'data-shop-stage="true"' "线上渲染店铺首屏"
ex_count="$(printf '%s' "$dom" | grep -o 'data-exhibit-id="[^"]*"' | sort -u | wc -l | tr -d ' ')"
if [ "$ex_count" = "5" ]; then ok "线上恰好五件展品"; else bad "线上恰好五件展品 (${ex_count})"; fi
for nav in shelf notes books badge; do
  need "$dom" "data-nav-object=\"${nav}\"" "线上导航物件 ${nav}"
done
need "$dom" 'data-contact-bubble' "线上联系气泡存在"
need "$dom" 'data-clerk-wave="done"' "店员入场招手一次（线上标记）"
if printf '%s' "$dom" | grep -q '商品'; then bad "无禁用术语「商品」"; else ok "无禁用术语「商品」"; fi

echo "== 截图（人工 read_image 查看，非像素 diff） =="
echo "[notice] CLI Chrome 的 --window-size=375 会被夹到 ~500px，截图不是真 375px；几何断言以 fixture 的固定 375 容器为准。"
chrome_shot "${ROOT}/scripts/mobile-storefront.png" 500,800 "${BASE}/"
chrome_shot "${ROOT}/scripts/mobile-sheet.png" 500,800 "${BASE}/?exhibit=card-market-nextjs"
chrome_shot "${ROOT}/scripts/mobile-fixture.png" 500,800 "$FIXTURE"
echo "[setup] screenshots: scripts/mobile-{storefront,sheet,fixture}.png"

echo "== 真 375×800 截图（CDP Emulation.setDeviceMetricsOverride） =="
REAL_SHOT="${ROOT}/scripts/mobile-real375.png"
if node -e 'if (typeof WebSocket === "undefined") process.exit(1)' 2>/dev/null; then
  if node - "${BASE}/" "$REAL_SHOT" <<'NODE'
const { spawn } = require('node:child_process');
const fs = require('node:fs');
const [url, out] = process.argv.slice(2);
const port = 9400 + (process.pid % 100);
const chrome = spawn('/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
  ['--headless','--disable-gpu','--no-sandbox','--disable-dev-shm-usage','--hide-scrollbars',
   `--remote-debugging-port=${port}`, `--user-data-dir=/tmp/mobile-cdp-${process.pid}`, 'about:blank'],
  { stdio: 'ignore' });
const sleep = ms => new Promise(r => setTimeout(r, ms));
(async () => {
  let target;
  for (let i = 0; i < 50; i++) {
    try {
      const r = await fetch(`http://127.0.0.1:${port}/json/new?${encodeURIComponent(url)}`, { method: 'PUT' });
      if (r.ok) { target = await r.json(); break; }
    } catch (e) {}
    await sleep(200);
  }
  if (!target) throw new Error('CDP target unavailable');
  const ws = new WebSocket(target.webSocketDebuggerUrl);
  let id = 0; const pend = new Map();
  ws.onmessage = ev => {
    const m = JSON.parse(ev.data);
    if (m.id && pend.has(m.id)) { pend.get(m.id)(m); pend.delete(m.id); }
  };
  await new Promise(r => ws.onopen = r);
  const send = (method, params = {}) => new Promise(res => {
    const i = ++id; pend.set(i, res); ws.send(JSON.stringify({ id: i, method, params }));
  });
  await send('Page.enable');
  await send('Emulation.setDeviceMetricsOverride', { width: 375, height: 800, deviceScaleFactor: 1, mobile: true });
  await send('Page.navigate', { url });
  await sleep(6000);
  const shot = await send('Page.captureScreenshot', { format: 'png', captureBeyondViewport: false });
  fs.writeFileSync(out, Buffer.from(shot.result.data, 'base64'));
  const m = await send('Runtime.evaluate', {
    expression: 'JSON.stringify({w:innerWidth,h:innerHeight})', returnByValue: true
  });
  console.log('[cdp] viewport=' + m.result.result.value);
  ws.close(); chrome.kill();
})().catch(e => { console.error('[cdp] ' + e.message); chrome.kill(); process.exit(1); });
NODE
  then ok "真 375×800 截图（scripts/mobile-real375.png）"
  else echo "[skip] CDP 截图不可用；几何断言仍以 fixture 固定 375 容器为准"
  fi
else
  echo "[skip] Node 无内置 WebSocket；CDP 截图跳过"
fi

if [ "$fail" = "1" ]; then
  echo "== 移动端 375px: FAIL =="
  exit 1
fi
echo "== 移动端 375px: PASS =="
exit 0
