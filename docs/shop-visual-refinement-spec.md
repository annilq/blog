# 店铺首页 · 视觉细化层（按已确认设计实施）

> 状态更新：本规格中关于 3D 场景、店员手势状态机、3D 命中与 WebGL 降级阶梯的部分已由 `docs/adr/0005-移除3D回到纯DOM首屏.md` 取代。首屏现为纯 DOM 实现，其余交互与视觉规则继续有效。

## Problem Statement

站点定位是「个人项目以及技能展示，希望可以获取一些开发任务」。作为访客，我打开首页时如果看到的是一个由平涂色块、几何块拼装的小人、9–11px 糊字和平板柜台组成的场景，我会觉得这是一个廉价的 demo，而不是一个认真做事的人的作品集——这直接削弱「可以找我做事」这个目的。

当前仓库里只有结构草案与确认图：信息架构（店铺首屏、五件展品、导航物件、技能板、店员、联系气泡）已经确认，但视觉执行停留在「能看出结构」的水平。用户原话是：「排版以及设计不够细腻，结构可以参考这个，但是细节实现要细腻，不粗糙」。

具体差距：

- 没有透视与消失点，墙、地、柜台都是水平色带，读不出空间。
- 没有统一光源，高光与投影方向不一致。
- 材质是纯色填充，没有木纹、纸纹、软木板、黄铜、接触阴影。
- 店员是头/躯干/手臂的几何拼装，五官是两个圆点。
- 文案字号普遍 9–11px，不在站点既有 type scale 上；行高与字距各自猜。
- 深色模式只是把整体压暗，纸牌上的文字反而看不见。
- 移动端展品网格被联系气泡遮挡，柜台与货架位置未按视口重新安排。

如果照草案实施，结构是对的，但成品会显得粗糙，撑不起作品集的定位。

## Solution

在**不改任何已确认结构**的前提下，把六张结构确认图里已经细化并校验过的视觉规则落到实现：

- 店铺首屏是一个有统一消失点的房间：地板缝收敛、侧墙低对比、墙地交线藏在柜台后。
- 全场景一个主光（左上侧光）；所有高光朝左上、接触阴影落右下。深色模式换的是灯光，不是模型。
- 木纹、软木板、纸纹、黄铜立架、图钉、书脊、接触阴影分层绘制；每件展品是一块带黄铜支架的实物陈列牌。
- 店员是手绘风格的低多边形角色：侧分发、带高光的眼睛、围裙褶、袖口与手；只露上半身、站在偏左的柜台后。
- 所有文字回到站点既有字号角色（title-1..4 / body / meta / caption），最小 13px，数字用等宽数字。
- 移动端：柜台抬高、展品退化为柜台下方的双列货架、联系气泡 50px 并避让安全区、展品 Modal 改为底部 sheet。
- 联系气泡完全静止、纯 DOM、全站存在；点开是联系面板（服务包 + 面议 + 邮箱/微信复制），不是对话窗，没有表单。

结构、入口去向、五件展品的内容、Modal 五段结构、三条关闭路径、降级阶梯与分阶段实施顺序全部保持。

## User Stories

