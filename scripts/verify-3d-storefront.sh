#!/usr/bin/env bash
# 3D 店铺首屏回归（ticket 08）
# ---------------------------------------------------------------
# 红→绿都跑同一条命令：自起 3108 上的 pnpm dev（127.0.0.1，不用 localhost），
# 用系统 Chrome 的 --dump-dom / --screenshot 断言渲染后的页面；不做像素 diff。
# 关键纪律：DOM 首屏必须原样保留；3D 只是覆盖层，WebGL 真正就绪才隐藏 DOM 视觉。
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
PORT=3108
URL="http://127.0.0.1:${PORT}/"
SHOT="${SHOT:-/tmp/shop-3d-storefront-1440x900.png}"
DUMP="$(mktemp)"
SSR="$(mktemp)"
DUMP_NOGL="$(mktemp)"
UDIR="$(mktemp -d /tmp/shop-3d-chrome.XXXXXX)"
UDIR2="$(mktemp -d /tmp/shop-3d-chrome-nogl.XXXXXX)"
FIXTURE="file://${ROOT}/scripts/three-storefront-fixture.html"
DEV_LOG=/tmp/shop-3d-storefront-dev.log
STARTED=0
DEV_PID=""

cleanup() {
  if [ "$STARTED" = "1" ] && [ -n "$DEV_PID" ]; then
    kill "$DEV_PID" 2>/dev/null || true
  fi
  rm -f "$DUMP" "$SSR" "$DUMP_NOGL"
  rm -rf "$UDIR" "$UDIR2"
}
trap cleanup EXIT

if ! curl -4 -fsS --max-time 60 "$URL" >/dev/null 2>&1; then
  echo ".. dev server not on :${PORT}, starting pnpm dev --port ${PORT}"
  (cd "$ROOT" && NEXTAUTH_SECRET=three-storefront-harness-dummy-secret pnpm dev --port "$PORT" --hostname 127.0.0.1) >"$DEV_LOG" 2>&1 &
  DEV_PID=$!
  STARTED=1
  ready=0
  for _ in $(seq 1 120); do
    if curl -4 -fsS --max-time 60 "$URL" >/dev/null 2>&1; then ready=1; break; fi
    sleep 1
  done
  if [ "$ready" != "1" ]; then
    echo "FAIL dev server did not become ready on :${PORT}"
    tail -50 "$DEV_LOG" 2>/dev/null || true
    exit 1
  fi
fi

if [ ! -x "$CHROME" ]; then
  echo "FAIL headless Chrome not found at $CHROME"
  exit 1
fi

# Chrome 127+ 要显式允许 SwiftShader 才能在 headless 下拿到 WebGL；不允许 --disable-gpu。
CHROME_FLAGS=(--headless --no-sandbox --disable-dev-shm-usage --hide-scrollbars --enable-unsafe-swiftshader --virtual-time-budget=9000 --window-size=1440,900)
NOGL_FLAGS=(--headless --no-sandbox --disable-dev-shm-usage --hide-scrollbars --disable-webgl --virtual-time-budget=6000 --window-size=1440,900)

curl -4 -fsS --max-time 60 "$URL" >"$SSR" 2>/dev/null || true
"${CHROME}" "${CHROME_FLAGS[@]}" --user-data-dir="$UDIR" --dump-dom "$URL" >"$DUMP" 2>/dev/null
"${CHROME}" "${CHROME_FLAGS[@]}" --user-data-dir="$UDIR" --screenshot="$SHOT" "$URL" >/dev/null 2>&1
echo ".. screenshot: $SHOT"
# WebGL 关闭：同一页面的降级路径
"${CHROME}" "${NOGL_FLAGS[@]}" --user-data-dir="$UDIR2" --dump-dom "$URL" >"$DUMP_NOGL" 2>/dev/null

fail=0
ok()   { echo "PASS $1"; }
bad()  { echo "FAIL $1"; fail=1; }
need() { if grep -q -- "$1" "$2"; then ok "$3"; else bad "$3"; fi; }
none() { if grep -q -- "$1" "$2"; then bad "$3"; else ok "$3"; fi; }
count_eq() {
  local n="$1" want="$2" msg="$3"
  if [ "$n" = "$want" ]; then ok "$msg (count=$n)"; else bad "$msg (count=$n, want=$want)"; fi
}
src_need() {
  if grep -q -- "$1" "$2"; then ok "$3"; else bad "$3"; fi
}
src_none() {
  if grep -q -- "$1" "$2"; then bad "$3"; else ok "$3"; fi
}

echo "== 1. DOM 首屏原样保留（WebGL 可用时） =="
need 'data-shop-stage="true"' "$DUMP" "店铺首屏舞台存在"
count_eq "$(grep -o 'data-exhibit-id="' "$DUMP" | wc -l | tr -d ' ')" 5 "五件展品仍在 DOM 树里"
for id in card-market-nextjs card-market openedu basketball-highlights chat-ollama; do
  need "data-exhibit-id=\"${id}\"" "$DUMP" "展品 ${id} 未被移除"
done
for cls in exhibit__num exhibit__name exhibit__tag; do
  count_eq "$(grep -o "$cls" "$DUMP" | wc -l | tr -d ' ')" 5 "${cls} ×5（编号/名称/描述分行）"
done
for obj in shelf notes books badge; do
  need "data-nav-object=\"${obj}\"" "$DUMP" "导航物件 ${obj} 仍在"
