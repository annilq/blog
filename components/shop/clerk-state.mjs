/* 店员手势 / 表情状态机（ticket 09）· 纯函数，零 DOM / React / 时间源依赖。
 * ---------------------------------------------------------------
 * 手势严格四个：idle / look / point / wave；表情严格三个：calm / smile / blink。
 * 摊手(shrug)与点头(nod)按总纲 §5.3 是 NOD 状态里的一次性反馈，不新增手势枚举；
 * 它们以布尔 flag + 独立 data-* 标记暴露，动画层叠加在 IDLE 之上。
 * 所有时间由调用方通过 now 注入——函数本身确定、可重放、便于 harness 逐帧断言。 */
export const GESTURES = Object.freeze(["idle", "look", "point", "wave"]);
export const EXPRESSIONS = Object.freeze(["calm", "smile", "blink"]);

export const CLERK_TIMING = Object.freeze({
  blinkMin: 4000,        // 随机眨眼间隔下界
  blinkMax: 8000,        // 随机眨眼间隔上界
  blinkDuration: 140,    // 一次眨眼持续
  smileDuration: 1600,   // 无悬停时（触屏点按）一次微笑持续
  waveDuration: 1400,    // 招手 / 闲置招手持续
  nodDuration: 420,      // 点击轻点头持续
  shrugDuration: 700,    // 连点摊手持续
  clickWindow: 2000,     // 连点判定窗口
  shrugCooldown: 5000,   // 摊手冷却，防重复触发
  idleWaveMs: 30000,     // 闲置多久招手一次
  maxLook: 0.32,         // 头部跟随角度上限（弧度，约 18°）
});

const clamp = (v, lo, hi) => Math.min(hi, Math.max(lo, v));

export function createClerkState() {
  return {
    gesture: "idle",
    expression: "calm",
    lookX: 0,
    lookY: 0,
    pointIndex: null,
    hover: "none", // none | clerk | exhibit
    nodding: false,
    shrugging: false,
    waving: false,
    blinkUntil: 0,
    smileUntil: 0,
    waveUntil: 0,
    nodUntil: 0,
    shrugUntil: 0,
    blinkCount: 0,
    waveCount: 0,
    nodCount: 0,
    shrugCount: 0,
    clickTimes: [],
    shrugCooldownUntil: 0,
    idleSince: 0,
    idleWaveDone: false,
    reduced: false,
  };
}

export const initialClerkState = Object.freeze(createClerkState());

function deriveGesture(s) {
  if (s.waving) return "wave";
  if (s.hover === "clerk") return "look";
  if (s.hover === "exhibit") return "point";
  return "idle";
}

/**
 * 店员状态转移。event ∈ HOVER_CLERK / HOVER_EXHIBIT / HOVER_NONE / CLICK_CLERK /
 * CLICK_EXHIBIT / BLINK / TICK / SET_REDUCED / RESET；now 由调用方注入。
 * 返回全新对象，不修改入参；reduced 时只保留静态 IDLE。
 */
