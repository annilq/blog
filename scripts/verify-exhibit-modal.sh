#!/usr/bin/env bash
# 展品 Modal 五段结构回归基线（ticket 03）
# ---------------------------------------------------------------
# 红→绿都跑同一条命令：先起（或复用）3103 上的 pnpm dev，再用系统 Chrome
# 的 --dump-dom 断言真实渲染 DOM、用 --screenshot 留视觉证据。
# · file:// fixture 跑计算样式 / 几何 / 三条关闭路径 / 焦点陷阱（模拟点击真实按钮）。
# · 线上 /?exhibit=<id> 深链取同一组件的打开态，逐件断言真实数据驱动的五段结构。
# 不引入测试框架，不做像素 diff。
# 注意：不能开 pipefail —— grep -q 命中即退出会让上游 printf 收到 SIGPIPE，
# 在 pipefail 下把本该成功的断言误判成失败（大 DOM 单行时尤其明显）。
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
PORT=3103
BASE="http://127.0.0.1:${PORT}"
FIXTURE="file://${ROOT}/scripts/exhibit-modal-fixture.html"
DEV_LOG=/tmp/exhibit-modal-dev-${PORT}.log
STARTED=0
DEV_PID=""
UDIR="$(mktemp -d /tmp/exhibit-modal-chrome.XXXXXX)"
CHROME_FLAGS=(--headless --disable-gpu --no-sandbox --disable-dev-shm-usage --hide-scrollbars --user-data-dir="$UDIR" --virtual-time-budget=8000)

cleanup() {
  if [ "$STARTED" = "1" ] && [ -n "$DEV_PID" ]; then
    kill "$DEV_PID" 2>/dev/null || true
  fi
  rm -rf "$UDIR"
}
trap cleanup EXIT

chrome_dump() { "${CHROME}" "${CHROME_FLAGS[@]}" --dump-dom "$1" 2>/dev/null; }
chrome_shot() { "${CHROME}" "${CHROME_FLAGS[@]}" --screenshot="$1" --window-size="$2" "$3" 2>/dev/null; }

if ! curl -4 -fsS --max-time 3 "${BASE}/" >/dev/null 2>&1; then
  echo "[setup] starting: NEXTAUTH_SECRET=exhibit-modal-harness-dummy-secret pnpm dev --port ${PORT} --hostname 127.0.0.1"
  ( cd "$ROOT" && NEXTAUTH_SECRET=exhibit-modal-harness-dummy-secret pnpm dev --port "$PORT" --hostname 127.0.0.1 ) >"$DEV_LOG" 2>&1 &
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

if [ ! -x "$CHROME" ]; then
  echo "FAIL headless Chrome not found at $CHROME"
  exit 1
fi

echo "[setup] dev server reachable at ${BASE}"
fail=0
ok()   { echo "PASS $1"; }
bad()  { echo "FAIL $1"; fail=1; }
need() { if printf '%s' "$1" | grep -q "$2"; then ok "$3"; else bad "$3"; fi; }

echo "== 夹具：计算样式 / 几何 / 交互（file://） =="
fixture_lines="$(chrome_dump "$FIXTURE" \
  | grep -E '^[[:space:]]*(PASS|FAIL) ' | sed 's/^[[:space:]]*//; s#</pre>##' || true)"
if [ -z "$fixture_lines" ]; then
  bad "fixture 未产出 PASS/FAIL 行"
else
  printf '%s\n' "$fixture_lines"
  if printf '%s\n' "$fixture_lines" | grep -q '^FAIL '; then fail=1; fi
fi

