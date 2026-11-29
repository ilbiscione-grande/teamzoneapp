// A canvas made into a video picture by picture, each with its own time, so
// the video plays evenly however long a picture took to draw. MP4 (H.264)
// where the browser can encode it, else WebM. Null where the browser has no
// video encoder (WebCodecs): then the recording is made as it plays.
import {
  BufferTarget, CanvasSource, getFirstEncodableVideoCodec, Mp4OutputFormat, Output, QUALITY_HIGH, WebMOutputFormat,
} from "mediabunny";

export type Encoder = {
  /** The canvas as it is now, as picture number `index`. */
  add: (index: number) => Promise<void>;
  finish: () => Promise<{ blob: Blob; extension: string }>;
  cancel: () => Promise<void>;
};

export async function startEncoder(canvas: HTMLCanvasElement, fps: number): Promise<Encoder | null> {
  if (typeof VideoEncoder === "undefined") return null;
  const size = { width: canvas.width, height: canvas.height, quality: QUALITY_HIGH };
  const avc = await getFirstEncodableVideoCodec(["avc"], size).catch(() => null);
  const codec = avc ?? await getFirstEncodableVideoCodec(["vp9", "vp8"], size).catch(() => null);
  if (!codec) return null;
  const mp4 = codec === "avc";
  const output = new Output({
    format: mp4 ? new Mp4OutputFormat({ fastStart: "in-memory" }) : new WebMOutputFormat(),
    target: new BufferTarget(),
  });
  const source = new CanvasSource(canvas, { codec, quality: QUALITY_HIGH, keyFrameInterval: 2 });
  output.addVideoTrack(source, { frameRate: fps });
  await output.start();
  return {
    add: index => source.add(index / fps, 1 / fps),
    finish: async () => {
      source.close();
      await output.finalize();
      const buffer = output.target.buffer;
      if (!buffer) throw new Error("The video came out empty.");
      return { blob: new Blob([buffer], { type: mp4 ? "video/mp4" : "video/webm" }), extension: mp4 ? "mp4" : "webm" };
    },
    cancel: () => output.cancel(),
  };
}
