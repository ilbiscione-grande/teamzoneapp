import { assert, assertEquals } from "jsr:@std/assert@1.0.14";
import {
  handoffKey,
  handoffLifetimeSeconds,
  handoffWebOrigins,
  openHandoff,
  parseHandoffRequest,
  sealHandoff,
} from "../_shared/session_handoff.ts";

const payload = { tokenHash: "a".repeat(56), userId: crypto.randomUUID() };

Deno.test("a code opens to its payload within its lifetime", async () => {
  const key = await handoffKey("secret-one");
  const code = await sealHandoff(key, payload, 1000);
  assert(/^[A-Za-z0-9_-]+$/.test(code));
  assert(!code.includes(payload.tokenHash));
  assertEquals(await openHandoff(key, code, 1000), payload);
  assertEquals(
    await openHandoff(key, code, 1000 + handoffLifetimeSeconds),
    payload,
  );
});

Deno.test("an expired, forged or foreign code opens to nothing", async () => {
  const key = await handoffKey("secret-one");
  const code = await sealHandoff(key, payload, 1000);
  assertEquals(
    await openHandoff(key, code, 1001 + handoffLifetimeSeconds),
    null,
  );
  const other = await handoffKey("secret-two");
  assertEquals(await openHandoff(other, code, 1000), null);
  const flipped = code.slice(0, -2) + (code.endsWith("AA") ? "BB" : "AA");
  assertEquals(await openHandoff(key, flipped, 1000), null);
  assertEquals(await openHandoff(key, "not a code", 1000), null);
  assertEquals(await openHandoff(key, "", 1000), null);
});

Deno.test("two codes for the same payload differ", async () => {
  const key = await handoffKey("secret-one");
  const first = await sealHandoff(key, payload, 1000);
  const second = await sealHandoff(key, payload, 1000);
  assert(first !== second);
});

Deno.test("only create and redeem with a code are requests", () => {
  assertEquals(parseHandoffRequest({ action: "create" }), { action: "create" });
  assertEquals(parseHandoffRequest({ action: "redeem", code: "x" }), {
    action: "redeem",
    code: "x",
  });
  assertEquals(parseHandoffRequest({ action: "redeem" }), null);
  assertEquals(
    parseHandoffRequest({ action: "redeem", code: "x".repeat(401) }),
    null,
  );
  assertEquals(parseHandoffRequest({ action: "delete" }), null);
  assertEquals(parseHandoffRequest([]), null);
  assertEquals(parseHandoffRequest(null), null);
});

Deno.test("each project allows only its own app and Webtools", () => {
  const live = handoffWebOrigins(
    "https://zfxcblgnemuenaqjkaic.supabase.co",
    undefined,
  );
  assert(live.has("https://app.teamzoneapp.se"));
  assert(live.has("https://webtools.teamzoneapp.se"));
  assert(!live.has("https://test.teamzoneapp.se"));
  const test = handoffWebOrigins(
    "https://hgcshgunvooyudvrcpig.supabase.co",
    "http://localhost:3000, javascript:alert(1)",
  );
  assert(test.has("https://test.teamzoneapp.se"));
  assert(test.has("http://localhost:3000"));
  assert(!test.has("https://app.teamzoneapp.se"));
  assertEquals(handoffWebOrigins(undefined, undefined).size, 0);
});