echo "== 线上真实组件（/ @ 1440x900，逐件打开） =="
IDS="card-market-nextjs card-market openedu basketball-highlights chat-ollama"
NAMES="card-market-nextjs card-market openedu basketball-highlights chat-ollama"
i=0
for id in $IDS; do
  i=$((i+1))
  name=$(echo "$NAMES" | awk -v n="$i" '{print $n}')
  dom="$(chrome_dump "${BASE}/?exhibit=${id}")"
  # 虚拟时间预算下 React 水合偶尔比 dump 晚一拍；没拿到面板就重试（最多 3 次）。
  tries=0
  while ! printf '%s' "$dom" | grep -q 'data-exhibit-modal="true"' && [ "$tries" -lt 3 ]; do
    sleep 1
    dom="$(chrome_dump "${BASE}/?exhibit=${id}")"
    tries=$((tries + 1))
  done

  if printf '%s' "$dom" | grep -q 'data-exhibit-modal="true"'; then
    ok "展品 ${id} 打开 Modal"
  else
    bad "展品 ${id} 打开 Modal"
  fi

  if printf '%s' "$dom" | grep -q "data-exhibit-id=\"${id}\""; then
    ok "展品 ${id} 面板绑定正确数据"
  else
    bad "展品 ${id} 面板绑定正确数据"
  fi

  secs="$(printf '%s' "$dom" | grep -o 'data-section="[^"]*"' | tr '\n' ' ' | sed 's/ $//')"
  want='data-section="positioning" data-section="story" data-section="stack" data-section="shots" data-section="exit"'
  if [ "$secs" = "$want" ]; then
    ok "展品 ${id} 恰好五段且段序一致"
  else
    bad "展品 ${id} 恰好五段且段序一致 (${secs})"
  fi

  groups="$(printf '%s' "$dom" | grep -o 'data-stack-group="[^"]*"' | tr '\n' ' ' | sed 's/ $//')"
  if [ "$groups" = 'data-stack-group="前端" data-stack-group="后端" data-stack-group="基础设施"' ]; then
    ok "展品 ${id} 技术栈分三组"
  else
    bad "展品 ${id} 技术栈分三组 (${groups})"
  fi

  if printf '%s' "$dom" | grep -q 'data-shots-scroll="true"'; then
    ok "展品 ${id} 截图横滑容器存在"
  else
    bad "展品 ${id} 截图横滑容器存在"
  fi

  if printf '%s' "$dom" | grep -q 'data-scene-paused="true"' \
     && printf '%s' "$dom" | grep -q 'shop-stage--paused'; then
    ok "展品 ${id} 场景压暗/暂停标记存在"
  else
    bad "展品 ${id} 场景压暗/暂停标记存在"
  fi

  if printf '%s' "$dom" | grep -q "id=\"ex-modal-title\"[^>]*>${name}<"; then
    ok "展品 ${id} 标题来自 exhibits.ts"
  else
    # 标题与 id 之间可能夹 className，退一步只查名字出现在面板里
    need "$dom" ">${name}<" "展品 ${id} 标题来自 exhibits.ts"
  fi

  if printf '%s' "$dom" | grep -qi '<form'; then
    bad "展品 ${id} 面板无表单"
  else
    ok "展品 ${id} 面板无表单"
  fi

  if printf '%s' "$dom" | grep -q '商品'; then
    bad "展品 ${id} 无禁用术语「商品」"
  else
    ok "展品 ${id} 无禁用术语「商品」"
  fi
done

# 三条关闭路径 / 焦点陷阱 / 焦点环由 fixture 覆盖；这里补 sr-only 真实入口。
closed="$(chrome_dump "${BASE}/")"
# 工单 05 的下方可见清单也带 data-open-exhibit；只数 sr-only 可达清单里的 5 个。
a11y="$(perl -0777 -ne 'if (/<nav\b[^>]*data-shop-a11y="true"[^>]*>.*?<\/nav>/s) { $b=$&; $n=()=$b=~/data-open-exhibit="/g; print $n }' <<<"$closed")"
a11y="${a11y:-0}"
if [ "$a11y" = "5" ]; then
  ok "sr-only 清单含 5 个真实开面板按钮"
else
  bad "sr-only 清单含 5 个真实开面板按钮 (${a11y})"
fi
if printf '%s' "$closed" | grep -q 'data-exhibit-modal="true"'; then
  bad "未打开时 Modal 不渲染"
else
  ok "未打开时 Modal 不渲染"
fi

# ---- 截图（人工 read_image 查看，非像素 diff） ----
# headless Chrome 的 --window-size 会把布局视口夹到最小 500px，无法用 CLI 取到真 375px；
# 500px 仍在 640px 断点内，能真实呈现移动端底部 sheet。
chrome_shot "${ROOT}/scripts/exhibit-modal-desktop.png" 1440,900 "${BASE}/?exhibit=card-market-nextjs"
chrome_shot "${ROOT}/scripts/exhibit-modal-sheet.png" 500,800 "${BASE}/?exhibit=card-market-nextjs"
echo "[setup] screenshots: scripts/exhibit-modal-{desktop,sheet}.png"

if [ "$fail" = "1" ]; then
  echo "== 展品 Modal: FAIL =="
  exit 1
fi
echo "== 展品 Modal: PASS =="
exit 0
