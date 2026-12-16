/* 展品 Modal · 五段结构（ticket 03）
 * ---------------------------------------------------------------
 * 受控、可复用的展品详情面板：①一句话定位（head 里的标题 + tagline）
 * ②应用场景 ③技术栈分组（前端 / 后端 / 基础设施）④截图横滑 ⑤出口。
 * 五件展品共用同一结构，内容全部来自 lib/shop/exhibits.ts。
 *
 * DOM UI 只用语义 token（ADR-0003），没有表单，术语严格按 GLOSSARY.md（展品 / 服务包）。
 * 打开时由宿主给场景加 data-scene-paused；ticket 10 的 3D 命中可复用
 * 同一个组件与 openExhibitModal() 入口。 */
"use client";

import { useCallback, useEffect, useRef } from "react";
import { createPortal } from "react-dom";
import type { Exhibit } from "@/lib/shop/exhibits";
import "./exhibit-modal.css";

/** 统一开放入口：sr-only 按钮、3D 命中（ticket 10）都向这个事件派发。 */
export const SHOP_OPEN_EXHIBIT_EVENT = "shop:open-exhibit";

export function openExhibitModal(id: string, origin?: HTMLElement | null) {
  if (typeof window === "undefined") return;
  window.dispatchEvent(
    new CustomEvent(SHOP_OPEN_EXHIBIT_EVENT, { detail: { id, origin } })
  );
}

export interface ExhibitModalProps {
  exhibit: Exhibit | null;
  /** 1-based，用于 head 里的 01 / 05 */
  index?: number;
  total?: number;
  onClose: () => void;
  /** 关闭后把焦点还给触发它的展品；不传则还给打开前聚焦的元素 */
  returnFocusTo?: HTMLElement | null;
}

const FOCUSABLE = 'a[href], button:not([disabled]), [tabindex]:not([tabindex="-1"])';
const pad = (n: number) => String(n).padStart(2, "0");

function ExternalLinkIcon() {
  return (
    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      <path d="M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6" />
      <polyline points="15 3 21 3 21 9" />
      <line x1="10" y1="14" x2="21" y2="3" />
    </svg>
  );
}

