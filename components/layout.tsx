"use client";

// 全站唯一内容容器：44rem 测量宽度 + 居中。
// mt-6 是去 header 后的必要呼吸：内容卡此前从 sticky 头部下方开始，现在直接对视口顶，
// 16px 圆角的上半截会被裁掉、看着像方角；留 24px 让圆角完整、页面有进入感。
const baseContainer =
  "mx-auto mt-6 w-full max-w-content px-4 py-4 flex-1 flex flex-col pb-8 reading-surface";

// 仅负责页面内容容器；全站外壳（请联系气泡外的工具与导航）统一收在根 layout 的
// SiteFooter，页面本身不渲染任何头部或导航。
export default function Layout({ children }: { children: React.ReactNode }) {
  return (
    <main className="min-h-[100dvh] flex flex-col">
      <div className={baseContainer}>{children}</div>
    </main>
  );
}
