#!/usr/bin/env bash
# 3D 导航物件与展品命中回归（ticket 10）
# ---------------------------------------------------------------
# 红→绿跑同一条命令：自起 3110 上的 pnpm dev（127.0.0.1，不用 localhost），
# 系统 Chrome --dump-dom / --screenshot 断言真实渲染页面；file:// fixture
# 断言键盘 / sr-only / 焦点环；不做像素 diff、不引测试框架。
# ?hit=<steps> 是 Scene.tsx 暴露的确定性命中钩子（与 ShopStage 的 ?exhibit=
# 深链同一思路），让 dump-dom 能取到 3D 命中后的真实组件状态与镜像。
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
PORT=3110
BASE="http://127.0.0.1:${PORT}"
SHOT="${SHOT:-/tmp/shop-3d-hit-testing-1440x900.png}"
DUMP="$(mktemp)"
D_EXHIBIT="$(mktemp)"
D_DEEPLINK="$(mktemp)"
D_HOVER="$(mktemp)"
D_NAV="$(mktemp)"
D_CLOSE="$(mktemp)"
D_FIXTURE="$(mktemp)"
UDIR="$(mktemp -d /tmp/shop-3d-hit-chrome.XXXXXX)"
FIXTURE="file://${ROOT}/scripts/three-hit-fixture.html"
DEV_LOG=/tmp/shop-3d-hit-testing-dev.log
STARTED=0
DEV_PID=""

cleanup() {
  if [ "$STARTED" = "1" ] && [ -n "$DEV_PID" ]; then
    kill "$DEV_PID" 2>/dev/null || true
  fi
  rm -f "$DUMP" "$D_EXHIBIT" "$D_DEEPLINK" "$D_HOVER" "$D_NAV" "$D_CLOSE" "$D_FIXTURE"
  rm -rf "$UDIR"
}
trap cleanup EXIT

if ! curl -4 -fsS --max-time 60 "$BASE/" >/dev/null 2>&1; then
  echo ".. dev server not on :${PORT}, starting pnpm dev --port ${PORT}"
  (cd "$ROOT" && NEXTAUTH_SECRET=hit-testing-harness-dummy-secret pnpm dev --port "$PORT" --hostname 127.0.0.1) >"$DEV_LOG" 2>&1 &
  DEV_PID=$!
  STARTED=1
  ready=0
  for _ in $(seq 1 120); do
    if curl -4 -fsS --max-time 60 "$BASE/" >/dev/null 2>&1; then ready=1; break; fi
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
FLAGS=(--headless --no-sandbox --disable-dev-shm-usage --hide-scrollbars --enable-unsafe-swiftshader --allow-file-access-from-files --virtual-time-budget=9000 --window-size=1440,900)
chrome_dump() { "${CHROME}" "${FLAGS[@]}" --user-data-dir="$UDIR" --dump-dom "$1" 2>/dev/null; }
chrome_shot() { "${CHROME}" "${FLAGS[@]}" --user-data-dir="$UDIR" --screenshot="$1" "$2" 2>/dev/null; }

echo "[setup] serving ${BASE}, dumping rendered DOM"
chrome_dump "$BASE/" >"$DUMP"
chrome_dump "$BASE/?hit=exhibit:2" >"$D_EXHIBIT"
chrome_dump "$BASE/?exhibit=openedu" >"$D_DEEPLINK"
chrome_dump "$BASE/?hit=hover:2" >"$D_HOVER"
chrome_dump "$BASE/?hit=nav:shelf" >"$D_NAV"
chrome_dump "$BASE/?hit=exhibit:2,close" >"$D_CLOSE"
chrome_dump "$FIXTURE" >"$D_FIXTURE"
chrome_shot "$SHOT" "$BASE/?hit=exhibit:2"
echo "[setup] screenshot: $SHOT"

fail=0
ok()   { echo "PASS $1"; }
bad()  { echo "FAIL $1"; fail=1; }
need() { if grep -qF -- "$1" "$2"; then ok "$3"; else bad "$3"; fi; }
none() { if grep -qF -- "$1" "$2"; then bad "$3"; else ok "$3"; fi; }
count_eq() {
  if [ "$1" = "$2" ]; then ok "$3 (count=$1)"; else bad "$3 (count=$1, want=$2)"; fi
}
src_need() {
  if [ -f "$2" ] && grep -qE -- "$1" "$2"; then ok "$3"; else bad "$3"; fi
}
src_needf() {
  if [ -f "$2" ] && grep -qF -- "$1" "$2"; then ok "$3"; else bad "$3"; fi
}
src_none() {
  if [ ! -f "$2" ]; then bad "$3 (file missing: $2)";
  elif grep -qE -- "$1" "$2"; then bad "$3"; else ok "$3"; fi;
}

echo "== 1. 四个 3D 导航物件命中模型与去向 =="
need 'data-3d-hit-model="true"' "$DUMP" "3D 命中模型镜像存在"
count_eq "$(grep -o 'data-3d-nav="' "$DUMP" | wc -l | tr -d ' ')" 4 "四个 3D 导航物件都在命中模型里"
count_eq "$(grep -o 'data-3d-exhibit="' "$DUMP" | wc -l | tr -d ' ')" 5 "五件 3D 展品都在命中模型里"
for pair in "shelf:/post" "notes:/thoughts" "books:/book" "badge:/profile"; do
  id="${pair%%:*}"; dest="${pair##*:}"
  if grep -qF "data-3d-nav=\"${id}\"" "$DUMP" && grep -qF "data-3d-nav-dest=\"${dest}\"" "$DUMP"; then
    ok "3D 导航物件 ${id} → ${dest}"
  else
    bad "3D 导航物件 ${id} → ${dest}"
  fi
