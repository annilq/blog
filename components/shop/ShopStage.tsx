/* 店铺首屏 · DOM 场景（ticket 02）
 * ---------------------------------------------------------------
 * 关掉 WebGL 也能完整逛的首屏：整宽 100dvh 固定机位，房间 / 实木柜台 /
 * 技能板横带 / 三个导航物件 / 柜台独立胸牌 / 五件带黄铜支架的展品。
 *
 * 舞台整体 aria-hidden，真实可达入口由 app/page.tsx 的 sr-only 清单提供
 * （工单 05 会再补下方可见 DOM 区）。舞台内的链接与按钮 tabIndex=-1，
 * 避免键盘用户 Tab 进入看不见、读不到的重复控件。
 *
 * 展品面板由本组件持有状态，但通过 createPortal 挂到 body 之外，
 * 因此不被舞台的 aria-hidden 吞掉；ticket 10 的 3D 命中复用同一个面板。 */
"use client";

import Link from "next/link";
import { useCallback, useEffect, useState } from "react";
import { exhibits, type Exhibit } from "@/lib/shop/exhibits";
import { shopNav } from "@/lib/shop/navigation";
import { exhibitSlotPercent, SKILLBOARD_TITLE, SKILL_CHIPS } from "@/lib/shop/scene";
import { SITE_NAME } from "@/lib/site";
import Clerk from "./Clerk";
import ExhibitModal, { SHOP_OPEN_EXHIBIT_EVENT } from "./ExhibitModal";
import RoomBackdrop from "./RoomBackdrop";
import ShopScene from "./ShopScene";
import "../../app/shop-3d.css";

type ActiveExhibit = { exhibit: Exhibit; origin: HTMLElement | null };

