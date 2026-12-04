#!/usr/bin/env bash
# 3D 店铺首屏 · 降级阶梯与静态海报回归（ticket 11）
# ---------------------------------------------------------------
# 红→绿都跑同一条命令：自起 3111 上的 pnpm dev（127.0.0.1，不用 localhost），
# 用系统 Chrome 的 --dump-dom / --screenshot 断言渲染后的页面；不做像素 diff。
# 关键纪律：DOM 首屏在每一档都完整存在、可点；海报是同一家店的细化静态版，
# 不含 WebGL / canvas；三档触发条件都能用可测阈值在 headless 里复现。
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
PORT=3111
URL="http://127.0.0.1:${PORT}/"
SHOT_POSTER="${SHOT_POSTER:-/tmp/shop-degradation-poster-1440x900.png}"
SHOT_LOW="${SHOT_LOW:-/tmp/shop-degradation-low-1440x900.png}"
DUMP_GL="$(mktemp)"
DUMP_NOGL="$(mktemp)"
DUMP_TIMEOUT="$(mktemp)"
DUMP_LOWFPS="$(mktemp)"
DUMP_LOW="$(mktemp)"
DUMP_REDUCE="$(mktemp)"
SSR="$(mktemp)"
UDIR="$(mktemp -d /tmp/shop-degrade-chrome.XXXXXX)"
FIXTURE="file://${ROOT}/scripts/degradation-fixture.html"
DEV_LOG=/tmp/shop-degradation-dev.log
STARTED=0
DEV_PID=""

cleanup() {
  if [ "$STARTED" = "1" ] && [ -n "$DEV_PID" ]; then
    kill "$DEV_PID" 2>/dev/null || true
  fi
  rm -f "$DUMP_GL" "$DUMP_NOGL" "$DUMP_TIMEOUT" "$DUMP_LOWFPS" "$DUMP_LOW" "$DUMP_REDUCE" "$SSR"
  rm -rf "$UDIR"
}
trap cleanup EXIT

if ! curl -4 -fsS --max-time 60 "$URL" >/dev/null 2>&1; then
  echo ".. dev server not on :${PORT}, starting pnpm dev --port ${PORT}"
  (cd "$ROOT" && NEXTAUTH_SECRET=degradation-harness-dummy-secret pnpm dev --port "$PORT" --hostname 127.0.0.1) >"$DEV_LOG" 2>&1 &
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

BASE=(--headless --no-sandbox --disable-dev-shm-usage --hide-scrollbars --window-size=1440,900)
# Chrome 127+ headless 拿 WebGL 要显式允许 SwiftShader；WebGL 关闭那条路径单独用 --disable-webgl。
GL_FLAGS=("${BASE[@]}" --enable-unsafe-swiftshader --virtual-time-budget=9000)
NOGL_FLAGS=("${BASE[@]}" --disable-webgl --virtual-time-budget=9000)
TIMEOUT_FLAGS=("${BASE[@]}" --enable-unsafe-swiftshader --virtual-time-budget=5000)
LOWFPS_FLAGS=("${BASE[@]}" --enable-unsafe-swiftshader --virtual-time-budget=6000)
REDUCE_FLAGS=("${BASE[@]}" --enable-unsafe-swiftshader --force-prefers-reduced-motion --virtual-time-budget=6000)

echo ".. rendering scenarios"
# 首次冷启动 next dev 会现编 3D chunk，可能超过 3s 初始化阈值；先预热一次，
# 让被测的是降级逻辑本身而不是 dev 编译耗时（生产构建没有这段编译）。
"${CHROME}" "${GL_FLAGS[@]}" --user-data-dir="$UDIR" --dump-dom "$URL" >/dev/null 2>/dev/null
curl -4 -fsS --max-time 60 "$URL" >"$SSR" 2>/dev/null || true
"${CHROME}" "${GL_FLAGS[@]}" --user-data-dir="$UDIR" --dump-dom "$URL" >"$DUMP_GL" 2>/dev/null
"${CHROME}" "${NOGL_FLAGS[@]}" --user-data-dir="$UDIR" --dump-dom "$URL" >"$DUMP_NOGL" 2>/dev/null
"${CHROME}" "${NOGL_FLAGS[@]}" --user-data-dir="$UDIR" --screenshot="$SHOT_POSTER" "$URL" >/dev/null 2>&1
"${CHROME}" "${TIMEOUT_FLAGS[@]}" --user-data-dir="$UDIR" --dump-dom "${URL}?degrade=timeout" >"$DUMP_TIMEOUT" 2>/dev/null
"${CHROME}" "${LOWFPS_FLAGS[@]}" --user-data-dir="$UDIR" --dump-dom "${URL}?degrade=lowfps" >"$DUMP_LOWFPS" 2>/dev/null
"${CHROME}" "${LOWFPS_FLAGS[@]}" --user-data-dir="$UDIR" --dump-dom "${URL}?degrade=low" >"$DUMP_LOW" 2>/dev/null
"${CHROME}" "${LOWFPS_FLAGS[@]}" --user-data-dir="$UDIR" --screenshot="$SHOT_LOW" "${URL}?degrade=low" >/dev/null 2>&1
"${CHROME}" "${REDUCE_FLAGS[@]}" --user-data-dir="$UDIR" --dump-dom "${URL}?degrade=reduce" >"$DUMP_REDUCE" 2>/dev/null
echo ".. poster screenshot: $SHOT_POSTER"
echo ".. low-tier screenshot: $SHOT_LOW"

