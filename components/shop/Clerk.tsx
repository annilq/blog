/* 店铺首屏 · 店员静态剪影（ticket 02）
 * 移植自已确认的 01-首屏构图.html：手绘 SVG、上半身、偏左、下缘藏在柜台后。
 * 店员不承载任何导航或联系动作（GLOSSARY）；手势/表情由工单 09 接管，
 * 这里只固定剪影位置与材质，渐变 id 加前缀避免撞名。
 *
 * ticket 07：进入视口时招手一次。只挂一次性 class / 标记，动画本体在
 * app/shop-mobile.css；减弱动效时完全不改 DOM，保持静态。 */
"use client";

import { useEffect, useRef } from "react";

export default function Clerk() {
  const rootRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    const el = rootRef.current;
    if (!el) return;
    if (window.matchMedia?.("(prefers-reduced-motion: reduce)").matches) return;

    let waved = false;
    let observer: IntersectionObserver | undefined;
    const waveOnce = () => {
      if (waved) return;
      waved = true;
      el.classList.add("clerk--wave");
      el.setAttribute("data-clerk-wave", "done");
      observer?.disconnect();
    };

    // 没有 IntersectionObserver 的环境直接招手，不让触屏用户漏掉问候。
    if (typeof IntersectionObserver === "undefined") {
      waveOnce();
      return;
    }
    observer = new IntersectionObserver(
      (entries) => {
        if (entries.some((entry) => entry.isIntersecting)) waveOnce();
      },
      { threshold: 0.2 }
    );
    observer.observe(el);
    return () => observer?.disconnect();
  }, []);

  return (
    <div className="clerk" data-clerk="true" aria-hidden="true" ref={rootRef}>
      <svg viewBox="0 0 320 460" focusable="false">
        <defs>
          <linearGradient id="shop-clerk-skin" x1=".2" y1="0" x2=".85" y2="1">
            <stop offset="0" stopColor="rgb(var(--shop-skin-a))" />
            <stop offset=".55" stopColor="rgb(var(--shop-skin-b))" />
            <stop offset="1" stopColor="rgb(var(--shop-skin-c))" />
          </linearGradient>
          <linearGradient id="shop-clerk-hair" x1="0" y1="0" x2="1" y2="1">
            <stop offset="0" stopColor="rgb(var(--shop-hair-a))" />
            <stop offset="1" stopColor="rgb(var(--shop-hair-b))" />
          </linearGradient>
          <linearGradient id="shop-clerk-shirt" x1="0" y1="0" x2="1" y2=".7">
            <stop offset="0" stopColor="rgb(var(--shop-garment-a))" />
            <stop offset=".5" stopColor="rgb(var(--shop-garment-b))" />
            <stop offset="1" stopColor="rgb(var(--shop-garment-c))" />
          </linearGradient>
          <linearGradient id="shop-clerk-apron" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0" stopColor="#f5efe4" />
            <stop offset="1" stopColor="#ddd2bd" />
          </linearGradient>
        </defs>

        {/* 接触阴影 */}
        <ellipse cx="160" cy="452" rx="118" ry="14" fill="#000" opacity=".09" />

        {/* 后发：短发底色 */}
        <path
          d="M100 104 C94 48 124 20 160 20 C198 20 228 48 222 104 L218 124 C210 108 196 98 160 98 C124 98 110 108 102 124 Z"
          fill="url(#shop-clerk-hair)"
        />
        {/* 颈：比原稿更宽，配合方下颌 */}
        <path d="M138 158 h44 v52 c0 12 -44 12 -44 0 z" fill="url(#shop-clerk-skin)" />
        <path d="M138 158 h44 v18 c-12 8 -32 8 -44 0 z" fill="#000" opacity=".12" />

        {/* 衬衫：肩线略宽 */}
        <path
          d="M160 205 C112 205 78 216 60 240 C46 262 40 330 38 460 H282 C280 330 274 262 260 240 C242 216 208 205 160 205 Z"
          fill="url(#shop-clerk-shirt)"
        />
        {/* 围裙与褶 */}
        <path d="M124 228 C136 242 184 242 196 228 L208 460 H112 Z" fill="url(#shop-clerk-apron)" />
        <path d="M146 252 q-8 104 -6 208" stroke="#000" strokeOpacity=".08" fill="none" strokeWidth="2" />
        <path d="M174 252 q8 104 6 208" stroke="#000" strokeOpacity=".08" fill="none" strokeWidth="2" />
        {/* 领 */}
        <path d="M128 207 L160 236 L192 207 L178 201 L160 218 L142 201 Z" fill="#f7f2e8" />
        <path d="M160 218 L160 236" stroke="#000" strokeOpacity=".12" />
        {/* 袖与手：左臂单独成组，工单 07 的入场招手只旋转这一组 */}
        <g className="clerk__arm" data-clerk-arm="left">
          <path
            d="M72 236 C56 250 48 300 46 372 L64 376 C70 310 78 268 90 250 Z"
            fill="url(#shop-clerk-shirt)"
          />
          <ellipse cx="56" cy="378" rx="15" ry="10" fill="url(#shop-clerk-skin)" />
        </g>
        <path
          d="M248 236 C264 250 272 300 274 372 L256 376 C250 310 242 268 230 250 Z"
          fill="url(#shop-clerk-shirt)"
        />
        <ellipse cx="264" cy="378" rx="15" ry="10" fill="url(#shop-clerk-skin)" />

        {/* 头：上方圆、下颌收成有棱角的方腮 */}
        <path
          d="M104 92 C104 50 126 28 160 28 C194 28 216 50 216 92 L212 128 L198 154 L176 164 L144 164 L122 154 L108 128 Z"
          fill="url(#shop-clerk-skin)"
        />
        <ellipse cx="102" cy="120" rx="10" ry="15" fill="url(#shop-clerk-skin)" />
        <ellipse cx="218" cy="120" rx="10" ry="15" fill="url(#shop-clerk-skin)" />
        {/* 下颌青色胡茬与唇上阴影：很淡，只用来读成成年男性 */}
        <path
          d="M109 126 L122 154 L144 164 L176 164 L198 154 L211 126 C204 146 184 156 160 156 C136 156 116 146 109 126 Z"
          fill="url(#shop-clerk-hair)"
          opacity=".2"
        />
        <path d="M148 139 q12 -4 24 0" stroke="url(#shop-clerk-hair)" strokeWidth="3" opacity=".16" fill="none" strokeLinecap="round" />
        {/* 眉：粗而平直 */}
        <path d="M124 90 q14 -5 28 0" stroke="rgb(var(--shop-hair-b))" strokeWidth="4.2" strokeLinecap="round" fill="none" opacity=".88" />
        <path d="M168 90 q14 -5 28 0" stroke="rgb(var(--shop-hair-b))" strokeWidth="4.2" strokeLinecap="round" fill="none" opacity=".88" />
        {/* 眼：略小，保留高光但不做圆润大眼 */}
        <ellipse cx="138" cy="107" rx="6" ry="4.4" fill="#fff" opacity=".9" />
        <circle cx="138" cy="107" r="3.8" fill="#3a2c24" />
        <circle cx="139.2" cy="105.8" r="1" fill="#fff" />
        <path d="M131 105 q7 -6 14 0" stroke="#3a2c24" strokeWidth="2.2" fill="none" strokeLinecap="round" />
        <ellipse cx="182" cy="107" rx="6" ry="4.4" fill="#fff" opacity=".9" />
        <circle cx="182" cy="107" r="3.8" fill="#3a2c24" />
        <circle cx="183.2" cy="105.8" r="1" fill="#fff" />
        <path d="M175 105 q7 -6 14 0" stroke="#3a2c24" strokeWidth="2.2" fill="none" strokeLinecap="round" />
        {/* 鼻梁更直、嘴更宽平 */}
        <path d="M160 112 L156 130 q4 5 10 0" stroke="#a9765a" strokeOpacity=".6" strokeWidth="2" fill="none" strokeLinecap="round" />
        <path d="M146 143 q14 7 28 0" stroke="#9b5b4a" strokeWidth="2.4" fill="none" strokeLinecap="round" />
        {/* 前发：短碎发 + 清晰发际线，不用侧分长刘海 */}
        <path
          d="M100 96 C96 46 124 22 160 22 C198 22 226 48 222 96 C212 76 200 64 186 60 C168 54 142 58 126 68 C114 76 106 86 100 96 Z"
          fill="url(#shop-clerk-hair)"
        />
        {/* 鬓角 */}
        <path d="M104 96 q-4 16 2 28 l7 -4 q-4 -12 -2 -24 Z" fill="url(#shop-clerk-hair)" />
        <path d="M216 96 q4 16 -2 28 l-7 -4 q4 -12 2 -24 Z" fill="url(#shop-clerk-hair)" />
        {/* 发丝纹理：短促几笔，不做柔顺长高光 */}
        <path d="M124 50 l16 -12" stroke="#fff" strokeOpacity=".12" strokeWidth="2.5" fill="none" strokeLinecap="round" />
        <path d="M150 42 l18 -10" stroke="#fff" strokeOpacity=".1" strokeWidth="2.5" fill="none" strokeLinecap="round" />
        <path d="M180 46 l16 -8" stroke="#fff" strokeOpacity=".1" strokeWidth="2.5" fill="none" strokeLinecap="round" />
      </svg>
    </div>
  );
}