done
# 胸牌必须是柜台独立立牌，绝不挂在店员：源码里坐标分离 + 镜像标记。
src_needf 'data-nav-object="badge"' "components/shop/ShopStage.tsx" "胸牌在 DOM 层是独立导航物件"
src_need 'NAV_HITS' "components/shop/Scene.tsx" "3D 命中模型复用一份导航数据"

echo "== 2. 五件 3D 展品点开同一个 Modal =="
need 'data-exhibit-modal="true"' "$D_EXHIBIT" "3D 命中展品后打开 Modal"
need 'id="ex-modal-title">openedu<' "$D_EXHIBIT" "3D 命中的展品绑定正确数据"
secs='data-section="positioning" data-section="story" data-section="stack" data-section="shots" data-section="exit"'
for f in "$D_EXHIBIT" "$D_DEEPLINK"; do
  got="$(grep -o 'data-section="[^"]*"' "$f" | tr '\n' ' ' | sed 's/ $//')"
  if [ "$got" = "$secs" ]; then ok "3D 命中与 DOM 深链是同一个五段 Modal"; else bad "3D 命中与 DOM 深链五段不一致 (${got})"; fi
done
src_needf 'openExhibitModal' "components/shop/Scene.tsx" "3D 命中复用 ExhibitModal 导出的开放入口"
src_needf 'SHOP_OPEN_EXHIBIT_EVENT' "components/shop/ExhibitModal.tsx" "统一事件由 ExhibitModal 导出，3D 命中不复制面板"
src_none '<ExhibitModal' "components/shop/Scene.tsx" "Scene 不自己渲染第二份面板"

echo "== 3. 悬停展品触发店员指向手势 =="
need 'data-3d-hovered="exhibit:openedu"' "$D_HOVER" "3D 悬停命中镜像记录展品"
need 'data-clerk-gesture="point"' "$D_HOVER" "悬停 3D 展品 → 店员指向手势"
need 'data-clerk-point="2"' "$D_HOVER" "指向对应展品槽位"
src_needf 'HOVER_EXHIBIT' "components/shop/Scene.tsx" "3D 命中喂给店员状态机的悬停事件"
src_needf 'useClerkController' "components/shop/Scene.tsx" "3D 命中与店员共用同一个控制器"

echo "== 4. 相机约 600ms 推近、关闭复位、无自由轨道 =="
need 'data-3d-camera-ms="600"' "$DUMP" "相机聚焦时长标记为 600ms"
need 'data-3d-camera="focused"' "$D_EXHIBIT" "点展品后相机完成推近"
need 'data-3d-camera="idle"' "$D_CLOSE" "关闭 Modal 后相机复位"
none 'data-exhibit-modal="true"' "$D_CLOSE" "关闭钩子确实关掉了 Modal"
src_need '600|0\.6' "components/shop/Scene.tsx" "相机用 600ms 显式补间"
src_none 'OrbitControls|TrackballControls|MapControls|PointerLockControls|ArcballControls' "components/shop/Scene.tsx" "没有自由轨道控制"
src_none 'drei|postprocessing' "components/shop/Scene.tsx" "未引入 drei / postprocessing"
src_needf 'frameloop="demand"' "components/shop/Scene.tsx" "固定机位仍是 demand 渲染"

echo "== 5. 键盘 / 读屏等价且不重复导航 =="
need 'data-shop-a11y="true"' "$DUMP" "sr-only 语义清单仍在（语义源）"
count_eq "$(grep -o 'data-a11y-href="' "$DUMP" | wc -l | tr -d ' ')" 4 "sr-only 四个真实导航链接"
count_eq "$(perl -0777 -ne 'if (/<nav\b[^>]*data-shop-a11y="true"[^>]*>.*?<\/nav>/s) { $b=$&; $n=()=$b=~/data-open-exhibit="/g; print $n }' "$DUMP")" 5 "sr-only 五个真实展品按钮"
need 'data-3d-nav-intent="/post"' "$D_NAV" "3D 书架命中解析到 /post"
need 'data-3d-nav-guard="true"' "$D_NAV" "3D 命中抑制了 DOM 链接的重复导航"
src_need 'stopPropagation\(\)|preventDefault\(\)' "components/shop/Scene.tsx" "捕获阶段拦住双份指针事件"
src_needf ':focus-visible' "components/shop/Scene.tsx" "焦点环样式存在"
src_needf 'data-shop-a11y' "components/shop/Scene.tsx" "焦点环只作用于 sr-only 语义清单"

echo "== 6. fixture：焦点环 / sr-only 计算样式 =="
f_lines="$(grep -E '^[[:space:]]*(PASS|FAIL) ' "$D_FIXTURE" | sed 's/^[[:space:]]*//; s#</pre>##' || true)"
if [ -z "$f_lines" ]; then
  bad "fixture 未产出 PASS/FAIL 行"
else
  printf '%s\n' "$f_lines"
  if printf '%s\n' "$f_lines" | grep -q '^FAIL '; then fail=1; fi
fi

echo "== 7. 术语 / 颜色边界 =="
none '商品' "$DUMP" "渲染页面无禁用术语「商品」"
src_none '商品' "components/shop/Scene.tsx" "场景代码无禁用术语"
src_none '\-\-shop-(wood|paper|brass|wall|floor|light)' "scripts/three-hit-fixture.html" "fixture 不读场景色 token"

echo "== 8. 截图 =="
if [ -s "$SHOT" ]; then ok "截图已生成：$SHOT"; else bad "截图未生成"; fi

if [ "$fail" = "1" ]; then
  echo "== 3D 命中: FAIL =="
  exit 1
fi
echo "== 3D 命中: PASS =="
exit 0
