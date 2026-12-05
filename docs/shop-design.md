# 店铺首页整改设计

- 状态：已实施；**首屏 3D 方案已被 ADR-0005 取代，当前为纯 DOM 首屏**
- 范围：`app/page.tsx`、`components/`（新增店铺组件）、`lib/shop/`、`app/globals.css`（场景色）、`tailwind.config.ts`、`package.json`
- 关联：`docs/adr/0001-首页改为3D店铺.md`（部分被 0005 取代）、`docs/adr/0002-全屏画布与44rem纪律.md`、`docs/adr/0003-场景色token破例.md`、`docs/adr/0005-移除3D回到纯DOM首屏.md`、`GLOSSARY.md`

---

## 0. 本文与既有文档的关系

`docs/ui-audit-design.md`（三轮）建立了本站的排版纪律。本文**不是**它的延续，而是对其中两条的显式修订：

| 旧文档条目 | 本文的处理 |
| --- | --- |
| 「全站内容容器固定 `max-w-content`（44rem）」 | **首页首屏例外**，整宽 `100dvh`；其余页面与首页下方内容区继续 44rem。见 ADR-0002 |
| 「不引入新色、不做 GSAP 动效」 | **新增三个场景色 token，只进 3D 材质**。见 ADR-0003 |
| 「不做 stock 图」 | 仍然有效。店铺不使用任何外部图片素材 |
| 「头部 / 正文 / footer 内边距全部 `px-4`」 | 仍然有效，且是首屏与内容区缝合的前提 |
| 「首页为导览式落地（Wayfinding Landing）」 | **被 ADR-0001 取代**。首页改为店铺；ADR-0005 进一步把店铺首屏收敛为纯 DOM，不再使用 3D |

实施时必须同时更新 `docs/ui-audit-design.md` 末尾补一行指向本文，否则半年后会有人照着旧 ADR 把首页改回 44rem。

---

## 1. 背景

站点定位从「写笔记的地方」变为「接活的门面」。`/profile` 里已经写明「想找远程全职或兼职」，但首页（Wayfinding Landing）只有站名、一句描述和三张导览卡——一个正在找外包的访客落地后，看不到任何一件做过的东西。

同时，仓库盘点暴露了一个更硬的事实：**作者有 24 个公开仓库，其中能作为作品展示的只有 5 个**。

| 仓库 | 语言 | 体量 | 线上 | 可展示性 |
| --- | --- | --- | --- | --- |
| `card-market-nextjs` | TS | 7.9 万行 TS+SCSS | `card-market-nextjs.vercel.app` | 强：Payload 3 + Next 16 + PG 17，三语，Docker，三层监控 |
| `card-market` | TS | 24 万行 TS | 无 | 强：同业务原版，TanStack Start + Directus 11 |
| `openedu` | Dart/Python | 265 万 + 224 万字节 | 无 | 强：教师/学生双端，间隔重复闭环，Typst 排版 |
| `basketball-highlights` | TS/Astro/Python | 29.7 万 + 9.5 万 + 3.4 万字节 | 无 | 中：Bun / CF Workers / React 19 |
| `chat-ollama` | TS | — | 无 | 中：RN + Ollama，**唯一有 star（4）** |

其余 19 个不可进店：`blog_astro` 是 Astro 官方 starter 原样、`yjg_app` 的 README 仍是 "A new Flutter project"、`ds-agent` 仅 5KB 且 README 404、`implement-programming-language` 是纯中文翻译文档无代码、`python`/`SwiftProgramming`/`smashingnode`/`iosforbeginer` 的描述就是书名（读书练习）、另有 3 个 fork。

**这决定了展品必须是手工策展的**：自动拉 GitHub API 会把 19 个空壳摆上柜台，反而暴露短板。24 个仓库里 topics 全空，`description` 大面积是 `null`——卖点文案只能人写，API 最多用来校验 star / 更新时间 / 线上地址。

---

## 2. 目标与非目标

### 目标

1. 访客在**首屏一眼**看懂「这是一间店、店主做过这些东西、可以联系他」。
2. 去掉顶部导航，改由场景内的导航物件 + 页脚承担站内可达性。
3. 首页产生一个明确的转化动作：打开联系面板。
4. 任何一环失败（WebGL 不可用、JS 未加载、读屏、键盘）都不丢失联系路径与内容。

### 非目标

- 不做可对话的 AI 店员。
- 不做下单流程、不建线索表、不做报价系统。
- 不把技能做成可售商品（技能是汇总说明，不单卖）。
- 不引入 postprocessing、不引入 drei、不做滚动驱动长镜头。
- 不改动 `/post`、`/thoughts`、`/book`、`/profile` 的内容与排版。

---

## 3. 决策总表

以下 56 条为逐轮确认后的最终结论。**实施时以此表为准**，与旧文档冲突处以本文为准。

### 3.1 范围与结构

