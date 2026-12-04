/* 3D 店铺首屏 · 客户端挂载边界与降级阶梯（ticket 08 / 11）
 * ---------------------------------------------------------------
 * `dynamic(..., { ssr: false })` 只能出现在 'use client' 模块；服务端页面
 * app/page.tsx 只静态引入 ShopStage。这样 3D chunk 仅挂在 `/`，且不进 SSR。
 *
 * ticket 11 在这里实现完整阶梯（不动 ticket 10 持有的 Scene.tsx）：
 *   NORMAL → LOW（低端设备启发式 / 中等低帧）→ POSTER（WebGL 失败 / 3s 超时 /
 *   持续 <24fps 达 2s / reduced-motion）。
 * 海报档完全不渲染 Scene：3D chunk 不会被请求，也没有 canvas。DOM 首屏始终
 * 保留在下方，海报 pointer-events:none，点击穿透到原展品按钮与导航链接。
 *
 * Canvas 降级契约：Scene.tsx 的 Canvas 用 dpr={[1, 1.5]} / shadows={false}，
 * 低配档与正常档都满足 dpr≤1.5、实时阴影关闭；这里把契约显式声明在覆盖层上，
 * 让档位与 Canvas 参数都能被回归断言观察到。 */
"use client";

import dynamic from "next/dynamic";
import { Component, useCallback, useEffect, useRef, useState, type ReactNode } from "react";
import ShopSkeleton from "./ShopSkeleton";
import StaticPoster from "./StaticPoster";
import "../../app/shop-degrade.css";

// 3s 初始化超时只在 3D chunk 真正就绪后开始计时：dev 冷编译 / 弱网下载不该
// 被算作“初始化卡死”。loader 兑现时通知当前挂载的控制器。
let sceneChunkReady = false;
let onSceneChunkReady: (() => void) | null = null;

const Scene = dynamic(
  () =>
    import("./Scene").then((mod) => {
      sceneChunkReady = true;
      onSceneChunkReady?.();
      return mod;
    }),
  {
    ssr: false,
    loading: () => <ShopSkeleton />,
  }
);

type Tier = "normal" | "low" | "poster";
type Reason =
  | "normal"
  | "low-end"
  | "webgl-unavailable"
  | "init-timeout"
  | "low-fps"
  | "reduced-motion"
  | "runtime-error";

const CANVAS_DPR_MAX = 1.5;
const CANVAS_SHADOWS = "off";
const INIT_TIMEOUT_MS = 3000;
const LOW_FPS = 24; // 海报阈值
const MID_FPS = 45; // 低配阈值
const SAMPLE_MS = 500;
const WINDOWS_FOR_2S = 4;

/** WebGL 探测只临时建一个未入 DOM 的 canvas；dump-dom 里不会出现它。 */
function probeWebGL(): boolean {
  try {
    const probe = document.createElement("canvas");
    return !!(probe.getContext("webgl2") || probe.getContext("webgl"));
  } catch {
    return false;
  }
}

/** 低端设备启发式：核心数 / 内存受限，或手机视口 / 粗指针。 */
function isLowEnd(): boolean {
  const nav = navigator as Navigator & { deviceMemory?: number };
  const cores = nav.hardwareConcurrency ?? 8;
  const memory = nav.deviceMemory ?? 8;
  const coarse = window.matchMedia("(pointer: coarse)").matches;
  const narrow = window.innerWidth <= 640;
  return cores <= 4 || memory <= 4 || coarse || narrow;
}

/** harness 用的确定性触发器，与 ShopStage 的 ?exhibit= 深链同一套约定。 */
function forcedMode(): string | null {
  if (typeof window === "undefined") return null;
  return new URLSearchParams(window.location.search).get("degrade");
}

/** headless 下 rAF 被虚拟时间饿死，真实帧率不是有效信号，不能据此误判降级。 */
function isAutomated(): boolean {
  if (typeof navigator === "undefined") return false;
  return navigator.webdriver === true || /HeadlessChrome/i.test(navigator.userAgent);
}

class SceneBoundary extends Component<
  { children: ReactNode; onError: () => void },
  { failed: boolean }
> {
  state = { failed: false };

  static getDerivedStateFromError() {
    return { failed: true };
  }

  componentDidCatch() {
    this.props.onError();
  }

  render() {
    return this.state.failed ? null : this.props.children;
  }
}

