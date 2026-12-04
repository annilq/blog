#!/usr/bin/env bash
# 店员角色与手势表情回归（ticket 09）
# ---------------------------------------------------------------
# 红→绿跑同一条命令：自起 3109 上的 pnpm dev（127.0.0.1，不用 localhost），
# 系统 Chrome --dump-dom / --screenshot 断言渲染后的页面；file:// fixture 直接
# import 运行时同一个纯状态机，做可重放的确定性断言。不做像素 diff、不引测试框架。
set -uo pipefail

ROOT="${CLERK_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
PORT=3109
URL="http://127.0.0.1:${PORT}/"
SHOT="${SHOT:-/tmp/shop-clerk-1440x900.png}"
DUMP="$(mktemp)"
DUMP_REDUCED="$(mktemp)"
FIXTURE_DUMP="$(mktemp)"
MIRROR="$(mktemp)"
UDIR="$(mktemp -d /tmp/shop-clerk-chrome.XXXXXX)"
UDIR2="$(mktemp -d /tmp/shop-clerk-chrome-reduced.XXXXXX)"
FIXTURE="file://${ROOT}/scripts/clerk-fixture.html"
DEV_LOG=/tmp/shop-clerk-dev.log
STARTED=0
DEV_PID=""

cleanup() {
  if [ "$STARTED" = "1" ] && [ -n "$DEV_PID" ]; then
    kill "$DEV_PID" 2>/dev/null || true
  fi
  rm -f "$DUMP" "$DUMP_REDUCED" "$FIXTURE_DUMP" "$MIRROR"
  rm -rf "$UDIR" "$UDIR2"
}
trap cleanup EXIT

if ! curl -4 -fsS --max-time 60 "$URL" >/dev/null 2>&1; then
  echo ".. dev server not on :${PORT}, starting pnpm dev --port ${PORT}"
  (cd "$ROOT" && NEXTAUTH_SECRET=clerk-harness-dummy-secret pnpm dev --port "$PORT" --hostname 127.0.0.1) >"$DEV_LOG" 2>&1 &
  DEV_PID=$!
  STARTED=1
  ready=0
  for _ in $(seq 1 120); do
    if curl -4 -fsS --max-time 60 "$URL" >/dev/null 2>&1; then ready=1; break; fi
    sleep 1
  done
  if [ "$ready" != "1" ]; then
    echo "FAIL dev server did not become ready on :${PORT}"
    tail -60 "$DEV_LOG" 2>/dev/null || true
    exit 1
  fi
fi

if [ ! -x "$CHROME" ]; then
  echo "FAIL headless Chrome not found at $CHROME"
  exit 1
fi

# Chrome 127+ 需显式允许 SwiftShader 才能在 headless 下拿到 WebGL；不禁用 GPU。
# 3D 场景（canvas / role=img / ClerkMirror）在客户端 hydration 后才挂载；dev 模式
# 加载 chunk 较慢，9s 虚拟时间不足以等到 webglOk，故放宽到 30s 避免 dump 抢跑。
CHROME_FLAGS=(--headless --no-sandbox --disable-dev-shm-usage --hide-scrollbars --enable-unsafe-swiftshader --allow-file-access-from-files --virtual-time-budget=30000 --window-size=1440,900)
REDUCED_FLAGS=(--headless --no-sandbox --disable-dev-shm-usage --hide-scrollbars --enable-unsafe-swiftshader --allow-file-access-from-files --force-prefers-reduced-motion --virtual-time-budget=30000 --window-size=1440,900)

"${CHROME}" "${CHROME_FLAGS[@]}" --user-data-dir="$UDIR" --dump-dom "$URL" >"$DUMP" 2>/dev/null
"${CHROME}" "${CHROME_FLAGS[@]}" --user-data-dir="$UDIR" --screenshot="$SHOT" "$URL" >/dev/null 2>&1
echo ".. screenshot: $SHOT"
"${CHROME}" "${REDUCED_FLAGS[@]}" --user-data-dir="$UDIR2" --dump-dom "$URL" >"$DUMP_REDUCED" 2>/dev/null
"${CHROME}" --headless --no-sandbox --disable-dev-shm-usage --allow-file-access-from-files --virtual-time-budget=4000 --dump-dom "$FIXTURE" >"$FIXTURE_DUMP" 2>/dev/null

