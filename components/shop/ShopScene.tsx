/* 3D 店铺首屏 · 客户端挂载边界（ticket 08 / docs/shop-design.md §8.4）
 * ---------------------------------------------------------------
 * `dynamic(..., { ssr: false })` 只能出现在 'use client' 模块；服务端页面
 * app/page.tsx 只静态引入 ShopStage。这样 3D chunk 仅挂在 `/`，且不进 SSR。
 * ErrorBoundary 兜住 three.js 运行时错误：失败时渲染空，DOM 首屏原样可见。 */
"use client";

import dynamic from "next/dynamic";
import { Component, type ReactNode } from "react";
import ShopSkeleton from "./ShopSkeleton";

const Scene = dynamic(() => import("./Scene"), {
  ssr: false,
  loading: () => <ShopSkeleton />,
});

class SceneBoundary extends Component<{ children: ReactNode }, { failed: boolean }> {
  state = { failed: false };

  static getDerivedStateFromError() {
    return { failed: true };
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
  return (
    <SceneBoundary>
      <Scene onReady={onReady} focused={focused} />
    </SceneBoundary>
  );
}
