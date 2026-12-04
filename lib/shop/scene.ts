/* 店铺首屏 · 场景几何与文案的单一事实源
 * ---------------------------------------------------------------
 * 展品横向槽位只在这里定义一次（归一化 0..1），DOM 首屏、3D 场景与静态海报
 * 都从它派生各自需要的形态。lib/shop/* 不在 tailwind content 扫描范围内，
 * 这里只放纯数值与文案常量，不生成任何 CSS 工具类。
 */

/** 五件展品自左向右的归一化槽位（与确认稿 01-首屏构图.html 一致）。 */
export const EXHIBIT_SLOTS = [0.42, 0.54, 0.66, 0.78, 0.9] as const;

/** DOM 首屏的 CSS left 百分比形态。 */
export function exhibitSlotPercent(index: number): string {
  return `${EXHIBIT_SLOTS[index] * 100}%`;
}

/**
 * 静态海报（viewBox 1440×900）的像素形态。
 *
 * 注意不是 `slot * 1440`：海报里的展品只摆在柜台可见的一段，横向从 x=470
 * 到 x=1070，两端正好对应归一化槽位的首末值。用两端锚点做线性插值，
 * 才能在换成派生值后仍得到原来的 470/620/770/920/1070，视觉零位移。
 */
const POSTER_SLOT_FIRST_X = 470;
const POSTER_SLOT_LAST_X = 1070;

export function exhibitSlotPixel(index: number): number {
  const first = EXHIBIT_SLOTS[0];
  const last = EXHIBIT_SLOTS[EXHIBIT_SLOTS.length - 1];
  const ratio = (EXHIBIT_SLOTS[index] - first) / (last - first);
  return Math.round(POSTER_SLOT_FIRST_X + ratio * (POSTER_SLOT_LAST_X - POSTER_SLOT_FIRST_X));
}

/** 技能板标题与能力纸签：DOM 首屏与 3D 场景共用同一份文案。 */
export const SKILLBOARD_TITLE = "技能板 · 不单卖";
export const SKILL_CHIPS = [
  "React",
  "React Native",
  "TypeScript",
  "Node",
  "Flutter",
  "Python",
  "工程化",
  "性能优化",
] as const;
