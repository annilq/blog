/* 3D 店铺首屏 · 真 3D 房间（ticket 08）
 * ---------------------------------------------------------------
 * 一间房、一个消失点、一套灯 rig：地板缝沿 z 轴平行，透视自然收敛到后墙；
 * 侧墙低对比，墙地交线藏在柜台后。白天主光左上，夜间由 shop-dark.css 的
 * --shop-key-light-x 把 rig 翻到右上橱窗；几何与五件展品文案一律不变。
 *
 * 场景色只在本文件的材质层从 shop-* 契约 token 读取（ADR-0003）；DOM UI
 * 仍只用语义 token。相机固定，只做轻微视差与展品聚焦时约 600ms 推近；
 * 没有自由轨道控制。frameloop=demand，相机变化手动 invalidate()。 */
"use client";

import { Canvas, useFrame, useThree } from "@react-three/fiber";
import { useEffect, useMemo, useRef, useState } from "react";
import * as THREE from "three";
import { exhibits } from "@/lib/shop/exhibits";
import ShopSkeleton from "./ShopSkeleton";

type Tokens = {
  dark: boolean;
  color: (token: string) => THREE.Color;
  css: (token: string) => string;
  keyX: number;
};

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

/** 店员：只露上半身、站在偏左的柜台后，低多边形但带五官与围裙褶。 */
function Clerk({ t }: { t: Tokens }) {
  const white = t.color("--shop-paper");
  const iris = t.color("--shop-hair-b");
  return (
    <group position={[-1.1, 0, 0.3]}>
      <mesh position={[0, 1.38, 0]}>
        <boxGeometry args={[0.84, 0.88, 0.42]} />
        <meshStandardMaterial color={t.color("--shop-garment-b")} roughness={0.92} />
      </mesh>
      <mesh position={[0, 1.28, 0.23]}>
        <boxGeometry args={[0.6, 0.74, 0.03]} />
        <meshStandardMaterial color={t.color("--shop-garment-a")} roughness={0.96} />
      </mesh>
      {[-0.22, 0.22].map((x) => (
        <mesh key={x} position={[x, 1.45, 0.06]} rotation={[0, 0, x > 0 ? -0.24 : 0.24]}>
          <boxGeometry args={[0.2, 0.62, 0.26]} />
          <meshStandardMaterial color={t.color("--shop-garment-c")} roughness={0.92} />
        </mesh>
      ))}
      <mesh position={[0, 1.86, 0]}>
        <cylinderGeometry args={[0.12, 0.14, 0.18, 8]} />
        <meshStandardMaterial color={t.color("--shop-skin-b")} roughness={0.9} />
      </mesh>
      <mesh position={[0, 2.12, 0]}>
        <sphereGeometry args={[0.27, 16, 12]} />
        <meshStandardMaterial color={t.color("--shop-skin-a")} roughness={0.86} />
      </mesh>
      <mesh position={[0, 2.24, -0.02]}>
        <sphereGeometry args={[0.28, 16, 12, 0, Math.PI * 2, 0, Math.PI * 0.55]} />
        <meshStandardMaterial color={t.color("--shop-hair-a")} roughness={0.9} />
      </mesh>
      {[-0.1, 0.1].map((x) => (
        <group key={x} position={[x, 2.12, 0.25]}>
          <mesh>
            <sphereGeometry args={[0.046, 10, 8]} />
            <meshStandardMaterial color={white} roughness={0.4} />
          </mesh>
          <mesh position={[0, 0, 0.036]}>
            <sphereGeometry args={[0.02, 8, 6]} />
            <meshStandardMaterial color={iris} roughness={0.3} />
          </mesh>
          <mesh position={[0.007, 0.011, 0.05]}>
            <sphereGeometry args={[0.006, 6, 4]} />
            <meshBasicMaterial color={white} />
          </mesh>
        </group>
      ))}
      <mesh position={[0, 2.01, 0.265]}>
        <boxGeometry args={[0.1, 0.012, 0.006]} />
        <meshStandardMaterial color={t.color("--shop-skin-c")} roughness={0.8} />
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
  const slots = [0.42, 0.54, 0.66, 0.78, 0.9];
  // fov 42°、z=0.95（距机位 3.55）、1440:900 下该深度的半视宽。
  const halfWidth = Math.tan((42 * Math.PI) / 360) * 3.55 * 1.6;
  return (
    <group>
      {exhibits.map((exhibit, i) => (
        <group key={exhibit.id} position={[(2 * slots[i] - 1) * halfWidth, 1.19, 0.95]}>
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

/** 固定机位：只有视差与聚焦推近，约 600ms 到位；减弱动效时完全静止。 */
function CameraRig({ focused, reduced }: { focused: boolean; reduced: boolean }) {
  const { camera, invalidate, gl } = useThree();
  const pointer = useRef({ x: 0, y: 0 });
  const progress = useRef(0);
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
    invalidate();
  }, [focused, invalidate]);

  useFrame((_, delta) => {
    const target = focused && !reduced ? 1 : 0;
    progress.current += (target - progress.current) * (1 - Math.exp(-delta / 0.18));
    const px = reduced ? 0 : pointer.current.x * 0.16;
    const py = reduced ? 0 : pointer.current.y * 0.09;
    goal.set(px, 1.6 - py, 4.5 - progress.current * 0.6);
    camera.position.lerp(goal, 1 - Math.exp(-delta * 7));
    camera.lookAt(0, 1.3, -2.2);
    if (camera.position.distanceToSquared(goal) > 1e-6 || Math.abs(target - progress.current) > 1e-3) {
      invalidate();
    }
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

  useEffect(() => {
    const probe = document.createElement("canvas");
    setWebglOk(!!(probe.getContext("webgl2") || probe.getContext("webgl")));
    const query = window.matchMedia("(prefers-reduced-motion: reduce)");
    const sync = () => setReduced(query.matches);
    sync();
    query.addEventListener("change", sync);
    return () => query.removeEventListener("change", sync);
  }, []);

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
      <ShopSkeleton ready={ready} />
      {webglOk && (
        <div
          role="img"
          aria-label="店铺场景：柜台上陈列五件展品，柜台后站着店员，墙上有技能板与三个导航物件"
        >
          <Canvas
            dpr={[1, 1.5]}
            shadows={false}
            frameloop="demand"
            gl={{ antialias: true, powerPreference: "high-performance" }}
            camera={{ position: [0, 1.6, 4.5], fov: 42, near: 0.1, far: 100 }}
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
            <Clerk t={tokens} />
            <NavObjects t={tokens} />
            <Placards t={tokens} textures={textures} />
            <CameraRig focused={focused} reduced={reduced} />
            <Invalidator tokens={tokens} />
          </Canvas>
        </div>
      )}
    </>
  );
}
