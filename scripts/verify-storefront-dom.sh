#!/usr/bin/env bash
# 作品优先首页 · 结构回归基线（direction A）
# ---------------------------------------------------------------
# 红→绿都跑同一条命令：清掉共享 .next 的旧 harness 进程 → 起 3102 的 pnpm dev
# （dummy secret）→ 系统 Chrome --dump-dom 断言渲染后的真实 DOM，--screenshot
# 留一张 1440×1000 视觉证据。不引入测试框架，不做像素 diff。
# 127.0.0.1 only（localhost 会走 ::1 卡住）。
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
PORT=3102
BASE="http://127.0.0.1:${PORT}"
SHOT="${SHOT:-${ROOT}/scripts/portfolio-home-1440x1000.png}"
DUMP="$(mktemp)"
UDIR="$(mktemp -d /tmp/portfolio-dom-chrome.XXXXXX)"
DEV_LOG="/tmp/portfolio-dom-dev-${PORT}.log"
DEV_PID=""
STARTED=0

cleanup() {
  if [ "$STARTED" = "1" ] && [ -n "$DEV_PID" ]; then kill "$DEV_PID" 2>/dev/null || true; fi
  rm -f "$DUMP"; rm -rf "$UDIR"
}
trap cleanup EXIT

echo "== 清理共享 .next 的 harness dev server（3102–3112） =="
for p in 3102 3103 3104 3105 3106 3107 3112; do
  pids="$(lsof -nP -iTCP:"$p" -sTCP:LISTEN -t 2>/dev/null | tr '\n' ' ' || true)"
  if [ -n "$pids" ]; then echo "[setup] kill port $p: $pids"; kill $pids 2>/dev/null || true; fi
done
sleep 1

if ! curl -4 -fsS --max-time 3 "$BASE/" >/dev/null 2>&1; then
  echo "[setup] NEXTAUTH_SECRET=portfolio-dom-harness-dummy-secret pnpm dev --port ${PORT} --hostname 127.0.0.1"
  (cd "$ROOT" && NEXTAUTH_SECRET=portfolio-dom-harness-dummy-secret pnpm dev --port "$PORT" --hostname 127.0.0.1) >"$DEV_LOG" 2>&1 &
  DEV_PID=$!; STARTED=1
  ready=0
  for _ in $(seq 1 120); do
    if curl -4 -fsS --max-time 3 "$BASE/" >/dev/null 2>&1; then ready=1; break; fi
    sleep 1
  done
  if [ "$ready" != "1" ]; then
    echo "FAIL dev server did not become ready at ${BASE}"; tail -40 "$DEV_LOG" 2>/dev/null || true; exit 1
  fi
fi
echo "[setup] dev server reachable at ${BASE}"

if [ ! -x "$CHROME" ]; then echo "FAIL headless Chrome not found at $CHROME"; exit 1; fi

CHROME_FLAGS=(--headless --disable-gpu --no-sandbox --disable-dev-shm-usage --hide-scrollbars --user-data-dir="$UDIR" --virtual-time-budget=8000 --window-size=1440,1000)
"${CHROME}" "${CHROME_FLAGS[@]}" --dump-dom "$BASE/" >"$DUMP" 2>/dev/null
"${CHROME}" "${CHROME_FLAGS[@]}" --screenshot="$SHOT" "$BASE/" >/dev/null 2>&1
echo ".. screenshot: $SHOT"

fail=0
ok()   { echo "PASS $1"; }
bad()  { echo "FAIL $1"; fail=1; }
need() { if grep -q "$1" "$DUMP"; then ok "$2"; else bad "$2"; fi; }
none() { if grep -q "$1" "$DUMP"; then bad "$2"; else ok "$2"; fi; }

echo "== 首页结构断言（/ @ 1440x1000） =="

