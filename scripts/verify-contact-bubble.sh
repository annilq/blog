#!/usr/bin/env bash
# 联系气泡回归基线（ticket 04）：headless Chrome 读取真实渲染 DOM。
# 夹具（file://）测计算样式/几何，线上三条路由测「全站存在 + 内容 + 无表单/动画」。
# 红→绿都跑同一条命令；不引入测试框架、不做像素 diff。
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
PORT=3104
# Chrome 在此机上解析 localhost 会走 ::1 卡住；用 IPv4 字面量。
BASE="http://127.0.0.1:${PORT}"
FIXTURE="file://${ROOT}/scripts/contact-bubble-fixture.html"
DEV_LOG="/tmp/contact-bubble-dev-${PORT}.log"
UDIR="$(mktemp -d /tmp/contact-bubble-chrome.XXXXXX)"
# Chrome 公共参数：独立 profile 避免复用用户正在跑的 Chrome；无沙箱/禁共享内存避免偶发卡死。
CHROME_FLAGS=(--headless --disable-gpu --no-sandbox --disable-dev-shm-usage --hide-scrollbars --user-data-dir="$UDIR" --virtual-time-budget=5000)

cleanup() {
  pids="$(lsof -nP -iTCP:"$PORT" -sTCP:LISTEN -t 2>/dev/null | tr '\n' ' ' || true)"
  [ -n "$pids" ] && kill $pids 2>/dev/null || true
  rm -rf "$UDIR"
}
trap cleanup EXIT

chrome_dump() { "${CHROME}" "${CHROME_FLAGS[@]}" --dump-dom "$1" 2>/dev/null; }
chrome_shot() { "${CHROME}" "${CHROME_FLAGS[@]}" --screenshot="$1" --window-size=1440,900 "$2" 2>/dev/null; }

lines=""

# 与其余 harness 同一约定：开跑前清掉共享 .next 的残留 dev server，且全程 127.0.0.1。
echo "== 清理共享 .next 的 harness dev server（3102–3112） =="
for p in 3102 3103 3104 3105 3106 3107 3112; do
  pids="$(lsof -nP -iTCP:"$p" -sTCP:LISTEN -t 2>/dev/null | tr '\n' ' ' || true)"
  if [ -n "$pids" ]; then echo "[setup] kill port $p: $pids"; kill $pids 2>/dev/null || true; fi
done
sleep 1

# 若 3104 未监听就自己起 dev server；已在跑则复用（不抢占别人的进程）。
started=0
if ! curl -4 -fsS --max-time 3 -o /dev/null "${BASE}/" 2>/dev/null; then
  echo "[setup] starting: NEXTAUTH_SECRET=contact-bubble-harness-dummy-secret pnpm dev --port ${PORT} --hostname 127.0.0.1"
  ( cd "$ROOT" && NEXTAUTH_SECRET=contact-bubble-harness-dummy-secret pnpm dev --port "$PORT" --hostname 127.0.0.1 >"$DEV_LOG" 2>&1 ) &
  started=1
  for _ in $(seq 1 120); do
    if curl -4 -fsS --max-time 3 -o /dev/null "${BASE}/" 2>/dev/null; then break; fi
    sleep 1
  done
fi

if ! curl -4 -fsS --max-time 3 -o /dev/null "${BASE}/" 2>/dev/null; then
  echo "FAIL dev server unreachable at ${BASE} (see ${DEV_LOG})"
  lines="FAIL dev server"
else
  echo "[setup] dev server reachable at ${BASE}"
fi

# ---- 1) 夹具：真实计算样式 / 几何 / 点击前后不移位 ----
dump="$(chrome_dump "${FIXTURE}")"
fixture_lines="$(printf '%s\n' "$dump" | grep -E '^[[:space:]]*(PASS|FAIL) ' | sed 's/^[[:space:]]*//; s#</pre>##' || true)"
if [ -z "$fixture_lines" ]; then
  echo "FAIL harness produced no PASS/FAIL lines (fixture did not run)"
  fixture_lines="FAIL harness"
fi
printf '%s\n' "$fixture_lines"
lines="${lines}
${fixture_lines}"

# ---- 2) 三条路由：全站存在 + 面板内容 + 无表单/动画类 ----
for route in / /post /profile; do
  dom="$(chrome_dump "${BASE}${route}")"
  route_lines=""

  if printf '%s' "$dom" | grep -q 'data-contact-bubble'; then
    route_lines="${route_lines}
PASS ${route} bubble present"
  else
    route_lines="${route_lines}
FAIL ${route} bubble present"
  fi

  if printf '%s' "$dom" | grep -q 'cb-root'; then
    route_lines="${route_lines}
PASS ${route} bubble has cb-root (fixed bottom-right)"
  else
    route_lines="${route_lines}
FAIL ${route} bubble has cb-root"
  fi

  # 面板始终在 DOM 中（关闭时 hidden），因此路由断言能直接看到联系方式与复制入口。
  for token in 服务包 面议 anniliuq@gmail.com annilq data-copy; do
    if printf '%s' "$dom" | grep -q "${token}"; then
      route_lines="${route_lines}
PASS ${route} panel content ${token}"
    else
      route_lines="${route_lines}
FAIL ${route} panel content ${token}"
    fi
  done

  if printf '%s' "$dom" | grep -qi '<form'; then
    route_lines="${route_lines}
FAIL ${route} has no form"
  else
    route_lines="${route_lines}
PASS ${route} has no form"
  fi

  if printf '%s' "$dom" | grep -Eq 'cb-(root|bubble|panel)[^>]*animate-'; then
    route_lines="${route_lines}
FAIL ${route} bubble has no animation classes"
  else
    route_lines="${route_lines}
PASS ${route} bubble has no animation classes"
  fi

  printf '%s\n' "$route_lines"
  lines="${lines}
${route_lines}"
done

# ---- 3) 截图（供人工 read_image 查看，非像素 diff） ----
chrome_shot "${ROOT}/scripts/contact-bubble-desktop.png" "${BASE}/"
chrome_shot "${ROOT}/scripts/contact-bubble-panel.png" "${FIXTURE}"
echo "[setup] screenshots: scripts/contact-bubble-{desktop,panel}.png"

if printf '%s\n' "$lines" | grep -q '^FAIL '; then
  echo "== contact bubble: FAIL =="
  exit 1
fi
echo "== contact bubble: PASS =="
exit 0
