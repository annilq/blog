"use client";

import Link from "next/link";
import useWindowScroll from "react-use/lib/useWindowScroll";
import GitHubLink from "@/components/GitHubLink";
import ThemeToggle from "@/components/ThemeToggle";
import SignIn from "@/components/SignIn";
import { SITE_NAME } from "@/lib/site";
import { cn } from "@/utils/utils";

// 正文测量宽度是全站唯一的：header、内容、骨架屏都从这里取，改一处全站对齐。
export const containerClass = "container max-w-content";

// 全局站点头部：只保留登录与工具，站点导航统一放在页脚，避免两处重复菜单。
export default function SiteHeader() {
  const { y: offsetTop } = useWindowScroll();

  return (
    <header
      className={cn(
        "sticky top-0 z-30 mx-auto flex w-full flex-row items-center justify-between gap-4 px-4 py-3 bg-background/80 backdrop-blur-lg",
        containerClass,
        offsetTop > 0 && "shadow-md",
      )}
    >
      <Link href="/" className="font-semibold text-title-3 text-foreground">
        {SITE_NAME}
      </Link>
      <div className="flex flex-row items-center gap-2">
        <GitHubLink />
        <ThemeToggle />
        <SignIn />
      </div>
    </header>
  );
}
