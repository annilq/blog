/* 店铺首屏 · 静态海报（ticket 11）
 * ---------------------------------------------------------------
 * 降级第三级的视觉：把细化后的房间（统一消失点 / 收敛地板缝 / 实木柜台榫接 /
 * 纸牌 / 黄铜支架 / 店员）烘焙成一张内联 SVG。它不是占位图，而是同一家店的
 * 静态呈现——透视与材质都跟 DOM 首屏、3D Scene 同源的 shop-* 材质 token。
 *
 * 零 3D 库依赖：本文件不 import 任何场景模块，档位为 poster 时挂载层
 * 根本不会渲染 Scene，3D chunk 不会被请求。root 是 pointer-events:none，
 * 点击穿透到下方保留的 DOM 展品按钮与导航链接（可达性 / SEO 补偿仍在 DOM）。
 * 没有任何动画、呼吸、眨眼、挥手或推近：reduced-motion 直接落到这里。 */
import { exhibits } from "@/lib/shop/exhibits";
import { SITE_NAME } from "@/lib/site";
import "../../app/shop-degrade.css";

// 与 DOM 首屏 / Scene.tsx 的横向槽位保持一致（0.42 / 0.54 / 0.66 / 0.78 / 0.90）。
const EXHIBIT_X = [470, 620, 770, 920, 1070];
// 地板缝都指向同一个消失点；clipPath 把它们限制在地板梯形里。
const VP_X = 720;
const VP_Y = 430;
const FLOOR_SEAM_BOTTOMS = [40, 240, 440, 640, 800, 1000, 1200, 1400];

function Placard({ x, index, name, tagline }: { x: number; index: number; name: string; tagline: string }) {
  return (
    <g className="poster__placard">
      <ellipse className="poster__contact-shadow" cx={x} cy={650} rx={34} ry={6} />
      <rect className="poster__brass" x={x - 2} y={604} width={4} height={40} rx={2} />
      <rect className="poster__brass-hi" x={x - 2} y={604} width={1.5} height={40} />
      <rect className="poster__paper" x={x - 59} y={544} width={118} height={62} rx={3} />
      <rect className="poster__paper-edge" x={x - 59} y={544} width={118} height={62} rx={3} />
      <text className="poster__exhibit-num" x={x - 49} y={562}>
        {String(index + 1).padStart(2, "0")}
      </text>
      <text
        className="poster__exhibit-name"
        x={x - 49}
        y={582}
        textLength={name.length > 13 ? 106 : undefined}
        lengthAdjust={name.length > 13 ? "spacingAndGlyphs" : undefined}
      >
        {name}
      </text>
      <text
        className="poster__exhibit-tag"
        x={x - 49}
        y={598}
        textLength={tagline.length > 8 ? 106 : undefined}
        lengthAdjust={tagline.length > 8 ? "spacingAndGlyphs" : undefined}
      >
        {tagline}
      </text>
    </g>
  );
}

