#!/usr/bin/env bash
# 首屏下方 DOM 区与接缝回归基线（ticket 05）
# ---------------------------------------------------------------
# 红→绿都跑同一条命令：自起（或复用）3105 上的 pnpm dev，再用系统 Chrome 的
# --dump-dom 断言渲染后的 DOM；计算样式 / 几何由 file:// fixture 断言，
# --screenshot 留视觉证据。不引入测试框架，不做像素 diff。
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
PORT=3105
BASE="http://127.0.0.1:${PORT}"
FIXTURE="file://${ROOT}/scripts/below-fold-fixture.html"
DEV_LOG="/tmp/below-fold-dev-${PORT}.log"
UDIR="$(mktemp -d /tmp/below-fold-chrome.XXXXXX)"
DEV_PID=""
STARTED=0

cleanup() {
  if [ "$STARTED" = "1" ] && [ -n "$DEV_PID" ]; then kill "$DEV_PID" 2>/dev/null || true; fi
  rm -rf "$UDIR"
}
trap cleanup EXIT

# Chrome 在此机解析 localhost 会走 ::1 卡住，所以一律用 IPv4 字面量。
CHROME_FLAGS=(--headless --disable-gpu --no-sandbox --disable-dev-shm-usage --hide-scrollbars --user-data-dir="$UDIR" --virtual-time-budget=6000 --window-size=1440,900)
chrome_dump() { "${CHROME}" "${CHROME_FLAGS[@]}" --dump-dom "$1" 2>/dev/null; }
chrome_shot() { "${CHROME}" "${CHROME_FLAGS[@]}" --screenshot="$1" --window-size="${2:-1440,900}" "$3" >/dev/null 2>&1; }

fail=0
ok()   { echo "PASS $1"; }
bad()  { echo "FAIL $1"; fail=1; }
need() { if grep -q "$1" "$2"; then ok "$3"; else bad "$3"; fi; }
none() { if grep -q "$1" "$2"; then bad "$3"; else ok "$3"; fi; }

if [ ! -x "$CHROME" ]; then
  echo "FAIL headless Chrome not found at $CHROME"
  exit 1
fi

# ---- setup: 自起 dev server（带 next-auth 需要的假 secret） ----
if ! curl -4 -fsS --max-time 5 "$BASE/" >/dev/null 2>&1; then
  echo ".. dev server not on :${PORT}, starting pnpm dev --port ${PORT}"
  (cd "$ROOT" && NEXTAUTH_SECRET=below-fold-harness-dummy-secret pnpm dev --port "$PORT" --hostname 127.0.0.1) >"$DEV_LOG" 2>&1 &
  DEV_PID=$!
  STARTED=1
  ready=0
  for _ in $(seq 1 120); do
    if curl -4 -fsS --max-time 5 "$BASE/" >/dev/null 2>&1; then ready=1; break; fi
    sleep 1
  done
  if [ "$ready" != "1" ]; then
    echo "FAIL dev server did not become ready on :${PORT}"
    tail -40 "$DEV_LOG" 2>/dev/null || true
    exit 1
  fi
fi
echo ".. dev server reachable at ${BASE}"

DUMP="$(mktemp)"
trap 'cleanup; rm -f "$DUMP"' EXIT
chrome_dump "$BASE/" >"$DUMP" 2>/dev/null

echo "== DOM 断言（/ @ 1440x900） =="

# 1) 首屏整宽 100dvh（宽度/高度的计算值由 fixture 断言，这里断言结构与无 max-w）。
stage_line="$(grep -o '[^<>]*data-shop-stage[^<>]*' "$DUMP" | head -1 || true)"
if [ -z "$stage_line" ]; then
  bad "店铺首屏舞台存在 (data-shop-stage)"
else
  ok "店铺首屏舞台存在 (data-shop-stage)"
  if printf '%s' "$stage_line" | grep -q 'max-w-'; then
    bad "首屏整宽、无 max-w 约束"
  else
    ok "首屏整宽、无 max-w 约束"
  fi
fi

# 2) 下方 DOM 区存在，且容器唯一。
need 'data-below-fold="true"' "$DUMP" "下方 DOM 区存在 (data-below-fold)"
need 'data-below-fold-container="true"' "$DUMP" "下方 44rem 容器存在"
n_container="$(grep -o 'data-below-fold-container="true"' "$DUMP" | wc -l | tr -d ' ')"
[ "$n_container" = "1" ] && ok "只有一个下方容器 (count=$n_container)" || bad "只有一个下方容器 (count=$n_container)"

