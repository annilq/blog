/* 店铺首屏 · DOM 场景（ticket 02）
 * ---------------------------------------------------------------
 * 关掉 WebGL 也能完整逛的首屏：整宽 100dvh 固定机位，房间 / 实木柜台 /
 * 技能板横带 / 三个导航物件 / 柜台独立胸牌 / 五件带黄铜支架的展品。
 *
 * 舞台整体 aria-hidden，真实可达入口由 app/page.tsx 的 sr-only 清单提供
 * （工单 05 会再补下方可见 DOM 区）。舞台内的链接与按钮 tabIndex=-1，
 * 避免键盘用户 Tab 进入看不见、读不到的重复控件。 */
"use client";

import Link from "next/link";
import { exhibits } from "@/lib/shop/exhibits";
import { SITE_NAME } from "@/lib/site";
import Clerk from "./Clerk";
import RoomBackdrop from "./RoomBackdrop";

const chips = [
  "React",
  "React Native",
  "TypeScript",
  "Node",
  "Flutter",
  "Python",
  "工程化",
  "性能优化",
];

// 展品在台面上自左向右的摆位（与 01-首屏构图.html 一致）。
const exhibitLefts = ["42%", "54%", "66%", "78%", "90%"];

export default function ShopStage() {
  return (
    <div className="shop-stage" data-shop-stage="true" aria-hidden="true">
      <RoomBackdrop />
      <div className="shop-grain" />
      <div className="shop-light-layer" />

      <div className="signboard">{SITE_NAME}</div>

      {/* 技能板：后墙上沿的软木板横带，只作能力汇总，不标价、不是展品 */}
      <div className="skillboard" data-skillboard="true">
        <div className="skillboard__head">
          <h3>技能板 · 不单卖</h3>
        </div>
        <div className="shop-chips">
          {chips.map((chip) => (
            <span className="shop-chip" key={chip}>
              {chip}
            </span>
          ))}
        </div>
      </div>

      {/* 导航物件：书架 → 文章 */}
      <Link
        href="/post"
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
        <span className="nav-obj__label">书架 → 文章</span>
      </Link>

      {/* 导航物件：便签墙 → 碎碎念 */}
      <Link
        href="/thoughts"
        className="nav-obj notes"
        data-nav-object="notes"
        tabIndex={-1}
      >
        {Array.from({ length: 6 }, (_, i) => (
          <i key={i} />
        ))}
        <span className="nav-obj__label">便签墙 → 碎碎念</span>
      </Link>

      {/* 导航物件：书堆 → 书籍 */}
      <Link
        href="/book"
        className="nav-obj books"
        data-nav-object="books"
        tabIndex={-1}
      >
        {Array.from({ length: 5 }, (_, i) => (
          <i key={i} />
        ))}
        <span className="nav-obj__label">书堆 → 书籍</span>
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
          style={{ left: exhibitLefts[index] }}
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
        href="/profile"
        className="badge"
        data-nav-object="badge"
        tabIndex={-1}
      >
        <span className="badge__shadow" />
        <span className="badge__card">
          <span className="badge__dot" />
          <span className="badge__t">关于</span>
        </span>
      </Link>

      <div className="fade-bottom" />
    </div>
  );
}