export default function ExhibitModal({
  exhibit,
  index = 1,
  total = 5,
  onClose,
  returnFocusTo,
}: ExhibitModalProps) {
  const panelRef = useRef<HTMLDivElement>(null);
  const closeRef = useRef<HTMLButtonElement>(null);

  useEffect(() => {
    if (!exhibit) return;
    const previouslyFocused = (document.activeElement as HTMLElement | null) ?? null;
    const prevOverflow = document.body.style.overflow;
    document.body.style.overflow = "hidden";

    // 打开后把焦点交给关闭按钮；键盘用户立刻知道面板是可操作的。
    const raf = requestAnimationFrame(() => closeRef.current?.focus());

    function onKeyDown(e: KeyboardEvent) {
      if (e.key === "Escape") {
        e.preventDefault();
        onClose();
        return;
      }
      if (e.key !== "Tab") return;
      const root = panelRef.current;
      if (!root) return;
      const items = Array.from(root.querySelectorAll<HTMLElement>(FOCUSABLE)).filter(
        (el) => el.getClientRects().length > 0
      );
      if (!items.length) {
        e.preventDefault();
        return;
      }
      const first = items[0];
      const last = items[items.length - 1];
      if (e.shiftKey && document.activeElement === first) {
        e.preventDefault();
        last.focus();
      } else if (!e.shiftKey && document.activeElement === last) {
        e.preventDefault();
        first.focus();
      }
    }

    // 焦点意外落到面板外（比如浏览器地址栏回切）时拉回来。
    function onFocusIn(e: FocusEvent) {
      const root = panelRef.current;
      if (!root) return;
      if (!root.contains(e.target as Node)) {
        const first = root.querySelector<HTMLElement>(FOCUSABLE);
        (first ?? root).focus();
      }
    }

    document.addEventListener("keydown", onKeyDown, true);
    document.addEventListener("focusin", onFocusIn, true);
    return () => {
      // 先摘监听器，再把焦点还回去，否则 focusin 会把焦点又拉进面板。
      document.removeEventListener("keydown", onKeyDown, true);
      document.removeEventListener("focusin", onFocusIn, true);
      cancelAnimationFrame(raf);
      document.body.style.overflow = prevOverflow;
      const target = returnFocusTo ?? previouslyFocused;
      if (target && typeof target.focus === "function") target.focus();
    };
  }, [exhibit, onClose, returnFocusTo]);

  if (!exhibit || typeof document === "undefined") return null;

  const stacks = [
    { label: "前端", items: exhibit.stack.frontend },
    { label: "后端", items: exhibit.stack.backend },
    { label: "基础设施", items: exhibit.stack.infra },
  ];
  // 截图由作者提供；未供稿时给同样的三段占位，保证横滑容器始终存在（spec Out of Scope）。
  const shots = exhibit.screenshots.length
    ? exhibit.screenshots.slice(0, 3)
    : [
        { src: "", alt: "截图 1 · 待补" },
        { src: "", alt: "截图 2 · 待补" },
        { src: "", alt: "截图 3 · 待补" },
      ];

  const demo = exhibit.liveUrl ? (
    <a className="ex-modal__btn ex-modal__btn--primary" data-exit="demo" href={exhibit.liveUrl} target="_blank" rel="noreferrer">
      <ExternalLinkIcon />
      线上 demo
    </a>
  ) : (
    <button type="button" className="ex-modal__btn ex-modal__btn--primary" data-exit="demo" disabled>
      <ExternalLinkIcon />
      线上 demo
    </button>
  );

  const github = exhibit.repoUrl ? (
    <a className="ex-modal__btn" data-exit="github" href={exhibit.repoUrl} target="_blank" rel="noreferrer">GitHub</a>
  ) : (
    <button type="button" className="ex-modal__btn" data-exit="github" disabled>GitHub</button>
  );

  return createPortal(
    <div className="ex-modal" data-exhibit-modal="true">
      <div className="ex-modal__scrim" data-ex-modal-backdrop onClick={onClose} aria-hidden="true" />

      <div
        className="ex-modal__panel"
        data-exhibit-id={exhibit.id}
        role="dialog"
        aria-modal="true"
        aria-labelledby="ex-modal-title"
        ref={panelRef}
      >
        {/* ① 一句话定位：head 内的 idx + 标题 + tagline */}
        <section className="ex-modal__head" data-section="positioning" aria-label="① 一句话定位">
          <div className="ex-modal__idx num">{pad(index)} / {pad(total)}</div>
          <div className="ex-modal__ttl">
            <div className="ex-modal__overline">① 一句话定位</div>
            <h2 className="ex-modal__title" id="ex-modal-title">{exhibit.name}</h2>
            <p className="ex-modal__tagline">{exhibit.tagline}</p>
          </div>
          <button
            type="button"
            className="ex-modal__close"
            data-exit="close-head"
            ref={closeRef}
            onClick={onClose}
            aria-label="关闭展品详情"
          >
            ✕
          </button>
        </section>

        <div className="ex-modal__body">
          <section className="ex-modal__sec" data-section="story" aria-label="② 应用场景">
            <h3>② 应用场景</h3>
            <div className="ex-modal__story"><p>{exhibit.story}</p></div>
          </section>

          <section className="ex-modal__sec" data-section="stack" aria-label="③ 技术栈分组">
            <h3>③ 技术栈 · 分组</h3>
            {stacks.map((group) => (
              <div className="ex-modal__group" data-stack-group={group.label} key={group.label}>
                <div className="ex-modal__gt">{group.label}</div>
                <div className="ex-modal__chips">
                  {group.items?.length
                    ? group.items.map((chip) => (
                        <span className="ex-modal__chip" key={chip}>{chip}</span>
                      ))
                    : <span className="ex-modal__chip ex-modal__chip--empty">暂无</span>}
                </div>
              </div>
            ))}
          </section>

          <section className="ex-modal__sec" data-section="shots" aria-label="④ 截图">
            <h3>④ 截图 · 横滑</h3>
            <div className="ex-modal__shots" data-shots-scroll="true">
              {shots.map((shot, i) => (
                <figure className="ex-modal__shot" data-shot={i + 1} key={i}>
                  {shot.src ? (
                    // 截图 URL 由作者提供，可能不在 next/image 的 remotePatterns 白名单内
                    // eslint-disable-next-line @next/next/no-img-element
                    <img src={shot.src} alt={shot.alt} />
                  ) : (
                    <span>{shot.alt}</span>
                  )}
                </figure>
              ))}
            </div>
          </section>

          <section className="ex-modal__sec" data-section="exit" aria-label="⑤ 出口">
            <h3>⑤ 出口</h3>
            <div className="ex-modal__actions">
              {demo}
              {github}
              <button type="button" className="ex-modal__btn" data-exit="close" onClick={onClose}>关闭</button>
            </div>
          </section>
        </div>
      </div>
    </div>,
    document.body
  );
}
