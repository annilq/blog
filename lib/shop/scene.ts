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

/** 技能板标题与能力纸签：DOM 首屏与下方内容区共用同一份文案。
 *  这里只放面向访客的文案；「不单卖 / 不是展品」等实施规则留在 GLOSSARY 与代码注释里。 */
export const SKILLBOARD_TITLE = "能力一览";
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
