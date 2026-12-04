/* 3D 店铺首屏 · 真 3D 房间（ticket 08 / ticket 10 命中层）
 * ---------------------------------------------------------------
 * 一间房、一个消失点、一套灯 rig：地板缝沿 z 轴平行，透视自然收敛到后墙；
 * 侧墙低对比，墙地交线藏在柜台后。白天主光左上，夜间由 shop-dark.css 的
 * --shop-key-light-x 把 rig 翻到右上橱窗；几何与五件展品文案一律不变。
 *
 * 场景色只在本文件的材质层从 shop-* 契约 token 读取（ADR-0003）；DOM UI
 * 仍只用语义 token。相机固定，只做轻微视差与展品聚焦时约 600ms 推近；
 * 没有自由轨道控制。frameloop=demand，相机变化手动 invalidate()。
 *
 * ticket 10：3D 覆盖层保持 pointer-events:none，DOM 首屏节点是唯一语义源；
 * 命中层在 document 捕获阶段把屏幕指针投影回 3D 场景，对四件导航物件与
 * 五件展品做命中判定，再走与 DOM 完全相同的开放入口 / 去向，并用 capture
 * 阶段的 stopPropagation 抑制 DOM 控件的第二份事件（不复制任何面板内容）。 */
"use client";

import { Canvas, useFrame, useThree } from "@react-three/fiber";
import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import * as THREE from "three";
import { exhibits } from "@/lib/shop/exhibits";
import ShopSkeleton from "./ShopSkeleton";
import Clerk3D, { ClerkMirror, useClerkController } from "./Clerk3D";
import { openExhibitModal } from "./ExhibitModal";

type Tokens = {
  dark: boolean;
  color: (token: string) => THREE.Color;
  css: (token: string) => string;
  keyX: number;
};

/**
 * 四件导航物件的 3D 命中体。dest 与 app/page.tsx 的 sr-only 清单逐字一致：
 * sr-only 是语义源，这里只放「手势等价」的世界坐标与命中半径，不另写一份
 * 文案 / 链接。胸牌是柜台独立立牌，坐标与店员分离，绝不挂在店员身上。
 */
type NavHit = {
  id: "shelf" | "notes" | "books" | "badge";
  name: string;
  dest: string;
  center: [number, number, number];
  radius: number;
};
const NAV_HITS: NavHit[] = [
  { id: "shelf", name: "书架 → 文章", dest: "/post", center: [-5.4, 1.1, -3.8], radius: 1.15 },
  { id: "notes", name: "便签墙 → 碎碎念", dest: "/thoughts", center: [5.2, 3.2, -5.87], radius: 0.95 },
  { id: "books", name: "书堆 → 书籍", dest: "/book", center: [-2.25, 1.28, 1.0], radius: 0.45 },
  { id: "badge", name: "柜台胸牌 → 关于", dest: "/profile", center: [-2.0, 1.35, 1.72], radius: 0.36 },
];

/** 展品槽位的世界 x：Placards 与命中模型共用，避免两处各写一份投影。 */
const EXHIBIT_SLOTS = [0.42, 0.54, 0.66, 0.78, 0.9];
const FOV = 42;
function exhibitWorldX(index: number): number {
  const halfWidth = Math.tan((FOV * Math.PI) / 360) * 3.55 * 1.6;
  return (2 * EXHIBIT_SLOTS[index] - 1) * halfWidth;
}

type Hit =
  | { kind: "nav"; id: NavHit["id"]; index?: undefined }
  | { kind: "exhibit"; id: string; index: number };

/**
 * 焦点环只加在 sr-only 语义清单上：被 Tailwind `sr-only` 裁剪的控件在
 * :focus-visible 时抬到屏幕角落并画 2px --link 环。语义源仍是那份清单，
 * 3D 层不新增第二套可聚焦控件，因此键盘用户不会遇到重复 Tab 停靠。
 * 只用语义 token，不引入任何 shop-* 场景色（ADR-0003）。
 */
