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

        {/* 后发 */}
        <path
          d="M96 128 C92 58 120 26 160 26 C200 26 228 58 224 128 L222 176 C214 196 198 206 160 206 C122 206 106 196 98 176 Z"
          fill="url(#shop-clerk-hair)"
        />
        {/* 颈 */}
        <path d="M140 176 h40 v46 c0 12 -40 12 -40 0 z" fill="url(#shop-clerk-skin)" />
        <path d="M140 176 h40 v16 c-10 8 -30 8 -40 0 z" fill="#000" opacity=".10" />

        {/* 衬衫 */}
        <path
          d="M160 204 C116 204 84 214 68 238 C54 260 48 320 46 460 H274 C272 320 266 260 252 238 C236 214 204 204 160 204 Z"
          fill="url(#shop-clerk-shirt)"
        />
        {/* 围裙与褶 */}
        <path d="M126 226 C136 240 184 240 194 226 L206 460 H114 Z" fill="url(#shop-clerk-apron)" />
        <path d="M146 252 q-8 104 -6 208" stroke="#000" strokeOpacity=".07" fill="none" strokeWidth="2" />
        <path d="M174 252 q8 104 6 208" stroke="#000" strokeOpacity=".07" fill="none" strokeWidth="2" />
        {/* 领 */}
        <path d="M132 206 L160 232 L188 206 L176 200 L160 216 L144 200 Z" fill="#f7f2e8" />
        <path d="M160 216 L160 232" stroke="#000" strokeOpacity=".10" />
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

        {/* 头 */}
        <ellipse cx="160" cy="112" rx="61" ry="70" fill="url(#shop-clerk-skin)" />
        <ellipse cx="100" cy="118" rx="9" ry="14" fill="url(#shop-clerk-skin)" />
        <ellipse cx="220" cy="118" rx="9" ry="14" fill="url(#shop-clerk-skin)" />
        {/* 腮红 */}
        <ellipse cx="126" cy="136" rx="15" ry="8" fill="#d98a72" opacity=".16" />
        <ellipse cx="194" cy="136" rx="15" ry="8" fill="#d98a72" opacity=".16" />
        {/* 眉 */}
        <path
          d="M126 92 q12 -7 24 -1"
          stroke="rgb(var(--shop-hair-b))"
          strokeWidth="2.4"
          strokeLinecap="round"
          fill="none"
          opacity=".82"
        />
        <path
          d="M170 91 q12 -6 24 1"
          stroke="rgb(var(--shop-hair-b))"
          strokeWidth="2.4"
          strokeLinecap="round"
          fill="none"
          opacity=".82"
        />
        {/* 眼：眼白 + 虹膜 + 高光 + 上睑 */}
        <ellipse cx="138" cy="106" rx="7" ry="5" fill="#fff" opacity=".92" />
        <circle cx="138" cy="106" r="4.2" fill="#3a2c24" />
        <circle cx="139.4" cy="104.6" r="1.3" fill="#fff" />
        <path d="M130 104 q8 -7 16 0" stroke="#3a2c24" strokeWidth="2" fill="none" strokeLinecap="round" />
        <ellipse cx="182" cy="106" rx="7" ry="5" fill="#fff" opacity=".92" />
        <circle cx="182" cy="106" r="4.2" fill="#3a2c24" />
        <circle cx="183.4" cy="104.6" r="1.3" fill="#fff" />
        <path d="M174 104 q8 -7 16 0" stroke="#3a2c24" strokeWidth="2" fill="none" strokeLinecap="round" />
        {/* 鼻 / 嘴 */}
        <path
          d="M160 112 q-3 10 2 13"
          stroke="#a9765a"
          strokeOpacity=".55"
          strokeWidth="1.6"
          fill="none"
          strokeLinecap="round"
        />
        <path d="M149 142 q11 8 22 0" stroke="#9b5b4a" strokeWidth="2.2" fill="none" strokeLinecap="round" />
        {/* 前发：侧分 + 发丝高光 */}
        <path
          d="M99 106 C94 54 122 28 160 28 C198 28 226 54 221 106 C216 82 206 70 194 64 C182 82 148 92 116 84 C108 92 103 100 99 106 Z"
          fill="url(#shop-clerk-hair)"
        />
        <path d="M118 58 q34 -22 70 -6" stroke="#fff" strokeOpacity=".16" strokeWidth="3" fill="none" strokeLinecap="round" />
        <path d="M132 48 q26 -12 48 -4" stroke="#fff" strokeOpacity=".10" strokeWidth="2" fill="none" strokeLinecap="round" />
      </svg>
    </div>
  );
}
