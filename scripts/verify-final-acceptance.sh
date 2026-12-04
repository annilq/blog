#!/usr/bin/env bash
# 工单 12 · 最终验收回归基线
# ---------------------------------------------------------------
# 覆盖面：① 构建门槛依赖 ② hydration 告警 ③ 包体超预算的有据处置 ④ 四处 mockup
# 修正 / 标注不落地 / 焦点环 / 双主题对比度 / 375px 无横向溢出 / 禁用术语。
# 唯一接缝：headless Chrome CDP + grep；不引入测试框架，不做像素 diff。
# 开发服务器约定：127.0.0.1、dummy NEXTAUTH_SECRET、端口 3112；开跑前清掉
# 3102–3112 上残留的 harness dev server（它们共享 .next）。
set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
PORT=3112
BASE="http://127.0.0.1:${PORT}"
DEV_LOG="/tmp/final-acceptance-dev-${PORT}.log"
STARTED=0
DEV_PID=""
fail=0

ok()   { echo "PASS $1"; }
bad()  { echo "FAIL $1"; fail=1; }
need() { if printf '%s' "$1" | grep -q "$2"; then ok "$3"; else bad "$3"; fi; }

cleanup() {
  if [ "$STARTED" = "1" ] && [ -n "$DEV_PID" ]; then
    kill "$DEV_PID" 2>/dev/null || true
  fi
}
trap cleanup EXIT

if [ ! -x "$CHROME" ]; then
  echo "FAIL headless Chrome not found at $CHROME"
  exit 1
fi

echo "== 清理共享 .next 的 harness dev server（3102–3112） =="
for p in $(seq 3102 3112); do
  pids="$(lsof -nP -iTCP:"$p" -sTCP:LISTEN -t 2>/dev/null | tr '\n' ' ' || true)"
  if [ -n "$pids" ]; then
    echo "[setup] kill port $p: $pids"
    kill $pids 2>/dev/null || true
  fi
done
sleep 1

echo "== ① 构建门槛：依赖声明 =="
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

echo "== ② hydration：源码修复 =="
if grep -Eq '<html[^>]*suppressHydrationWarning' "$ROOT/app/layout.tsx"; then
  ok "<html> 带 suppressHydrationWarning"
else
  bad "<html> 缺少 suppressHydrationWarning"
fi

echo "== ③ 包体：有据的超限处置 =="
ADR="$ROOT/docs/adr/0004-包体超预算.md"
if [ -f "$ADR" ] && grep -q '248,525' "$ADR" && grep -q '256,564' "$ADR"; then
  ok "ADR 0004 记录了实测 gzip 数字"
else
  bad "ADR 0004 缺失或未记录实测数字"
fi
if grep -Eq '"(drei|postprocessing|@react-three/drei)"' "$ROOT/package.json"; then
  bad "未引入新 3D 依赖"
else
  ok "未引入新 3D 依赖"
fi
if grep -q '0004-包体超预算' "$ROOT/docs/shop-design.md"; then
  ok "R2 指向 ADR 0004"
else
  bad "R2 未指向 ADR 0004"
fi

echo "== ④ 静态：标注不落地 / 禁用术语 / 焦点环 =="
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

echo "== 开发服务器（127.0.0.1:${PORT}） =="
if ! curl -4 -fsS --max-time 3 "${BASE}/" >/dev/null 2>&1; then
  echo "[setup] NEXTAUTH_SECRET=final-harness-dummy-secret pnpm dev --port ${PORT} --hostname 127.0.0.1"
  ( cd "$ROOT" && NEXTAUTH_SECRET=final-harness-dummy-secret pnpm dev --port "$PORT" --hostname 127.0.0.1 ) >"$DEV_LOG" 2>&1 &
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
echo "[setup] dev server reachable at ${BASE}"