const SR_FOCUS_CSS = `
nav[data-shop-a11y="true"] :is(a, button):focus-visible {
  position: fixed;
  left: 16px;
  bottom: 16px;
  z-index: 100;
  width: auto;
  height: auto;
  margin: 0;
  padding: 8px 12px;
  overflow: visible;
  clip: auto;
  white-space: normal;
  background: rgb(var(--background));
  color: rgb(var(--foreground));
  outline: 2px solid rgb(var(--link));
  outline-offset: 2px;
  border-radius: 6px;
}`;

/** 跟 next-themes 写在 <html> 上的开关同步，与 shop-dark.css 用同一个属性。 */
function useShopTheme(): boolean {
  const [dark, setDark] = useState(false);
  useEffect(() => {
    const read = () =>
      setDark(document.documentElement.getAttribute("data-joy-color-scheme") === "dark");
    read();
    const observer = new MutationObserver(read);
    observer.observe(document.documentElement, {
      attributes: true,
      attributeFilter: ["data-joy-color-scheme"],
    });
    return () => observer.disconnect();
  }, []);
  return dark;
}

/** 场景色的唯一入口：CSS 三元组 → three.js Color（sRGB 正确转换）。 */
function readTokens(dark: boolean): Tokens {
  const style = getComputedStyle(document.documentElement);
  const raw = (token: string) => style.getPropertyValue(token).trim() || "136 136 136";
  const color = (token: string) => {
    const [r, g, b] = raw(token).split(/[\s,]+/).map(Number);
    return new THREE.Color().setRGB(
      (r || 0) / 255,
      (g || 0) / 255,
      (b || 0) / 255,
      THREE.SRGBColorSpace
    );
  };
  const css = (token: string) => `rgb(${raw(token).replace(/\s+/g, " ")})`;
  return {
    dark,
    color,
    css,
    keyX: parseFloat(style.getPropertyValue("--shop-key-light-x")) || 14,
  };
}

function fit(ctx: CanvasRenderingContext2D, text: string, max: number): string {
  let result = text;
  while (result.length > 3 && ctx.measureText(result).width > max) result = result.slice(0, -1);
  return result;
}

/** 展品纸牌文字用运行时小贴图绘制，不加载字体、不引入外部素材。 */
function placardTexture(t: Tokens, index: number, name: string, tagline: string): THREE.CanvasTexture {
  const canvas = document.createElement("canvas");
  canvas.width = 320;
  canvas.height = 176;
  const ctx = canvas.getContext("2d");
  if (!ctx) return new THREE.CanvasTexture(canvas);
  ctx.fillStyle = t.css("--shop-paper");
  ctx.fillRect(0, 0, 320, 176);
  ctx.strokeStyle = t.css("--shop-paper-edge");
  ctx.lineWidth = 8;
  ctx.strokeRect(4, 4, 312, 168);
  ctx.fillStyle = t.css("--shop-ink-soft");
  ctx.font = "600 30px ui-monospace, SFMono-Regular, Menlo, monospace";
  ctx.fillText(String(index + 1).padStart(2, "0"), 22, 48);
  ctx.fillStyle = t.css("--shop-ink");
  ctx.font = "600 30px system-ui, sans-serif";
  ctx.fillText(fit(ctx, name, 276), 22, 96);
  ctx.fillStyle = t.css("--shop-ink-soft");
  ctx.font = "24px system-ui, sans-serif";
  ctx.fillText(fit(ctx, tagline, 276), 22, 140);
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  texture.anisotropy = 4;
  return texture;
}

