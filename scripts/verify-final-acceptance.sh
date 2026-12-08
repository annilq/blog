#!/usr/bin/env bash
# 最终验收回归基线（direction A）
# ---------------------------------------------------------------
# 覆盖面：构建门槛依赖 / hydration / 无 3D 依赖 / 标注不落地 / 焦点环 /
# 五项目名可见 / 规则口播不落地 / 13px 字号地板 / 深浅对比度 / 375px 无溢出。
# 唯一接缝：headless Chrome CDP + grep；不引入测试框架，不做像素 diff。
# 开发服务器：127.0.0.1、dummy NEXTAUTH_SECRET、端口 3112；开跑前清 3102–3112。
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
PORT=3112
BASE="http://127.0.0.1:${PORT}"
DEV_LOG="/tmp/final-acceptance-dev-${PORT}.log"
DEV_PID=""; STARTED=0; fail=0

ok()   { echo "PASS $1"; }
bad()  { echo "FAIL $1"; fail=1; }
need() { if printf '%s' "$1" | grep -q "$2"; then ok "$3"; else bad "$3"; fi; }

cleanup() {
  if [ "$STARTED" = "1" ] && [ -n "$DEV_PID" ]; then kill "$DEV_PID" 2>/dev/null || true; fi
}
trap cleanup EXIT

if [ ! -x "$CHROME" ]; then echo "FAIL headless Chrome not found at $CHROME"; exit 1; fi

echo "== 清理共享 .next 的 harness dev server（3102–3112） =="
for p in $(seq 3102 3112); do
  pids="$(lsof -nP -iTCP:"$p" -sTCP:LISTEN -t 2>/dev/null | tr '\n' ' ' || true)"
  if [ -n "$pids" ]; then echo "[setup] kill port $p: $pids"; kill $pids 2>/dev/null || true; fi
done
sleep 1

echo "== 构建门槛：依赖声明 =="
for dep in remark-parse remark-rehype; do
  if grep -Eq "\"${dep}\"" "$ROOT/package.json" && grep -Eq "^  ${dep}@" "$ROOT/pnpm-lock.yaml"; then
    ok "${dep} 已声明且进 lockfile"
  else
    bad "${dep} 未声明或未进 lockfile"
  fi
done
if [ -e "$ROOT/node_modules/remark-parse/package.json" ] && [ -e "$ROOT/node_modules/remark-rehype/package.json" ]; then
  ok "remark-parse / remark-rehype 在 node_modules 可解析"
else
  bad "remark-parse / remark-rehype 在 node_modules 不可解析"
fi

echo "== hydration：源码修复 =="
if grep -Eq '<html[^>]*suppressHydrationWarning' "$ROOT/app/layout.tsx"; then
  ok "<html> 带 suppressHydrationWarning"
else
  bad "<html> 缺少 suppressHydrationWarning"
fi

echo "== 包体：无 3D 依赖 / ADR 留痕 =="
ADR="$ROOT/docs/adr/0004-包体超预算.md"
if [ -f "$ADR" ] && grep -q '248,525' "$ADR" && grep -q '256,564' "$ADR"; then
  ok "ADR 0004 记录了实测 gzip 数字"
else
  bad "ADR 0004 缺失或未记录实测数字"
fi
if grep -Eq '"(drei|postprocessing|@react-three/drei)"' "$ROOT/package.json" || grep -q 'from "three"' "$ROOT/components/portfolio/PortfolioHome.tsx"; then
  bad "未引入新 3D / three 依赖"
else
  ok "未引入新 3D / three 依赖"
fi
if grep -q '0004-包体超预算' "$ROOT/docs/shop-design.md"; then
  ok "R2 指向 ADR 0004"
else
  bad "R2 未指向 ADR 0004"
fi

echo "== 静态：标注不落地 / 术语 / focus ring / build 接缝 =="
ANN="$(grep -rnE'(class|className)="(mk|legend|anno)"|class="mk"|class="legend"|class="anno"' \
  "$ROOT/app" "$ROOT/components" "$ROOT/lib" 2>/dev/null || true)"