1. As a first-time visitor, I want the storefront first screen to read as a real room with depth, so that I feel I am walking into a place rather than looking at a diagram.
2. As a first-time visitor, I want the floor seams and wall edges to converge consistently, so that the scene has one believable viewpoint.
3. As a visitor, I want light and shadow to agree with each other, so that the objects look like they belong in the same room.
4. As a visitor, I want the counter to look like a solid piece of joinery with a top edge and cabinet doors, so that the scene feels crafted rather than assembled.
5. As a visitor, I want to see wood grain, paper texture and brass fittings, so that the shop feels warm and tactile.
6. As a visitor, I want contact shadows under the exhibits and the badge, so that objects feel grounded on the counter instead of floating.
7. As a visitor, I want to read the exhibit names and taglines at a comfortable size, so that I can decide which one to open without squinting.
8. As a visitor, I want headings, body text and captions to use a consistent type scale, so that the page feels edited rather than improvised.
9. As a visitor, I want the shop sign to have a distinct personality, so that I remember the site.
10. As a visitor, I want the 店员 to have a face with eyes and expression, so that the shop feels staffed rather than empty.
11. As a visitor, I want the 店员 to look like a considered character, so that the scene does not read as a children's toy.
12. As a visitor who hovers the 店员, I want a small human response, so that I know the character is part of the experience.
13. As a visitor, I want the 店员 to stay silent and never generate text, so that the character does not pretend to be an assistant.
14. As a visitor, I want the 店员 to never carry navigation or contact actions, so that the shop's information architecture stays predictable.
15. As a visitor, I want to find the articles entrance through the bookshelf, so that navigation feels like exploring a shop.
16. As a visitor, I want to find the thoughts entrance through the note wall, so that the metaphor is consistent.
17. As a visitor, I want to find the books entrance through the book stack, so that all three internal destinations are equally discoverable.
18. As a visitor, I want the 关于 entrance to be a separate stand on the counter, so that I do not confuse a navigation object with the clerk's body.
19. As a visitor, I want the 技能板 to read as a summary of capabilities, so that I understand it is not something I can buy.
20. As a visitor, I want exactly five 展品 on the counter, so that the choice is finite and reviewable.
21. As a visitor, I want each 展品 to be a physical placard with its number, name and one-line tagline, so that I can scan them left to right.
22. As a visitor, I want the number and the name on a placard to be visually separated, so that I can tell the index from the content.
23. As a visitor, I want to click an 展品 and get a panel with the five fixed sections, so that I always know what I will find.
24. As a visitor, I want the 展品 panel to slide in from the right on desktop, so that the shop stays visible behind it.
25. As a visitor, I want the scene behind the panel paused and dimmed, so that I can focus on the content.
26. As a visitor, I want the panel to be dismissible by Escape, the close button, or the backdrop, so that I am never trapped.
27. As a visitor, I want the 展品 panel to show grouped technology stacks, so that I can judge the technical fit quickly.
28. As a visitor, I want screenshots to scroll horizontally inside the panel, so that the panel height stays manageable.
29. As a visitor, I want clear GitHub and demo exits, so that I can verify the work myself.
30. As a visitor in dark theme, I want the shop to become a closed shop at night, so that theme switching feels intentional.
31. As a visitor in dark theme, I want the key light to come from the window instead, so that the lighting change is visible.
32. As a visitor in dark theme, I want exhibit names to stay readable on the placards, so that dark mode does not hide information.
33. As a visitor in dark theme, I want the brass fittings to keep their highlight, so that the materials survive the lighting change.
34. As a mobile visitor, I want the whole storefront first screen to fit one viewport, so that I do not have to scroll before seeing anything.
35. As a mobile visitor, I want the 展品 to become a two-column shelf below the counter, so that five placards do not shrink into illegibility.
36. As a mobile visitor, I want the 店员 to greet me once when the scene enters view, so that touch users get the same welcome.
37. As a mobile visitor, I want every tap target to be at least 50px, so that I can use the site one-handed.
38. As a mobile visitor, I want the contact bubble to avoid the safe area, so that it is not hidden by the home indicator.
39. As a mobile visitor, I want the 展品 panel to rise from the bottom with a sliver of the scene still visible, so that I keep my place.
40. As a mobile visitor, I want the panel content to scroll, so that all five sections remain reachable.
41. As a visitor without hover, I want every interaction to be tap-triggered, so that no feature is desktop-only.
42. As a visitor with reduced-motion preference, I want animation reduced to a static presentation, so that I am not made uncomfortable.
43. As a visitor whose browser cannot create a WebGL context, I want a static poster of the shop, so that the site still works.
44. As a visitor on a slow device, I want a low-detail scene without shadows, so that the page stays responsive.
45. As a keyboard user, I want to reach every 展品, navigation object and the 联系气泡 by Tab, so that the shop is not mouse-only.
46. As a keyboard user, I want visible focus rings, so that I know where I am.
47. As a screen-reader user, I want each scene object to have a text alternative with its destination, so that I can navigate without seeing the scene.
48. As a screen-reader user, I want the DOM content below the first screen to repeat the same information, so that nothing is trapped in the canvas.
49. As a visitor who wants to work with the author, I want the 联系气泡 always available on every route, so that I never have to hunt for a contact method.
50. As a visitor, I want the 联系气泡 to stay completely still, so that it does not compete with the scene.
51. As a visitor, I want the contact panel to state the service package and "面议" openly, so that I know the terms before writing.
52. As a visitor, I want one-tap copy for email and WeChat, so that I can contact the author without a form.
53. As a visitor, I want there to be no form or lead capture, so that my details are not stored.
54. As a visitor who scrolls past the first screen, I want the seam between scene and content to be visually stitched, so that it reads as one page.
55. As a visitor on an inner page, I want the 44rem content width unchanged, so that the reading experience stays consistent.
56. As a maintainer, I want one shared visual token layer for all storefront surfaces, so that a detail change does not need six edits.
57. As a maintainer, I want scene colors confined to materials, so that UI components do not inherit shop tones.
58. As a maintainer, I want the type roles reused from the site scale, so that the storefront does not invent a second typographic system.
59. As a maintainer, I want a static poster fallback that already contains the refined perspective and materials, so that degradation does not look like a different site.
60. As a maintainer, I want DOM implemented before 3D, so that an interrupted round still leaves a usable site.
61. As a maintainer, I want the five 展品 defined as data, so that adding or reordering one does not require touching the scene.
62. As a maintainer, I want terminology fixed by the domain glossary, so that no surface calls an 展品 a 商品.