| # | 决策 |
| --- | --- |
| 1 | 交付物为文档（本文 + 3 条 ADR），代码另起一轮 |
| 2 | `/` 直接变成店铺，取消 Wayfinding 三卡 |
| 3 | 页脚是唯一的结构性导航；店内用场景化物件做次要入口 |
| 11 | 全屏首屏 `100dvh` + 固定机位，相机只做视差与推近 |
| 12 | 全平台真 3D，按设备降画质；移动端无实时阴影 |
| 13 | SEO/可达性靠「首屏下方可见 DOM 内容区」+「`sr-only` 完整清单」双补偿 |
| 16 | 全店唯一可「谈」的是服务包；无价格、无下单；词汇用「展品」不用「商品」 |
| 18 | 首屏下方只放：引导 + 四个场景入口的 DOM 复刻 + 联系方式，控制在 1 屏内 |
| 42 | 首屏底部渐隐到 `--background`；下方卡片允许 `--shop-warm` 8% 底（仅首页） |
| 48 | 先 DOM 后 3D：第一轮做完 DOM 与数据，第二轮套 3D |

### 3.2 视觉

| # | 决策 |
| --- | --- |
| 10 | 保留 One Piece 母题但只做轻引用（招牌、店员命名），不堆海贼元素；文案只中文，字段预留 `en` |
| 14 | 新增 `--shop-wood` / `--shop-warm` / `--shop-shadow`，只进材质不进 UI（ADR-0003） |
| 15 | 深色模式 = 换灯光不换模型（环境光压暗、暖光更亮、橱窗成为光源） |
| 44 | 加载态用骨架化的店铺轮廓（灰块摆出柜台/店员位置），3D 就绪后淡入替换 |
| 55 | 不使用 postprocessing |

### 3.3 店员

| # | 决策 |
| --- | --- |
| 4 | 店员不是 2D 立绘，走 3D（与 Q49 合并后的结论） |
| 21 | 店员站在柜台后方**偏左**（右下角留给气泡） |
| 25/33/41 | 店员**可点**，但只触发基础互动：不弹 UI、不改页面状态、不跳转 |
| 26 | 手势 4 个：待机（呼吸 + 随机眨眼）/ 注视（头部跟随，有角度上限）/ 指向（悬停展品时手臂抬起）/ 招手（悬停店员、或闲置 30s 后一次） |
| 27 | 表情 3 个：平静（默认）/ 微笑（悬停或点开展品）/ 眨眼（4~8s 随机一次） |
| 28 | 手势与表情**零信息承载**，全部信息在 DOM 里 |
| 34 | 「基础互动」= ①点击：眨眼 + 微笑 + 轻微点头 ②2 秒内连点 ≥3 次：摊手或歪头，且不重复触发 ③闲置 30s 自动招手一次 |
| 49 | 资产路线：**CC0 低模角色包 + 自绘表情贴图**（不用 VRM、不用 RPM、不用 Mixamo） |
| 50 | 只做上半身（腰部以上），腿不建模、不做动画 |
| 51 | 见 §8.3 包体预算（原 ≤150KB 推荐已作废） |

### 3.4 交互

| # | 决策 |
| --- | --- |
| 7 | 柜台正面摆展品，后墙挂技能板；技能不单卖 |
| 8 | 点展品 → Modal：应用场景 / 技术栈 / 截图 / demo 链接 / GitHub |
| 19 | 点展品时相机推近约 600ms，Modal 侧向滑入，关闭后复位 |
| 20 | Modal 打开时暂停 3D 渲染（`frameloop="demand"`），关闭后恢复 |
| 24 | 导航物件：书架→`/post`、便签墙→`/thoughts`、书堆→`/book`、胸牌→`/profile` |
| 29/35 | 服务包文字放在**联系气泡**的面板里（远程全职/兼职/面议 + mailto + 一键复制微信） |
| 36 | 联系气泡是 **DOM 固定定位浮层**，不依赖 WebGL |
| 37 | 店员移到柜台后方偏左，右下角留给气泡 |
| 38 | 气泡**完全静止**，不做弹跳/呼吸/角标 |
| 39 | 气泡全站常驻（所有路由），首页避让店员，文章页避开代码块右缘 |
| 40 | `/profile` 保留为「关于」，联系信息只保留气泡一份，profile 内改为一句「点右下角联系我」 |
| 30 | 全程静音，无任何音效 |
| 31 | 移动端：进入视口自动招手一次；触摸店员触发招手 + 微笑；触摸展品触发指向 + 微笑 |
| 46 | Modal 固定五段：①一句话定位 ②应用场景 ③技术栈分组标签 ④截图 1~3 张可横滑 ⑤出口（GitHub / 线上 demo / 关闭） |
| 52 | 柜台摆 **5 件**展品 |

### 3.5 技术

| # | 决策 |
| --- | --- |
| 45 | 数据拆三个文件：`lib/shop/exhibits.ts` / `lib/shop/scene.ts` / `lib/shop/service.ts` |
| 47 | 三级降级：正常 → 低配（关阴影、dpr≤1.5、贴图降级）→ 静态海报 |
| 53 | **升级到 React 19** + `@react-three/fiber@9` |
| 54 | **不安装 drei**（固定机位不需要 OrbitControls，drei 值钱部件一个不用） |
| 56 | canvas 可达性：外层 `<div role="img" aria-label>` 承担语义 + `sr-only` 里放真实 `<a>`/`<button>` |

### 3.6 已作废的决策（勿实施）

以下是过程中被后续结论取代的条目，**记录在此是为了防止有人翻到旧讨论后照着做**：

