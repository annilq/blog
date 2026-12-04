#!/usr/bin/env bash
# 深色模式「换灯光不换模型」回归基线（ticket 06）
# ---------------------------------------------------------------
# 红→绿都跑同一条命令：自起（或复用）3106 上的 pnpm dev，再用系统 Chrome 的
# --dump-dom 断言真实 / 页在两种主题下的 DOM，用 file:// fixture 断言计算样式
# 与几何；--screenshot 留视觉证据。不引入测试框架，不做像素 diff。
#
# 主题开关（本机实测）：next-themes attribute="data-joy-color-scheme" 跟随
# prefers-color-scheme。Chrome headless 里 --force-dark-mode → dark，
# --blink-settings=preferredColorScheme=1 → light（0 是 dark）。fixture 直接把
# 属性写到 <html>，与 next-themes 的落点一致，所以不需要 Chrome 参与。
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
PORT=3106
BASE="http://127.0.0.1:${PORT}"
FIXTURE="file://${ROOT}/scripts/dark-mode-fixture.html"
DEV_LOG="/tmp/dark-mode-dev-${PORT}.log"
UDIR="$(mktemp -d /tmp/dark-mode-chrome.XXXXXX)"
DEV_PID=""
STARTED=0
fail=0

cleanup() {
  if [ "$STARTED" = "1" ] && [ -n "$DEV_PID" ]; then kill "$DEV_PID" 2>/dev/null || true; fi
  rm -rf "$UDIR" "$TMPDIR_WORK"
}
trap cleanup EXIT
TMPDIR_WORK="$(mktemp -d /tmp/dark-mode-data.XXXXXX)"
LIGHT_DOM="$TMPDIR_WORK/light-dom.html"
DARK_DOM="$TMPDIR_WORK/dark-dom.html"
LIGHT_KV="$TMPDIR_WORK/light-kv.txt"
DARK_KV="$TMPDIR_WORK/dark-kv.txt"

ok()   { echo "PASS $1"; }
bad()  { echo "FAIL $1"; fail=1; }
need() { if grep -q "$1" "$2"; then ok "$3"; else bad "$3"; fi; }
none() { if grep -q "$1" "$2"; then bad "$3"; else ok "$3"; fi; }
kv()   { grep -m1 "^$1=" "$2" | sed "s/^$1=//" || true; }
check(){ if [ "$2" = "$3" ]; then ok "$1"; else bad "$1 ($2 != $3)"; fi; }
num()  { awk "BEGIN{print ($1)}" 2>/dev/null || echo 0; }

if [ ! -x "$CHROME" ]; then
  echo "FAIL headless Chrome not found at $CHROME"
  exit 1
fi

# ---- setup: 自起 dev server（带 next-auth 需要的假 secret） ----
if ! curl -4 -fsS --max-time 5 "$BASE/" >/dev/null 2>&1; then
  echo ".. dev server not on :${PORT}, starting pnpm dev --port ${PORT}"
  (cd "$ROOT" && NEXTAUTH_SECRET=dark-mode-harness-dummy-secret pnpm dev --port "$PORT" --hostname 127.0.0.1) >"$DEV_LOG" 2>&1 &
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

# Chrome 在此机解析 localhost 会走 ::1 卡住，所以一律用 IPv4 字面量。
CHROME_FLAGS=(--headless --disable-gpu --no-sandbox --disable-dev-shm-usage --hide-scrollbars --virtual-time-budget=8000 --window-size=1440,900)
chrome_dump() { "${CHROME}" "${CHROME_FLAGS[@]}" --user-data-dir="$UDIR" "$@" 2>/dev/null; }
dump_fixture() {
  "${CHROME}" --headless --disable-gpu --no-sandbox --disable-dev-shm-usage \
    --user-data-dir="$UDIR" --virtual-time-budget=4000 \
    --dump-dom "${FIXTURE}?theme=$1" 2>/dev/null \
    | grep '^HARNESS-KV|' | sed 's/^HARNESS-KV|//; s#</pre>.*##' >"$2"
}

echo "== 真实 / 页：两种主题的 DOM =="
chrome_dump --blink-settings=preferredColorScheme=1 --dump-dom "$BASE/" >"$LIGHT_DOM"
chrome_dump --force-dark-mode --dump-dom "$BASE/" >"$DARK_DOM"

