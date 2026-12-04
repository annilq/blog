/* 店铺首屏 · 房间底图（ticket 02）
 * 唯一消失点 (720,560)：后墙、地面缝、侧墙色带全部收敛到同一点。
 * 墙地交线藏在柜台后；侧墙低对比，不抢五件展品。
 * 视觉值取自 docs/mockups/01-首屏构图.html，仅把渐变 id 加前缀避免与工单 09 的店员 SVG 撞名。 */
export default function RoomBackdrop() {
  return (
    <svg
      className="shop-room"
      viewBox="0 0 1440 900"
      preserveAspectRatio="xMidYMid slice"
      aria-hidden="true"
      focusable="false"
    >
      <defs>
        <linearGradient id="shop-wall-grad" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" stopColor="var(--wall-a)" />
          <stop offset="1" stopColor="var(--wall-b)" />
        </linearGradient>
        <linearGradient id="shop-floor-grad" x1="0" y1="0" x2="0" y2="1">
          <stop offset="0" stopColor="var(--floor-a)" />
          <stop offset="1" stopColor="var(--floor-b)" />
        </linearGradient>
        <linearGradient id="shop-side-l-grad" x1="0" y1="0" x2="1" y2="0">
          <stop offset="0" stopColor="var(--side-l)" />
          <stop offset="1" stopColor="var(--wall-b)" />
        </linearGradient>
        <linearGradient id="shop-side-r-grad" x1="1" y1="0" x2="0" y2="0">
          <stop offset="0" stopColor="var(--side-r)" />
          <stop offset="1" stopColor="var(--wall-b)" />
        </linearGradient>
        <radialGradient id="shop-pool-grad" cx="50%" cy="50%" r="50%">
          <stop offset="0" stopColor="var(--light)" stopOpacity=".52" />
          <stop offset="1" stopColor="var(--light)" stopOpacity="0" />
        </radialGradient>
        <radialGradient id="shop-vig-grad" cx="50%" cy="42%" r="72%">
          <stop offset=".52" stopColor="#000" stopOpacity="0" />
          <stop offset="1" stopColor="#000" stopOpacity=".15" />
        </radialGradient>
      </defs>

      {/* 后墙 / 地面 */}
      <rect width="1440" height="560" fill="url(#shop-wall-grad)" />
      <rect y="560" width="1440" height="340" fill="url(#shop-floor-grad)" />

      {/* 地板缝：全部收敛到消失点 */}
      <g stroke="var(--shop-shadow)" strokeOpacity=".11" strokeWidth="1">
        <line x1="720" y1="560" x2="-720" y2="900" />
        <line x1="720" y1="560" x2="-360" y2="900" />
        <line x1="720" y1="560" x2="0" y2="900" />
        <line x1="720" y1="560" x2="360" y2="900" />
        <line x1="720" y1="560" x2="1080" y2="900" />
        <line x1="720" y1="560" x2="1440" y2="900" />
        <line x1="720" y1="560" x2="1800" y2="900" />
        <line x1="720" y1="560" x2="2160" y2="900" />
      </g>
      <g stroke="var(--shop-shadow)" strokeOpacity=".07" strokeWidth="1">
        <line x1="0" y1="626" x2="1440" y2="626" />
        <line x1="0" y1="706" x2="1440" y2="706" />
        <line x1="0" y1="806" x2="1440" y2="806" />
      </g>

      {/* 两侧墙：竖向色带，只给尺度不抢戏 */}
      <path d="M0 0 H132 V560 H0 Z" fill="url(#shop-side-l-grad)" />
      <path d="M1440 0 H1308 V560 H1440 Z" fill="url(#shop-side-r-grad)" />

      {/* 踢脚线与挂画线：给墙面尺度 */}
      <path d="M146 546 H1294" stroke="var(--shop-shadow)" strokeOpacity=".16" strokeWidth="2" />
      <path d="M146 551 H1294" stroke="#fff" strokeOpacity=".30" strokeWidth="1" />
      <path d="M146 118 H1294" stroke="var(--shop-shadow)" strokeOpacity=".07" strokeWidth="1" />

      {/* 顶部光池 + 暗角 */}
      <ellipse cx="720" cy="648" rx="780" ry="196" fill="url(#shop-pool-grad)" />
      <rect width="1440" height="900" fill="url(#shop-vig-grad)" />
    </svg>
  );
}