| 原编号 | 原内容 | 作废原因 |
| --- | --- | --- |
| 6 | 商品数据「手工策展 + 构建时校验」 | 仍然有效，但已并入 §7 数据模型与 §3.5 的 45；单列会造成「商品」与「展品」两套说法 |
| 9 | 动效预算「不引入 three.js、优先 CSS、必要时 framer-motion」 | **被 Q5:c 与 Q53/Q54 取代**：已决定用真 3D（three + fiber），且不引入 framer-motion |
| 17 | 文档形态「一篇总纲 + 2~3 条 ADR」 | 已执行完毕，不再是待决项；产出即本文 + 三条 ADR |
| 22 | 店员台词气泡「场景内 3D 气泡，随相机转动」 | **被「店员不说话」取代**。店员不产生任何文本，气泡方案整体取消 |
| 23 | 台词内容「固定文案写在 `lib/shop.ts`，手写 10~15 句」 | 同上，无台词 |
| 32 | 确认 Q18/Q19/Q20/Q24 四条成立 | 已确认并分散到 §3.1（18）、§3.4（19/20/24），保留原编号只会制造重复 |
| 43 | 联系气泡「明确做成网页控件」（`--surface` 底 + `--rule` 边 + `--link` 图标） | 内容未变，已并入 §6.2 外观规格；单列会与气泡整体规格分散 |

---

## 4. 场景规格

### 4.1 构图

固定机位，正对柜台，略高于视线（模拟站立看柜台）。三层纵深：

```
        ┌─────────────────────────────┐
        │  后墙：技能板 / 招牌          │   z ≈ -3
        │  ┌────┐ ┌────┐ ┌────┐        │
        │  │书架│ │便签│ │书堆│        │   z ≈ -2.2
        │  └────┘ └────┘ └────┘        │
        │        [店员·上半身]          │   z ≈ -1.2（偏左）
        │  ═══════ 柜台台面 ═══════     │   z ≈ 0
        │  [展品1] [展品2] [展品3] …    │   台面上
        │        [胸牌]                 │   台面右前
        └─────────────────────────────┘
                    ▲
                 相机 z ≈ 4.5
```

- 柜台台面用 `perspective` 压出进深，展品立在台面上而非贴在平面上。
- 相机只做两件事：①鼠标视差微动（角度上限 ±3°）②点击展品时推近。
- **不引入 OrbitControls**，因为机位固定。

### 4.2 导航物件

| 物件 | 指向 | 说明 |
| --- | --- | --- |
| 书架 | `/post` | 后墙左侧 |
| 便签墙 | `/thoughts` | 后墙中部，贴若干便签 |
| 书堆 | `/book` | 后墙右侧 |
| 胸牌 | `/profile` | **柜台右前方的独立立牌，不挂在店员身上** |

> **胸牌为什么不挂在店员身上**：`GLOSSARY.md` 规定店员「不作为站内导航入口」。若胸牌是店员的可点部位，就会同时出现「点店员不导航」和「点店员导航」两条规则，必然实施歧义。因此胸牌必须是台面上的独立物件。

### 4.3 灯光

| 主题 | 配置 |
| --- | --- |
| 浅色 | 环境光中性偏暖、一盏主光从右上、柜台底部弱补光；橱窗作为次光源 |
| 深色 | 环境光压到最低、暖光更亮且更集中、橱窗成为主光源；整体读作「打烊后的店」 |

灯光参数放在 `lib/shop/scene.ts`，不写死在组件里——这是为了 §5.3 的双主题切换只改数据不改代码。

### 4.4 降级阶梯

| 级别 | 触发条件 | 表现 |
| --- | --- | --- |
| ① 正常 | 默认 | 全贴图、阴影开 |
| ② 低配 | 移动端，或 `devicePixelRatio > 2` | 关阴影、`dpr` 上限 1.5、贴图降到 1 档 |
| ③ 静态海报 | WebGL 不可用 / 初始化超时 3s / 帧率持续 < 24fps 超过 2s | 显示预渲染的静态图，四个导航物件与五件展品改为 DOM 热区 |

**第三级的触发必须是可测阈值**，不能是「感觉卡」。帧率采样用滑动窗口，连续 2 秒低于 24fps 才降级，避免一次性卡顿误判。

---

## 5. 店员规格

### 5.1 为什么不用 VRM / RPM / Mixamo

这是本轮最重要的技术结论，全部有据：

