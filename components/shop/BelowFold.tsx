/* 首屏下方 DOM 内容区（ticket 05）
 * ---------------------------------------------------------------
 * 紧接 100dvh 整宽舞台之后，立刻回到站点唯一的 44rem 内容宽度（ADR-0002）。
 * 这里把场景里无法被读屏 / 搜索引擎看见的信息复刻成真实 DOM：
 * · lead：h1 + 一行身份介绍
 * · 四个 导航物件 的真实链接（与场景里的书架/便签墙/书堆/胸牌同去向）
 * · 五件 展品 的可读清单，标题与描述是两个 block 元素，分行呈现
 * · 联系条：可接的活 + 面议 + 一个按钮，转发 click 给全局 联系气泡
 *
 * 没有第三宽度、没有表单、没有新的 shop-* token；场景色只以
 * --shop-warm/8% 出现在入口卡片上（ADR-0003 唯一放行），且只在本页。
 */
"use client";

import Link from "next/link";
import { exhibits } from "@/lib/shop/exhibits";
import "./below-fold.css";

const entries = [
  { href: "/post", title: "文章", desc: "Web、RN、工程化" },
  { href: "/thoughts", title: "碎碎念", desc: "还没成文的短句" },
  { href: "/book", title: "书籍", desc: "在读与划线笔记" },
  { href: "/profile", title: "关于", desc: "经历与联系方式" },
] as const;

export default function BelowFold() {
  // 联系面板归全局 ContactBubble 管：这里只转发一次 click，不复制面板、
  // 不新增表单、也不改气泡自身的位置（它始终固定在右下角）。
  const openContact = () => {
    const bubble = document.querySelector<HTMLButtonElement>("[data-contact-bubble]");
    bubble?.click();
  };

  return (
    <section
      className="below-fold"
      id="below-fold"
      data-below-fold="true"
      aria-labelledby="below-fold-lead"
    >
      <div className="below-fold__inner" data-below-fold-container="true">
        <div className="bf-lead">
          <h1 id="below-fold-lead">One Piece</h1>
          <p>刘强 · 前端开发。这里是我做过的项目，以及可以找我做的事。</p>
        </div>

        {/* 四个 导航物件 的 DOM 复刻：场景里的道具在这里是普通链接。 */}
        <nav className="bf-entries" aria-label="站内导览">
          {entries.map((entry) => (
            <Link
              key={entry.href}
              href={entry.href}
              className="bf-entry"
              data-below-entry="true"
            >
              <span className="bf-entry__t">{entry.title}</span>
              <span className="bf-entry__d">{entry.desc}</span>
            </Link>
          ))}
        </nav>

        {/* 五件 展品：数据来源与舞台相同，标题/描述分行；data-open-exhibit
            交给工单 03 的 展品面板接管，这里只负责让它可读可达。 */}
        <div className="bf-ex-list">
          <h2 className="bf-sec-h">柜台上的五件展品</h2>
          <ul className="bf-ex-list__items">
            {exhibits.map((exhibit, index) => (
              <li key={exhibit.id}>
                <button
                  type="button"
                  className="bf-ex-item"
                  data-below-exhibit={exhibit.id}
                  data-open-exhibit={exhibit.id}
                >
                  <span className="bf-ex-item__n">
                    {String(index + 1).padStart(2, "0")}
                  </span>
                  <span className="bf-ex-item__main">
                    <span className="bf-ex-item__nm">{exhibit.name}</span>
                    <span className="bf-ex-item__tl">{exhibit.tagline}</span>
                  </span>
                  <span className="bf-ex-item__go" aria-hidden="true">
                    查看 →
                  </span>
                </button>
              </li>
            ))}
          </ul>
        </div>

        <div className="bf-foot-contact">
          <div className="bf-foot-contact__txt">
            <strong>在找远程全职 / 兼职 / 按项目合作</strong>
            <span>价格面议 · 直接联系最快</span>
          </div>
          <button
            type="button"
            className="bf-contact-btn"
            data-open-contact="true"
            onClick={openContact}
          >
            联系我
          </button>
        </div>
      </div>
    </section>
  );
}