export default function StaticPoster() {
  return (
    <div
      className="shop-static-poster"
      data-static-poster="true"
      aria-hidden="true"
      data-poster-perspective="true"
      data-poster-material="wood,paper,brass"
      data-poster-joinery="true"
    >
      <svg
        className="poster__svg"
        viewBox="0 0 1440 900"
        preserveAspectRatio="xMidYMid slice"
        xmlns="http://www.w3.org/2000/svg"
      >
        <title>店铺首屏静态海报</title>
        <desc>统一透视的房间：收敛的地板缝、实木柜台、纸牌展品与黄铜支架、柜台后的店员</desc>
        <defs>
          <linearGradient id="poster-wood" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0%" className="poster-stop-wood-top-hi" />
            <stop offset="52%" className="poster-stop-wood-top" />
            <stop offset="100%" className="poster-stop-wood-top-lo" />
          </linearGradient>
          <linearGradient id="poster-wood-face" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0%" className="poster-stop-wood-face" />
            <stop offset="100%" className="poster-stop-wood-face-lo" />
          </linearGradient>
          <linearGradient id="poster-brass" x1="0" y1="0" x2="1" y2="0">
            <stop offset="0%" className="poster-stop-brass" />
            <stop offset="45%" className="poster-stop-brass-hi" />
            <stop offset="100%" className="poster-stop-brass" />
          </linearGradient>
          <linearGradient id="poster-paper" x1="0" y1="0" x2="0" y2="1">
            <stop offset="0%" className="poster-stop-paper" />
            <stop offset="100%" className="poster-stop-paper-edge" />
          </linearGradient>
          <radialGradient id="poster-light" cx="30%" cy="18%" r="78%">
            <stop offset="0%" className="poster-stop-light" />
            <stop offset="100%" className="poster-stop-light-fade" />
          </radialGradient>
          <clipPath id="poster-floor-clip">
            <polygon points="0,900 1440,900 1060,610 380,610" />
          </clipPath>
        </defs>

        {/* 一间房、一个消失点：天花 / 侧墙低对比，墙地交线藏在柜台后 */}
        <polygon className="poster__ceiling" points="0,0 1440,0 1060,150 380,150" />
        <polygon className="poster__side-l" points="0,0 380,150 380,610 0,900" />
        <polygon className="poster__side-r" points="1440,0 1060,150 1060,610 1440,900" />
        <rect className="poster__wall" x={380} y={150} width={680} height={460} />
        <rect className="poster__wall-band" x={380} y={470} width={680} height={140} />

        {/* 技能板：后墙上沿的软木板横带 + 纸标签 */}
        <rect className="poster__skillboard" x={500} y={172} width={440} height={58} rx={4} />
        {Array.from({ length: 8 }, (_, i) => (
          <rect className="poster__skill-chip" key={i} x={512 + i * 54} y={186} width={44} height={30} rx={2} />
        ))}

        {/* 招牌 */}
        <rect className="poster__sign" x={585} y={300} width={270} height={72} rx={6} />
        <text className="poster__sign-text" x={720} y={346} textAnchor="middle">
          {SITE_NAME}
        </text>

        {/* 便签墙 → 碎碎念（后墙右上） */}
        <g className="poster__notes">
          {[
            [900, 250], [954, 268], [1002, 244], [928, 316], [986, 330], [1022, 292],
          ].map(([x, y], i) => (
            <rect className="poster__note" key={i} x={x} y={y} width={30} height={30} rx={2} />
          ))}
        </g>

        {/* 地板与收敛缝：所有纵缝都指向 VP，横缝随深度收窄 */}
        <polygon className="poster__floor" points="0,900 1440,900 1060,610 380,610" />
        <g clipPath="url(#poster-floor-clip)">
          {FLOOR_SEAM_BOTTOMS.map((bottom) => (
            <line
              className="poster__seam"
              key={bottom}
              x1={bottom}
              y1={900}
              x2={VP_X + (bottom - VP_X) * 0.22}
              y2={610}
            />
          ))}
          {[0.25, 0.5, 0.75].map((t) => {
            const y = 610 + t * 290;
            return (
              <line
                className="poster__seam poster__seam--cross"
                key={t}
                x1={380 - t * 380}
                y1={y}
                x2={1060 + t * 380}
                y2={y}
              />
            );
          })}
        </g>

        {/* 书架 → 文章（左侧墙） */}
        <g className="poster__shelf">
          <rect className="poster__shelf-body" x={48} y={330} width={230} height={300} rx={4} />
          {[400, 480, 560].map((y) => (
            <rect className="poster__shelf-rail" key={y} x={60} y={y} width={206} height={6} rx={2} />
          ))}
          {Array.from({ length: 12 }, (_, i) => (
            <rect
              className="poster__shelf-book"
              key={i}
              x={64 + (i % 6) * 34}
              y={i < 6 ? 352 : 432}
              width={22}
              height={i < 6 ? 44 : 44}
              rx={2}
            />
          ))}
        </g>

        {/* 店员：上半身站在柜台后、偏左；只做静态呈现，无眨眼/挥手。
            海报里的店员就是 reduced-motion 的静态等价物，沿用 ticket 09 的
            data-clerk-* 状态契约，让降级路径仍能被既有回归观察（不引入 3D 依赖）。 */}
        <g
          className="poster__clerk"
          data-clerk-mirror="true"
          data-clerk-reduced="true"
          data-clerk-gesture="idle"
          data-clerk-expression="calm"
          data-clerk-blink-count="0"
          data-clerk-wave-count="0"
        >
          <path
            className="poster__garment"
            d="M398 610 Q404 508 512 500 Q620 508 626 610 Z"
          />
          <path className="poster__apron" d="M452 610 L466 536 Q512 552 558 536 L572 610 Z" />
          <path className="poster__apron-fold" d="M512 552 L512 610 M482 560 L476 610 M542 560 L548 610" />
          <rect className="poster__skin-b" x={494} y={474} width={36} height={44} rx={14} />
          <ellipse className="poster__skin-a" cx={512} cy={452} rx={46} ry={54} />
          <path className="poster__hair" d="M466 448 Q470 388 512 392 Q560 392 558 450 Q548 418 518 420 Q494 408 466 448 Z" />
          <path className="poster__hair-hi" d="M486 414 Q512 400 540 416 Q516 410 486 414 Z" />
          <ellipse className="poster__eye-white" cx={496} cy={456} rx={9} ry={7} />
          <ellipse className="poster__eye-white" cx={530} cy={456} rx={9} ry={7} />
          <circle className="poster__eye-iris" cx={498} cy={456} r={4} />
          <circle className="poster__eye-iris" cx={532} cy={456} r={4} />
          <circle className="poster__eye-catch" cx={499.5} cy={454.5} r={1.4} />
          <circle className="poster__eye-catch" cx={533.5} cy={454.5} r={1.4} />
          <path className="poster__brow" d="M486 442 Q496 438 506 442 M518 442 Q528 438 538 442" />
          <path className="poster__nose" d="M512 460 L508 474 Q512 478 518 474" />
          <ellipse className="poster__blush" cx={482} cy={474} rx={8} ry={4} />
          <ellipse className="poster__blush" cx={542} cy={474} rx={8} ry={4} />
          <path className="poster__smile" d="M500 486 Q512 496 524 486" />
        </g>

        {/* 柜台：梯形台面 + 倒角高光 + 柜门立面 + 顶缘内阴影，显式榫接结构 */}
        <g className="poster__counter">
          <polygon className="poster__counter-top" points="420,610 1020,610 1160,670 280,670" />
          <polygon className="poster__wood-grain" points="420,610 1020,610 1160,670 280,670" />
          <rect className="poster__counter-top-hi" x={280} y={664} width={880} height={6} rx={2} />
          <rect className="poster__counter-top-lo" x={280} y={670} width={880} height={3} />
          <rect className="poster__counter-face" x={280} y={673} width={880} height={227} />
          <rect className="poster__counter-inner-shadow" x={280} y={673} width={880} height={14} />
          {[360, 640, 920].map((x) => (
            <g className="poster__panel" key={x}>
              <rect className="poster__panel-face" x={x} y={706} width={240} height={150} rx={4} />
              <rect className="poster__panel-inset" x={x + 10} y={716} width={220} height={130} rx={3} />
              <rect className="poster__panel-hi" x={x + 10} y={716} width={220} height={3} />
            </g>
          ))}
        </g>

        {/* 书堆 → 书籍（柜台左前） */}
        <g className="poster__book-stack">
          {[0, 1, 2].map((i) => (
            <rect
              className="poster__book"
              key={i}
              x={318 + (i % 2) * 6}
              y={630 - i * 11}
              width={96}
              height={11}
              rx={2}
            />
          ))}
        </g>

        {/* 五件展品：纸牌 + 黄铜支架 + 接触阴影；编号/名称/定位分行 */}
        {exhibits.map((exhibit, i) => (
          <Placard key={exhibit.id} x={EXHIBIT_X[i]} index={i} name={exhibit.name} tagline={exhibit.tagline} />
        ))}

        {/* 独立胸牌 → 关于：柜台左前方，不挂在店员身上 */}
        <g className="poster__badge">
          <ellipse className="poster__contact-shadow" cx={336} cy={700} rx={22} ry={5} />
          <rect className="poster__brass" x={334} y={656} width={4} height={42} rx={2} />
          <rect className="poster__paper" x={298} y={616} width={76} height={46} rx={3} />
          <circle className="poster__badge-dot" cx={312} cy={630} r={4} />
          <text className="poster__badge-text" x={322} y={636}>关于</text>
        </g>

        {/* 统一光 rig：左上午后侧光的光池 + 极淡颗粒，不用外部贴图 */}
        <rect className="poster__light" x={0} y={0} width={1440} height={900} />
        <rect className="poster__grain" x={0} y={0} width={1440} height={900} />
      </svg>
    </div>
  );
}