## Implementation Decisions

- **Single visual source of truth.** One shared style layer carries the scene material tokens and the typographic roles consumed by every storefront surface (first screen, 展品 panel, contact panel, DOM content area, mobile). This came out of the prototype: the six confirmation mockups originally duplicated styles, and consolidating them into one shared sheet was what made consistent refinement possible. Implementation keeps that one-layer shape rather than re-deriving values per component.
- **Scene color boundary.** The three existing scene tokens (`--shop-wood`, `--shop-warm`, `--shop-shadow`) plus any derived material values (paper, brass, wall, floor, skin, hair, garment) belong to the scene material layer only. DOM UI uses only the semantic tokens. The only allowed crossing is the homepage DOM 展品 card tint at 8% opacity for the scene-to-content seam; inner pages never use it. This preserves ADR-0003.
- **Type scale reused, not reinvented.** Storefront text uses the site's existing roles: title-1 for the below-fold lead, title-3 for panel headings, title-4 for row titles, body for narrative, meta for taglines, caption for scene labels and annotations. Nothing below caption (13px). Numerals use tabular figures. The sign alone may use a serif face for character; all other text stays on the site sans stack.
- **One room, one vanishing point.** The back wall, floor seams and side wall bands share a single convergence point. The wall/floor junction is hidden behind the counter. Side wall contrast stays low so the wall does not compete with the exhibits. These are material/geometry facts, not an interactive camera feature; the camera remains fixed with parallax and push-in only.
- **One light rig.** A single key light from the upper left defines every highlight and contact shadow. Dark theme swaps the rig to a window light from the upper right and darkens the wall/floor materials; it never swaps the character or the geometry. Paper placards keep a light surface with dark ink in both themes, and wall-facing labels use a separate token so they stay legible on a dark wall. Prototype-derived: an early dark pass lightened the ink with the wall and made all exhibit names vanish.
- **Counter geometry needs explicit height.** The counter is a trapezoid top with a chamfer highlight plus a cabinet face with panel frames and an inner shadow at the top edge. Its height must be explicit on the container; percentage heights on children of an auto-height container collapse. Prototype-derived: this exact collapse made the counter disappear in the first refined render.
- **店员 implementation.** A considered low-poly/hand-drawn character: rounded shoulders, side-parted hair with strand highlights, eyes with whites, irises and catchlights, brows, blush, nose and a closed smile, apron with fold lines, sleeves and hands. Upper body only, positioned left of center, lower edge occluded by the counter. Gestures are limited to the agreed idle / look / point / wave set and expressions to calm / smile / blink. The 店员 carries no information, no navigation and no contact action, per the domain glossary. A CC0 low-poly character pack plus a hand-drawn expression atlas remains the asset route; VRM, RPM and Mixamo stay rejected.
- **展品 as physical placards.** Exactly five, hand-curated, defined as data. Each renders as a paper card on a brass stand with a contact shadow, carrying a tabular index, name and one-line tagline; name and tagline occupy separate lines. Click opens the fixed five-section panel. The star count belongs to the placard, not to the card body.
- **技能板 as a wall band.** A horizontal cork band across the top of the back wall, carrying capability chips as small paper tags. It is a summary only: not an 展品, not sold, not priced.
- **Navigation objects unchanged.** Bookshelf → articles, note wall → thoughts, book stack → books, badge stand → about. The badge is an independent stand on the counter front, never mounted on the 店员. Hover feedback is a small lift; touch uses tap.
- **联系气泡 unchanged.** Fixed bottom-right, completely static: no bounce, breathing, badge or auto-expand. DOM only, present on all routes, never dependent on WebGL. Opening the contact panel does not move it. Panel content is the 服务包 (remote full-time / part-time / per-project, "面议"), email with copy, WeChat with copy. No form, no lead table.
- **Mobile layout.** At 375px the counter sits at 47% of the first screen; the five 展品 become a two-column shelf immediately below it, fully clear of the contact bubble. The 店员 waves once on entering the viewport. The bubble is 50px tall with safe-area inset. The panel becomes a bottom sheet with 8% of the scene visible above it and a 40px minimum exit button. No hover-dependent behavior.
- **Degradation preserved.** Normal → low (no shadows, dpr ≤ 1.5) → static poster on WebGL failure, 3s init timeout, or sustained sub-24fps. The poster contains the refined perspective and materials baked in, so fallback does not change the visual identity. prefers-reduced-motion resolves to the static presentation.
- **Order preserved.** DOM first, 3D second. Visual refinement applies to both layers; every round must leave a usable site.
- **Four corrections from the mockups.** These now override the earlier prose where they conflict: the 技能板 is a horizontal band at the top of the back wall; the badge is an independent stand on the counter; the mobile counter sits at 47% with the exhibit shelf below it; the below-fold 展品 list puts title and description on separate lines.
- **Vocabulary.** 展品 / 服务包 / 店员 / 店铺首屏 / 导航物件 / 技能板 / 场景色 / 联系气泡 are the only terms used in code comments, copy and docs. 商品 is forbidden by the glossary.
- **Accessibility.** Keyboard reach and visible focus for every scene object; text alternatives carrying destination; the below-fold DOM area repeats all scene information; contrast checked in both themes, with paper ink and wall ink as separate roles.
- **Scope of dependencies.** No new 3D libraries beyond the already decided React 19 + fiber v9 + three route; no drei, no postprocessing. Visual richness comes from geometry, materials and lighting, not large textures, because the bundle budget leaves very little room for scene code.