/** 房间：后墙 / 地面 / 侧墙 / 收敛的地板缝 / 技能板横带。 */
function Room({ t }: { t: Tokens }) {
  const vertical = [-6, -4, -2, 0, 2, 4, 6];
  const horizontal = [-4, -1, 2];
  const seams = t.color("--shop-shadow");
  const paper = t.color("--shop-paper");
  return (
    <group>
      <mesh position={[0, 3.6, -6]}>
        <planeGeometry args={[20, 4.8]} />
        <meshStandardMaterial color={t.color("--shop-wall-a")} roughness={1} />
      </mesh>
      <mesh position={[0, 0.9, -6]}>
        <planeGeometry args={[20, 1.8]} />
        <meshStandardMaterial color={t.color("--shop-wall-b")} roughness={1} />
      </mesh>
      <mesh rotation={[-Math.PI / 2, 0, 0]} position={[0, 0, -1]}>
        <planeGeometry args={[20, 14]} />
        <meshStandardMaterial color={t.color("--shop-floor-a")} roughness={0.95} />
      </mesh>
      {vertical.map((x) => (
        <mesh key={x} rotation={[-Math.PI / 2, 0, 0]} position={[x, 0.003, -1]}>
          <planeGeometry args={[0.014, 14]} />
          <meshBasicMaterial color={seams} transparent opacity={0.13} />
        </mesh>
      ))}
      {horizontal.map((z) => (
        <mesh key={z} rotation={[-Math.PI / 2, 0, 0]} position={[0, 0.004, z]}>
          <planeGeometry args={[20, 0.012]} />
          <meshBasicMaterial color={seams} transparent opacity={0.08} />
        </mesh>
      ))}
      <mesh position={[-7, 2.8, -1]} rotation={[0, Math.PI / 2, 0]}>
        <planeGeometry args={[14, 5.6]} />
        <meshStandardMaterial color={t.color("--shop-side-l")} roughness={1} />
      </mesh>
      <mesh position={[7, 2.8, -1]} rotation={[0, -Math.PI / 2, 0]}>
        <planeGeometry args={[14, 5.6]} />
        <meshStandardMaterial color={t.color("--shop-side-r")} roughness={1} />
      </mesh>
      {/* 技能板：后墙上沿横带 + 纸标签；只作汇总，不标价、不是展品 */}
      <mesh position={[0, 4.5, -5.93]}>
        <boxGeometry args={[8.4, 0.78, 0.08]} />
        <meshStandardMaterial color={t.color("--shop-wood-face-lo")} roughness={1} />
      </mesh>
      {Array.from({ length: 8 }, (_, i) => (
        <mesh key={i} position={[-3.55 + i, 4.5, -5.87]}>
          <boxGeometry args={[0.72, 0.3, 0.02]} />
          <meshStandardMaterial color={paper} roughness={1} />
        </mesh>
      ))}
    </group>
  );
}

/** 实木柜台：显式高度，台面倒角高光 + 柜门立面；墙地交线藏在它后面。 */
function Counter({ t }: { t: Tokens }) {
  const panels = [-1.65, 0, 1.65];
  return (
    <group position={[0, 0, 1.2]}>
      <mesh position={[0, 0.55, 0]}>
        <boxGeometry args={[5.2, 1.1, 0.9]} />
        <meshStandardMaterial color={t.color("--shop-wood-face")} roughness={0.72} />
      </mesh>
      {panels.map((x) => (
        <mesh key={x} position={[x, 0.55, 0.46]}>
          <boxGeometry args={[1.45, 0.84, 0.02]} />
          <meshStandardMaterial color={t.color("--shop-wood-face-lo")} roughness={0.86} />
        </mesh>
      ))}
      <mesh position={[0, 1.13, 0]}>
        <boxGeometry args={[5.5, 0.1, 1.14]} />
        <meshStandardMaterial color={t.color("--shop-wood-top")} roughness={0.52} />
      </mesh>
      <mesh position={[0, 1.165, 0.57]}>
        <boxGeometry args={[5.5, 0.016, 0.022]} />
        <meshStandardMaterial color={t.color("--shop-wood-top-hi")} roughness={0.34} />
      </mesh>
      <mesh position={[0, 1.06, 0.58]}>
        <boxGeometry args={[5.5, 0.02, 0.02]} />
        <meshStandardMaterial color={t.color("--shop-wood-top-lo")} roughness={0.7} />
      </mesh>
    </group>
  );
}