| 路线 | 结论 | 依据 |
| --- | --- | --- |
| **Ready Player Me** | **服务已关停**。Netflix 于 2025-12 收购，公共服务 2026-01-31 停止；实测 `models.readyplayer.me` 已 NXDOMAIN | [Variety 2025-12-19](https://variety.com/2025/digital/news/netflix-acquires-ready-player-me-games-avatar-creation-1236612915)、[Wikipedia](https://en.wikipedia.org/wiki/Ready_Player_Me) |
| **Mixamo** | 两条硬伤：①实测 `Soldier.glb` / `Xbot.glb` 的 morph target 数 = **0**，只有骨骼没有面部通道；②官方 FAQ 明写**中国大陆区账号不可用**，且只导出 FBX（进 three.js 需 Blender 转 glTF） | [Mixamo FAQ](https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html) |
| **VRM / VRoid** | 唯一同时满足「真表情 + 手势」的路线（18 个预设表情，`three-vrm` gzip 39KB，VRoid Studio 免费且不需要 Unity）。**但**：模型通常 5–10MB，正面撞破移动端预算；且规范里 18 个预设表情**全部 optional**（`required` 只有 `specVersion`/`meta`/`humanoid`），「用了 VRM」不等于「一定有表情」 | [VRM 1.0 expressions](https://github.com/vrm-c/vrm-specification/blob/master/specification/VRMC_vrm-1.0/expressions.md)、[schema](https://github.com/vrm-c/vrm-specification/blob/master/specification/VRMC_vrm-1.0/schema/VRMC_vrm.schema.json) |
| **CC0 低模角色包** | Quaternius「Ultimate Modular Men」11 角色 / 24 动画，glTF 直出，CC0 可商用；**但基本不带面部 blendshape** | [Quaternius](https://quaternius.com/packs/ultimatemodularcharacters.html) |
| **程序化几何体** | 零资产、体积最小，但「表情」会退化成身体语言 | — |

**选定：CC0 低模角色包 + 自绘表情贴图。**

理由：店员不说话、只用表情和手势，且是远景角色——**低模换帧的表情在 3D 场景里的可读性，与真 blendshape 几乎没有差别**，因为没人会凑近看一个远景角色的脸部肌肉。而 VRM 的体积与 Q12 的移动端预算正面冲突。

**代价必须写明**：表情只有离散几档（平静 / 微笑 / 眨眼），无法做连续过渡，也没有嘴型动画。这是有意接受的。

### 5.2 表情与手势实现

- **表情**：脸部是一块独立平面，贴图为图集（atlas），用 `Texture.offset` / `Texture.repeat` 切换帧。three.js 原生支持 UV 变换。
- **手势**：低模骨骼 + 4 段内置 clip（idle / look / point / wave），用 `AnimationMixer` 播放，切换用 `crossFadeTo`。
- **注意单位**：若素材来自 Mixamo 或厘米制导出，需 `/100` 缩放。本方案用 CC0 包（glTF 米制）可规避。

### 5.3 状态机

```
                 ┌──────────────────────────────┐
                 │        IDLE（待机）           │
                 │  呼吸 + 4~8s 随机眨眼 + 平静  │
                 └───┬───────┬───────┬───────┬──┘
        悬停展品     │  悬停店员 │ 点击店员 │ 闲置 30s
                     ▼       ▼       ▼       ▼
              ┌──────────┐ ┌──────────────┐ ┌────────┐
              │  POINT   │ │    WAVE      │ │  WAVE  │
              │ 指向+微笑│ │ 招手+微笑    │ │ 招手一次│
              └────┬─────┘ └──────┬───────┘ └───┬────┘
                   │ 移出          │ 结束       │ 结束
                   └───────────────┴────────────┴──→ IDLE

              ┌──────────────────────────────┐
              │  NOD（点击反馈）              │
              │ 眨眼 + 微笑 + 轻微点头        │
              │ 2s 内连点 ≥3 次 → SHRUG（不重复）│
              └──────────────────────────────┘
```

**状态机约束**：

- 同一时刻只有一个状态，`WAVE` / `POINT` / `NOD` 结束后必须回 `IDLE`。
- `SHRUG` 有冷却：触发一次后 5 秒内不再触发。
- 所有状态切换用 `crossFadeTo`，时长 0.25s。
- `prefers-reduced-motion: reduce` 时：只保留 `IDLE` 的眨眼（每 8s 一次），其余全部禁用，`frameloop` 切 `demand`。

### 5.4 移动端

触屏没有 hover，因此：

- 进入视口时自动 `WAVE` 一次（1.5s 后）。
- 触摸店员 → `NOD`（不区分单击/连点）。
- 触摸展品 → `POINT` + 微笑，持续 1.2s 后回 `IDLE`。

---

## 6. 交互规格

### 6.1 展品点击链路

```
悬停展品 → 店员 POINT + 微笑、展品浮起 8px、光标变 pointer
   ↓ 点击
相机推近（600ms，缓动）→ Modal 侧向滑入 → 3D 暂停渲染
   ↓ 关闭
Modal 滑出 → 相机复位（600ms）→ 3D 恢复渲染 → 店员回 IDLE
```

- 相机位移在 `prefers-reduced-motion: reduce` 时降级为**瞬时到位 + Modal 淡入**。
- Modal 打开时 `frameloop="demand"` 且停止 `invalidate()`；关闭后恢复。
- Modal 必须是**可关闭的三条路**：右上关闭按钮、`Esc`、点击遮罩。

### 6.2 联系气泡

| 项 | 规格 |
| --- | --- |
| 位置 | `position: fixed`，右下角，距边 16px；移动端避开安全区（`env(safe-area-inset-bottom)`） |
| 层级 | 高于内容，低于 Modal；与 `MobileHeader` 的 `z-10`、`Navigation` 的 `z-30` 不冲突（建议 `z-40`） |
| 外观 | `--surface` 底 + `--rule` 边 + `--link` 图标，与全站按钮同语言 |
| 动效 | **完全静止**（Q38）。不做弹跳、呼吸、角标、红点、自动展开 |
| 常驻范围 | 全站所有路由 |
| 避让 | 首页避让店员（店员在偏左，气泡在右下）；文章详情页避开代码块右缘（代码块 `overflow-x: auto`，气泡不覆盖其滚动区） |
| 点击后 | 打开联系面板：服务包说明（远程全职 / 兼职 / 按项目，价格面议）+ `mailto:` + 一键复制微信号 |
| 可达性 | 必须是真实 `<button>`，带 `aria-label="联系我"`；键盘可 Tab 到并 Enter 打开 |

> **气泡静止的代价**：不做任何动效后，它只能靠视觉本身显眼。因此它的对比度、尺寸、图标可识别性必须单独验收（见 §11 的 A7），不能指望动效吸引注意。

### 6.3 联系面板内容

```
联系我
─────
目前在找：远程全职 / 兼职 / 按项目合作
价格：面议
邮箱：anniliuq@gmail.com        [复制] [发邮件]
微信：annilq                    [复制]
─────
（可附一句：擅长 Web 前端，React / RN / Node，也做过 Flutter 与 Python 后端）
```

- **不建表单、不建 Lead 表**。目的是让人联系你，不是让你管 CRM。
- 复制用 `copy-to-clipboard`（已在依赖里）。

### 6.4 展品 Modal 五段结构

| 段 | 内容 | 数据字段 |
| --- | --- | --- |
| ① 一句话定位 | 这是什么、为谁做 | `tagline` |
| ② 应用场景 | 解决什么问题 | `story` |
| ③ 技术栈 | 分组标签（前端/后端/基础设施） | `stack` |
| ④ 截图 | 1~3 张，可横滑 | `screenshots` |
| ⑤ 出口 | GitHub / 线上 demo / 关闭 | `repoUrl` / `liveUrl` |

**五段固定**是为了让五个展品长得一样——访客第二次打开就知道往哪看。

---

## 7. 数据模型

### 7.1 目录结构

```
lib/shop/
├── exhibits.ts    # 五件展品的文案与链接（改动频率低）
├── scene.ts       # 摆位、灯光、相机参数（改动频率高）
└── service.ts     # 服务包文案与联系方式
```

**为什么拆三个文件**：`sceneSlot` 会反复调，文案基本不动。放一起会让人为了挪一件展品的位置去动文案文件。

### 7.2 类型定义

```ts
// lib/shop/exhibits.ts
export interface Exhibit {
  id: string;
  name: string;          // 展品名（可中文）
  tagline: string;       // 一句话定位
  story: string;         // 应用场景：解决什么问题
  stack: {
    frontend?: string[];
    backend?: string[];
    infra?: string[];
  };
  screenshots: { src: string; alt: string }[];  // 1~3 张
  repoUrl: string;
  liveUrl?: string;
  /** 预留给日后英文版 */
  en?: Partial<Pick<Exhibit, "name" | "tagline" | "story">>;
}

export const exhibits: Exhibit[] = [ /* 5 件 */ ];
```

```ts
// lib/shop/scene.ts
export interface ExhibitSlot {
  exhibitId: string;
  /** 台面上的位置，单位米；x 从左到右，z 从远到近 */
  position: [number, number, number];
  rotationY: number;
  /** 点击时相机推近的目标点 */
  focus: [number, number, number];
}

export const counterSlots: ExhibitSlot[] = [ /* 5 个 */ ];

export const camera = {
  base: [0, 1.6, 4.5] as const,
  parallaxDeg: 3,
  focusDuration: 600,
};

export const lightRig = {
  light: { /* 浅色 */ },
  dark: { /* 深色：环境光压暗、暖光更亮 */ },
};
```

```ts
// lib/shop/service.ts
export const service = {
  title: "联系我",
  availability: ["远程全职", "兼职", "按项目合作"],
  priceNote: "面议",
  email: "anniliuq@gmail.com",
  wechat: "annilq",
  blurb: "擅长 Web 前端，React / RN / Node，也做过 Flutter 与 Python 后端。",
};
```

### 7.3 五件展品的内容要点

> 以下为策划要点，**最终文案由作者本人撰写**。这里只固定结构与已知事实。

| # | id | 定位 | 关键事实 |
| --- | --- | --- | --- |
| 1 | `card-market-nextjs` | 同一业务的第二套技术栈实现，用于对比开发效率与部署方案 | Payload CMS 3 + Next.js 16 + PostgreSQL 17；后台 + 前台；中/日/英三语；`pg_trgm` GIN 搜索索引；Docker 单机部署；Sentry / Dozzle / Uptime Kuma 三层监控；线上 `card-market-nextjs.vercel.app` |
| 2 | `card-market` | 同一业务的原始实现 | TanStack Start + Directus 11；24 万行 TS；README 有完整数据模型说明 |
| 3 | `openedu` | 面向中小学的错题复习工具 | Flutter（平板优先）+ Python/FastAPI + SQLModel + uv；教师/学生双端；间隔重复 1/2/4/7/15 天毕业制；AI 流式出题且必须逐题审阅后才落库；Typst 排版打印练习卷（只含题干不含答案） |
| 4 | `basketball-highlights` | 技术栈最现代的一件 | Bun + Cloudflare Workers + React 19 + Astro；TS 29.7 万字节 |
| 5 | `chat-ollama` | 唯一有社区认可的一件 | React Native + TypeScript；4 star |

> **策展提示**：#1 与 #2 是同一业务的两套实现。若并列摆出而不说明，会被读成「一个项目数了两次」。**建议在 #1 的 `tagline` 里直接写明「同一业务的第二套技术栈实现」**，把它变成叙事优势（能对比两套栈的开发效率，对甲方是强信号），而不是重复计数。

---

## 8. 技术选型与预算

### 8.1 版本决策

| 项 | 现状（`pnpm-lock` 实际锁定） | 目标 | 依据 |
| --- | --- | --- | --- |
| React | **18.3.1** | **19.x（<19.4）** | fiber v9 的 peer 是 `>=19 <19.4` |
| Next | **15.5.25** | 不变 | Next 15 官方要求 React 19，当前 18 属「能 build 但不受支持」 |
| `@react-three/fiber` | 无 | **9.8.x** | v8 已于 2025-02-19 冻结；v9 活跃 |
| `@react-three/drei` | 无 | **不安装** | 固定机位不需要 OrbitControls |
| `three` | 无 | 最新 | — |
| `postprocessing` | 无 | **不安装** | +105~113KB gzip，收益未证实 |

**升 React 19 的依赖阻力（已逐一核实 peer）**：

| 依赖 | peer 要求 | 结论 |
| --- | --- | --- |
| `@mui/joy@5.0.0-beta.51` | `^17 \|\| ^18 \|\| ^19` | ✅ |
| `@mui/material@6.4.7` | `^17 \|\| ^18 \|\| ^19` | ✅ |
| `next-auth@5.0.0-beta.25` | `^18.2.0 \|\| ^19.0.0-0` | ✅ |
| `react-use@17.5.0` | `*` | ✅ |
| `zustand@4.5.1` | `>=16.8` | ✅ |

**既存问题（顺带修）**：`eslint-config-next` 停在 **14.1.0**，与 next 15 不匹配，升 React 19 时应一并升到 15.x。

### 8.2 已核实的体积数据（min+gzip，esbuild 实测）

| 组合 | gzip |
| --- | --- |
| `three` 真实子集（WebGLRenderer/Scene/Camera/Mesh/BoxGeometry/StandardMaterial…） | **134KB** |
| `@react-three/fiber` v9 全量 | **61KB** |
| `@react-three/fiber` v8 全量 | 45KB |
| `three` + fiber v8 | 179KB |
| `three` + fiber v8 + drei 9 子集 | 264KB |
| `three` + fiber v9 + drei 10 子集 | 280KB |
| `postprocessing` | +105~113KB |
| `three-vrm`（未采用，仅参考） | 39KB |

### 8.3 包体预算

> **必须诚实记录**：Q51 最初推荐的「≤150KB」在技术上不可达——`three` 真实子集单独就要 134KB。预算在拿到实测数据后重定为 **≤200KB gzip**（Q54）。

```
three 真实子集           134KB
fiber v9 全量             61KB
────────────────────────────────
合计                     195KB   ← 预算 200KB
剩余给场景代码             5KB   ← 见风险 R2
```

**约束**：

- 3D chunk 必须 `dynamic import` 且 `ssr: false`，**只挂在 `/`**，绝不进根 layout。
- 3D chunk 不得出现在 `/post`、`/thoughts`、`/book`、`/profile` 的任何路由包里。
- 场景不使用任何外部贴图素材（纹理程序化生成或极小图集）。

### 8.4 Next 15 App Router 的正确挂载形态

`dynamic(..., { ssr: false })` **只能在 `'use client'` 模块里调用**。在 Server Component 里调用会直接编译失败：

```
Error: `ssr: false` is not allowed with `next/dynamic` in Server Components.
```

正确形态：

```tsx
// app/page.tsx（Server Component）
import ShopStage from "@/components/shop/ShopStage";   // 它是 'use client'

// components/shop/ShopStage.tsx
"use client";
const Scene = dynamic(() => import("./Scene"), { ssr: false, loading: () => <ShopSkeleton /> });

// components/shop/Scene.tsx
"use client";
export default function Scene() { return <Canvas ... />; }
```

### 8.5 Canvas 参数

```tsx
<Canvas
  dpr={[1, 1.5]}                  // 移动端上限 1.5
  shadows={false}                 // 移动端关闭；桌面可选
  frameloop="demand"              // 静止不耗帧；相机变化时手动 invalidate()
  gl={{ antialias: true, powerPreference: "high-performance" }}
/>
```

- `frameloop="demand"` 下，相机矩阵这类 React 不可见的变化**必须手动 `invalidate()`**，否则画面不更新。
- `prefers-reduced-motion: reduce` 时 `frameloop` 恒为 `"demand"`。
- **drei 没有 reduced-motion 辅助**（全包 483 个文件 grep `reduced`/`matchMedia` 命中 0），必须自己写 `matchMedia` 订阅。

---

## 9. 可达性、SEO 与降级

### 9.1 三层补偿

一个 canvas 首页对爬虫和读屏用户等于空白页。三层补偿缺一不可：

| 层 | 内容 | 作用 |
| --- | --- | --- |
| **① 可见 DOM 内容区**（首屏下方） | 引导句 + 四个场景入口的文字复刻 + 五件展品列表 + 联系方式 | 给人、给爬虫 |
| **② `sr-only` 等价清单** | 五件展品的完整 `<a>`/`<button>` + 四个导航物件的真实链接 | 给读屏、给键盘 |
| **③ canvas 语义** | 外层 `<div role="img" aria-label="...">` | 说明「这是一间店铺场景」 |

### 9.2 canvas 语义的正确写法

R3F 的 `<Canvas>` 把 `...props` 展开在**外层 div** 上，`<canvas>` 只接收 `fallback` 作为子节点。所以：

```tsx
// ❌ 错误：aria-label 落在 wrapper div，语义不精确
<Canvas aria-label="..." />

// ✅ 正确：显式外包一层承担语义
<div role="img" aria-label="店铺场景：柜台上有五件展品，柜台后站着店员">
  <Canvas ... />
</div>
```

### 9.3 键盘可达

- 五件展品必须能被 Tab 到，Enter 打开 Modal。
- 四个导航物件同理。
- 实现方式：`sr-only` 容器里放真实可聚焦元素，与 3D 物件共享同一份 `exhibits` / 导航数据——**不允许两处各写一份**。
- Modal 打开后焦点移入 Modal，关闭后焦点回到触发的展品。
- 焦点环用全站既有的 `:focus-visible`（`outline: 2px solid rgb(var(--link))`）。

### 9.4 SEO

- 首页 `<title>` / `<meta description>` 继续走 `lib/site.ts`，但**描述要改**：现在写的是「前端开发笔记」，应改为能体现「可接活」的表述。
- 五件展品的文案必须 SSR 在 DOM 里（`sr-only` 也算），不能只存在于 JS 数据里。
- `sitemap.xml` 无需改（首页已有）。
- 若日后为展品做独立路由 `/shop/[id]`，需加进 `lib/generate-static.ts` 的 sitemap 生成。**本轮不做独立路由**（Q8 定为 Modal）。

### 9.5 失败兜底

| 失败 | 兜底 |
| --- | --- |
| JS 未加载 | `sr-only` 清单 + 下方 DOM 内容区仍可读（它们是 SSR 的） |
| WebGL 不可用 | 静态海报（降级第三级） |
| three.js 运行时抛错 | ErrorBoundary 包住 Scene，落到静态海报 |
| 3D chunk 加载失败 | `dynamic` 的 `loading` 换成静态海报，不无限骨架 |
| 联系气泡 | **永远不依赖以上任何一环**，纯 DOM |

---

## 10. 分阶段实施

**原则：任何一轮中断，站点都是可用的。**

### 第一轮：DOM 先行（不含 3D）

1. `lib/shop/exhibits.ts` / `scene.ts` / `service.ts` —— 数据与类型（`scene.ts` 先只放常量占位）
2. `components/contact/ContactBubble.tsx` —— 联系气泡 + 面板，全站挂载
3. `components/shop/ExhibitModal.tsx` —— 五段式 Modal
4. 首页下方 DOM 内容区：引导 + 四入口 + 五展品列表 + 联系方式
5. `sr-only` 等价清单
6. `/profile` 联系方式改为「点右下角联系我」
7. `lib/site.ts` 的 `SITE_DESCRIPTION` 改为体现可接活

**第一轮结束时的状态**：首页仍是一个普通的文字页，但已经有完整的展品、联系路径、可达性。**此时上线也是可用的。**

### 第二轮：3D 场景

1. 升 React 19 + 装 `three` / `@react-three/fiber@9`
2. `app/globals.css` 加三个场景色 token + `tailwind.config.ts` 登记
3. `components/shop/ShopStage.tsx`（client 包装）+ `Scene.tsx`（Canvas）
4. 柜台、后墙、四件导航物件、五件展品的低模几何
5. 店员：CC0 角色 + 表情图集 + 4 段 clip + 状态机
6. 相机：视差 + 推近 + 复位
7. 降级三级 + 骨架轮廓
8. `frameloop="demand"` 与 `invalidate()` 接线

### 第三轮：打磨与验收

1. `prefers-reduced-motion` 全链路
2. 深色模式灯光
3. 移动端触屏交互
4. 包体实测与超预算处理（见 R2）
5. 跑 §11 全部验收项

---

## 11. 验收标准

> 每条都必须可测。不可测的条目不允许进入本表。

### 功能

| # | 验收项 | 判定 |
| --- | --- | --- |
| F1 | 五件展品均可点击并打开 Modal | 逐件点击，Modal 五段齐全 |
| F2 | Modal 三条关闭路径 | 关闭按钮 / `Esc` / 点遮罩，均生效 |
| F3 | 四个导航物件跳转正确 | 书架→`/post`、便签→`/thoughts`、书堆→`/book`、胸牌→`/profile` |
| F4 | 联系气泡全站常驻 | 遍历五个路由，均可见可点 |
| F5 | 联系面板内容完整 | 服务包 + 价格口径 + mailto + 复制微信 |
| F6 | 点店员不产生任何页面状态变化 | 点击前后 URL、DOM 结构、滚动位置均不变 |
| F7 | 店员连点有冷却 | 2s 内连点 3 次只触发一次 `SHRUG`，5s 内不再触发 |

### 性能

| # | 验收项 | 判定 |
| --- | --- | --- |
| P1 | 3D chunk gzip ≤ 200KB | `next build` 后查 chunk 体积 |
| P2 | 3D chunk 不进其他路由 | `/post`、`/thoughts`、`/book`、`/profile` 的 bundle 里不含 three |
| P3 | 首屏可交互 ≤ 2.5s（中端安卓 4G 节流） | Lighthouse / DevTools 节流 |
| P4 | Modal 打开时零渲染 | Performance 面板确认无持续 GPU 帧 |
| P5 | 帧率低于 24fps 持续 2s 触发降级 | 人工节流验证 |
| P6 | 移动端无实时阴影 | 检查 `shadows={false}` |

### 可达性

| # | 验收项 | 判定 |
| --- | --- | --- |
| A1 | 五件展品可 Tab 到并 Enter 打开 | 纯键盘操作走通 |
| A2 | 四个导航物件可 Tab 到 | 同上 |
| A3 | Modal 焦点管理正确 | 打开时焦点入 Modal，关闭后回触发元素 |
| A4 | canvas 有 `role="img"` + `aria-label` | 检查外层 div |
| A5 | `sr-only` 清单含完整展品信息 | 读屏可读到五件展品的定位与技术栈 |
| A6 | 联系气泡是真实 `<button>` 且有 `aria-label` | 检查 DOM |
| A7 | **气泡静止但仍可发现** | 对比度 ≥ 3:1，尺寸 ≥ 44×44px，图标可识别 |
| A8 | `prefers-reduced-motion: reduce` 下无自动动效 | 系统开启该偏好后验证，仅保留眨眼 |

### 视觉

| # | 验收项 | 判定 |
| --- | --- | --- |
| V1 | 首屏与下方内容区无接缝 | 底部渐隐到 `--background`，无硬边 |
| V2 | 深浅色切换时画布与内容区同时切换 | 无一半亮一半暗 |
| V3 | 深色下读作「打烊后的店」 | 环境光压暗、暖光集中、橱窗为主光源 |
| V4 | 场景色不出现在内页 | grep `shop-` 类名，仅首页内容区允许 |
| V5 | 加载态是店铺轮廓而非空白 | 骨架灰块位置与最终构图一致 |

---

## 12. 风险

| # | 风险 | 影响 | 应对 |
| --- | --- | --- | --- |
| **R1** | 升 React 19 引入回归 | MUI Joy 与 next-auth 都是 beta；Joy 的 dark mode 选择器 `[data-joy-color-scheme="dark"]` 与 Tailwind `darkMode` 配置耦合 | 第一轮结束（DOM 阶段）后先单独跑一次 React 19 升级并回归全站，再进 3D |
| **R2** | **包体预算只剩 5KB** | three 134 + fiber 61 = 195，预算 200；实测已超限（核心 248.5KB / 含场景 256.6KB gzip） | 三条退路，按顺序尝试：① `three` 换用更窄的入口（只 import 用到的类，已计入 134KB 估算）② 降级为 vanilla three.js（不装 fiber，省 61KB）③ 预算上调到 260KB 并记录理由。**工单 12 已按路线 (b) 明确接受超限，实测与代价见 `docs/adr/0004-包体超预算.md`；不得声称达标。** |
| **R3** | CC0 角色包质量不可控 | 可能找不到「气质合适」的角色；低模风格与极简文档站不搭 | 备选：程序化几何体拼装（零资产、风格可控），但表情退化为身体语言 |
| **R4** | 表情贴图图集需要美术工作 | 换帧表情需要有人画；作者不是美术 | 最小方案：只画「平静 / 微笑 / 眨眼闭眼」三帧，用同一张底图做变形 |
| **R5** | 深色模式灯光调参成本被低估 | 灯光参数是手工调出来的，无法一次到位 | 灯光参数全部放 `lib/shop/scene.ts`，允许反复试而不动组件代码 |
| **R6** | 移动端 Safari 的 WebGL 兼容 | `100dvh`、`frameloop`、贴图上限都可能踩坑 | 第一轮就上真机（iOS Safari + 中端安卓）验证，不要等到第三轮 |
| **R7** | 五件展品里有 3 件 GitHub `description` 为 `null` | 若照搬 API 文案，Modal 里会出现空白段 | 全部文案手写，API 只用来校验 star / 更新时间 / 线上地址 |
| **R8** | `card-market` 与 `card-market-nextjs` 被读成同一项目 | 削弱「有 5 件作品」的观感 | 在 #1 的 `tagline` 里显式写明「同一业务的第二套技术栈实现」，把重复变成对照 |

---

## 13. 后续（本轮不做）

- 展品独立路由 `/shop/[id]`（可被搜索引擎单独收录）——本轮 Modal 已够用，若日后要 SEO 再加。
- 英文版（`Exhibit.en` 字段已预留）。
- 真实的 AI 店员（若真要做，需解决 API key、限流、滥用防护，与静态站定位冲突）。
- 展品的截图素材（当前五件都没有整理好的截图，需作者补）。

---

## 附：术语

见 `GLOSSARY.md`。本文严格使用其中的 `展品` / `服务包` / `店员` / `店铺首屏` / `导航物件` / `技能板` / `场景色` / `联系气泡`，**不使用「商品」**。