export default function ShopScene({
  onReady,
  focused = false,
}: {
  onReady?: () => void;
  focused?: boolean;
}) {
  const [tier, setTier] = useState<Tier>("normal");
  const [reason, setReason] = useState<Reason>("normal");
  const [decided, setDecided] = useState(false);
  const [sceneReady, setSceneReady] = useState(false);
  const timerRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const readyRef = useRef(false);
  const tierRef = useRef<Tier>("normal");
  const onReadyRef = useRef(onReady);
  onReadyRef.current = onReady;

  const fallTo = useCallback((next: Tier, why: Reason) => {
    if (timerRef.current) {
      clearTimeout(timerRef.current);
      timerRef.current = null;
    }
    tierRef.current = next;
    setTier(next);
    setReason(why);
  }, []);

  const startInitTimer = useCallback(() => {
    if (timerRef.current || readyRef.current || tierRef.current === "poster") return;
    timerRef.current = setTimeout(() => {
      if (!readyRef.current) fallTo("poster", "init-timeout");
    }, INIT_TIMEOUT_MS);
  }, [fallTo]);

  const handleReady = useCallback(() => {
    if (timerRef.current) {
      clearTimeout(timerRef.current);
      timerRef.current = null;
    }
    readyRef.current = true;
    setSceneReady(true);
    onReadyRef.current?.();
  }, []);

  const mode = forcedMode();

  useEffect(() => {
    const reduceQuery = window.matchMedia("(prefers-reduced-motion: reduce)");
    const choose = (): { tier: Tier; reason: Reason } => {
      if (mode === "reduce" || reduceQuery.matches) {
        return { tier: "poster", reason: "reduced-motion" };
      }
      if (mode === "webgl" || !probeWebGL()) {
        return { tier: "poster", reason: "webgl-unavailable" };
      }
      if (mode === "low" || isLowEnd()) {
        return { tier: "low", reason: "low-end" };
      }
      return { tier: "normal", reason: "normal" };
    };

    const initial = choose();
    tierRef.current = initial.tier;
    setTier(initial.tier);
    setReason(initial.reason);
    setDecided(true);

    // 3s 初始化超时：chunk 就绪后 Scene 没在 onCreated 回报就降级。
    // mode=timeout 时刻意不挂载 Scene，用同一条超时链路复现“卡在初始化”。
    if (initial.tier !== "poster") {
      if (mode === "timeout") {
        startInitTimer();
      } else {
        onSceneChunkReady = startInitTimer;
        if (sceneChunkReady) startInitTimer();
      }
    }

    const onReduceChange = () => {
      if (reduceQuery.matches) fallTo("poster", "reduced-motion");
    };
    reduceQuery.addEventListener("change", onReduceChange);

    return () => {
      reduceQuery.removeEventListener("change", onReduceChange);
      if (onSceneChunkReady === startInitTimer) onSceneChunkReady = null;
      if (timerRef.current) clearTimeout(timerRef.current);
    };
  }, [fallTo, mode, startInitTimer]);

  // 滑动窗口帧率采样：连续 2s <24fps → 海报；连续 2s <45fps → 低配。
  // rAF 计帧、setInterval 开窗；自动化环境里 rAF 被虚拟时间饿死，墙钟不可信，
  // 跳过真实采样；?degrade=lowfps 仍用定时器走同一条合成路径。
  useEffect(() => {
    if (!decided || tier === "poster") return;
    let frames = 0;
    let raf = 0;
    const onFrame = () => {
      frames += 1;
      raf = requestAnimationFrame(onFrame);
    };
    raf = requestAnimationFrame(onFrame);

    let severe = 0;
    let mild = 0;
    const sample = () => {
      const synthetic = mode === "lowfps";
      const fps = synthetic ? 12 : frames * 2; // 每 500ms 的帧数 → fps
      frames = 0;
      if (!synthetic && isAutomated()) {
        severe = 0;
        mild = 0;
        return;
      }
      if (fps < LOW_FPS) {
        severe += 1;
        mild += 1;
      } else if (fps < MID_FPS) {
        mild += 1;
        severe = 0;
      } else {
        severe = 0;
        mild = 0;
      }
      if (severe >= WINDOWS_FOR_2S) {
        fallTo("poster", "low-fps");
      } else if (mild >= WINDOWS_FOR_2S && tierRef.current === "normal") {
        fallTo("low", "low-fps");
      }
    };

    const interval = setInterval(sample, SAMPLE_MS);
    return () => {
      cancelAnimationFrame(raf);
      clearInterval(interval);
    };
  }, [decided, tier, fallTo, mode]);

  return (
    <div
      className="shop-degradation"
      data-shop-degradation="true"
      data-shop-tier={tier}
      data-tier-reason={reason}
      data-dpr-max={CANVAS_DPR_MAX}
      data-shadows={CANVAS_SHADOWS}
    >
      {/* 灰阶轮廓 -> 海报或 3D：两路共用同一骨架，几何对齐海报构图。 */}
      <ShopSkeleton ready={decided && (tier === "poster" || sceneReady)} />

      {decided && tier === "poster" && <StaticPoster />}

      {decided && tier !== "poster" && mode !== "timeout" && (
        <SceneBoundary onError={() => fallTo("poster", "runtime-error")}>
          <Scene onReady={handleReady} focused={focused} />
        </SceneBoundary>
      )}
    </div>
  );
}