export default function ShopStage() {
  const [active, setActive] = useState<ActiveExhibit | null>(null);
  // WebGL 真正 onCreated 才置位：在此之前 DOM 视觉必须原样可见（降级纪律）。
  const [sceneReady, setSceneReady] = useState(false);

  const openFor = useCallback((id: string, origin: HTMLElement | null) => {
    const exhibit = exhibits.find((item) => item.id === id);
    if (exhibit) setActive({ exhibit, origin });
  }, []);

  const close = useCallback(() => setActive(null), []);

  useEffect(() => {
    // 统一开放入口：舞台纸牌、sr-only 真实按钮、ticket 10 的 3D 命中都汇到 openFor。
    function onShopEvent(e: Event) {
      const detail = (e as CustomEvent<{ id: string; origin?: HTMLElement | null }>).detail;
      if (detail?.id) openFor(detail.id, detail.origin ?? null);
    }
    function onDocClick(e: MouseEvent) {
      const target = e.target as HTMLElement | null;
      const trigger = target?.closest?.("[data-open-exhibit]") as HTMLElement | null;
      const id = trigger?.getAttribute("data-open-exhibit");
      if (id) openFor(id, trigger);
    }
    window.addEventListener(SHOP_OPEN_EXHIBIT_EVENT, onShopEvent);
    document.addEventListener("click", onDocClick);

    // 深链：?exhibit=<id> 让 headless harness 的 --dump-dom 能取到同一组件的打开态，
    // 也是 3D 工单之外的一个稳定入口；不影响默认首屏。
    // 稳定契约（harness seam / spec 的单一测试接缝决定）：query key `exhibit` 与
    // id 取值是回归断言的固定入口，只在这里读一次并汇入 openFor；它不是给
    // 访客的新功能，因此不随 UI 重构改名，也不搬到 dev-only 模块里。
    const deepId = new URLSearchParams(window.location.search).get("exhibit");
    if (deepId) openFor(deepId, null);

    return () => {
      window.removeEventListener(SHOP_OPEN_EXHIBIT_EVENT, onShopEvent);
      document.removeEventListener("click", onDocClick);
    };
  }, [openFor]);

  return (
    <>
      <div
        className={`shop-stage${active ? " shop-stage--paused" : ""}${sceneReady ? " shop-stage--3d-ready" : ""}`}
        data-shop-stage="true"
        data-scene-paused={active ? "true" : undefined}
        data-shop-3d-ready={sceneReady ? "true" : undefined}
        aria-hidden="true"
      >
        {/* DOM 首屏整块保留：3D 就绪只淡出视觉（CSS opacity），节点从不卸载。 */}
        <div className="shop-stage__dom">
          <RoomBackdrop />
        <div className="shop-grain" />
        <div className="shop-light-layer" />

        <div className="signboard">{SITE_NAME}</div>

        {/* 技能板：后墙上沿的软木板横带，只作能力汇总，不标价、不是展品 */}
        <div className="skillboard" data-skillboard="true">
          <div className="skillboard__head">
            <h3>{SKILLBOARD_TITLE}</h3>
          </div>
          <div className="shop-chips">
            {SKILL_CHIPS.map((chip) => (
              <span className="shop-chip" key={chip}>
                {chip}
              </span>
            ))}
          </div>
        </div>

        {/* 导航物件：书架 → 文章 */}
        <Link
          href={shopNav("shelf").href}
          className="nav-obj shelf"
          data-nav-object="shelf"
          tabIndex={-1}
        >
          {[6, 5, 6].map((count, row) => (
            <div className="shelf__row" key={row}>
              {Array.from({ length: count }, (_, i) => (
                <i key={i} />
              ))}
            </div>
          ))}
          <span className="nav-obj__label">{shopNav("shelf").label}</span>
        </Link>

        {/* 导航物件：便签墙 → 碎碎念 */}
        <Link
          href={shopNav("notes").href}
          className="nav-obj notes"
          data-nav-object="notes"
          tabIndex={-1}
        >
          {Array.from({ length: 6 }, (_, i) => (
            <i key={i} />
          ))}
          <span className="nav-obj__label">{shopNav("notes").label}</span>
        </Link>

        {/* 导航物件：书堆 → 书籍 */}
        <Link
          href={shopNav("books").href}
          className="nav-obj books"
          data-nav-object="books"
          tabIndex={-1}
        >
          {Array.from({ length: 5 }, (_, i) => (
            <i key={i} />
          ))}
          <span className="nav-obj__label">{shopNav("books").label}</span>
        </Link>

        <Clerk />

        {/* 柜台：显式高度，台面倒角 + 柜门立面；墙地交线藏在它后面 */}
        <div className="counter" data-counter="true">
          <div className="counter__top" />
          <div className="counter__face" />
        </div>

        {/* 五件展品：纸牌 + 黄铜支架 + 接触阴影；编号/名称/描述严格分行 */}
        {exhibits.map((exhibit, index) => (
          <button
            type="button"
            className="exhibit"
            key={exhibit.id}
            data-exhibit-id={exhibit.id}
            tabIndex={-1}
            style={{ left: exhibitSlotPercent(index) }}
            onClick={(e) => openFor(exhibit.id, e.currentTarget)}
          >
            <span className="exhibit__shadow" />
            <span className="exhibit__card">
              <span className="exhibit__num">{String(index + 1).padStart(2, "0")}</span>
              <span className="exhibit__name">{exhibit.name}</span>
              <span className="exhibit__tag">{exhibit.tagline}</span>
            </span>
            <span className="exhibit__stand" />
            {typeof exhibit.starCount === "number" && (
              <span className="exhibit__star">{`★ ${exhibit.starCount}`}</span>
            )}
          </button>
        ))}

        {/* 胸牌：柜台左前方的独立立牌 → /profile，绝不挂在店员身上 */}
        <Link
          href={shopNav("badge").href}
          className="badge"
          data-nav-object="badge"
          tabIndex={-1}
        >
          <span className="badge__shadow" />
          <span className="badge__card">
            <span className="badge__dot" />
            <span className="badge__t">{shopNav("badge").shortLabel}</span>
          </span>
        </Link>

          <div className="fade-bottom" />
        </div>

        {/* 3D 覆盖层：pointer-events:none，点击穿透到上面保留的 DOM 控件。
            加载骨架与骨架淡出由 Scene 自己持有；WebGL 失败时这里为空。 */}
        <div className="shop-3d-layer" data-shop-3d-layer="true">
          <ShopScene onReady={() => setSceneReady(true)} focused={active !== null} />
        </div>
      </div>

      {/* 面板挂在 body 上，不受舞台 aria-hidden / filter 影响 */}
      <ExhibitModal
        exhibit={active?.exhibit ?? null}
        index={active ? exhibits.indexOf(active.exhibit) + 1 : 1}
        total={exhibits.length}
        returnFocusTo={active?.origin ?? null}
        onClose={close}
      />
    </>
  );
}
