"use client";

import { usePathname } from "next/navigation";
import SiteHeader from "./SiteHeader";

export default function GlobalHeader() {
  const pathname = usePathname();

  // 首页自带 pf-topbar，这里不再渲染第二排导航。
  if (pathname === "/") {
    return null;
  }

  return <SiteHeader />;
}
