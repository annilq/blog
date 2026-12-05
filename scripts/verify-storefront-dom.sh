#!/usr/bin/env bash
# 店铺首屏 DOM 版回归基线（ticket 02）
# ---------------------------------------------------------------
# 红→绿都跑同一条命令：先起（或复用）3102 上的 pnpm dev，再用系统 Chrome
# 的 --dump-dom 断言渲染后的 DOM、用 --screenshot 留一张 1440×900 视觉证据。
# 不引入测试框架，不做像素 diff；计算样式另由 file:// fixture 断言。
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
PORT=3102
URL="http://127.0.0.1:${PORT}/"
SHOT="${SHOT:-/tmp/shop-storefront-dom-1440x900.png}"
DUMP="$(mktemp)"
UDIR="$(mktemp -d /tmp/storefront-chrome.XXXXXX)"
FIXTURE="file://${ROOT}/scripts/storefront-dom-fixture.html"
DEV_LOG=/tmp/shop-storefront-dom-dev.log
STARTED=0
DEV_PID=""

cleanup() {
  if [ "$STARTED" = "1" ] && [ -n "$DEV_PID" ]; then
    kill "$DEV_PID" 2>/dev/null || true
  fi
  rm -f "$DUMP"
  rm -rf "$UDIR"
}
trap cleanup EXIT

if ! curl -4 -fsS --max-time 25 "$URL" >/dev/null 2>&1; then
  echo ".. dev server not on :${PORT}, starting pnpm dev --port ${PORT}"
  # 本地无 Auth secret 时 SessionProvider 会不断 500，既污染截图也拖慢 headless Chrome。
  # harness 只跑本地 DOM 断言，注入一个 dummy secret 让 /api/auth/session 正常返回即可。
  (cd "$ROOT" && NEXTAUTH_SECRET=storefront-dom-harness-dummy-secret pnpm dev --port "$PORT" --hostname 127.0.0.1) >"$DEV_LOG" 2>&1 &
  DEV_PID=$!
  STARTED=1
  ready=0
  for _ in $(seq 1 90); do
    if curl -4 -fsS --max-time 25 "$URL" >/dev/null 2>&1; then ready=1; break; fi
    sleep 1
  done
  if [ "$ready" != "1" ]; then
    echo "FAIL dev server did not become ready on :${PORT}"
    tail -40 "$DEV_LOG" 2>/dev/null || true
    exit 1
  fi
fi

if [ ! -x "$CHROME" ]; then
  echo "FAIL headless Chrome not found at $CHROME"
  exit 1
fi

CHROME_FLAGS=(--headless --disable-gpu --no-sandbox --disable-dev-shm-usage --hide-scrollbars --user-data-dir="$UDIR" --virtual-time-budget=6000 --window-size=1440,900)

# 客户端渲染后的 DOM + 视觉证据（同一 1440×900 视口）
"${CHROME}" "${CHROME_FLAGS[@]}" --dump-dom "$URL" >"$DUMP" 2>/dev/null
"${CHROME}" "${CHROME_FLAGS[@]}" --screenshot="$SHOT" "$URL" >/dev/null 2>&1
echo ".. screenshot: $SHOT"

fail=0
ok()   { echo "PASS $1"; }
bad()  { echo "FAIL $1"; fail=1; }
need() { if grep -q "$1" "$DUMP"; then ok "$2"; else bad "$2"; fi; }
none() { if grep -q "$1" "$DUMP"; then bad "$2"; else ok "$2"; fi; }

echo "== DOM 断言（/ @ 1440x900） =="

# 1) 整宽舞台：存在且没有 max-w-* 约束
stage_line="$(grep -o '[^<>]*data-shop-stage[^<>]*' "$DUMP" | head -1 || true)"
if [ -z "$stage_line" ]; then
  bad "店铺首屏舞台存在 (data-shop-stage)"