need 'data-joy-color-scheme="light"' "$LIGHT_DOM" "浅色主题属性写在 <html>（prefers-color-scheme=light）"
need 'data-joy-color-scheme="dark"' "$DARK_DOM" "深色主题属性写在 <html>（--force-dark-mode）"
for f in "$LIGHT_DOM" "$DARK_DOM"; do
  label="light"; [ "$f" = "$DARK_DOM" ] && label="dark"
  need 'data-shop-stage="true"' "$f" "[$label] 店铺首屏舞台存在"
  need 'data-clerk="true"' "$f" "[$label] 店员存在"
  need 'data-below-fold="true"' "$f" "[$label] 下方 DOM 区存在"
  n_ex="$(grep -o 'data-exhibit-id="' "$f" | wc -l | tr -d ' ')"
  [ "$n_ex" = "5" ] && ok "[$label] 恰好五件展品 (count=$n_ex)" || bad "[$label] 恰好五件展品 (count=$n_ex)"
  none '商品' "$f" "[$label] 无禁用术语「商品」"
done
ids_light="$(grep -o 'data-exhibit-id="[^"]*"' "$LIGHT_DOM" | sort | tr '\n' ',')"
ids_dark="$(grep -o 'data-exhibit-id="[^"]*"' "$DARK_DOM" | sort | tr '\n' ',')"
check "五件展品 id 在深浅主题完全一致（模型没换）" "$ids_dark" "$ids_light"

echo "== fixture：计算样式 / 几何（跨主题比较） =="
dump_fixture light "$LIGHT_KV"
dump_fixture dark "$DARK_KV"
if [ ! -s "$LIGHT_KV" ] || [ ! -s "$DARK_KV" ]; then
  bad "fixture 产出 HARNESS-KV 行"
  echo ".. light KV:"; head -40 "$LIGHT_KV" 2>/dev/null || true
  echo ".. dark KV:"; head -40 "$DARK_KV" 2>/dev/null || true
else
  ok "fixture 产出 HARNESS-KV 行 ($(wc -l < "$LIGHT_KV" | tr -d ' ') / $(wc -l < "$DARK_KV" | tr -d ' '))"
fi

# 1) 灯光 rig 的 token 在两套主题里都存在且方向翻转。
for t in key-light-x key-light-y cast-shadow-x cast-shadow-y window-beam; do
  l="$(kv "$t" "$LIGHT_KV")"; d="$(kv "$t" "$DARK_KV")"
  if [ -n "$l" ] && [ -n "$d" ]; then ok "灯光 rig token $t 两主题均有值"; else bad "灯光 rig token $t 两主题均有值 (L='$l' D='$d')"; fi
done
lx="$(kv key-light-x "$LIGHT_KV" | tr -dc '0-9.')"; dx="$(kv key-light-x "$DARK_KV" | tr -dc '0-9.')"
if [ -n "$lx" ] && [ -n "$dx" ] && [ "$(num "$lx < 30")" = "1" ] && [ "$(num "$dx > 70")" = "1" ]; then
  ok "主光从左上移到右上 (x: ${lx}% → ${dx}%)"
else
  bad "主光从左上移到右上 (x: '${lx}' → '${dx}')"
fi
cx_l="$(kv cast-shadow-x "$LIGHT_KV")"; cx_d="$(kv cast-shadow-x "$DARK_KV")"
if [ "$(num "${cx_l%px} > 0")" = "1" ] && [ "$(num "${cx_d%px} < 0")" = "1" ]; then
  ok "投影方向翻转（右下 → 左下: ${cx_l} → ${cx_d}）"
else
  bad "投影方向翻转（右下 → 左下: '${cx_l}' → '${cx_d}'）"
fi
lb_d="$(kv light-layer-bg "$DARK_KV")"
if printf '%s' "$lb_d" | grep -q "${dx}%"; then ok "深色光池位置由 rig token 驱动"; else bad "深色光池位置由 rig token 驱动 ($lb_d)"; fi
wb_l="$(kv window-beam "$LIGHT_KV")"; wb_d="$(kv window-beam "$DARK_KV")"
[ "$wb_l" = "none" ] && ok "白天没有橱窗光束" || bad "白天没有橱窗光束 ($wb_l)"
printf '%s' "$wb_d" | grep -q 'gradient' && ok "夜间橱窗光束存在" || bad "夜间橱窗光束存在 ($wb_d)"
after_d="$(kv light-layer-after-bg "$DARK_KV")"
printf '%s' "$after_d" | grep -q 'gradient' && ok "橱窗光束真的应用到了灯光层" || bad "橱窗光束真的应用到了灯光层 ($after_d)"

# 2) 材质：墙地压暗，深浅取值不同。
for t in --shop-wall-a --shop-floor-a --shop-wood-top --shop-warm --shop-shadow; do
  l="$(kv "$t" "$LIGHT_KV")"; d="$(kv "$t" "$DARK_KV")"
  if [ -n "$l" ] && [ -n "$d" ] && [ "$l" != "$d" ]; then ok "材质 token $t 深浅不同 ($l → $d)"; else bad "材质 token $t 深浅不同 ('$l' → '$d')"; fi
done

# 3) 纸牌：浅底深字在两套主题都成立；墙上标签用独立的浅墨。
l_ink="$(kv --shop-ink "$LIGHT_KV")"; d_ink="$(kv --shop-ink "$DARK_KV")"
l_ink_lum="$(num "$(echo "$l_ink" | awk '{print .2126*$1+.7152*$2+.0722*$3}')")"
d_ink_lum="$(num "$(echo "$d_ink" | awk '{print .2126*$1+.7152*$2+.0722*$3}')")"
if [ "$(num "$l_ink_lum < 100")" = "1" ] && [ "$(num "$d_ink_lum < 100")" = "1" ]; then
  ok "纸牌 ink 两主题都是深墨 (${l_ink_lum%.*} / ${d_ink_lum%.*})"
else
  bad "纸牌 ink 两主题都是深墨 ($l_ink / $d_ink)"
fi
for f in "$LIGHT_KV" "$DARK_KV"; do
  label="light"; [ "$f" = "$DARK_KV" ] && label="dark"
  paper="$(kv --shop-paper "$f")"
  pl="$(num "$(echo "$paper" | awk '{print .2126*$1+.7152*$2+.0722*$3}')")"
  [ "$(num "$pl > 200")" = "1" ] && ok "[$label] 纸牌仍是浅底 (L=${pl%.*})" || bad "[$label] 纸牌仍是浅底 ($paper)"
  pin="$(kv paper-ink-color "$f" | sed 's/[^0-9,.]//g')"
  pin_lum="$(num "$(echo "$pin" | awk -F, '{print .2126*$1+.7152*$2+.0722*$3}')")"
  [ "$(num "$pin_lum < 100")" = "1" ] && ok "[$label] 展品名计算色是深墨 (L=${pin_lum%.*})" || bad "[$label] 展品名计算色是深墨 ($pin)"
done
d_wallink="$(kv --shop-wall-ink "$DARK_KV")"
d_walllum="$(num "$(echo "$d_wallink" | awk '{print .2126*$1+.7152*$2+.0722*$3}')")"
if [ "$(num "$d_walllum > 140")" = "1" ] && [ "$d_wallink" != "$d_ink" ]; then
  ok "墙上标签用独立浅墨角色 (${d_walllum%.*})"
else
  bad "墙上标签用独立浅墨角色 ($d_wallink / $d_ink)"
fi

# 4) 黄铜与招牌：夜间保留高光。
b_l="$(kv --shop-brass-hi "$LIGHT_KV")"; b_d="$(kv --shop-brass-hi "$DARK_KV")"
b_l_lum="$(num "$(echo "$b_l" | awk '{print .2126*$1+.7152*$2+.0722*$3}')")"
b_d_lum="$(num "$(echo "$b_d" | awk '{print .2126*$1+.7152*$2+.0722*$3}')")"
if [ "$(num "$b_d_lum > 180")" = "1" ] && [ "$(num "$b_d_lum >= $b_l_lum")" = "1" ]; then
  ok "黄铜高光夜间保留 (${b_l_lum%.*} → ${b_d_lum%.*})"
else
  bad "黄铜高光夜间保留 ($b_l → $b_d)"
fi
stand_d="$(kv brass-stand-bg "$DARK_KV")"
if printf '%s' "$stand_d" | grep -q 'rgb(240, 212, 156)'; then ok "黄铜支架用 brass-hi 高光"; else bad "黄铜支架用 brass-hi 高光 ($stand_d)"; fi
glint_l="$(kv brass-stand-filter "$LIGHT_KV")"; glint_d="$(kv brass-stand-filter "$DARK_KV")"
[ "$glint_d" != "$glint_l" ] && ok "夜间黄铜有额外高光" || bad "夜间黄铜有额外高光 ($glint_l / $glint_d)"
sign_l="$(kv signboard-bg "$LIGHT_KV")"; sign_d="$(kv signboard-bg "$DARK_KV")"
[ "$sign_d" != "$sign_l" ] && ok "招牌在夜间保留/增加 glint" || bad "招牌在夜间保留/增加 glint"

# 5) 布光副证：店员暖光勾边、接触阴影偏移、卡片投影方向。
f_l="$(kv clerk-filter "$LIGHT_KV")"; f_d="$(kv clerk-filter "$DARK_KV")"
[ "$f_l" = "none" ] && printf '%s' "$f_d" | grep -q 'drop-shadow' \
  && ok "夜间店员得到暖光勾边（几何不变）" || bad "夜间店员得到暖光勾边 ('$f_l' / '$f_d')"
sl_l="$(kv exhibit-shadow-left "$LIGHT_KV" | tr -dc '0-9.\-')"; sl_d="$(kv exhibit-shadow-left "$DARK_KV" | tr -dc '0-9.\-')"
if [ -n "$sl_l" ] && [ -n "$sl_d" ] && [ "$(num "$sl_d < $sl_l")" = "1" ]; then
  ok "接触阴影转向左下 (${sl_l}px → ${sl_d}px)"
else
  bad "接触阴影转向左下 ('$sl_l' → '$sl_d')"
fi
card_l="$(kv exhibit-card-shadow "$LIGHT_KV")"; card_d="$(kv exhibit-card-shadow "$DARK_KV")"
if [ "$card_d" != "$card_l" ] && printf '%s' "$card_d" | grep -qE 'rgba\(18, 14, 11[^)]*\) -[0-9]'; then
  ok "纸牌投影在夜间翻向左下"
else
  bad "纸牌投影在夜间翻向左下 ($card_l / $card_d)"
fi

# 6) 接缝：场景渐隐终点与下方内容区、body 同色。
for f in "$LIGHT_KV" "$DARK_KV"; do
  label="light"; [ "$f" = "$DARK_KV" ] && label="dark"
  below="$(kv below-bg "$f")"; body="$(kv body-bg "$f")"; fade="$(kv fade-bg-image "$f")"
  check "[$label] 下方内容区与 body 同底色" "$below" "$body"
  if printf '%s' "$fade" | grep -q "$below"; then ok "[$label] 场景渐隐终点 = 下方底色"; else bad "[$label] 场景渐隐终点 = 下方底色 ($fade / $below)"; fi
done
[ "$(kv below-bg "$DARK_KV")" != "$(kv below-bg "$LIGHT_KV")" ] \
  && ok "接缝底色深浅确实不同" || bad "接缝底色深浅确实不同"

# 7) 几何 / 内容：换灯不换模型。
for t in clerk-rect counter-rect exhibit-rects exhibit-count exhibit-names; do
  check "几何/内容 $t 两主题一致" "$(kv "$t" "$DARK_KV")" "$(kv "$t" "$LIGHT_KV")"
done

# ---- 截图证据：真实首页两种主题 ----
chrome_shot() { "${CHROME}" "${CHROME_FLAGS[@]}" --user-data-dir="$UDIR" "$1" --screenshot="$2" "$BASE/" >/dev/null 2>&1; }
chrome_shot --blink-settings=preferredColorScheme=1 "${ROOT}/scripts/dark-mode-light.png"
chrome_shot --force-dark-mode "${ROOT}/scripts/dark-mode-dark.png"
echo ".. screenshots: scripts/dark-mode-{light,dark}.png"

if [ "$fail" = "1" ]; then
  echo "== 深色模式: FAIL =="
  exit 1
fi
echo "== 深色模式: PASS =="
exit 0
