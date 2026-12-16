/* 作品优先首页（direction A）
 * ---------------------------------------------------------------
 * 这是一个纯 DOM 的作品集落地页：身份 / 可接状态 / 五个真实项目 / 能力 / 联系方式。
 * 店员只作为一张静态装饰立绘出现——不说话、不手势、不承载交互或导航（GLOSSARY.md）。
 * 展品详情复用 components/shop/ExhibitModal.tsx 的同一个五段面板，不另造副本。
 * DOM UI 只用语义 token（ADR-0003）；场景色只出现在精选卡片的 10% 暖色底这一处例外。
 */
"use client";

import { useCallback, useEffect, useState } from "react";
import ExhibitModal, {
  SHOP_OPEN_EXHIBIT_EVENT,
} from "@/components/shop/ExhibitModal";
import { exhibits, type Exhibit } from "@/lib/shop/exhibits";
import { service } from "@/lib/shop/service";
import "@/app/portfolio.css";

type ActiveExhibit = { exhibit: Exhibit; origin: HTMLElement | null };

const pad = (n: number) => String(n).padStart(2, "0");

/** 与 SKILL_CHIPS 同源，按方向分成三组；Next.js / PostgreSQL / Docker 来自五件展品的真实技术栈。 */
const CAPABILITY_GROUPS = [
  { label: "前端", tags: ["React", "TypeScript", "React Native", "Next.js"] },
  { label: "后端与数据", tags: ["Node", "Python", "PostgreSQL"] },
  { label: "工程化", tags: ["性能优化", "Docker", "工程化"] },
] as const;

/**
 * 作者头像（PFP 扁平卡通方向）。
 * 修正旧版两处问题：冷暗色调（灰蓝圆底 + 深蓝衬衫）与「对视」的呆板表情
 * （瞳孔内外不平行 + 下垂眉）。新版：暖橙圆底 + 粗黑描边 + 耳机（开发者意象）、
 * 双色瞳大圆眼且瞳孔平行居中、高光统一左上方、平行上挑眉 + 白牙微笑，
 * 视线一起看向镜头。纯装饰：aria-hidden、无动画、无点击。
 */
