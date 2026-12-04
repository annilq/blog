/* 店铺首屏 · 五件展品的策展数据（ticket 02）
 * ---------------------------------------------------------------
 * id / 定位 / 关键事实全部来自 docs/shop-design.md:416-422（人工策展），
 * 不抓 GitHub API：24 个仓库里 19 个是空壳，抓回来只会得到噪音。
 * 最终文案由作者本人撰写；这里只固定已知事实与结构，供后续 Modal 工单消费。
 * 词表见 GLOSSARY.md：这是「展品」，不另起称呼。 */

export interface Exhibit {
  id: string;
  /** 纸牌上的名称，直接用策展 id，与 mockup 的命名方式一致 */
  name: string;
  /** 纸牌上的一行定位，必须短到不换行 */
  tagline: string;
  /** 应用场景：解决什么问题（Modal 第 ② 段） */
  story: string;
  stack: {
    frontend?: string[];
    backend?: string[];
    infra?: string[];
  };
  screenshots: { src: string; alt: string }[];
  repoUrl: string;
  liveUrl?: string;
  /** 社区星数：只属于纸牌，不属于 Modal 正文 */
  starCount?: number;
  en?: Partial<Pick<Exhibit, "name" | "tagline" | "story">>;
}

export const exhibits: Exhibit[] = [
  {
    id: "card-market-nextjs",
    name: "card-market-nextjs",
    tagline: "同一业务的第二套栈",
    story:
      "同一业务的第二套技术栈实现，用于对比开发效率与部署方案：Payload CMS 3 + Next.js 16 + PostgreSQL 17，含后台与前台、中/日/英三语、pg_trgm GIN 搜索索引、Docker 单机部署，以及 Sentry / Dozzle / Uptime Kuma 三层监控。",
    stack: {
      frontend: ["Next.js 16", "Payload CMS 3"],
      backend: ["PostgreSQL 17", "pg_trgm"],
      infra: ["Docker", "Sentry", "Dozzle", "Uptime Kuma"],
    },
    screenshots: [],
    repoUrl: "https://github.com/annilq/card-market-nextjs",
    liveUrl: "https://card-market-nextjs.vercel.app",
  },
  {
    id: "card-market",
    name: "card-market",
    tagline: "TanStack + Directus",
    story:
      "同一业务的原始实现：TanStack Start + Directus 11，约 24 万行 TypeScript；README 里有完整的数据模型说明。",
    stack: {
      frontend: ["TanStack Start"],
      backend: ["Directus 11"],
    },
    screenshots: [],
    repoUrl: "https://github.com/annilq/card-market",
  },
  {
    id: "openedu",
    name: "openedu",
    tagline: "Flutter + FastAPI",
    story:
      "面向中小学的错题复习工具：Flutter（平板优先）+ Python/FastAPI + SQLModel + uv，教师/学生双端；间隔重复按 1/2/4/7/15 天毕业制，AI 流式出题且必须逐题审阅后才落库，Typst 排版打印只含题干的练习卷。",
    stack: {
      frontend: ["Flutter"],
      backend: ["FastAPI", "SQLModel", "uv"],
      infra: ["Typst"],
    },
    screenshots: [],
    repoUrl: "https://github.com/annilq/openedu",
  },
  {
    id: "basketball-highlights",
    name: "basketball-highlights",
    tagline: "Bun + CF Workers",
    story:
      "技术栈最现代的一件：Bun + Cloudflare Workers + React 19 + Astro，约 29.7 万字节 TypeScript。",
    stack: {
      frontend: ["React 19", "Astro"],
      backend: ["Bun"],
      infra: ["Cloudflare Workers"],
    },
    screenshots: [],
    repoUrl: "https://github.com/annilq/basketball-highlights",
  },
  {
    id: "chat-ollama",
    name: "chat-ollama",
    tagline: "RN + Ollama",
    story:
      "唯一有社区认可的一件：React Native + TypeScript，本地 Ollama 推理。",
    stack: {
      frontend: ["React Native", "TypeScript"],
      backend: ["Ollama"],
    },
    screenshots: [],
    repoUrl: "https://github.com/annilq/chat-ollama",
    starCount: 4,
  },
];
