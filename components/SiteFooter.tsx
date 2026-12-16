/* Hallmark · component: SiteFooter · genre: editorial · theme: project tokens preserved (light/breezy) */
import Link from "next/link";
import GitHubLink from "@/components/GitHubLink";
import ThemeToggle from "@/components/ThemeToggle";
import { SITE_NAME } from "@/lib/site";

/*
 * 全站唯一的外壳导航：非首页不渲染任何头部，站名回退到页脚顶部。
 * 品牌字标与首页 .pf-brand 用同一份 --font-serif，字号/字距/字重对齐；
 * 整段文字按仕様依序是 品牌 → 导航 → 版权与工具，是一条垂直的信息流。
 */
const links = [
  { href: "/", title: "主页" },
  { href: "/post", title: "文章" },
  { href: "/thoughts", title: "碎碎念" },
  { href: "/book", title: "书籍" },
  { href: "/profile", title: "关于" },
];

export default function SiteFooter() {
  const year = new Date().getFullYear();
  return (
    <footer className="mt-16 border-t border-rule/10">
      <div className="mx-auto flex max-w-content flex-col gap-4 px-4 pb-10 pt-8">
        {/* 品牌字标：首页顶栏同款衬线字标，作为回首页的入口 */}
        <Link
          href="/"
          className="font-serif text-[1.0625rem] font-semibold tracking-[0.16em] text-foreground hover:text-link"
        >
          {SITE_NAME}
        </Link>

        <nav
          aria-label="页脚导航"
          className="flex flex-wrap gap-x-4 gap-y-2 text-meta text-muted"
        >
          {links.map((l) => (
            <Link
              key={l.href}
              href={l.href}
              className="transition-colors hover:text-foreground"
            >
              {l.title}
            </Link>
          ))}
        </nav>

        <div className="mt-2 flex flex-wrap items-center justify-between gap-x-4 gap-y-3 border-t border-rule/10 pt-4">
          <p className="m-0 text-caption text-muted">
            © {year} {SITE_NAME}
          </p>
          {/* 换主题与 GitHub 源码从头部挪到这里：全站只剩页脚一处外壳工具。 */}
          <span className="flex flex-row items-center gap-1">
            <GitHubLink />
            <ThemeToggle />
          </span>
        </div>
      </div>
    </footer>
  );
}