# 3) 四入口：真实 <a href>，去向与场景一致。
entry_anchors="$(grep -o '<a[^>]*data-below-entry[^>]*>' "$DUMP" || true)"
n_entry="$(printf '%s\n' "$entry_anchors" | grep -c '<a' || true)"
[ "$n_entry" = "4" ] && ok "四个入口 DOM 复刻 (count=$n_entry)" || bad "四个入口 DOM 复刻 (count=$n_entry)"
for href in /post /thoughts /book /profile; do
  if printf '%s\n' "$entry_anchors" | grep -q "href=\"${href}\""; then
    ok "入口真实链接 ${href}"
  else
    bad "入口真实链接 ${href}"
  fi
done

# 4) 五件展品：标题与描述分行（block 计算样式由 fixture 断言）。
EXHIBITS="card-market-nextjs card-market openedu basketball-highlights chat-ollama"
for id in $EXHIBITS; do
  need "data-below-exhibit=\"${id}\"" "$DUMP" "展品 ${id} 在下方清单"
done
n_rows="$(grep -o 'data-below-exhibit="' "$DUMP" | wc -l | tr -d ' ')"
[ "$n_rows" = "5" ] && ok "恰好五件展品 (count=$n_rows)" || bad "恰好五件展品 (count=$n_rows)"
for cls in bf-ex-item__nm bf-ex-item__tl; do
  n="$(grep -o "$cls" "$DUMP" | wc -l | tr -d ' ')"
  [ "$n" = "5" ] && ok "${cls} ×5（标题/描述分行）" || bad "${cls} ×5（实际 $n）"
done

# 5) 联系条 + 按钮 + 全局气泡仍在。
need '在找远程全职 / 兼职 / 按项目合作' "$DUMP" "联系条写明可接的活"
need '价格面议 · 直接联系最快' "$DUMP" "联系条写明面议与直接联系"
need 'data-open-contact="true"' "$DUMP" "联系我按钮存在"
need 'data-contact-bubble' "$DUMP" "全局联系气泡仍在"
none '<form' "$DUMP" "下方区没有表单"

# 6) 术语纪律。
none '商品' "$DUMP" "无禁用术语「商品」"

echo "== 内页回归（/post /thoughts /book /profile） =="
for route in /post /thoughts /book /profile; do
  rdump="$(chrome_dump "${BASE}${route}")"
  rfile="$(mktemp)"
  printf '%s\n' "$rdump" >"$rfile"
  need 'max-w-content' "$rfile" "${route} 仍用 44rem 容器"
  none 'data-below-fold=' "$rfile" "${route} 没有下方 DOM 区（零改动）"
  none 'data-shop-stage=' "$rfile" "${route} 没有店铺首屏（零改动）"
  rm -f "$rfile"
done

echo "== 计算样式断言（file:// fixture） =="
fixture_lines="$({ "${CHROME}" --headless --disable-gpu --no-sandbox --disable-dev-shm-usage --user-data-dir="$UDIR" --virtual-time-budget=4000 --dump-dom "$FIXTURE" 2>/dev/null || true; } \
  | grep -E '^[[:space:]]*(PASS|FAIL) ' | sed 's/^[[:space:]]*//; s#</pre>##' || true)"
if [ -z "$fixture_lines" ]; then
  bad "fixture 未产出 PASS/FAIL 行"
else
  printf '%s\n' "$fixture_lines"
  if printf '%s\n' "$fixture_lines" | grep -q '^FAIL '; then fail=1; fi
fi

# ---- 截图：真实首屏（接缝）+ 夹具桌面/移动全貌，供 read_image 人工查看 ----
chrome_shot "${ROOT}/scripts/below-fold-home.png" "1440,900" "$BASE/"
chrome_shot "${ROOT}/scripts/below-fold-fixture.png" "1440,1200" "$FIXTURE"
# Chrome headless 的最小布局宽度约 500px：用 375 会截出半张图，故窄视口取 500。
chrome_shot "${ROOT}/scripts/below-fold-narrow.png" "500,900" "$FIXTURE"
echo ".. screenshots: scripts/below-fold-{home,fixture,narrow}.png"

if [ "$fail" = "1" ]; then
  echo "== 首屏下方 DOM 区: FAIL =="
  exit 1
fi
echo "== 首屏下方 DOM 区: PASS =="
exit 0