/** 导航物件：书架 / 便签墙 / 书堆 / 独立胸牌。去向由 DOM 与 sr-only 清单承载。 */
function NavObjects({ t }: { t: Tokens }) {
  const brass = t.color("--shop-brass");
  const paper = t.color("--shop-paper");
  const notes = [
    [-0.4, 0.2],
    [0.1, -0.1],
    [0.45, 0.25],
    [-0.15, -0.35],
    [0.3, -0.4],
    [-0.5, -0.25],
  ];
  return (
    <group>
      <group position={[-5.4, 0, -3.8]}>
        <mesh position={[0, 1.1, 0]}>
          <boxGeometry args={[1.5, 2.2, 0.5]} />
          <meshStandardMaterial color={t.color("--shop-wood-face")} roughness={0.85} />
        </mesh>
        {[0.6, 1.2, 1.8].map((y) => (
          <mesh key={y} position={[0, y, 0.26]}>
            <boxGeometry args={[1.4, 0.04, 0.02]} />
            <meshStandardMaterial color={brass} roughness={0.5} />
          </mesh>
        ))}
        {Array.from({ length: 6 }, (_, i) => (
          <mesh key={i} position={[-0.52 + i * 0.2, 0.85, 0.29]}>
            <boxGeometry args={[0.14, 0.45, 0.05]} />
            <meshStandardMaterial color={i % 2 ? paper : t.color("--shop-garment-b")} roughness={0.9} />
          </mesh>
        ))}
      </group>
      <group position={[5.2, 3.2, -5.9]}>
        {notes.map(([x, y], i) => (
          <mesh key={i} position={[x, y, 0.03]} rotation={[0, 0, (i % 3 - 1) * 0.08]}>
            <planeGeometry args={[0.34, 0.34]} />
            <meshStandardMaterial color={paper} roughness={1} />
          </mesh>
        ))}
      </group>
      <group position={[-2.25, 1.19, 1.0]}>
        {[0, 1, 2].map((i) => (
          <mesh key={i} position={[0, 0.045 + i * 0.09, 0]} rotation={[0, (i % 2) * 0.2, 0]}>
            <boxGeometry args={[0.55, 0.09, 0.4]} />
            <meshStandardMaterial
              color={i % 2 ? t.color("--shop-garment-a") : t.color("--shop-brass-hi")}
              roughness={0.85}
            />
          </mesh>
        ))}
      </group>
      {/* 胸牌：柜台前方的独立立牌，与店员（x=-1.1, z=0.3）分离，绝不挂在店员身上 */}
      <group position={[-2.0, 1.19, 1.72]}>
        <mesh rotation={[-Math.PI / 2, 0, 0]} position={[0, 0.008, 0.02]}>
          <circleGeometry args={[0.2, 16]} />
          <meshBasicMaterial color={t.color("--shop-shadow")} transparent opacity={0.32} />
        </mesh>
        <mesh position={[0, 0.12, 0]}>
          <cylinderGeometry args={[0.012, 0.012, 0.24, 8]} />
          <meshStandardMaterial color={brass} metalness={0.7} roughness={0.3} />
        </mesh>
        <mesh position={[0, 0.3, 0]}>
          <boxGeometry args={[0.4, 0.26, 0.02]} />
          <meshStandardMaterial color={paper} roughness={0.9} />
        </mesh>
      </group>
    </group>
  );
}

/** 五件展品：纸牌 + 铜支架 + 接触阴影；编号 / 名称 / 定位分行排在贴图上。
 *  横向槽位直接取 DOM 首屏的 left 百分比投影，保留下来的 DOM 按钮与视觉对齐。 */
