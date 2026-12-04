/* 店员 3D 角色与手势 / 表情（ticket 09）
 * ---------------------------------------------------------------
 * 程序化几何体手绘风低多边形店员：侧分发 + 发丝高光、带眼白/虹膜/高光的眼睛、
 * 眉、腮红、鼻、闭嘴微笑、围裙褶、袖口与手。只做上半身，站在柜台后方偏左，
 * 下缘被柜台遮住——不建下肢，也没有下半身动画。
 *
 * 状态机在 clerk-state.mjs（纯函数）；本文件只负责：①把 DOM 悬停/点击/闲置/
 * reduced-motion 翻译成事件 ②把状态渲染成几何变换 ③给 harness 暴露 data-* 镜像。
 * 店员不生成文字、不做导航、不触发任何面板；它是画布里的角色，不是控件。
 * 场景色只在本文件的材质层从 shop-* 契约 token 读取（ADR-0003）。 */
"use client";

import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { useFrame, useThree } from "@react-three/fiber";
import * as THREE from "three";
import { exhibits } from "@/lib/shop/exhibits";
import {
  CLERK_TIMING,
  clerkTransition,
  createClerkState,
  type ClerkEvent,
  type ClerkState,
} from "./clerk-state.mjs";

/** Scene 的 Tokens 在本组件只需要 color()；结构兼容即可，避免循环 import。 */
export type ClerkTokens = { color: (token: string) => THREE.Color };

const clamp01 = (v: number) => Math.min(1, Math.max(0, v));

/* ============================== 控制器 ============================== */

/**
 * 把真实 DOM 的指针 / 点击 / 计时 / 动效偏好喂给纯状态机。
 * 3D 覆盖层是 pointer-events:none，事件落在保留下来的 DOM 首屏节点上，
 * 所以用 document.elementFromPoint 判定悬停的是展品纸牌还是店员剪影。
 */
export function useClerkController(reduced: boolean) {
  const [state, setState] = useState<ClerkState>(() => createClerkState());
  const stateRef = useRef(state);

  const dispatch = useCallback((event: ClerkEvent) => {
    setState((prev) => {
      const next = clerkTransition(prev, event, performance.now());
      stateRef.current = next;
      return next;
    });
  }, []);

  // 确定性测试钩子：与运行时共用同一个纯函数，但 now 由调用方注入，可重放。
  // 稳定契约（harness seam / spec 的单一测试接缝决定）：window.__clerkTest 的
  // dispatch/state/reset 三个方法与 ClerkEvent 是店员状态机回归的固定入口。
  // 它只是把同一台状态机暴露给 headless Chrome，不是产品功能；但十二条 harness
  // 都从这里取状态，因此保留在产品代码里，不搬到 dev-only 模块。
  useEffect(() => {
    if (typeof window === "undefined") return;
    (window as unknown as Record<string, unknown>).__clerkTest = {
      dispatch: (event: ClerkEvent, now: number) => {
        setState((prev) => {
          const next = clerkTransition(prev, event, now);
          stateRef.current = next;
          return next;
        });
      },
      state: () => stateRef.current,
      reset: () => {
        const next = createClerkState();
        stateRef.current = next;
        setState(next);
      },
    };
    return () => {
      delete (window as unknown as Record<string, unknown>).__clerkTest;
    };
  }, []);

  useEffect(() => {
    dispatch({ type: "SET_REDUCED", reduced });
  }, [reduced, dispatch]);

  useEffect(() => {
    if (reduced) return;
    let raf = 0;
    let lastHover = "none";
    let lastIndex = -1;
    const onMove = (event: PointerEvent) => {
      if (raf) return;
      raf = requestAnimationFrame(() => {
        raf = 0;
        const el = document.elementFromPoint(event.clientX, event.clientY);
        const exhibit = el?.closest?.("[data-exhibit-id]") as HTMLElement | null;
        const clerk = el?.closest?.('[data-clerk="true"]') as HTMLElement | null;
        if (exhibit) {
          const id = exhibit.getAttribute("data-exhibit-id");
          const index = exhibits.findIndex((item) => item.id === id);
          if (index >= 0) {
            if (lastHover !== "exhibit" || lastIndex !== index) {
              dispatch({ type: "HOVER_EXHIBIT", index });
            }
            lastHover = "exhibit";
            lastIndex = index;
            return;
          }
        }
        if (clerk) {
          const nx = (event.clientX / window.innerWidth) * 2 - 1;
          const ny = (event.clientY / window.innerHeight) * 2 - 1;
          dispatch({ type: "HOVER_CLERK", nx, ny });
          lastHover = "clerk";
          lastIndex = -1;
          return;
        }
        if (lastHover !== "none") dispatch({ type: "HOVER_NONE" });
        lastHover = "none";
        lastIndex = -1;
      });
    };
    const onClick = (event: MouseEvent) => {
      const el = event.target as HTMLElement | null;
      if (el?.closest?.('[data-clerk="true"]')) dispatch({ type: "CLICK_CLERK" });
      else if (el?.closest?.("[data-exhibit-id]")) dispatch({ type: "CLICK_EXHIBIT" });
    };
    document.addEventListener("pointermove", onMove, { passive: true });
    document.addEventListener("click", onClick, { passive: true });
    return () => {
      if (raf) cancelAnimationFrame(raf);
      document.removeEventListener("pointermove", onMove);
      document.removeEventListener("click", onClick);
    };
  }, [reduced, dispatch]);

  useEffect(() => {
    const tick = window.setInterval(() => dispatch({ type: "TICK" }), 100);
    return () => window.clearInterval(tick);
  }, [dispatch]);

  useEffect(() => {
    if (reduced) return;
    let timer = 0;
    const schedule = () => {
      const delay =
        CLERK_TIMING.blinkMin +
        Math.random() * (CLERK_TIMING.blinkMax - CLERK_TIMING.blinkMin);
      timer = window.setTimeout(() => {
        dispatch({ type: "BLINK" });
        schedule();
      }, delay);
    };
    schedule();
    return () => window.clearTimeout(timer);
  }, [reduced, dispatch]);

  return { state, stateRef, dispatch };
}

