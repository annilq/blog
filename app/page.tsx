/* 店铺首屏 · 首页（ticket 02）
 * ADR-0001/0002：首屏是整宽 100dvh 的场景，不再有 h1 + 描述的文档结构；
 * DOM 内容区（工单 05）一旦开始就回到 44rem，此处不提前引入第三宽度。
 * 场景本身 aria-hidden，SEO / 读屏补偿用 sr-only 清单给每个场景对象一个真实链接或按钮。 */
import Link from "next/link";
import ShopStage from "@/components/shop/ShopStage";
import BelowFold from "@/components/shop/BelowFold";
import { exhibits } from "@/lib/shop/exhibits";
import "./shop-stage.css";

export default function Home() {
  return (
    <>
      <ShopStage />

      {/* 工单 05：紧接 100dvh 舞台的下方 DOM 区，立刻回到唯一的 44rem 宽度。
          舞台底部的渐隐与此处的 --background 接成同一页。 */}
      <BelowFold />

      {/* 可达性 / SEO 补偿：舞台是纯视觉，这里给出等价的真实控件。
          工单 03 会把 data-open-exhibit 接成展品面板，工单 05 会给一份可见副本。 */}
      <nav className="sr-only" aria-label="店铺场景可达入口" data-shop-a11y="true">
        <h2>店铺场景可达入口</h2>
        <ul>
          <li>
            <Link data-a11y-href="/post" href="/post">
              书架 → 文章
            </Link>
          </li>
          <li>
            <Link data-a11y-href="/thoughts" href="/thoughts">
              便签墙 → 碎碎念
            </Link>
          </li>
          <li>
            <Link data-a11y-href="/book" href="/book">
              书堆 → 书籍
            </Link>
          </li>
          <li>
            <Link data-a11y-href="/profile" href="/profile">
              柜台胸牌 → 关于
            </Link>
          </li>
          {exhibits.map((exhibit, index) => (
            <li key={exhibit.id}>
              <button
                type="button"
                data-open-exhibit={exhibit.id}
                aria-label={`打开展品 ${index + 1} ${exhibit.name} 的详情`}
              >
                展品 {String(index + 1).padStart(2, "0")} {exhibit.name}：{exhibit.tagline}
              </button>
            </li>
          ))}
          <li>
            店员：站在柜台后的角色，只用手势与表情回应，不承载站内导航或联系动作。
          </li>
          <li>技能板：能力汇总，不是展品、不出售、不标价。</li>
        </ul>
      </nav>
    </>
  );
}

export const revalidate = 60;
