/* 店员 3D 控制器与镜像的 TypeScript 声明（ticket 09）。 */
export type Gesture = "idle" | "look" | "point" | "wave";
export type Expression = "calm" | "smile" | "blink";
export type Hover = "none" | "clerk" | "exhibit";

export interface ClerkState {
  gesture: Gesture;
  expression: Expression;
  lookX: number;
  lookY: number;
  pointIndex: number | null;
  hover: Hover;
  nodding: boolean;
  shrugging: boolean;
  waving: boolean;
  blinkUntil: number;
  smileUntil: number;
  waveUntil: number;
  nodUntil: number;
  shrugUntil: number;
  blinkCount: number;
  waveCount: number;
  nodCount: number;
  shrugCount: number;
  clickTimes: number[];
  shrugCooldownUntil: number;
  idleSince: number;
  idleWaveDone: boolean;
  reduced: boolean;
}

export type ClerkEvent =
  | { type: "HOVER_CLERK"; nx: number; ny: number }
  | { type: "HOVER_EXHIBIT"; index: number }
  | { type: "HOVER_NONE" }
  | { type: "CLICK_CLERK" }
  | { type: "CLICK_EXHIBIT" }
  | { type: "BLINK" }
  | { type: "TICK" }
  | { type: "SET_REDUCED"; reduced: boolean }
  | { type: "RESET" };

export const GESTURES: readonly Gesture[];
export const EXPRESSIONS: readonly Expression[];
export const CLERK_TIMING: Readonly<{
  blinkMin: number;
  blinkMax: number;
  blinkDuration: number;
  smileDuration: number;
  waveDuration: number;
  nodDuration: number;
  shrugDuration: number;
  clickWindow: number;
  shrugCooldown: number;
  idleWaveMs: number;
  maxLook: number;
}>;

export function createClerkState(): ClerkState;
export const initialClerkState: Readonly<ClerkState>;
export function clerkTransition(prev: ClerkState, event: ClerkEvent, now: number): ClerkState;