function Placards({ t, textures }: { t: Tokens; textures: THREE.CanvasTexture[] }) {
  return (
    <group>
      {exhibits.map((exhibit, i) => (
        <group key={exhibit.id} position={[exhibitWorldX(i), 1.19, 0.95]}>
          <mesh rotation={[-Math.PI / 2, 0, 0]} position={[0, 0.006, 0.03]}>
            <circleGeometry args={[0.24, 16]} />
            <meshBasicMaterial color={t.color("--shop-shadow")} transparent opacity={0.3} />
          </mesh>
          <mesh position={[0, 0.1, 0]}>
            <cylinderGeometry args={[0.012, 0.012, 0.2, 8]} />
            <meshStandardMaterial color={t.color("--shop-brass")} metalness={0.7} roughness={0.28} />
          </mesh>
          <mesh position={[0, 0.3, -0.03]} rotation={[-0.16, 0, 0]}>
            <boxGeometry args={[0.48, 0.27, 0.016]} />
            <meshStandardMaterial color={t.color("--shop-paper")} roughness={0.92} />
          </mesh>
          <mesh position={[0, 0.3, -0.02]} rotation={[-0.16, 0, 0]}>
            <planeGeometry args={[0.455, 0.25]} />
            <meshBasicMaterial map={textures[i]} transparent />
          </mesh>
        </group>
      ))}
    </group>
  );
}

/**
 * 屏幕指针 → 3D 命中：把固定机位下每个物件的世界中心投影到屏幕，按像素
 * 半径判定。覆盖层仍是 pointer-events:none，事件落在保留的 DOM 控件上；
 * 命中结果通过回调交给宿主，宿主在 document 捕获阶段去重并派发统一入口。
 */
function HitBridge({
  onHover,
  onActivate,
}: {
  onHover: (hit: Hit | null) => void;
  onActivate: (hit: Hit) => void;
}) {
  const { camera, gl, invalidate } = useThree();

  const hitAt = useCallback(
    (clientX: number, clientY: number): Hit | null => {
      const rect = gl.domElement.getBoundingClientRect();
      if (!rect.width || !rect.height) return null;
      camera.updateMatrixWorld();
      const mx = ((clientX - rect.left) / rect.width) * 2 - 1;
      const my = -((clientY - rect.top) / rect.height) * 2 + 1;
      const halfTan = Math.tan((FOV * Math.PI) / 360);
      const candidates: { hit: Hit; dist: number }[] = [];

      NAV_HITS.forEach((nav) => {
        const world = new THREE.Vector3(...nav.center);
        const ndc = world.clone().project(camera);
        if (ndc.z > 1) return;
        const distance = camera.position.distanceTo(world);
        const rPx = (nav.radius / distance) * (rect.height / 2) / halfTan;
        const px = ((ndc.x + 1) / 2) * rect.width;
        const py = ((1 - ndc.y) / 2) * rect.height;
        const dist = Math.hypot(clientX - rect.left - px, clientY - rect.top - py);
        if (dist <= rPx) candidates.push({ hit: { kind: "nav", id: nav.id }, dist: dist / rPx });
      });

      exhibits.forEach((exhibit, i) => {
        const world = new THREE.Vector3(exhibitWorldX(i), 1.49, 0.92);
        const ndc = world.clone().project(camera);
        if (ndc.z > 1) return;
        const distance = camera.position.distanceTo(world);
        const rPx = (0.34 / distance) * (rect.height / 2) / halfTan;
        const px = ((ndc.x + 1) / 2) * rect.width;
        const py = ((1 - ndc.y) / 2) * rect.height;
        const dist = Math.hypot(clientX - rect.left - px, clientY - rect.top - py);
        if (dist <= rPx) {
          candidates.push({ hit: { kind: "exhibit", id: exhibit.id, index: i }, dist: dist / rPx });
        }
      });

      if (!candidates.length) return null;
      candidates.sort((a, b) => a.dist - b.dist);
      return candidates[0].hit;
    },
    [camera, gl]
  );

  useEffect(() => {
    let lastClick = 0;
    const onMove = (event: PointerEvent) => {
      onHover(hitAt(event.clientX, event.clientY));
      invalidate();
    };
    const onClick = (event: MouseEvent) => {
      // capture 阶段：同一指针事件只处理一次，避免 DOM 控件再派发第二份。
      const now = performance.now();
      if (now - lastClick < 50) return;
      lastClick = now;
      const hit = hitAt(event.clientX, event.clientY);
      if (!hit) return;
      if (hit.kind === "nav") {
        event.preventDefault();
        event.stopPropagation();
      } else {
        // 展品也拦住 DOM 按钮的 click：面板走 openExhibitModal 的唯一入口。
        event.stopPropagation();
      }
      onActivate(hit);
    };
    // document 捕获：先于 React 根节点与 ShopStage 的 document 冒泡监听。
    document.addEventListener("pointermove", onMove, { passive: true, capture: true });
    document.addEventListener("click", onClick, true);
    return () => {
      document.removeEventListener("pointermove", onMove, true);
      document.removeEventListener("click", onClick, true);
    };
  }, [hitAt, onHover, onActivate, invalidate]);

  return null;
}