if [ -z "$ANN" ]; then ok "确认图编号标记 / 图例未进入实现"; else bad "确认图标注进入实现"; printf '%s\n' "$ANN"; fi
TERM="$(grep -rn '商品' "$ROOT/app" "$ROOT/components" "$ROOT/lib" 2>/dev/null || true)"
if [ -z "$TERM" ]; then ok "app/components/lib 中无「商品」"; else bad "出现禁用术语「商品」"; printf '%s\n' "$TERM"; fi
if grep -A2 ':focus-visible' "$ROOT/app/globals.css" | grep -q 'outline: 2px solid'; then
  ok ":focus-visible 焦点环存在"
else
  bad ":focus-visible 焦点环缺失"
fi
if grep -q 'export const revalidate = 60' "$ROOT/app/page.tsx"; then ok "首页保留 revalidate = 60"; else bad "首页缺少 revalidate = 60"; fi
if grep -q 'import "@/app/portfolio.css"' "$ROOT/components/portfolio/PortfolioHome.tsx"; then ok "PortfolioHome 引入 portfolio.css"; else bad "PortfolioHome 未引入 portfolio.css"; fi
STALE="$(grep -rnE 'import .*(ShopStage|BelowFold|RoomBackdrop|Clerk|shop-stage\.css)|<ShopStage|<BelowFold|<RoomBackdrop' "$ROOT/app" "$ROOT/components" "$ROOT/lib" 2>/dev/null || true)"
if [ -z "$STALE" ]; then ok "旧店铺组件 / 样式零引用"; else bad "仍有旧店铺引用"; printf '%s\n' "$STALE"; fi

echo "== 开发服务器（127.0.0.1:${PORT}） =="
if ! curl -4 -fsS --max-time 3 "${BASE}/" >/dev/null 2>&1; then
  echo "[setup] NEXTAUTH_SECRET=final-harness-dummy-secret pnpm dev --port ${PORT} --hostname 127.0.0.1"
  ( cd "$ROOT" && NEXTAUTH_SECRET=final-harness-dummy-secret pnpm dev --port "$PORT" --hostname 127.0.0.1 ) >"$DEV_LOG" 2>&1 &
  DEV_PID=$!; STARTED=1
  ready=0
  for _ in $(seq 1 120); do
    if curl -4 -fsS --max-time 3 "${BASE}/" >/dev/null 2>&1; then ready=1; break; fi
    sleep 1
  done
  if [ "$ready" != "1" ]; then echo "FAIL dev server did not become ready at ${BASE}"; tail -40 "$DEV_LOG" 2>/dev/null || true; exit 1; fi
fi
echo "[setup] dev server reachable at ${BASE}"

