// A board's video as a list of pictures, one per video frame: where the
// playhead stands in each and whether it plays there. Made ahead of time, so
// the video is drawn picture by picture at its own pace and every move comes
// out even, however long the computer takes over each picture.
import type { Frame } from "./model.ts";
import { playheadAt } from "./timeline.ts";

/** How long the first frame stands still, and the last, in milliseconds. */
export const HOLD_FIRST = 500;
export const HOLD_LAST = 600;
/** Step by step: how long each frame between stands still. */
export const HOLD_STEP = 1500;

export type Shot = { playhead: number; playing: boolean };

/** Never longer than ten minutes, whatever the board says. */
const LONGEST = 10 * 60 * 1000;

/** The pictures of the board played once from the start, at a speed, `fps` a second. */
export function videoSchedule(frames: Frame[], { speed = 1, stepwise = false, fps = 30 } = {}): Shot[] {
  const shots: Shot[] = [];
  if (frames.length < 2) return shots;
  const pace = speed > 0 ? speed : 1;
  const per = 1000 / fps;
  const limit = Math.ceil(LONGEST / per);
  const last = frames.length - 1;
  const hold = (ms: number, playhead: number) => {
    for (let n = Math.round(ms / per); n > 0 && shots.length < limit; n--) shots.push({ playhead, playing: false });
  };
  const play = (from: number, to: number) => {
    for (let time = 0; shots.length < limit; time += per) {
      const playhead = playheadAt(frames, time, pace, false, from);
      if (playhead === null || playhead >= to) return;
      shots.push({ playhead, playing: true });
    }
  };
  hold(HOLD_FIRST, 0);
  if (stepwise) {
    for (let index = 0; index < last; index++) {
      play(index, index + 1);
      if (index + 1 < last) hold(HOLD_STEP, index + 1);
    }
  } else play(0, last);
  hold(HOLD_LAST, last);
  return shots;
}