/**
 * 供 headless Chrome --dump-dom 断言的隐形镜像：只有 data-*，没有文字和控件。
 * 稳定契约（harness seam / spec 的单一测试接缝决定）：data-clerk-3d 与
 * data-clerk-gesture / expression / *-count 是店员回归的固定只读投影。
 * 它挂在 3D 覆盖层里而不是 dev-only 模块，是为了让 WebGL 降级路径外的
 * 构建也能被同一条断言覆盖；不新增可聚焦控件，也不复制任何面板内容。
 */
export function ClerkMirror({ state }: { state: ClerkState }) {
  return (
    <div
      className="clerk-3d-mirror"
      data-clerk-3d="true"
      data-clerk-side="left"
      data-clerk-occluded="true"
      data-clerk-gesture={state.gesture}
      data-clerk-expression={state.expression}
      data-clerk-look={state.lookX.toFixed(3)}
      data-clerk-point={state.pointIndex === null ? "none" : String(state.pointIndex)}
      data-clerk-nod={state.nodding ? "true" : "false"}
      data-clerk-shrug={state.shrugging ? "true" : "false"}
      data-clerk-wave={state.waving ? "true" : "false"}
      data-clerk-wave-count={String(state.waveCount)}
      data-clerk-blink-count={String(state.blinkCount)}
      data-clerk-shrug-count={String(state.shrugCount)}
      data-clerk-reduced={state.reduced ? "true" : "false"}
      aria-hidden="true"
    />
  );
}

/* ============================== 3D 角色 ============================== */

