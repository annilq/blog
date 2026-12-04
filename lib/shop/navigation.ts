/* 站内导览 · 四个导航物件的单一事实源
 * ---------------------------------------------------------------
 * sr-only 清单（app/page.tsx）、DOM 舞台（ShopStage）、3D 命中模型（Scene）
 * 和下方内容区（BelowFold）此前各写了一份去向与文案。这里以 {kind, label, href}
 * 为核心记录，四个消费点全部从它派生，保证复制与跳转地址逐字一致：
 *   label      —— 场景物件的完整称呼，如「书架 → 文章」
 *   shortLabel —— 下方内容区卡片标题 / 胸牌立牌上的短称呼，如「文章」「关于」
 *   desc       —— 下方内容区的一行说明
 * 这里不引入场景色，也不生成 CSS 工具类（lib/shop 不在 tailwind 扫描范围内）。
 */

export type ShopNavKind = "shelf" | "notes" | "books" | "badge";

export interface ShopNavDestination {
  kind: ShopNavKind;
  label: string;
  shortLabel: string;
  href: string;
  desc: string;
}

export const SHOP_NAV_DESTINATIONS: readonly ShopNavDestination[] = [
  { kind: "shelf", label: "书架 → 文章", shortLabel: "文章", href: "/post", desc: "Web、RN、工程化" },
  { kind: "notes", label: "便签墙 → 碎碎念", shortLabel: "碎碎念", href: "/thoughts", desc: "还没成文的短句" },
  { kind: "books", label: "书堆 → 书籍", shortLabel: "书籍", href: "/book", desc: "在读与划线笔记" },
  { kind: "badge", label: "柜台胸牌 → 关于", shortLabel: "关于", href: "/profile", desc: "经历与联系方式" },
];

/** 按种类取回唯一一条记录；种类是本模块内的联合类型，必命中。 */
export function shopNav(kind: ShopNavKind): ShopNavDestination {
  return SHOP_NAV_DESTINATIONS.find((item) => item.kind === kind)!;
}