function ClerkAvatar() {
  return (
    <svg viewBox="0 0 200 200" aria-hidden="true" focusable="false">
      <circle cx="100" cy="100" r="94" className="pf-avatar__bg" />
      <circle cx="100" cy="100" r="94" fill="none" stroke="#2b2118" strokeWidth="6" />
      {/* 耳机头带：横跨圆顶的粗弧线，外黑内蓝 */}
      <path d="M24 96 A 76 76 0 0 1 176 96" fill="none" stroke="#2b2118" strokeWidth="13" strokeLinecap="round" />
      <path d="M28 96 A 72 72 0 0 1 172 96" fill="none" stroke="#5f9cc0" strokeWidth="6" strokeLinecap="round" />
      {/* 耳罩 */}
      <ellipse cx="30" cy="122" rx="14" ry="24" fill="#2b2118" />
      <ellipse cx="30" cy="122" rx="8" ry="15" fill="#5f9cc0" />
      <ellipse cx="170" cy="122" rx="14" ry="24" fill="#2b2118" />
      <ellipse cx="170" cy="122" rx="8" ry="15" fill="#5f9cc0" />
      {/* 脖子与衣领 */}
      <rect x="88" y="156" width="24" height="26" rx="6" fill="#ffc98a" />
      <path d="M62 200 L70 158 Q100 146 130 158 L138 200 Z" fill="#3f7dab" />
      <path d="M100 152 L88 172 L100 186 L112 172 Z" fill="#ffffff" />
      {/* 头型轮廓 + 肤色 */}
      <path d="M52 116 C52 44 76 26 100 26 C124 26 148 44 148 116 L144 130 Q100 104 56 130 Z" fill="#2b2118" />
      <path d="M56 112 C56 48 78 32 100 32 C122 32 144 48 144 112 C138 86 122 76 100 76 C78 76 62 86 56 112 Z" fill="#e9c39b" />
      {/* 头发（上）：深棕 + 层叠高光 */}
      <path d="M56 106 C58 66 76 38 100 38 C124 38 142 66 144 106 C138 74 122 60 100 60 C78 60 62 74 56 106 Z" fill="#3a2c22" />
      <path d="M58 60 C70 42 86 34 100 34 C114 34 130 42 142 60 C128 50 114 46 100 46 C86 46 72 50 58 60 Z" fill="#5c4632" />
      <path d="M120 40 C132 42 140 50 145 62 C136 52 128 48 120 46 Z" fill="#7a5d43" />
      {/* 耳朵 */}
      <circle cx="46" cy="120" r="10" fill="#e9c39b" />
      <circle cx="154" cy="120" r="10" fill="#e9c39b" />
      {/* 眉毛：平行上挑，显精神 */}
      <path d="M66 88 C74 82 86 82 94 86" stroke="#2b2118" strokeWidth="5" strokeLinecap="round" fill="none" />
      <path d="M106 86 C114 82 126 82 134 88" stroke="#2b2118" strokeWidth="5" strokeLinecap="round" fill="none" />
      {/* 大圆眼：瞳孔平行居中，双层瞳孔 + 双层高光（统一左上） */}
      <circle cx="82" cy="102" r="15" fill="#ffffff" />
      <circle cx="118" cy="102" r="15" fill="#ffffff" />
      <circle cx="82" cy="102" r="10" fill="#2b2118" />
      <circle cx="118" cy="102" r="10" fill="#2b2118" />
      <circle cx="82" cy="102" r="6.4" fill="#5c3b2a" />
      <circle cx="118" cy="102" r="6.4" fill="#5c3b2a" />
      <circle cx="78.4" cy="97.6" r="3.4" fill="#ffffff" />
      <circle cx="114.4" cy="97.6" r="3.4" fill="#ffffff" />
      <circle cx="85" cy="105" r="1.6" fill="#ffffff" opacity=".85" />
      <circle cx="121" cy="105" r="1.6" fill="#ffffff" opacity=".85" />
      {/* 鼻子 */}
      <path d="M100 112 Q104 116 100 119" stroke="#b98a68" strokeWidth="2.6" fill="none" strokeLinecap="round" />
      {/* 微笑 + 白牙 */}
      <path d="M84 126 Q100 140 116 126" stroke="#2b2118" strokeWidth="4.6" strokeLinecap="round" fill="none" />
      <path d="M90 128 Q100 135 110 128" fill="#ffffff" />
      {/* 腮红 */}
      <circle cx="62" cy="118" r="8" fill="#ff9d78" opacity=".5" />
      <circle cx="138" cy="118" r="8" fill="#ff9d78" opacity=".5" />
    </svg>
  );
}

const allStackTags = (exhibit: Exhibit): string[] => [
  ...(exhibit.stack.frontend ?? []),
  ...(exhibit.stack.backend ?? []),
  ...(exhibit.stack.infra ?? []),
];