fail=0
ok()   { echo "PASS $1"; }
bad()  { echo "FAIL $1"; fail=1; }
need() { if grep -q -- "$1" "$2"; then ok "$3"; else bad "$3"; fi; }
none() { if grep -q -- "$1" "$2"; then bad "$3"; else ok "$3"; fi; }
count_eq() {
  local n="$1" want="$2" msg="$3"
  if [ "$n" = "$want" ]; then ok "$msg (count=$n)"; else bad "$msg (count=$n, want=$want)"; fi
}
src_need() { if grep -q -- "$1" "$2"; then ok "$3"; else bad "$3"; fi; }
src_needf() { if grep -F -q -- "$1" "$2"; then ok "$3"; else bad "$3"; fi; }
src_none() { if grep -q -- "$1" "$2"; then bad "$3"; else ok "$3"; fi; }

# 每一档都必须保留的 DOM 内容与可点入口。
dom_contract() {
  local dump="$1" label="$2"
  need 'data-shop-stage="true"' "$dump" "[${label}] 店铺首屏舞台存在"
  count_eq "$(grep -o 'data-exhibit-id="' "$dump" | wc -l | tr -d ' ')" 5 "[${label}] 五件展品仍在 DOM 树里"
  need 'data-contact-bubble="true"' "$dump" "[${label}] 联系气泡仍在（纯 DOM，不依赖 WebGL）"
  need 'data-shop-a11y="true"' "$dump" "[${label}] sr-only 等价清单仍在"
  need 'data-skillboard="true"' "$dump" "[${label}] 技能板仍在"
  need 'data-counter="true"' "$dump" "[${label}] 实木柜台仍在"
  need 'data-nav-object="shelf"' "$dump" "[${label}] 书架导航仍在"
  need 'data-nav-object="badge"' "$dump" "[${label}] 独立胸牌仍在"
  none '商品' "$dump" "[${label}] 无禁用术语「商品」"
}

poster_contract() {
  local dump="$1" label="$2"
  need 'data-static-poster="true"' "$dump" "[${label}] 静态海报已呈现"
  need 'data-shop-tier="poster"' "$dump" "[${label}] 档位为静态海报"
  none '<canvas' "$dump" "[${label}] 海报路径没有创建 canvas / 无 WebGL 依赖"
  need 'data-poster-perspective="true"' "$dump" "[${label}] 海报含统一透视标记"
  need 'data-poster-material="wood,paper,brass"' "$dump" "[${label}] 海报含木/纸/铜材质标记"
  need 'data-poster-joinery="true"' "$dump" "[${label}] 海报含柜台榫接结构标记"
  need 'poster__seam' "$dump" "[${label}] 海报绘制收敛地板缝"
  need 'poster__wood-grain' "$dump" "[${label}] 海报绘制木纹"
  need 'poster__brass' "$dump" "[${label}] 海报绘制黄铜支架"
}

echo "== 1. SSR 不渲染 3D，也不渲染海报选择态 =="
none '<canvas' "$SSR" "SSR HTML 里没有 canvas"
none 'data-static-poster="true"' "$SSR" "海报选择是客户端行为，不进 SSR"

echo "== 2. WebGL 不可用 → 静态海报（同一家店，无 canvas） =="
dom_contract "$DUMP_NOGL" "webgl-off"
poster_contract "$DUMP_NOGL" "webgl-off"
need 'data-tier-reason="webgl-unavailable"' "$DUMP_NOGL" "WebGL 探测失败是明确的降级原因"
none 'shop-stage--3d-ready' "$DUMP_NOGL" "WebGL 失败时不隐藏 DOM 视觉（DOM 仍可点）"
need 'data-shop-3d-layer="true"' "$DUMP_NOGL" "海报位于 3D 覆盖层内，DOM 首屏原样保留"