/** 程序化店员：上半身，偏左，下缘落在柜台之后。全部几何在材质层读场景色。 */
export default function Clerk3D({ t, state }: { t: ClerkTokens; state: ClerkState }) {
  const { invalidate } = useThree();
  const stateRef = useRef(state);
  stateRef.current = state;

  const breathRef = useRef<THREE.Group>(null);
  const headRef = useRef<THREE.Group>(null);
  const leftArmRef = useRef<THREE.Group>(null);
  const rightArmRef = useRef<THREE.Group>(null);
  const eyeLRef = useRef<THREE.Group>(null);
  const eyeRRef = useRef<THREE.Group>(null);
  const smileRef = useRef<THREE.Mesh>(null);
  const calmRef = useRef<THREE.Mesh>(null);

  // 材质：场景色只在这里出现，UI 层永不继承。
  const m = useMemo(() => {
    const skinA = t.color("--shop-skin-a");
    const skinB = t.color("--shop-skin-b");
    const skinC = t.color("--shop-skin-c");
    const hairA = t.color("--shop-hair-a");
    const hairB = t.color("--shop-hair-b");
    const white = t.color("--shop-paper");
    const ink = t.color("--shop-ink");
    return {
      skinA,
      skinB,
      skinC,
      hairA,
      hairB,
      white,
      ink,
      // 发丝高光：受光发色朝白色轻推，保持低多边形手绘感。
      strand: hairA.clone().lerp(white, 0.28),
      // 腮红：背光肤色与一点暖玫瑰混合，始终是很淡的一层。
      blush: skinC.clone().lerp(new THREE.Color(0xd98a72), 0.4),
      fold: t.color("--shop-shadow"),
    };
  }, [t]);

  useFrame(() => {
    const s = stateRef.current;
    const now = performance.now();
    const seconds = now / 1000;
    const T = CLERK_TIMING;

    // 呼吸：只动胸腔，腰线以下没有任何动画。
    if (breathRef.current) {
      const b = s.reduced ? 0 : Math.sin(seconds * 1.6) * 0.014;
      breathRef.current.scale.set(1 + b * 0.45, 1 + b, 1 + b * 0.45);
      breathRef.current.position.y = s.reduced ? 0 : Math.sin(seconds * 1.6) * 0.008;
    }

    // 头：注视有角度上限；点头 / 歪头是一次性反馈，叠加在 IDLE 上。
    if (headRef.current) {
      let rx = s.reduced ? 0 : s.lookY;
      let ry = s.reduced ? 0 : s.lookX;
      let rz = 0;
      if (!s.reduced && s.nodding) {
        const p = clamp01((now - (s.nodUntil - T.nodDuration)) / T.nodDuration);
        rx += Math.sin(p * Math.PI) * 0.18;
      }
      if (!s.reduced && s.shrugging) {
        const p = clamp01((now - (s.shrugUntil - T.shrugDuration)) / T.shrugDuration);
        rz += Math.sin(p * Math.PI) * 0.2;
      }
      headRef.current.rotation.set(rx, ry, rz);
    }

    // 左臂：悬停店员 / 闲置时招手一次；连点时摊手。
    if (leftArmRef.current) {
      let z = 0.18;
      let y = 0;
      if (!s.reduced && s.waving) {
        const p = clamp01((now - (s.waveUntil - T.waveDuration)) / T.waveDuration);
        const env = Math.sin(p * Math.PI);
        z = 0.18 - env * 1.95 + Math.sin(seconds * 13) * 0.3 * env;
        y = -0.24 * env;
      } else if (!s.reduced && s.shrugging) {
        const p = clamp01((now - (s.shrugUntil - T.shrugDuration)) / T.shrugDuration);
        z = 0.18 + Math.sin(p * Math.PI) * 0.92;
      }
      leftArmRef.current.rotation.set(0, y, z);
    }

    // 右臂：悬停展品时抬起指向对应槽位；连点时一起摊手。
    if (rightArmRef.current) {
      let z = -0.18;
      let y = 0;
      if (!s.reduced && s.hover === "exhibit" && s.pointIndex !== null) {
        z = -0.18 - 1.7;
        y = -0.5 + (s.pointIndex / 4) * 1.0;
      } else if (!s.reduced && s.shrugging) {
        const p = clamp01((now - (s.shrugUntil - T.shrugDuration)) / T.shrugDuration);
        z = -0.18 - Math.sin(p * Math.PI) * 0.92;
      }
      rightArmRef.current.rotation.set(0, y, z);
    }

    // 眨眼：眼球纵向压扁，不影响嘴与头部。
    const blinking = !s.reduced && s.blinkUntil > now;
    if (eyeLRef.current) eyeLRef.current.scale.y = blinking ? 0.12 : 1;
    if (eyeRRef.current) eyeRRef.current.scale.y = blinking ? 0.12 : 1;

    // 表情：闭嘴微笑与平静短横二选一，始终只有静态两档。
    if (smileRef.current) smileRef.current.visible = s.expression === "smile";
    if (calmRef.current) calmRef.current.visible = s.expression !== "smile";

    // demand 渲染：动效在跑时手动续帧，reduced 时自然停在一帧静态画面。
    if (!s.reduced) invalidate();
  });

  const eye = (side: -1 | 1, ref: React.RefObject<THREE.Group | null>) => (
    <group ref={ref} position={[side * 0.105, 0, 0.258]}>
      <mesh scale={[1, 0.74, 0.42]}>
        <sphereGeometry args={[0.048, 12, 8]} />
        <meshStandardMaterial color={m.white} roughness={0.5} />
      </mesh>
      <mesh position={[0, 0, 0.019]}>
        <sphereGeometry args={[0.025, 10, 8]} />
        <meshStandardMaterial color={m.ink} roughness={0.34} />
      </mesh>
      <mesh position={[0.008, 0.011, 0.031]}>
        <sphereGeometry args={[0.008, 6, 4]} />
        <meshBasicMaterial color={m.white} />
      </mesh>
      <mesh position={[0, 0.04, 0.011]}>
        <boxGeometry args={[0.094, 0.011, 0.012]} />
        <meshStandardMaterial color={m.hairB} roughness={0.8} />
      </mesh>
    </group>
  );

  const arm = (side: -1 | 1, ref: React.RefObject<THREE.Group | null>) => (
    <group ref={ref} position={[side * 0.5, 1.68, 0.02]}>
      <mesh position={[0, -0.26, 0]} rotation={[0, 0, side * 0.05]}>
        <boxGeometry args={[0.21, 0.56, 0.25]} />
        <meshStandardMaterial color={m.skinB.clone().lerp(m.hairA, 0.82)} roughness={0.92} />
      </mesh>
      <mesh position={[0, -0.56, 0.04]}>
        <sphereGeometry args={[0.086, 10, 8]} />
        <meshStandardMaterial color={m.skinB} roughness={0.88} />
      </mesh>
    </group>
  );

  return (
    // 偏左（x=-1.1）；柜台在 z=1.2 更靠近相机，遮住本组下缘。
    <group position={[-1.1, 0, 0.3]}>
      <group ref={breathRef}>
        {/* 圆肩躯干 */}
        <mesh position={[0, 1.5, 0]} scale={[1, 0.78, 0.55]}>
          <sphereGeometry args={[0.56, 16, 12]} />
          <meshStandardMaterial color={m.skinB.clone().lerp(m.hairA, 0.86)} roughness={0.94} />
        </mesh>
        {/* 围裙 + 褶 */}
        <mesh position={[0, 1.38, 0.315]}>
          <boxGeometry args={[0.46, 0.74, 0.024]} />
          <meshStandardMaterial color={m.white} roughness={0.97} />
        </mesh>
        {[-0.12, 0.12].map((x) => (
          <mesh key={x} position={[x, 1.38, 0.33]}>
            <boxGeometry args={[0.012, 0.66, 0.006]} />
            <meshBasicMaterial color={m.fold} transparent opacity={0.14} />
          </mesh>
        ))}
        {/* 领口 */}
        <mesh position={[-0.11, 1.79, 0.26]} rotation={[0, 0, 0.62]}>
          <boxGeometry args={[0.13, 0.2, 0.02]} />
          <meshStandardMaterial color={m.white} roughness={0.95} />
        </mesh>
        <mesh position={[0.11, 1.79, 0.26]} rotation={[0, 0, -0.62]}>
          <boxGeometry args={[0.13, 0.2, 0.02]} />
          <meshStandardMaterial color={m.white} roughness={0.95} />
        </mesh>
        {/* 颈 */}
        <mesh position={[0, 1.93, 0]}>
          <cylinderGeometry args={[0.088, 0.108, 0.17, 10]} />
          <meshStandardMaterial color={m.skinB} roughness={0.9} />
        </mesh>

        <group ref={headRef} position={[0, 2.16, 0]}>
          {/* 后发 */}
          <mesh position={[0, 0.04, -0.035]} scale={[1, 1.03, 0.94]}>
            <sphereGeometry args={[0.3, 16, 12]} />
            <meshStandardMaterial color={m.hairB} roughness={0.92} />
          </mesh>
          {/* 头与耳 */}
          <mesh>
            <sphereGeometry args={[0.28, 20, 14]} />
            <meshStandardMaterial color={m.skinA} roughness={0.86} />
          </mesh>
          {[-1, 1].map((side) => (
            <mesh key={side} position={[side * 0.27, -0.02, 0]}>
              <sphereGeometry args={[0.055, 8, 6]} />
              <meshStandardMaterial color={m.skinA} roughness={0.88} />
            </mesh>
          ))}
          {/* 眼（眼白 / 虹膜 / 高光 / 上睑） */}
          {eye(-1, eyeLRef)}
          {eye(1, eyeRRef)}
          {/* 眉：侧分刘海下的两笔 */}
          {[-1, 1].map((side) => (
            <mesh key={side} position={[side * 0.105, 0.095, 0.262]} rotation={[0, 0, side * 0.12]}>
              <boxGeometry args={[0.096, 0.013, 0.012]} />
              <meshStandardMaterial color={m.hairB} roughness={0.85} />
            </mesh>
          ))}
          {/* 腮红 */}
          {[-1, 1].map((side) => (
            <mesh key={side} position={[side * 0.185, -0.075, 0.213]} scale={[1, 0.52, 0.3]}>
              <sphereGeometry args={[0.07, 10, 8]} />
              <meshBasicMaterial color={m.blush} transparent opacity={0.34} />
            </mesh>
          ))}
          {/* 鼻 */}
          <mesh position={[0, -0.055, 0.278]} rotation={[0.22, 0, 0]}>
            <coneGeometry args={[0.018, 0.06, 8]} />
            <meshStandardMaterial color={m.skinC} roughness={0.86} />
          </mesh>
          {/* 嘴：平静短横 / 闭嘴微笑，静态两档 */}
          <mesh ref={calmRef} position={[0, -0.128, 0.265]}>
            <boxGeometry args={[0.086, 0.012, 0.01]} />
            <meshStandardMaterial color={m.skinC} roughness={0.8} />
          </mesh>
          <mesh ref={smileRef} position={[0, -0.135, 0.265]} rotation={[0, 0, Math.PI]} visible={false}>
            <torusGeometry args={[0.055, 0.009, 6, 14, Math.PI]} />
            <meshStandardMaterial color={m.skinC} roughness={0.8} />
          </mesh>
          {/* 侧分前发 + 发丝高光：下缘停在眉线之上，眼睛与高光不被遮住 */}
          <mesh position={[0, 0.17, -0.012]}>
            <sphereGeometry args={[0.288, 18, 12, 0, Math.PI * 2, 0, Math.PI * 0.5]} />
            <meshStandardMaterial color={m.hairA} roughness={0.9} />
          </mesh>
          <mesh position={[-0.14, 0.17, 0.115]} rotation={[0, 0, -0.42]} scale={[1, 0.42, 0.55]}>
            <sphereGeometry args={[0.17, 12, 8]} />
            <meshStandardMaterial color={m.hairA} roughness={0.9} />
          </mesh>
          {[-0.07, 0.04].map((x, i) => (
            <mesh key={x} position={[x, 0.28 - i * 0.022, 0.16]} rotation={[0, 0, -0.26]}>
              <boxGeometry args={[0.14 - i * 0.03, 0.012, 0.008]} />
              <meshBasicMaterial color={m.strand} transparent opacity={i ? 0.16 : 0.24} />
            </mesh>
          ))}
        </group>

        {arm(-1, leftArmRef)}
        {arm(1, rightArmRef)}
      </group>
    </group>
  );
}