export default function PortfolioHome() {
  const [active, setActive] = useState<ActiveExhibit | null>(null);

  const openFor = useCallback((id: string, origin: HTMLElement | null) => {
    const exhibit = exhibits.find((item) => item.id === id);
    if (exhibit) setActive({ exhibit, origin });
  }, []);

  const close = useCallback(() => setActive(null), []);

  useEffect(() => {
    // 与旧 ShopStage 相同的统一入口：可见卡片、sr-only 真实按钮、程序化事件都汇到这里。
    function onShopEvent(e: Event) {
      const detail = (
        e as CustomEvent<{ id: string; origin?: HTMLElement | null }>
      ).detail;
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

    // 稳定接缝：?exhibit=<id> 让 headless harness 拿到同一面板的打开态。
    const deepId = new URLSearchParams(window.location.search).get("exhibit");
    if (deepId) openFor(deepId, null);

    return () => {
      window.removeEventListener(SHOP_OPEN_EXHIBIT_EVENT, onShopEvent);
      document.removeEventListener("click", onDocClick);
    };
  }, [openFor]);

  return (
    <>
      <header className="pf-topbar pf-wrap">
        <span className="pf-brand">One Piece</span>
        <div className="pf-topbar__right">
          <span className="pf-status">
            <span className="pf-status__dot" aria-hidden="true" />
            目前可接受合作
          </span>
          <a className="pf-topbar__link" href="#contact">
            联系我 →
          </a>
        </div>
      </header>

      <main className="pf-wrap" data-portfolio-home="true">
        <section className="pf-hero" aria-labelledby="pf-hero-title">
          <div>
            <p className="pf-overline">PORTFOLIO · 前端开发</p>
            <h1 id="pf-hero-title">
              把复杂的前端，<em>做成能用的产品</em>
            </h1>
            <p className="pf-lead">
              我是刘强。做过卡牌交易平台、教育 App、数据可视化与 AI
              客户端。现在找一份能长期投入的远程工作，或者一个目标明确的项目。
            </p>
            <div className="pf-facts">
              <span>
                <b>方向</b> Web / React Native / Node
              </span>
              <span>
                <b>合作</b> 远程全职 · 兼职 · 按项目
              </span>
              <span className="pf-num">
                <b>价格</b> 面议
              </span>
            </div>
            <div className="pf-cta">
              <a className="pf-btn pf-btn--primary" href="#work">
                看我做过什么
              </a>
              <a className="pf-btn" href="#contact">
                直接联系我
              </a>
            </div>
          </div>

          <aside className="pf-avatar" aria-label="作者形象：刘强">
            <ClerkAvatar />
            <div className="pf-avatar__role">刘强</div>
            <div className="pf-avatar__cap">前端开发 · 南昌</div>
          </aside>
        </section>

        <section id="work" className="pf-section" data-portfolio-work="true" aria-labelledby="pf-work-label">
          <h2 id="pf-work-label" className="pf-sec-label">
            精选项目 / SELECTED WORK
          </h2>
          <div className="pf-work-grid">
            {exhibits.map((exhibit, index) => {
              const featured = index === 0;
              return (
                <button
                  type="button"
                  key={exhibit.id}
                  className={`pf-card${featured ? " pf-card--featured" : ""}`}
                  data-portfolio-card="true"
                  data-open-exhibit={exhibit.id}
                  aria-label={`查看项目 ${exhibit.name} 的详情`}
                >
                  <span className="pf-card__n pf-num">
                    {featured ? "01 · 同业务的两套技术栈" : pad(index + 1)}
                  </span>
                  <span className="pf-card__name">{exhibit.name}</span>
                  <span className="pf-card__desc">
                    {featured ? exhibit.story : exhibit.tagline}
                  </span>
                  {typeof exhibit.starCount === "number" && (
                    <span className="pf-card__star pf-num">★ {exhibit.starCount}</span>
                  )}
                  <span className="pf-card__tags">
                    {allStackTags(exhibit).map((tag) => (
                      <span className="pf-tag" key={tag}>
                        {tag}
                      </span>
                    ))}
                  </span>
                </button>
              );
            })}
          </div>
        </section>

        <section className="pf-capabilities" aria-labelledby="pf-cap-label">
          <h2 id="pf-cap-label" className="pf-sec-label">
            能力 / CAPABILITIES
          </h2>
          <div className="pf-cap-grid">
            {CAPABILITY_GROUPS.map((group) => (
              <div className="pf-cap" key={group.label}>
                <h3>{group.label}</h3>
                <div className="pf-card__tags">
                  {group.tags.map((tag) => (
                    <span className="pf-tag" key={tag}>
                      {tag}
                    </span>
                  ))}
                </div>
              </div>
            ))}
          </div>
        </section>

        <section id="contact" className="pf-contact" aria-labelledby="pf-contact-label">
          <div>
            <h2 id="pf-contact-label" className="pf-contact__title">
              在找远程全职 / 兼职 / 按项目合作
            </h2>
            <p className="pf-contact__meta">{`价格面议 · ${service.email}`}</p>
          </div>
          <a className="pf-btn pf-btn--primary" href={`mailto:${service.email}`}>
            发邮件联系
          </a>
        </section>
      </main>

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
