/* 3D 店铺首屏 · 加载骨架（ticket 08 / 决策 #44）
 * ---------------------------------------------------------------
 * 3D chunk 还在下载、或 WebGL 尚未真正就绪时，用语义 token（--skeleton）
 * 画一个灰阶店铺轮廓：柜台、店员占位、五件展品位。它只是占位，不承载任何
 * 信息；真实内容与可达入口始终保留在 DOM 首屏与 sr-only 清单里。
 * 3D 就绪后只淡出（data-ready），节点不移除。 */
export default function ShopSkeleton({ ready = false }: { ready?: boolean }) {
  return (
    <div
      className="shop-3d-skeleton"
      data-shop-skeleton="true"
      data-ready={ready ? "true" : undefined}
      aria-hidden="true"
    >
      <div className="shop-3d-skeleton__clerk" />
      <div className="shop-3d-skeleton__counter" />
      <div className="shop-3d-skeleton__exhibits">
        {Array.from({ length: 5 }, (_, i) => (
          <i key={i} />
        ))}
      </div>
    </div>
  );
}
