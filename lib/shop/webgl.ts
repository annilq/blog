/* 店铺首屏 · WebGL 能力探测（单一事实源）
 * ---------------------------------------------------------------
 * 只在内存里建一个不入 DOM 的 canvas：--dump-dom 里看不到它，也不会产生
 * 第二份可见画面。ShopScene 的降级档位判定与 Scene 的 3D 挂载判定共用这一份，
 * 避免两处探测对同一台设备给出不同答案。
 */

export function probeWebGL(): boolean {
  if (typeof document === "undefined") return false;
  try {
    const probe = document.createElement("canvas");
    return !!(probe.getContext("webgl2") || probe.getContext("webgl"));
  } catch {
    return false;
  }
}