/** 固定机位：只有视差与聚焦推近，约 600ms 到位；减弱动效时完全静止。 */
function CameraRig({ focused, reduced }: { focused: boolean; reduced: boolean }) {
  const { camera, invalidate, gl } = useThree();
  const pointer = useRef({ x: 0, y: 0 });
  const push = useRef(0);
  const tween = useRef({ from: 0, to: 0, start: 0 });
  const goal = useMemo(() => new THREE.Vector3(), []);

  useEffect(() => {
    if (reduced) return;
    const element = gl.domElement.parentElement;
    if (!element) return;
    const onMove = (event: PointerEvent) => {
      const rect = element.getBoundingClientRect();
      pointer.current.x = ((event.clientX - rect.left) / rect.width) * 2 - 1;
      pointer.current.y = ((event.clientY - rect.top) / rect.height) * 2 - 1;
      invalidate();
    };
    element.addEventListener("pointermove", onMove);
    return () => element.removeEventListener("pointermove", onMove);
  }, [gl, invalidate, reduced]);

  useEffect(() => {
    const to = focused ? 1 : 0;
    if (reduced) {
      push.current = to;
      tween.current = { from: to, to, start: 0 };
    } else {
      tween.current = { from: push.current, to, start: performance.now() };
    }
    invalidate();
  }, [focused, reduced, invalidate]);

  useFrame(() => {
    const { from, to, start } = tween.current;
    const t = reduced ? 1 : Math.min(1, (performance.now() - start) / 600);
    const eased = t * t * (3 - 2 * t);
    push.current = from + (to - from) * eased;
    const px = reduced ? 0 : pointer.current.x * 0.16;
    const py = reduced ? 0 : pointer.current.y * 0.09;
    goal.set(px, 1.6 - py, 4.5 - push.current * 0.6);
    camera.position.lerp(goal, reduced ? 1 : 0.35);
    camera.lookAt(0, 1.3, -2.2);
    if (t < 1 || camera.position.distanceToSquared(goal) > 1e-6) invalidate();
  });
  return null;
}

function Invalidator({ tokens }: { tokens: Tokens }) {
  const { invalidate } = useThree();
  useEffect(() => {
    invalidate();
  }, [tokens, invalidate]);
  return null;
}

/** 3D 命中的隐形镜像：只暴露 data-*，没有文字 / 控件 / 导航，供 harness 断言。 */
function HitMirror({
  hovered,
  activated,
  navIntent,
  navGuard,
  focusPhase,
}: {
  hovered: string;
  activated: string;
  navIntent: string;
  navGuard: boolean;
  focusPhase: string;
}) {
  return (
    <div
      hidden
      data-3d-hit-model="true"
      data-3d-navs={String(NAV_HITS.length)}
      data-3d-exhibits={String(exhibits.length)}
      data-3d-hovered={hovered}
      data-3d-activated={activated}
      data-3d-nav-intent={navIntent}
      data-3d-nav-guard={navGuard ? "true" : "false"}
      data-3d-camera={focusPhase}
      data-3d-camera-ms="600"
      aria-hidden="true"
    >
      {NAV_HITS.map((nav) => (
        <span
          key={nav.id}
          data-3d-nav={nav.id}
          data-3d-nav-name={nav.name}
          data-3d-nav-dest={nav.dest}
        />
      ))}
      {exhibits.map((exhibit, i) => (
        <span
          key={exhibit.id}
          data-3d-exhibit={exhibit.id}
          data-3d-exhibit-index={String(i + 1)}
        />
      ))}
    </div>
  );
}