done
need 'data-shop-a11y="true"' "$DUMP" "sr-only 等价清单仍在"
need 'data-skillboard="true"' "$DUMP" "技能板仍在"
need 'data-counter="true"' "$DUMP" "实木柜台仍在（DOM 节点不移除）"
need 'data-clerk="true"' "$DUMP" "店员仍在（DOM 节点不移除）"
need 'aria-label="页脚导航"' "$DUMP" "SiteFooter 仍是结构性导航"
none '商品' "$DUMP" "无禁用术语「商品」"

echo "== 2. Canvas 只在客户端 hydration 后出现，wrapper 带语义 =="
none '<canvas' "$SSR" "SSR HTML 里没有 canvas（3D chunk 不进服务端）"
need '<canvas' "$DUMP" "客户端 hydration 后 canvas 存在"
wrapper="$(perl -0777 -ne 'if (/<div\b[^>]*role="img"[^>]*aria-label="[^"]*店铺[^"]*"[^>]*>/s) { print $& }' "$DUMP")"
if [ -n "$wrapper" ]; then
  ok "Canvas 外层 div 带 role=img 与含「店铺」的 aria-label"
else
  bad "Canvas 外层 div 带 role=img 与含「店铺」的 aria-label"
fi
need 'data-shop-3d-layer="true"' "$DUMP" "3D 覆盖层存在"
need 'shop-stage--3d-ready' "$DUMP" "WebGL 就绪后舞台进入 3D 态（DOM 视觉隐藏）"

echo "== 3. WebGL 关闭时回落到 DOM 首屏 =="
need 'data-shop-stage="true"' "$DUMP_NOGL" "无 WebGL 时舞台仍在"
count_eq "$(grep -o 'data-exhibit-id="' "$DUMP_NOGL" | wc -l | tr -d ' ')" 5 "无 WebGL 时五件展品仍可读"
none '<canvas' "$DUMP_NOGL" "无 WebGL 时不创建 canvas"
none 'shop-stage--3d-ready' "$DUMP_NOGL" "无 WebGL 时不隐藏 DOM 视觉"
none '商品' "$DUMP_NOGL" "降级路径无禁用术语"

echo "== 4. 挂载形态 / 固定相机 / 依赖边界（源码断言） =="
src_need 'dynamic(' "components/shop/ShopScene.tsx" "dynamic import 在 'use client' 模块 ShopScene.tsx"
src_need 'ssr: false' "components/shop/ShopScene.tsx" "ssr:false 只在客户端模块"
src_need 'loading:' "components/shop/ShopScene.tsx" "3D chunk 加载期有 loading 态"
src_none 'dynamic(' "app/page.tsx" "服务端页面没有 dynamic(..., ssr:false)"
src_none 'ssr: false' "app/page.tsx" "服务端页面没有 ssr:false"
# 3D chunk 只在首页：其余路由连覆盖层容器都不该出现
if curl -4 -fsS --max-time 60 "${URL}post" 2>/dev/null | grep -q 'data-shop-3d-layer'; then
  bad "3D 覆盖层只挂在 /（/post 未出现）"
else
  ok "3D 覆盖层只挂在 /（/post 未出现）"
fi
src_need '\-\-shop-key-light-x' "components/shop/Scene.tsx" "夜间灯 rig 与 shop-dark.css token 同步"
src_none 'OrbitControls' "components/shop/Scene.tsx" "没有 OrbitControls"
src_none 'drei' "components/shop/Scene.tsx" "没有引入 drei"
src_none 'postprocessing' "components/shop/Scene.tsx" "没有引入 postprocessing"
src_none 'TrackballControls\|MapControls\|PointerLockControls\|ArcballControls' "components/shop/Scene.tsx" "没有任何自由轨道控制"
src_need 'frameloop="demand"' "components/shop/Scene.tsx" "固定机位用 demand 渲染，不常驻耗帧"
src_need 'invalidate' "components/shop/Scene.tsx" "相机变化手动 invalidate"

echo "== 5. 场景色只在 3D 材质层（ADR-0003） =="
for token in '--shop-wood' '--shop-paper' '--shop-brass' '--shop-wall' '--shop-floor' '--shop-light'; do
  src_need "$token" "components/shop/Scene.tsx" "材质层读取 $token token"
done
src_none '\-\-shop-' "components/shop/ShopStage.tsx" "DOM 舞台不读场景色 token"
src_none '\-\-shop-' "app/shop-3d.css" "3D 覆盖层 CSS 不读场景色 token"
src_none '商品' "components/shop/Scene.tsx" "场景代码无禁用术语"
src_none '商品' "components/shop/ShopScene.tsx" "挂载代码无禁用术语"
src_none '商品' "components/shop/ShopSkeleton.tsx" "骨架代码无禁用术语"

echo "== 6. 骨架 / 覆盖层计算样式（file:// fixture） =="
fixture_lines="$({ "${CHROME}" --headless --disable-gpu --no-sandbox --disable-dev-shm-usage --user-data-dir="$UDIR" --virtual-time-budget=4000 --dump-dom "$FIXTURE" 2>/dev/null || true; } \
  | grep -E '^[[:space:]]*(PASS|FAIL) ' | sed 's/^[[:space:]]*//; s#</pre>##' || true)"
if [ -z "$fixture_lines" ]; then
  bad "fixture 未产出 PASS/FAIL 行"
else
  printf '%s\n' "$fixture_lines"
  if printf '%s\n' "$fixture_lines" | grep -q '^FAIL '; then fail=1; fi
fi

if [ "$fail" = "1" ]; then
  echo "== 3D 店铺首屏: FAIL =="
  exit 1
fi
echo "== 3D 店铺首屏: PASS =="
exit 0
