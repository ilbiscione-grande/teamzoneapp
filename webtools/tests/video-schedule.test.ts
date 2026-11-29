import assert from "node:assert/strict";
import { test } from "node:test";
import { newFrame } from "../lib/tactics/document.ts";
import type { Frame } from "../lib/tactics/model.ts";
import { HOLD_FIRST, HOLD_LAST, HOLD_STEP, videoSchedule } from "../lib/tactics/video-schedule.ts";

const frame = (durationMs = 1000): Frame => ({ ...newFrame([]), durationMs });

test("the video's pictures are evenly spaced through the moves", () => {
  const frames = [frame(), frame(1000), frame(2000)];
  const shots = videoSchedule(frames, { fps: 30 });
  const playing = shots.filter(shot => shot.playing);
  // 3 seconds of moves at 30 a second, the holds before and after.
  assert.equal(playing.length, 90);
  assert.equal(shots.length, 90 + Math.round(HOLD_FIRST / (1000 / 30)) + Math.round(HOLD_LAST / (1000 / 30)));
  assert.equal(shots[0].playhead, 0);
  assert.equal(shots.at(-1)?.playhead, 2);
  // The first move takes 30 pictures, the second, twice as long, 60.
  assert.equal(playing.filter(shot => shot.playhead < 1).length, 30);
  for (let index = 1; index < playing.length; index++) assert.ok(playing[index].playhead > playing[index - 1].playhead);
});

test("faster plays in fewer pictures; step by step stands still on each frame between", () => {
  const frames = [frame(), frame(1000), frame(1000)];
  assert.equal(videoSchedule(frames, { fps: 30, speed: 2 }).filter(shot => shot.playing).length, 30);
  const stepwise = videoSchedule(frames, { fps: 30, stepwise: true });
  const still = stepwise.filter(shot => !shot.playing && shot.playhead === 1).length;
  assert.equal(still, Math.round(HOLD_STEP / (1000 / 30)));
  assert.deepEqual(videoSchedule([frame()], { fps: 30 }), []);
});