export default function Scene({
  onReady,
  focused = false,
}: {
  onReady?: () => void;
  focused?: boolean;
}) {
  const dark = useShopTheme();
  const tokens = useMemo(() => readTokens(dark), [dark]);
  const [webglOk, setWebglOk] = useState(false);
  const [ready, setReady] = useState(false);
  const [reduced, setReduced] = useState(false);
  const { state: clerkState, dispatch } = useClerkController(reduced);

  const [hovered, setHovered] = useState("none");
  const [activated, setActivated] = useState("none");
  const [navIntent, setNavIntent] = useState("none");
  const [navGuard, setNavGuard] = useState(false);
  const [focusPhase, setFocusPhase] = useState("idle");
  // 命中展品先起相机推近，600ms 后再交给 Modal 的滑入；宿主 focused 是关闭依据。
  const [localFocus, setLocalFocus] = useState(false);
  const focusActive = focused || localFocus;
  const openTimer = useRef(0);
  const wasFocused = useRef(false);

  // ?hit=<steps> 确定性命中钩子：与 ShopStage 的 ?exhibit= 深链同一思路，
  // 让 headless Chrome 的 --dump-dom 能取到 3D 命中后的真实组件状态。
  const harnessSpec = useMemo(
    () => (typeof window === "undefined" ? null : new URLSearchParams(window.location.search).get("hit")),
    []
  );
  const harnessMode = harnessSpec !== null;

  const hoverTarget = useCallback(
    (hit: Hit | null) => {
      const key = hit ? `${hit.kind}:${hit.id}` : "none";
      setHovered(key);
      if (hit?.kind === "exhibit") dispatch({ type: "HOVER_EXHIBIT", index: hit.index });
      else if (hit === null) dispatch({ type: "HOVER_NONE" });
    },
    [dispatch]
  );

  const activateTarget = useCallback(
    (hit: Hit) => {
      setActivated(`${hit.kind}:${hit.id}`);
      if (hit.kind === "exhibit") {
        dispatch({ type: "CLICK_EXHIBIT" });
        setLocalFocus(true);
        // 相机先推近 600ms，再滑入面板；两者复用同一个 ExhibitModal 开放入口。
        window.clearTimeout(openTimer.current);
        openTimer.current = window.setTimeout(() => openExhibitModal(hit.id, null), 600);
        return;
      }
      const nav = NAV_HITS.find((item) => item.id === hit.id);
      if (!nav) return;
      setNavIntent(nav.dest);
      setNavGuard(true);
      // 真实点击在 document 捕获阶段已 stopPropagation/preventDefault，
      // 这里补一次显式跳转；harness 只解析去向，不离开当前页面。
      if (!harnessMode) window.location.assign(nav.dest);
    },
    [dispatch, harnessMode]
  );

  useEffect(() => {
    const probe = document.createElement("canvas");
    setWebglOk(!!(probe.getContext("webgl2") || probe.getContext("webgl")));
    const query = window.matchMedia("(prefers-reduced-motion: reduce)");
    const sync = () => setReduced(query.matches);
    sync();
    query.addEventListener("change", sync);
    return () => query.removeEventListener("change", sync);
  }, []);

  // 相机聚焦相位：聚焦/复位各走 600ms，reduced 时瞬时到位。
  // 宿主 focused 由 Modal 的 active 驱动；Modal 关闭后清掉命中层的临时聚焦。
  useEffect(() => {
    if (wasFocused.current && !focused) setLocalFocus(false);
    wasFocused.current = focused;
  }, [focused]);
  useEffect(() => () => window.clearTimeout(openTimer.current), []);
  useEffect(() => {
    if (reduced) {
      setFocusPhase(focusActive ? "focused" : "idle");
      return;
    }
    setFocusPhase(focusActive ? "focusing" : "resetting");
    const timer = window.setTimeout(() => setFocusPhase(focusActive ? "focused" : "idle"), 600);
    return () => window.clearTimeout(timer);
  }, [focusActive, reduced]);

  useEffect(() => {
    if (!harnessSpec) return;
    const timers: number[] = [];
    let cancelled = false;
    harnessSpec.split(",").forEach((step, i) => {
      const [action, arg] = step.split(":");
      timers.push(
        window.setTimeout(() => {
          if (cancelled) return;
          if (action === "hover") {
            const index = Number(arg);
            if (exhibits[index]) hoverTarget({ kind: "exhibit", id: exhibits[index].id, index });
          } else if (action === "exhibit") {
            const index = Number(arg);
            if (exhibits[index]) activateTarget({ kind: "exhibit", id: exhibits[index].id, index });
          } else if (action === "nav") {
            const nav = NAV_HITS.find((item) => item.id === arg);
            if (nav) activateTarget({ kind: "nav", id: nav.id });
          } else if (action === "close") {
            document.dispatchEvent(new KeyboardEvent("keydown", { key: "Escape", bubbles: true }));
            hoverTarget(null);
          }
        }, 900 * (i + 1))
      );
    });
    return () => {
      cancelled = true;
      timers.forEach((timer) => window.clearTimeout(timer));
    };
  }, [harnessSpec, hoverTarget, activateTarget]);

  const textures = useMemo(
    () =>
      exhibits.map((exhibit, index) =>
        placardTexture(tokens, index, exhibit.name, exhibit.tagline)
      ),
    [tokens]
  );
  useEffect(() => () => textures.forEach((texture) => texture.dispose()), [textures]);

  return (
    <>
      <style>{SR_FOCUS_CSS}</style>
      <HitMirror
        hovered={hovered}
        activated={activated}
        navIntent={navIntent}
        navGuard={navGuard}
        focusPhase={focusPhase}
      />
      <ShopSkeleton ready={ready} />
      {webglOk && (
        <div
          role="img"
          aria-label="店铺场景：柜台上陈列五件展品，柜台后站着店员，墙上有技能板与四个导航物件"
        >
          {/* 店员手势镜像：只暴露 data-*，无文字 / 控件 / 导航 / 联系动作 */}
          <ClerkMirror state={clerkState} />
          <Canvas
            dpr={[1, 1.5]}
            shadows={false}
            frameloop="demand"
            gl={{ antialias: true, powerPreference: "high-performance" }}
            camera={{ position: [0, 1.6, 4.5], fov: FOV, near: 0.1, far: 100 }}
            onCreated={() => {
              setReady(true);
              onReady?.();
            }}
          >
            <color attach="background" args={[tokens.color("--shop-wall-b")]} />
            <ambientLight intensity={dark ? 0.4 : 0.8} color={tokens.color("--shop-light")} />
            <directionalLight
              position={[(tokens.keyX / 100) * 10 - 5, 6.5, 3]}
              intensity={dark ? 1.45 : 1.75}
              color={tokens.color(dark ? "--shop-warm" : "--shop-light")}
            />
            <Room t={tokens} />
            <Counter t={tokens} />
            <Clerk3D t={tokens} state={clerkState} />
            <NavObjects t={tokens} />
            <Placards t={tokens} textures={textures} />
            <CameraRig focused={focusActive} reduced={reduced} />
            <HitBridge onHover={hoverTarget} onActivate={activateTarget} />
            <Invalidator tokens={tokens} />
          </Canvas>
        </div>
      )}
    </>
  );
}