else
  ok "店铺首屏舞台存在 (data-shop-stage)"
  if printf '%s' "$stage_line" | grep -q 'max-w-'; then
    bad "舞台整宽、无 max-w 约束"
  else
    ok "舞台整宽、无 max-w 约束"
  fi
fi

# 2) 五件展品、各自编号/名称/单行描述分行
EXHIBITS="card-market-nextjs card-market openedu basketball-highlights chat-ollama"
for id in $EXHIBITS; do
  need "data-exhibit-id=\"${id}\"" "展品 ${id} 在台面上"
done
count="$(grep -o 'data-exhibit-id="' "$DUMP" | wc -l | tr -d ' ')"
[ "$count" = "5" ] && ok "恰好五件展品 (count=$count)" || bad "恰好五件展品 (count=$count)"
for cls in exhibit__num exhibit__name exhibit__tag; do
  n="$(grep -o "${cls}" "$DUMP" | wc -l | tr -d ' ')"
  [ "$n" = "5" ] && ok "${cls} ×5（编号/名称/描述分行）" || bad "${cls} ×5（实际 $n）"
done
need 'exhibit__star' 'chat-ollama 纸牌带星数标记'
need '★ 4' '星数为 4（来自设计文档事实）'

# 3) 四个导航物件 / 胸牌去向
for obj in shelf notes books badge; do
  need "data-nav-object=\"${obj}\"" "导航物件 ${obj} 存在"
done
need 'data-shop-a11y="true"' 'sr-only 补偿清单存在'
for href in /post /thoughts /book /profile; do
  need "data-a11y-href=\"${href}\"" "sr-only 清单含真实链接 ${href}"
done
# 工单 05 在下方可见清单里也放了 5 个 data-open-exhibit 按钮；这里只数 sr-only 可达清单里的。
a11y_buttons="$(perl -0777 -ne 'if (/<nav\b[^>]*data-shop-a11y="true"[^>]*>.*?<\/nav>/s) { $b=$&; $n=()=$b=~/data-open-exhibit="/g; print $n }' "$DUMP")"
a11y_buttons="${a11y_buttons:-0}"
[ "$a11y_buttons" = "5" ] && ok "sr-only 清单含 5 个真实 button" || bad "sr-only button 数 ($a11y_buttons)"

# 4) 技能板 / 柜台 / sr-only 里的店员说明
need 'data-skillboard="true"' '技能板是后墙上的横带'
need 'data-counter="true"' '实木柜台存在'
need 'data-clerk="true"' '店员存在（胸牌不挂在店员身上）'

# 5) 顶部菜单不再渲染，页脚保留
none 'aria-label="站点导航"' '顶部导航 (SiteHeader/Navigation) 不再渲染'
none 'backdrop-blur-lg' '移动头部 (MobileHeader) 不再渲染'
need 'aria-label="页脚导航"' 'SiteFooter 仍是唯一结构性导航'

# 6) 术语纪律
none '商品' '无禁用术语「商品」'

echo "== 计算样式断言（file:// fixture） =="
fixture_lines="$({ "${CHROME}" --headless --disable-gpu --no-sandbox --disable-dev-shm-usage --user-data-dir="$UDIR" --virtual-time-budget=4000 --dump-dom "$FIXTURE" 2>/dev/null || true; } \
  | grep -E '^[[:space:]]*(PASS|FAIL) ' | sed 's/^[[:space:]]*//; s#</pre>##' || true)"
if [ -z "$fixture_lines" ]; then
  bad "fixture 未产出 PASS/FAIL 行"
else
  printf '%s\n' "$fixture_lines"
  if printf '%s\n' "$fixture_lines" | grep -q '^FAIL '; then fail=1; fi
fi

if [ "$fail" = "1" ]; then
  echo "== 店铺首屏 DOM 版: FAIL =="
  exit 1
fi
echo "== 店铺首屏 DOM 版: PASS =="
exit 0