need 'data-portfolio-home="true"' '作品集首屏存在 (data-portfolio-home)'
need 'pf-brand">One Piece' '顶栏品牌 One Piece'
need '目前可接受合作' '顶栏可接状态'
need 'pf-status__dot' '绿色状态点'
need 'href="#contact"' '顶栏联系锚点指向 #contact'
need 'PORTFOLIO · 前端开发' 'Hero overline'
need '把复杂的前端，' 'Hero 标题上半句'
need '<em>做成能用的产品</em>' 'Hero 标题下半句带强调'
need '我是刘强' 'Hero lead 介绍身份'
need '远程工作' 'Hero lead 说明在找远程工作'
need '<b>方向</b>' '事实行：方向'
need '<b>合作</b>' '事实行：合作'
need '<b>价格</b>' '事实行：价格'
need 'href="#work">看我做过什么' 'CTA 看我做过什么 → #work'
need 'href="#contact">直接联系我' 'CTA 直接联系我 → #contact'
need '前端开发 · 南昌' '装饰立绘署名'

need '精选项目 / SELECTED WORK' '#work 段落标签'
need 'id="work"' '#work 锚点存在'
cards="$(grep -o 'data-portfolio-card="true"' "$DUMP" | wc -l | tr -d ' ')"
[ "$cards" = "5" ] && ok "恰好五张项目卡片 (count=$cards)" || bad "恰好五张项目卡片 (count=$cards)"
opens="$(grep -o 'data-open-exhibit="' "$DUMP" | wc -l | tr -d ' ')"
[ "$opens" = "10" ] && ok "五张可见卡片 + 五个 sr-only 真实按钮 (count=$opens)" || bad "data-open-exhibit 总数 (count=$opens)"
for id in card-market-nextjs card-market openedu basketball-highlights chat-ollama; do
  need "data-open-exhibit=\"${id}\"" "项目卡片 ${id} 可打开面板"
done
need 'pf-card--featured' '第一张卡片为精选宽卡'
need 'Payload CMS 3' '精选卡用 exhibit story 的描述'
need '能力 / CAPABILITIES' '能力段落存在'
for tag in React TypeScript 'React Native' 'Next.js' Node Python PostgreSQL 性能优化 Docker 工程化; do
  need ">${tag}<" "能力标签 ${tag}"
done
need 'id="contact"' '#contact 锚点存在'
need '在找远程全职 / 兼职 / 按项目合作' '联系条写明可接的活'
need '价格面议 · anniliuq@gmail.com' '联系条写明面议与邮箱'
need 'href="mailto:anniliuq@gmail.com"' '发邮件联系是真实 mailto'

need 'data-portfolio-a11y="true"' 'sr-only 可达清单存在'
for href in /post /thoughts /book /profile; do
  need "data-a11y-href=\"${href}\"" "sr-only 清单含真实链接 ${href}"
done
a11y_buttons="$(perl -0777 -ne 'if (/<nav\b[^>]*data-portfolio-a11y="true"[^>]*>.*?<\/nav>/s) { $b=$&; $n=()=$b=~/data-open-exhibit="/g; print $n }' "$DUMP")"
a11y_buttons="${a11y_buttons:-0}"
[ "$a11y_buttons" = "5" ] && ok "sr-only 清单含 5 个真实 button" || bad "sr-only button 数 ($a11y_buttons)"

echo "== 旧店铺结构 / 术语纪律 =="
for marker in data-shop-stage data-below-fold data-clerk data-nav-object data-skillboard data-counter shop-stage--paused; do
  none "$marker" "不再渲染旧店铺标记 ${marker}"
done
none '商品' '无禁用术语「商品」'
none '不单卖' '可见文案无规则口播「不单卖」'
none '不是展品' '可见文案无规则口播「不是展品」'
need 'aria-label="页脚导航"' 'SiteFooter 仍保留'

if [ "$fail" = "1" ]; then echo "== 作品优先首页结构: FAIL =="; exit 1; fi
echo "== 作品优先首页结构: PASS =="
exit 0
