/* 作品优先首页（direction A）
 * ---------------------------------------------------------------
 * 页面只有作品集落地页与一份 sr-only 可达清单。旧店铺首屏（ShopStage /
 * BelowFold / RoomBackdrop / Clerk）已整体撤下：舞台里的链接与按钮原本靠
 * 读屏补偿提供等价控件，这里继续用真实 <a href> 与真实 <button> 保留
 * /post /thoughts /book /profile 与五件展品的键盘 / SEO 入口。
 * 点击 sr-only 展品按钮会冒泡到 PortfolioHome 的 document 委托，打开同一个
 * ExhibitModal —— 不渲染第二份面板。 */
import Link from "next/link";
import PortfolioHome from "@/components/portfolio/PortfolioHome";
import { exhibits } from "@/lib/shop/exhibits";
import { SHOP_NAV_DESTINATIONS } from "@/lib/shop/navigation";

export default function Home() {
  return (
    <>
      <PortfolioHome />

      <nav className="sr-only" aria-label="作品集可达入口" data-portfolio-a11y="true">
        <h2>作品集可达入口</h2>
        <ul>
          {SHOP_NAV_DESTINATIONS.map((nav) => (
            <li key={nav.kind}>
              <Link data-a11y-href={nav.href} href={nav.href}>
                {nav.shortLabel}
              </Link>
            </li>
          ))}
          {exhibits.map((exhibit, index) => (
            <li key={exhibit.id}>
              <button
                type="button"
                data-open-exhibit={exhibit.id}
                aria-label={`查看项目 ${index + 1} ${exhibit.name} 的详情`}
              >
                项目 {String(index + 1).padStart(2, "0")} {exhibit.name}：{exhibit.tagline}
              </button>
            </li>
          ))}
        </ul>
      </nav>
    </>
  );
}

export const revalidate = 60;