## Testing Decisions

A good test asserts something a visitor can observe on the rendered `/` page — structure, text, computed style, geometry, and theme/mobile behavior — and never reaches into component internals, state shape or helper functions. We do not pixel-diff screenshots: visual detail is reviewed by a human, while machine assertions target computed values that cannot silently drift.

- **One seam only:** render `/` in headless Chrome at desktop 1440×900 and mobile 375×800, in both light and dark themes. This is an existing seam in this repo — the same workflow produced the six confirmation screenshots — so no test framework is introduced.
- Assert the 店铺首屏 container fills the viewport and that the first below-fold content block is constrained to the site content width; assert there is no third width.
- Assert exactly five 展品 render on the counter, each with index, name and tagline in separate elements, and that no copy uses the forbidden term.
- Assert the three 导航物件 and the independent badge stand exist with their destinations; assert the 技能板 is present and carries no price.
- Assert the 联系气泡 is present on all routes, is positioned bottom-right, and that opening the contact panel does not change its computed position.
- Assert computed font sizes of lead, panel heading, row title and scene labels map to the declared type roles, and that no rendered text is smaller than caption.
- Assert scene color tokens appear only on scene material elements; assert semantic UI tokens on the panel, bubble and below-fold card surfaces, with the single 8% homepage exception.
- Assert the counter has non-zero computed height and that placards sit above it; assert contact shadows exist under placards and the badge.
- Assert the dark theme swaps material and light values while the 店员 geometry and all five 展品 names remain present and readable.
- Assert at 375px the exhibit shelf renders below the counter, all five cards are visible, no card is overlapped by the bubble, every tap target is at least 50px, and horizontal overflow is absent.
- Assert the 展品 panel exposes five sections, grouped stacks, horizontally scrollable screenshots, and three dismissal paths; assert the mobile variant renders as a bottom sheet with the scene still visible above it.
- Assert a static poster is present when WebGL is unavailable or reduced motion is requested, and that the DOM content area still contains all five 展品.
- Prior art: the headless-Chrome screenshot pass used on the six confirmation mockups. `jsdom` is installed but is deliberately not used — component-level rendering would create a second seam and would not verify computed layout.

## Out of Scope

- Any change to the confirmed structure: routes, destinations, the five 展品, the five-section panel, the three dismissal paths, the static 联系气泡, or its panel contents.
- Revisiting the rejected character routes: VRM, VRoid, Ready Player Me, Mixamo, or any talking/AI assistant behavior for the 店员.
- Pricing UI, checkout, order objects, forms, lead capture, CRM, or turning 服务包 into a sellable catalog item.
- Selling skills separately; the 技能板 stays a single summary.
- Re-opening the 3D dependency decision, bundle budget, or degradation ladder.
- Editing article, thoughts, book or profile pages; they keep the 44rem content width.
- Writing final copy or screenshots for the five 展品; those are supplied by the author.
- Introducing a test framework, or adding automated pixel-diff visual regression.
- Adding a third container width or new ad-hoc color tokens.

## Further Notes

- The six confirmation mockups are the visual reference for this spec. Their numbered markers and legend blocks are annotation only and must not ship.
- ADR-0001 (首页改为 3D 店铺), ADR-0002 (全屏画布与 44rem 纪律) and ADR-0003 (场景色 token 破例) all still hold. This spec adds a visual refinement layer; where the earlier prose and the confirmed mockups disagree on visual detail, the mockups and this spec win.
- The master design spec remains the source for decisions, inventory, acceptance criteria and risks. This spec is the focused optimization layer on top of it and does not replace it.
- Bundle budget remains tight (roughly 5KB of headroom for scene code after the three.js subset). Prefer geometry and material parameters over image textures; any texture must be tiny and shared.
- The 店员 in the mockups is a hand-drawn visual target for silhouette, proportion and expression quality, not the literal final asset.
- Unresolved author input: the five exhibit screenshots, and whether the hand-drawn character look is preferred over a CC0 low-poly pack. Neither blocks the DOM-first round.