fail=0
ok()     { echo "PASS $1"; }
bad()    { echo "FAIL $1"; fail=1; }
need()   { if grep -qE -- "$1" "$2"; then ok "$3"; else bad "$3"; fi; }
none()   { if grep -qE -- "$1" "$2"; then bad "$3"; else ok "$3"; fi; }
src_need() {
  if [ -f "$2" ] && grep -qE -- "$1" "$2"; then ok "$3"; else bad "$3"; fi
}
src_needf() {
  if [ -f "$2" ] && grep -qF -- "$1" "$2"; then ok "$3"; else bad "$3"; fi
}
src_none() {
  if [ ! -f "$2" ]; then bad "$3 (file missing: $2)";
  elif grep -qE -- "$1" "$2"; then bad "$3"; else ok "$3"; fi
}
count_eq() {
  if [ "$1" = "$2" ]; then ok "$3 (count=$1)"; else bad "$3 (count=$1, want=$2)"; fi
}

echo "== 1. 店员在 3D 场景里，偏左且被柜台遮挡 =="
need '<canvas' "$DUMP" "WebGL 可用时 3D canvas 存在"
need 'role="img"' "$DUMP" "canvas 外层带 role=img 语义"
wrapper="$(perl -0777 -ne 'if (/<div\b[^>]*role="img"[^>]*aria-label="[^"]*店员[^"]*"[^>]*>/s) { print $& }' "$DUMP")"
if [ -n "$wrapper" ]; then ok "场景 aria-label 明确含店员"; else bad "场景 aria-label 明确含店员"; fi
need 'data-clerk-3d="true"' "$DUMP" "3D 店员存在（data-clerk-3d 镜像）"
need 'data-clerk-side="left"' "$DUMP" "店员位于偏左"
need 'data-clerk-occluded="true"' "$DUMP" "店员下缘被柜台遮挡"
need 'data-clerk="true"' "$DUMP" "DOM 店员剪影仍在（移动端一次性招手未被取代）"
src_needf '[-1.1, 0, 0.3]' "components/shop/Clerk3D.tsx" "3D 店员世界坐标 x=-1.1（偏左、柜台后）"
src_needf '[0, 0, 1.2]' "components/shop/Scene.tsx" "柜台在更靠近相机的 z=1.2，遮住店员下缘"
src_none 'legGeometry|footGeometry|腿' "components/shop/Clerk3D.tsx" "不建下肢、无下半身动画"

echo "== 2. 手势 / 表情状态机：确定性钩子（纯函数 + DOM 镜像） =="
fixture_lines="$({ grep -E '^[[:space:]]*(PASS|FAIL) ' "$FIXTURE_DUMP" || true; } | sed 's/^[[:space:]]*//; s/&gt;/>/g; s#</pre>##')"
if [ -z "$fixture_lines" ]; then
  bad "fixture 未产出 PASS/FAIL 行"
else
  printf '%s\n' "$fixture_lines"
  if printf '%s\n' "$fixture_lines" | grep -q '^FAIL '; then fail=1; fi
fi
src_need 'export function clerkTransition' "components/shop/clerk-state.mjs" "导出纯转移函数"
src_none 'document\.|window\.|performance\.|Date\.' "components/shop/clerk-state.mjs" "纯函数不碰 DOM / 时间源"
need 'data-clerk-gesture="idle"' "$DUMP" "DOM 镜像暴露 gesture"
need 'data-clerk-expression="calm"' "$DUMP" "DOM 镜像暴露 expression"
need 'data-clerk-blink-count=' "$DUMP" "DOM 镜像暴露 blink 计数"
need 'data-clerk-wave-count=' "$DUMP" "DOM 镜像暴露 wave 计数"

