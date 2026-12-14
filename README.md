# 不知所云

个人博客与作品集，使用 Next.js 构建。

## 本地开发

需要 Node.js 和 pnpm。项目要求 `pnpm@12.4.1`，锁文件为 `pnpm-lock.yaml`。

1. `pnpm install` 安装依赖。
2. `cp .env.example .env.local` 创建环境变量文件，再填入真实值。
3. `pnpm migrate` 迁移数据库。
4. `pnpm dev` 启动开发服务器。

`.env.example` 含四个变量。`AUTH_SECRET` 用于会话签名，`GITHUB_CLIENT_ID` 和 `GITHUB_CLIENT_SECRET` 用于 GitHub 登录，`POSTGRES_PRISMA_URL` 是 Prisma 连接池地址。

## Vercel

必须在 Vercel 项目里把 `AUTH_SECRET` 设为环境变量。缺少它时 `/api/auth/session` 返回 500，浏览器控制台报认证配置错误。这就是上面那个 500 错误的直接修复办法。另外三个变量同样要在 Vercel 项目里设置，本地 `.env.local` 不会部署。

页脚是站点唯一的导航，页眉只保留登录与工具。