echo "== 真实页面 / CDP 断言 =="
node - "$BASE" "$CHROME" <<'NODE'
const { spawn } = require('node:child_process');
const [base, chrome] = process.argv.slice(2);
const port = 9500 + (process.pid % 100);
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
  let id = 0; const pending = new Map();
  const messages = [];
  ws.onmessage = ev => {
    const m = JSON.parse(ev.data);
    if (m.id && pending.has(m.id)) { pending.get(m.id)(m); pending.delete(m.id); return; }
    if (m.method === 'Runtime.consoleAPICalled') {
      const text = (m.params.args || []).map(a => a.value ?? a.description ?? '').join(' ');
      messages.push({ type: m.params.type, text });
    }
    if (m.method === 'Log.entryAdded') {
      messages.push({ type: m.params.entry.level, text: m.params.entry.text });
    }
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
  const hydrateErrors = () => messages.filter(m =>
    /hydrat/i.test(m.text) && /fail|didn't match|did not match|mismatch|text content/i.test(m.text)
  );
  // Next 开发遮罩把错误渲染在 nextjs-portal 的 shadow DOM 里，--dump-dom 看不到；
  // 直接读 shadowRoot 文本，确认里面没有 hydration 错误面板。
  const overlayHydration = async () => {
    const v = await evaluate(`(() => {
      const p = document.querySelector('nextjs-portal');
      return JSON.stringify({ text: p && p.shadowRoot ? p.shadowRoot.textContent || '' : '' });
    })()`);
    const text = (JSON.parse(v).text || '');
    return /hydrat/i.test(text) && /fail|didn't match|did not match|mismatch/i.test(text);
  };
  const ratio = (fg, bg) => {
    const lum = c => {
      const v = (c || '').match(/[\d.]+/g);
      if (!v || v.length < 3) return null;
      const ch = v.slice(0, 3).map(Number).map(x => {
        x /= 255; return x <= 0.03928 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4);
      });
      return 0.2126 * ch[0] + 0.7152 * ch[1] + 0.0722 * ch[2];
    };
    const a = lum(fg), b = lum(bg);
    if (a === null || b === null) return null;
    return (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05);
  };
  const metrics = async (width, height, mobile) => send('Emulation.setDeviceMetricsOverride',
    { width, height, deviceScaleFactor: 1, mobile });
  const goto = async (url, theme) => {
    messages.length = 0;
    await send('Page.enable');
    await send('Page.navigate', { url });
    await sleep(5500);
    if (theme === 'dark') {
      await evaluate(`localStorage.setItem('theme','dark')`);
      messages.length = 0;
      await send('Page.reload', { ignoreCache: true });
      await sleep(5500);
    }
  };

  await send('Runtime.enable');
  await send('Log.enable');

  // ---- 桌面浅色 / ----
  await metrics(1440, 900, false);
  await goto(`${base}/`, 'light');
  const desk = JSON.parse(await evaluate(`(() => {
    const stage = document.querySelector('[data-shop-stage]');
    const sb = document.querySelector('[data-skillboard]');
    const badge = document.querySelector('[data-nav-object="badge"]');
    const clerk = document.querySelector('.clerk');
    const sr = stage.getBoundingClientRect();
    const br = sb ? sb.getBoundingClientRect() : {width:0,height:0,top:0};
    const nm = document.querySelector('.bf-ex-item__nm');
    const tl = document.querySelector('.bf-ex-item__tl');
    const nr = nm ? nm.getBoundingClientRect() : {top:0,bottom:0};
    const tr = tl ? tl.getBoundingClientRect() : {top:0,bottom:0};
    const cs = getComputedStyle(document.body);
    const rs = getComputedStyle(document.documentElement);
    return JSON.stringify({
      stageW: sr.width, innerW: innerWidth, stageH: sr.height, innerH: innerHeight,
      bandW: br.width, bandH: br.height, bandTop: br.top - sr.top,
      badge: !!badge, badgeIndependent: !!badge && !!clerk && !clerk.contains(badge) && !!badge.querySelector('.badge__shadow'),
      markers: document.querySelectorAll('.mk,.legend,.anno').length,
      exhibits: document.querySelectorAll('[data-exhibit-id]').length,
      belowEx: document.querySelectorAll('[data-below-exhibit]').length,
      focusables: document.querySelectorAll('[data-contact-bubble],[data-below-entry],[data-open-exhibit]').length,
      nmTop: nr.top, nmBottom: nr.bottom, tlTop: tr.top,
      color: cs.color, bg: cs.backgroundColor === 'rgba(0, 0, 0, 0)' ? rs.backgroundColor : cs.backgroundColor,
      theme: document.documentElement.getAttribute('data-joy-color-scheme'),
      bodyText: document.body.innerText
    });
  })()`));
  check(Math.abs(desk.stageW - desk.innerW) < 2 && desk.stageH >= desk.innerH * 0.95,
    '店铺首屏整宽铺满视口', { w: desk.stageW, h: desk.stageH });
  check(desk.bandW > desk.bandH * 3 && desk.bandTop < desk.stageH * 0.3,
    '技能板为后墙上沿横向带', { w: desk.bandW, h: desk.bandH, top: desk.bandTop });
  check(desk.badge && desk.badgeIndependent, '胸牌为柜台独立立牌（不挂店员）');
  check(desk.exhibits === 5 && desk.belowEx === 5, '五件展品在舞台与下方 DOM 各一份',
    { stage: desk.exhibits, below: desk.belowEx });
  check(desk.markers === 0, '页面无编号标记 / 图例块', desk.markers);
  check(desk.focusables >= 10, '键盘可达控件齐备（气泡 / 入口 / 展品）', desk.focusables);
  check(desk.tlTop >= desk.nmBottom - 1, '下方展品标题与描述分行',
    { nmBottom: desk.nmBottom, tlTop: desk.tlTop });
  check(!/商品/.test(desk.bodyText), '页面文案无「商品」');

  // 字号地板：真读计算样式，而不是 grep tailwind role key。
  // 覆盖已知的四个 12/11px 落点，并兜底扫描舞台与下方内容区所有可见文本节点。
  const shopFonts = JSON.parse(await evaluate(`(() => {
    var bad = [];
    var sels = ['.skillboard h3', '.exhibit__num', '.exhibit__tag', '.exhibit__star',
                '.shop-chip', '.nav-obj__label', '.badge__t', '.bf-ex-item__nm', '.bf-ex-item__tl'];
    sels.forEach(function (s) {
      document.querySelectorAll(s).forEach(function (el) {
        var px = parseFloat(getComputedStyle(el).fontSize);
        if (!isNaN(px) && px < 13) bad.push(s + '=' + px);
      });
    });
    document.querySelectorAll('[data-shop-stage] *, [data-below-fold] *').forEach(function (el) {
      var hasText = Array.prototype.some.call(el.childNodes, function (n) {
        return n.nodeType === 3 && !!n.textContent.trim();
      });
      if (!hasText || !el.getClientRects().length) return;
      var cs = getComputedStyle(el);
      if (cs.display === 'none' || cs.visibility === 'hidden') return;
      var px = parseFloat(cs.fontSize);
      if (!isNaN(px) && px < 13) {
        bad.push((typeof el.className === 'string' && el.className ? el.className : el.tagName) + '=' + px);
      }
    });
    return JSON.stringify({ bad: bad.slice(0, 12), total: bad.length });
  })()`));
  check(shopFonts.total === 0, '店铺可见正文计算字号 ≥ 13px', shopFonts.bad);
  const lightRatio = ratio(desk.color, desk.bg);
  check(lightRatio !== null && lightRatio >= 4.5, '浅色主题正文对比度 ≥ 4.5:1',
    { fg: desk.color, bg: desk.bg, ratio: lightRatio });
  const he = hydrateErrors();
  check(he.length === 0, '`/` 浅色无 hydration 告警', he.slice(0, 3));
  check(!(await overlayHydration()), '`/` 浅色无 hydration 开发遮罩');

  // 键盘焦点环：Tab 后检查计算样式的 outline
  await send('Input.dispatchKeyEvent', { type: 'keyDown', key: 'Tab', code: 'Tab', windowsVirtualKeyCode: 9, nativeVirtualKeyCode: 9 });
  await send('Input.dispatchKeyEvent', { type: 'keyUp', key: 'Tab', code: 'Tab', windowsVirtualKeyCode: 9, nativeVirtualKeyCode: 9 });
  const focus = JSON.parse(await evaluate(`(() => {
    const el = document.activeElement;
    const cs = el ? getComputedStyle(el) : null;
    return JSON.stringify({ tag: el && el.tagName, w: cs && cs.outlineWidth, s: cs && cs.outlineStyle });
  })()`));
  check(parseFloat(focus.w) >= 2 && focus.s !== 'none', 'Tab 焦点有可见焦点环', focus);

  // ---- 深色 / ----
  await goto(`${base}/`, 'dark');
  const dark = JSON.parse(await evaluate(`(() => {
    const cs = getComputedStyle(document.body);
    const rs = getComputedStyle(document.documentElement);
    return JSON.stringify({
      attr: document.documentElement.getAttribute('data-joy-color-scheme'),
      color: cs.color, bg: cs.backgroundColor === 'rgba(0, 0, 0, 0)' ? rs.backgroundColor : cs.backgroundColor,
      exhibits: document.querySelectorAll('[data-exhibit-id]').length,
      names: Array.from(document.querySelectorAll('.exhibit__name')).map(e => e.textContent).join('|')
    });
  })()`));
  const darkRatio = ratio(dark.color, dark.bg);
  check(dark.attr === 'dark', '深色主题已切换', dark.attr);
  check(darkRatio !== null && darkRatio >= 4.5, '深色主题正文对比度 ≥ 4.5:1',
    { fg: dark.color, bg: dark.bg, ratio: darkRatio });
  check(dark.exhibits === 5 && dark.names.length > 10, '深色下五件展品仍在且可读');
  check(hydrateErrors().length === 0, '`/` 深色无 hydration 告警', hydrateErrors().slice(0, 3));
  check(!(await overlayHydration()), '`/` 深色无 hydration 开发遮罩');

  // ---- 移动端 375 / ----
  await metrics(375, 800, true);
  await goto(`${base}/`, 'light');
  const mob = JSON.parse(await evaluate(`(() => {
    const stage = document.querySelector('[data-shop-stage]');
    const counter = document.querySelector('[data-counter]');
    const cards = Array.from(document.querySelectorAll('[data-exhibit-id]'));
    const bubble = document.querySelector('[data-contact-bubble]');
    const sr = stage.getBoundingClientRect(), cr = counter.getBoundingClientRect();
    const br = bubble.getBoundingClientRect();
    const tops = cards.map(e => e.getBoundingClientRect().top);
    return JSON.stringify({
      stageH: sr.height, counterTop: cr.top - sr.top, counterBottom: cr.bottom - sr.top,
      cardTops: tops, cardCount: cards.length,
      bubbleTop: br.top, bubbleLeft: br.left, innerW: innerWidth,
      scrollW: document.documentElement.scrollWidth,
      stageW: sr.width
    });
  })()`));
  const pct = mob.counterTop / mob.stageH;
  check(pct >= 0.44 && pct <= 0.50, '375px 柜台位于首屏 47%', { pct: Number(pct.toFixed(3)) });
  check(mob.cardCount === 5 && mob.cardTops.every(t => t >= mob.counterBottom - 2),
    '五件展品位于柜台下方货架', { bottom: mob.counterBottom, tops: mob.cardTops });
  check(mob.scrollW <= mob.innerW + 1 && Math.abs(mob.stageW - mob.innerW) < 2,
    '375px 无横向溢出', { scrollW: mob.scrollW, innerW: mob.innerW });
  check(mob.bubbleTop > Math.max(...mob.cardTops), '联系气泡不遮挡货架', { bubbleTop: mob.bubbleTop });
  check(hydrateErrors().length === 0, '375px 无 hydration 告警', hydrateErrors().slice(0, 3));
  check(!(await overlayHydration()), '375px 无 hydration 开发遮罩');

  // ---- /post 深浅两主题 ----
  await metrics(1440, 900, false);
  await goto(`${base}/post`, 'light');
  const postLight = JSON.parse(await evaluate(`(() => {
    const cs = getComputedStyle(document.body), rs = getComputedStyle(document.documentElement);
    return JSON.stringify({ color: cs.color, bg: cs.backgroundColor === 'rgba(0, 0, 0, 0)' ? rs.backgroundColor : cs.backgroundColor,
      bubble: !!document.querySelector('[data-contact-bubble]') });
  })()`));
  check(postLight.bubble, '`/post` 联系气泡常驻');
  const pr = ratio(postLight.color, postLight.bg);
  check(pr !== null && pr >= 4.5, '`/post` 浅色对比度 ≥ 4.5:1', { ratio: pr, fg: postLight.color, bg: postLight.bg });
  check(hydrateErrors().length === 0, '`/post` 浅色无 hydration 告警', hydrateErrors().slice(0, 3));
  check(!(await overlayHydration()), '`/post` 浅色无 hydration 开发遮罩');

  await goto(`${base}/post`, 'dark');
  const postDark = JSON.parse(await evaluate(`(() => {
    const cs = getComputedStyle(document.body), rs = getComputedStyle(document.documentElement);
    return JSON.stringify({ attr: document.documentElement.getAttribute('data-joy-color-scheme'),
      color: cs.color, bg: cs.backgroundColor === 'rgba(0, 0, 0, 0)' ? rs.backgroundColor : cs.backgroundColor });
  })()`));
  const pdr = ratio(postDark.color, postDark.bg);
  check(postDark.attr === 'dark' && pdr !== null && pdr >= 4.5,
    '`/post` 深色对比度 ≥ 4.5:1', { attr: postDark.attr, ratio: pdr, fg: postDark.color, bg: postDark.bg });
  check(hydrateErrors().length === 0, '`/post` 深色无 hydration 告警', hydrateErrors().slice(0, 3));
  check(!(await overlayHydration()), '`/post` 深色无 hydration 开发遮罩');

  ws.close();
  proc.kill();
  if (failures.length) {
    console.log('CDP_FAILURES=' + failures.length);
    process.exit(1);
  }
  console.log('CDP_FAILURES=0');
  process.exit(0);
})().catch(e => { console.error('[cdp] ' + e.message); proc.kill(); process.exit(1); });
NODE
if [ $? -ne 0 ]; then bad "CDP 真实页面断言"; fi

if [ "$fail" = "1" ]; then
  echo "== 最终验收: FAIL =="
  exit 1
fi
echo "== 最终验收: PASS =="
exit 0