echo "== 3. 指针悬停 / 点击接线（fixture 已逐条断言状态转移） =="
src_need 'elementFromPoint' "components/shop/Clerk3D.tsx" "用 elementFromPoint 判定悬停对象"
src_need 'pointermove' "components/shop/Clerk3D.tsx" "监听指针移动"
src_need 'HOVER_EXHIBIT' "components/shop/Clerk3D.tsx" "悬停展品 -> 指向事件"
src_need 'HOVER_CLERK' "components/shop/Clerk3D.tsx" "悬停店员 -> 注视/招手事件"
src_need 'CLICK_CLERK' "components/shop/Clerk3D.tsx" "点击店员 -> 眨眼+微笑+点头"
src_need 'CLICK_EXHIBIT' "components/shop/Clerk3D.tsx" "打开展品 -> 微笑"
src_need 'setTimeout' "components/shop/Clerk3D.tsx" "4~8s 随机眨眼调度器"
src_need 'useFrame' "components/shop/Clerk3D.tsx" "几何变换由 useFrame 驱动"
src_need 'frameloop="demand"' "components/shop/Scene.tsx" "相机仍用 demand 渲染"

echo "== 4. reduced-motion 退化为静态店员 =="
need 'data-clerk-reduced="true"' "$DUMP_REDUCED" "减弱动效时标记 reduced"
need 'data-clerk-gesture="idle"' "$DUMP_REDUCED" "reduced 时手势停在 idle"
need 'data-clerk-expression="calm"' "$DUMP_REDUCED" "reduced 时表情停在 calm"
need 'data-clerk-blink-count="0"' "$DUMP_REDUCED" "reduced 时无眨眼"
need 'data-clerk-wave-count="0"' "$DUMP_REDUCED" "reduced 时无招手"
none 'data-clerk-nod="true"|data-clerk-shrug="true"' "$DUMP_REDUCED" "reduced 时无点头/摊手"
src_need 'prefers-reduced-motion' "components/shop/Scene.tsx" "Scene 读取 prefers-reduced-motion"

echo "== 5. 零信息承载：不产出文字 / 控件 / 导航 / 联系 =="
mirror_inner="$(perl -0777 -ne 'if (/<div\b[^>]*clerk-3d-mirror[^>]*>(.*?)<\/div>/s) { print $1 }' "$DUMP")"
if [ -z "$mirror_inner" ]; then ok "店员镜像无文字内容"; else bad "店员镜像含文字内容: $mirror_inner"; fi
perl -0777 -ne 'if (/<div\b[^>]*clerk-3d-mirror[^>]*>/s) { print $& }' "$DUMP" >"$MIRROR"
none 'href=|<button|<a |mailto|联系|商品' "$MIRROR" "店员镜像无链接/按钮/联系动作"
src_none 'window\.open|location\.href|navigate\(|mailto|联系' "components/shop/Clerk3D.tsx" "3D 店员代码无导航/联系出口"
count_eq "$(grep -o 'data-exhibit-id="' "$DUMP" | wc -l | tr -d ' ')" 5 "五件展品 DOM 未被店员替换"
count_eq "$(grep -o 'data-nav-object="' "$DUMP" | wc -l | tr -d ' ')" 4 "四个导航物件仍在"

echo "== 6. shop-* 场景色只在材质代码（ADR-0003） =="
src_need --shop- "components/shop/Clerk3D.tsx" "店员材质层读取 shop-* token"
src_none --shop- "app/shop-3d.css" "CSS 层不读场景色 token"
src_none --shop- "scripts/clerk-fixture.html" "fixture 不读场景色 token"
src_none '商品' "components/shop/Clerk3D.tsx" "3D 店员代码无禁用术语"
src_none '商品' "components/shop/clerk-state.mjs" "状态机代码无禁用术语"
src_none 'drei|postprocessing|GLTFLoader' "components/shop/Clerk3D.tsx" "未引入 drei / postprocessing / glTF"

echo "== 7. 截图 =="
if [ -s "$SHOT" ]; then ok "截图已生成：$SHOT"; else bad "截图未生成"; fi

if [ "$fail" = "1" ]; then
  echo "== 店员角色与手势表情: FAIL =="
  exit 1
fi
echo "== 店员角色与手势表情: PASS =="
exit 0
