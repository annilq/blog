"use client";

import React, { useCallback, useEffect, useRef, useState } from "react";
import { usePathname } from "next/navigation";
import copy from "copy-to-clipboard";
import { service } from "@/lib/shop/service";
import "./contact-bubble.css";

/*
 * 全站唯一的联系入口。纯 DOM、position: fixed、不依赖 WebGL；
 * 完全静止——没有弹跳 / 呼吸 / 角标 / 自动展开，点开面板也不改变自身位置。
 * 面板是联系面板（服务包 + 面议 + 邮箱/微信一键复制），不是对话窗，没有表单。
 */
const ContactBubble: React.FC = () => {
  const [open, setOpen] = useState(false);
  const [copied, setCopied] = useState<"email" | "wechat" | null>(null);
  const rootRef = useRef<HTMLDivElement>(null);
  const timerRef = useRef<ReturnType<typeof setTimeout> | null>(null);

  /*
   * 文章详情页的 pre 是 overflow-x:auto，固定在右下角的普通气泡会压住代码块
   * 右缘与横向滚动区（docs/shop-design.md §6.2 的避让要求）。只在 /post/[id]
   * 收成 44px 图标气泡以缩小 footprint；/post 列表与其它路由完全不动。
   * 这是一个静态类切换，没有 transition / animation，气泡仍然完全静止。
   */
  const pathname = usePathname();
  const onArticle = /^\/post\/[^/]+/.test(pathname ?? "");

  useEffect(() => {
    if (!open) return;

    const onKeyDown = (event: KeyboardEvent) => {
      if (event.key === "Escape") setOpen(false);
    };
    const onMouseDown = (event: MouseEvent) => {
      if (rootRef.current && !rootRef.current.contains(event.target as Node)) {
        setOpen(false);
      }
    };

    document.addEventListener("keydown", onKeyDown);
    document.addEventListener("mousedown", onMouseDown);
    return () => {
      document.removeEventListener("keydown", onKeyDown);
      document.removeEventListener("mousedown", onMouseDown);
    };
  }, [open]);

  useEffect(
    () => () => {
      if (timerRef.current) clearTimeout(timerRef.current);
    },
    [],
  );

  const handleCopy = useCallback((kind: "email" | "wechat", text: string) => {
    copy(text);
    setCopied(kind);
    if (timerRef.current) clearTimeout(timerRef.current);
    timerRef.current = setTimeout(() => setCopied(null), 1500);
  }, []);

  return (
    <div className={`cb-root${onArticle ? " cb-root--article" : ""}`} ref={rootRef}>
      <div
        className="cb-panel"
        id="contact-panel"
        data-contact-panel
        role="dialog"
        aria-label="联系面板"
        hidden={!open}
      >
        <div className="cb-head">
          <span className="cb-icon" aria-hidden="true">
            <svg
              viewBox="0 0 24 24"
              fill="none"
              stroke="currentColor"
              strokeWidth={1.8}
              strokeLinecap="round"
              strokeLinejoin="round"
            >
              <path d="M4 4h16v12H7l-3 3V4z" />
            </svg>
          </span>
          <span className="cb-titlewrap">
            <span className="cb-title">{service.title}</span>
            <span className="cb-sub">刘强 · 前端开发 · 南昌</span>
          </span>
          <button
            className="cb-close"
            type="button"
            aria-label="关闭联系面板"
            onClick={() => setOpen(false)}
          >
            ✕
          </button>
        </div>

        <div className="cb-body">
          <div className="cb-offer">
            <div className="cb-offer-label">服务包 · 目前在找</div>
            <div className="cb-tags">
              {service.availability.map((mode) => (
                <span className="cb-tag" key={mode}>
                  {mode}
                </span>
              ))}
            </div>
            <div className="cb-price">
              价格：<b>{service.priceNote}</b>
            </div>
            <div className="cb-blurb">{service.blurb}</div>
          </div>

          <div className="cb-row">
            <span className="cb-key">邮箱</span>
            <span className="cb-value">{service.email}</span>
            <span className="cb-acts">
              <button
                className="cb-copy"
                type="button"
                data-copy="email"
                aria-label={`复制邮箱 ${service.email}`}
                onClick={() => handleCopy("email", service.email)}
              >
                {copied === "email" ? "已复制" : "复制"}
              </button>
              <a className="cb-mail" href={`mailto:${service.email}`}>
                发邮件
              </a>
            </span>
          </div>

          <div className="cb-row">
            <span className="cb-key">微信</span>
            <span className="cb-value">{service.wechat}</span>
            <span className="cb-acts">
              <button
                className="cb-copy"
                type="button"
                data-copy="wechat"
                aria-label={`复制微信号 ${service.wechat}`}
                onClick={() => handleCopy("wechat", service.wechat)}
              >
                {copied === "wechat" ? "已复制" : "复制"}
              </button>
            </span>
          </div>
        </div>

        <div className="cb-foot">点右下角气泡随时回来。这里没有表单，直接联系最快。</div>
      </div>

      <button
        className="cb-bubble"
        type="button"
        data-contact-bubble
        aria-controls="contact-panel"
        aria-expanded={open}
        aria-label="联系我，打开联系面板"
        onClick={() => setOpen((value) => !value)}
      >
        <svg
          viewBox="0 0 24 24"
          fill="none"
          stroke="currentColor"
          strokeWidth={1.8}
          strokeLinecap="round"
          strokeLinejoin="round"
          aria-hidden="true"
        >
          <path d="M21 11.5a8.38 8.38 0 0 1-.9 3.8 8.5 8.5 0 0 1-7.6 4.7 8.38 8.38 0 0 1-3.8-.9L3 21l1.9-5.7a8.38 8.38 0 0 1-.9-3.8 8.5 8.5 0 0 1 4.7-7.6 8.38 8.38 0 0 1 3.8-.9h.5a8.48 8.48 0 0 1 8 8v.5z" />
        </svg>
        <span className="cb-bubble__label">联系我</span>
      </button>
    </div>
  );
};

export default ContactBubble;