echo "== 真实页面 / CDP 断言 =="
node - "$BASE" "$CHROME" <<'NODE'
const { spawn } = require('node:child_process');
const [base, chrome] = process.argv.slice(2);
const port = 10000 + (process.pid % 100);
const profile = `/tmp/final-cdp-${process.pid}`;
const proc = spawn(chrome, [
  '--headless', '--disable-gpu', '--no-sandbox', '--disable-dev-shm-usage', '--hide-scrollbars',
  `--remote-debugging-port=${port}`, `--user-data-dir=${profile}`, 'about:blank'
], { stdio: 'ignore' });
const sleep = ms => new Promise(r => setTimeout(r, ms));
const failures = [];
const check = (cond, label, detail) => {
  if (cond) console.log('PASS ' + label);
  else { console.log('FAIL ' + label + (detail !== undefined ? ' :: ' + JSON.stringify(detail) : '')); failures.push(label); }
};
(async () => {
  let target;
  for (let i = 0; i < 60; i++) {
    try {
      const r = await fetch(`http://127.0.0.1:${port}/json/new?about:blank`, { method: 'PUT' });
      if (r.ok) { target = await r.json(); break; }
    } catch (e) {}
    await sleep(200);
  }
  if (!target) throw new Error('CDP target unavailable');
  const ws = new WebSocket(target.webSocketDebuggerUrl);
  let id = 0; const pending = new Map(); const messages = [];
  ws.onmessage = ev => {
    const m = JSON.parse(ev.data);
    if (m.id && pending.has(m.id)) { pending.get(m.id)(m); pending.delete(m.id); return; }
    if (m.method === 'Runtime.consoleAPICalled') {
      messages.push({ type: m.params.type, text: (m.params.args || []).map(a => a.value ?? a.description ?? '').join(' ') });
    }
    if (m.method === 'Log.entryAdded') messages.push({ type: m.params.entry.level, text: m.params.entry.text });
  };
  await new Promise(r => ws.onopen = r);
  const send = (method, params = {}) => new Promise(res => {
    const i = ++id; pending.set(i, res); ws.send(JSON.stringify({ id: i, method, params }));
  });
  const evaluate = async expr => {
    const r = await send('Runtime.evaluate', { expression: expr, returnByValue: true, awaitPromise: true });
    if (r.result && r.result.exceptionDetails) throw new Error(r.result.exceptionDetails.text);
    return r.result && r.result.result ? r.result.result.value : undefined;
  };
  const hydrateErrors = () => messages.filter(m => /hydrat/i.test(m.text) && /fail|didn't match|did not match|mismatch|text content/i.test(m.text));
  const overlayHydration = async () => {
    const v = await evaluate(`(() => { const p = document.querySelector('nextjs-portal'); return p && p.shadowRoot ? p.shadowRoot.textContent || '' : ''; })()`);
    return /hydrat/i.test(v || '') && /fail|didn't match|did not match|mismatch/i.test(v || '');
  };
  const ratio = (fg, bg) => {
    const lum = css => {
      const v = (css || '').match(/[\d.]+/g); if (!v || v.length < 3) return null;
      const ch = v.slice(0, 3).map(Number).map(x => { x /= 255; return x <= 0.03928 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4); });
      return 0.2126 * ch[0] + 0.7152 * ch[1] + 0.0722 * ch[2];
    };
    const a = lum(fg), b = lum(bg);
    if (a === null || b === null) return null;
    return (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05);
  };
  const metrics = (w, h, mobile) => send('Emulation.setDeviceMetricsOverride', { width: w, height: h, deviceScaleFactor: 1, mobile });
  const goto = async (url, theme) => {
    messages.length = 0;
    await send('Page.enable'); await send('Page.navigate', { url }); await sleep(5000);
    if (theme === 'dark') {
      await evaluate(`localStorage.setItem('theme','dark')`);
      messages.length = 0; await send('Page.reload', { ignoreCache: true }); await sleep(5000);
    }
  };
  const names = ['card-market-nextjs','card-market','openedu','basketball-highlights','chat-ollama'];
  const pageMetricsExpr = `(() => {
    const cs = getComputedStyle(document.body), rs = getComputedStyle(document.documentElement);
    const small = Array.from(document.querySelectorAll('[data-portfolio-home] *')).filter(e => {
      if (!e.getClientRects().length) return false;
      const hasText = Array.prototype.some.call(e.childNodes, n => n.nodeType === 3 && n.textContent.trim());
      if (!hasText) return false;
      const px = parseFloat(getComputedStyle(e).fontSize);
      return !isNaN(px) && px < 13;
    }).map(e => (typeof e.className === 'string' && e.className ? e.className : e.tagName) + '=' + getComputedStyle(e).fontSize);
    return JSON.stringify({
      color: cs.color, bg: cs.backgroundColor === 'rgba(0, 0, 0, 0)' ? rs.backgroundColor : cs.backgroundColor,
      theme: document.documentElement.getAttribute('data-joy-color-scheme'),
      cards: document.querySelectorAll('[data-portfolio-card]').length,
      text: document.body.innerText,
      small,
      bubble: !!document.querySelector('[data-contact-bubble]'),
      shop: !!document.querySelector('[data-shop-stage],[data-below-fold],[data-clerk]'),
      scrollW: document.documentElement.scrollWidth, innerW: innerWidth
    });
  })()`;

  await send('Runtime.enable'); await send('Log.enable');
  await metrics(1440, 900, false);
  await goto(`${base}/`, 'light');
  const desk = JSON.parse(await evaluate(pageMetricsExpr));
  check(desk.cards === 5 && names.every(n => desk.text.includes(n)), '五个真实项目名均可见', { cards: desk.cards });
  check(!/商品|不单卖|不是展品/.test(desk.text), '可见文案无规则口播 / 禁用术语');
  check(!desk.shop && desk.bubble, '旧店铺结构为零、气泡常驻');
  check(desk.small.length === 0, '首页可见正文计算字号 ≥ 13px', desk.small.slice(0, 8));
  const lr = ratio(desk.color, desk.bg);
  check(lr !== null && lr >= 4.5, '浅色主题正文对比度 ≥ 4.5:1', { fg: desk.color, bg: desk.bg, ratio: lr && Number(lr.toFixed(2)) });
  check(hydrateErrors().length === 0, '`/` 浅色无 hydration 告警', hydrateErrors().slice(0, 3));
  check(!(await overlayHydration()), '`/` 浅色无 hydration 开发遮罩');

  await send('Input.dispatchKeyEvent', { type: 'keyDown', key: 'Tab', code: 'Tab', windowsVirtualKeyCode: 9, nativeVirtualKeyCode: 9 });
  await send('Input.dispatchKeyEvent', { type: 'keyUp', key: 'Tab', code: 'Tab', windowsVirtualKeyCode: 9, nativeVirtualKeyCode: 9 });
  const focus = JSON.parse(await evaluate(`(() => { const el = document.activeElement, cs = el ? getComputedStyle(el) : null; return JSON.stringify({ tag: el && el.tagName, w: cs && cs.outlineWidth, s: cs && cs.outlineStyle }); })()`));
  check(parseFloat(focus.w) >= 2 && focus.s !== 'none', 'Tab 焦点有可见焦点环', focus);

  await goto(`${base}/`, 'dark');
  const dark = JSON.parse(await evaluate(pageMetricsExpr));
  const dr = ratio(dark.color, dark.bg);
  check(dark.theme === 'dark', '深色主题已切换', dark.theme);
  check(dr !== null && dr >= 4.5, '深色主题正文对比度 ≥ 4.5:1', { fg: dark.color, bg: dark.bg, ratio: dr && Number(dr.toFixed(2)) });
  check(dark.cards === 5 && names.every(n => dark.text.includes(n)), '深色下五项目仍可见');
  check(hydrateErrors().length === 0 && !(await overlayHydration()), '`/` 深色无 hydration 告警');

  await metrics(375, 800, true);
  await goto(`${base}/`, 'light');
  const mob = JSON.parse(await evaluate(pageMetricsExpr));
  check(mob.innerW === 375 && mob.scrollW <= mob.innerW + 1, '375px 无横向溢出', { scrollW: mob.scrollW, innerW: mob.innerW });
  check(mob.cards === 5 && mob.small.length === 0, '375px 五卡齐全且字号 ≥ 13px', { cards: mob.cards, small: mob.small.slice(0, 5) });
  check(hydrateErrors().length === 0 && !(await overlayHydration()), '375px 无 hydration 告警');

  await metrics(1440, 900, false);
  await goto(`${base}/post`, 'light');
  const post = JSON.parse(await evaluate(pageMetricsExpr));
  check(post.bubble === true, '`/post` 联系气泡常驻');
  const pr = ratio(post.color, post.bg);
  check(pr !== null && pr >= 4.5, '`/post` 浅色对比度 ≥ 4.5:1', { ratio: pr && Number(pr.toFixed(2)) });
  check(hydrateErrors().length === 0 && !(await overlayHydration()), '`/post` 无 hydration 告警');

  ws.close(); proc.kill();
  console.log(failures.length ? `CDP_FAILURES=${failures.length}` : 'CDP_FAILURES=0');
  process.exit(failures.length ? 1 : 0);
})().catch(e => { console.error('[cdp] ' + e.message); proc.kill(); process.exit(1); });
NODE
if [ $? -ne 0 ]; then bad "CDP 真实页面断言"; fi

if [ "$fail" = "1" ]; then echo "== 最终验收: FAIL =="; exit 1; fi
echo "== 最终验收: PASS =="
exit 0