echo "== 3. 3s 初始化超时 → 静态海报 =="
dom_contract "$DUMP_TIMEOUT" "init-timeout"
poster_contract "$DUMP_TIMEOUT" "init-timeout"
need 'data-tier-reason="init-timeout"' "$DUMP_TIMEOUT" "3s 超时是明确的降级原因"

echo "== 4. 持续低帧（<24fps 达 2s）→ 静态海报 =="
dom_contract "$DUMP_LOWFPS" "low-fps"
poster_contract "$DUMP_LOWFPS" "low-fps"
need 'data-tier-reason="low-fps"' "$DUMP_LOWFPS" "低帧率窗口是明确的降级原因"

echo "== 5. 低配档：Canvas 仍存在，dpr≤1.5 且阴影关闭 =="
dom_contract "$DUMP_LOW" "low-tier"
need 'data-shop-tier="low"' "$DUMP_LOW" "低配档位生效"
need 'data-tier-reason="low-end"' "$DUMP_LOW" "低端设备启发式是明确的降级原因"
need 'data-dpr-max="1.5"' "$DUMP_LOW" "低配档声明 dpr 上限 1.5"
need 'data-shadows="off"' "$DUMP_LOW" "低配档声明关闭实时阴影"
need '<canvas' "$DUMP_LOW" "低配档仍是 3D（不是海报）"
none 'data-static-poster="true"' "$DUMP_LOW" "低配档不误落海报"
src_needf 'dpr={[1, 1.5]}' "components/shop/Scene.tsx" "Scene 的 Canvas dpr 上限确实是 1.5"
src_need 'shadows={false}' "components/shop/Scene.tsx" "Scene 的 Canvas 确实关闭实时阴影"
src_none 'drei\|postprocessing\|OrbitControls' "components/shop/Scene.tsx" "无新增 3D 依赖 / 自由轨道控制"

echo "== 6. reduced-motion → 直接静态呈现，无呼吸/眨眼/挥手/推近 =="
dom_contract "$DUMP_REDUCE" "reduced-motion"
poster_contract "$DUMP_REDUCE" "reduced-motion"
need 'data-tier-reason="reduced-motion"' "$DUMP_REDUCE" "减弱动效直接落到静态海报"
src_none 'animation:' "app/shop-degrade.css" "海报样式不播放任何动画"
src_need '@media (prefers-reduced-motion: reduce)' "app/shop-degrade.css" "降级层显式尊重减弱动效"

echo "== 7. 默认档：WebGL 可用时仍是 3D，DOM 首屏完整 =="
dom_contract "$DUMP_GL" "normal"
need '<canvas' "$DUMP_GL" "正常档 hydration 后有 canvas"

echo "== 8. 骨架与海报一致 / 可点穿透（file:// fixture） =="
fixture_lines="$({ "${CHROME}" --headless --disable-gpu --no-sandbox --disable-dev-shm-usage --user-data-dir="$UDIR" --virtual-time-budget=4000 --dump-dom "$FIXTURE" 2>/dev/null || true; } \
  | grep -E '^[[:space:]]*(PASS|FAIL) ' | sed 's/^[[:space:]]*//; s#</pre>##' || true)"
if [ -z "$fixture_lines" ]; then
  bad "fixture 未产出 PASS/FAIL 行"
else
  printf '%s\n' "$fixture_lines"
  if printf '%s\n' "$fixture_lines" | grep -q '^FAIL '; then fail=1; fi
fi

echo "== 9. 降级层源码纪律 =="
src_need 'data-static-poster' "components/shop/StaticPoster.tsx" "海报是独立、可断言的组件"
src_none 'three\|@react-three/fiber\|webgl' "components/shop/StaticPoster.tsx" "海报零 WebGL 依赖"
src_none '商品' "components/shop/StaticPoster.tsx" "海报文案无禁用术语"
src_none '商品' "components/shop/ShopScene.tsx" "降级控制器无禁用术语"
src_none '商品' "app/shop-degrade.css" "降级样式无禁用术语"
src_need 'ShopSkeleton' "components/shop/ShopScene.tsx" "3D/海报两路都先显示灰阶骨架"
src_none '\-\-shop-' "app/shop-3d.css" "不得改动 3D 覆盖层 CSS 的场景色边界"

if [ "$fail" = "1" ]; then
  echo "== 降级阶梯: FAIL =="
  exit 1
fi
echo "== 降级阶梯: PASS =="
exit 0