export function clerkTransition(prev, event, now) {
  const T = CLERK_TIMING;
  const s = { ...prev, clickTimes: prev.clickTimes.slice() };

  if (event.type === "SET_REDUCED") {
    if (event.reduced) return { ...createClerkState(), reduced: true };
    return { ...s, reduced: false, idleSince: now };
  }
  if (s.reduced) return s; // 静态店员：忽略一切动态事件

  // 除纯计时事件外，任何交互都重置闲置计时。
  if (event.type !== "TICK" && event.type !== "BLINK") s.idleSince = now;

  switch (event.type) {
    case "HOVER_CLERK": {
      const nx = clamp(Number(event.nx) || 0, -1, 1);
      const ny = clamp(Number(event.ny) || 0, -1, 1);
      s.lookX = clamp(nx * T.maxLook, -T.maxLook, T.maxLook);
      s.lookY = clamp(ny * T.maxLook * 0.5, -T.maxLook * 0.5, T.maxLook * 0.5);
      // 悬停店员触发一次招手（进入悬停才算，重复 pointermove 不再触发）。
      if (prev.hover !== "clerk" && !s.waving) {
        s.waving = true;
        s.waveUntil = now + T.waveDuration;
        s.waveCount += 1;
      }
      s.hover = "clerk";
      s.pointIndex = null;
      s.expression = "smile";
      break;
    }
    case "HOVER_EXHIBIT": {
      const i = clamp(Math.round(Number(event.index) || 0), 0, 4);
      s.hover = "exhibit";
      s.pointIndex = i;
      // 头随展品位置转动，同样受角度上限约束。
      s.lookX = clamp(((i - 2) / 2) * T.maxLook, -T.maxLook, T.maxLook);
      s.lookY = 0;
      s.waving = false;
      s.waveUntil = 0;
      s.expression = "smile";
      break;
    }
    case "HOVER_NONE": {
      s.hover = "none";
      s.pointIndex = null;
      s.lookX = 0;
      s.lookY = 0;
      s.waving = false;
      s.waveUntil = 0;
      s.expression = "calm";
      break;
    }
    case "CLICK_CLERK": {
      // ①点击：眨眼 + 微笑 + 轻点头。
      s.expression = "blink";
      s.blinkUntil = now + T.blinkDuration;
      s.blinkCount += 1;
      s.smileUntil = now + T.smileDuration;
      s.nodding = true;
      s.nodUntil = now + T.nodDuration;
      s.nodCount += 1;
      // ②2 秒内连点 ≥3 次：摊手一次，之后冷却 5s 防重复。
      s.clickTimes = s.clickTimes.filter((t) => now - t <= T.clickWindow);
      s.clickTimes.push(now);
      if (s.clickTimes.length >= 3 && now >= s.shrugCooldownUntil) {
        s.shrugging = true;
        s.shrugUntil = now + T.shrugDuration;
        s.shrugCount += 1;
        s.shrugCooldownUntil = now + T.shrugCooldown;
        s.clickTimes = []; // 清空窗口，避免第 4、5 次再次触发
      }
      break;
    }
    case "CLICK_EXHIBIT": {
      // 展品打开时店员微笑；信息全在 DOM，这里不携带任何语义。
      s.expression = "smile";
      s.smileUntil = now + T.smileDuration;
      break;
    }
    case "BLINK": {
      if (now >= s.blinkUntil) {
        s.blinkUntil = now + T.blinkDuration;
        s.blinkCount += 1;
        s.expression = "blink";
      }
      break;
    }
    case "TICK": {
      if (s.blinkUntil && now >= s.blinkUntil) {
        s.blinkUntil = 0;
        const smiling = s.hover !== "none" || now < s.smileUntil;
        s.expression = smiling ? "smile" : "calm";
      }
      if (!s.blinkUntil && s.smileUntil && now >= s.smileUntil && s.hover === "none") {
        s.smileUntil = 0;
        s.expression = "calm";
      }
      if (s.waveUntil && now >= s.waveUntil) {
        s.waving = false;
        s.waveUntil = 0;
      }
      if (s.nodUntil && now >= s.nodUntil) {
        s.nodding = false;
        s.nodUntil = 0;
      }
      if (s.shrugUntil && now >= s.shrugUntil) {
        s.shrugging = false;
        s.shrugUntil = 0;
      }
      s.clickTimes = s.clickTimes.filter((t) => now - t <= T.clickWindow);
      // ③闲置 30s 招手一次，整个会话只做一次。
      if (s.hover === "none" && !s.waving) {
        if (s.idleSince === 0) s.idleSince = now;
        else if (now - s.idleSince >= T.idleWaveMs && !s.idleWaveDone) {
          s.waving = true;
          s.waveUntil = now + T.waveDuration;
          s.waveCount += 1;
          s.idleWaveDone = true;
          s.idleSince = now;
        }
      }
      break;
    }
    case "RESET":
      return createClerkState();
    default:
      return s;
  }
  s.gesture = deriveGesture(s);
  return s;
}
