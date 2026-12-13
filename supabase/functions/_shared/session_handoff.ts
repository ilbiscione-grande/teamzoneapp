// Helpers for session-handoff: TeamZone hands its sign-in to Webtools
// (Tacticsboard) without a token in any address. The app asks for a code,
// opens Webtools with it in the address fragment, and Webtools trades it for
// a single-use Auth link token that only its own browser ever sees.
//
// The code is the Auth token sealed with AES-GCM under a key derived from the
// project's secret, with a 60-second expiry inside: useless after a minute,
// unreadable outside this function, and single-use because Auth consumes the
// token it carries. No table is needed.

/** How long a code can be traded, in seconds. */
export const handoffLifetimeSeconds = 60;

export type HandoffPayload = { tokenHash: string; userId: string };

const encoder = new TextEncoder();
const decoder = new TextDecoder();

/** The AES-GCM key for handoff codes, derived from the project's secret. */
export async function handoffKey(secret: string): Promise<CryptoKey> {
  const material = await crypto.subtle.importKey(
    "raw",
    encoder.encode(secret),
    "HKDF",
    false,
    ["deriveKey"],
  );
  return crypto.subtle.deriveKey(
    {
      name: "HKDF",
      hash: "SHA-256",
      salt: encoder.encode("teamzone-session-handoff"),
      info: encoder.encode("v1"),
    },
    material,
    { name: "AES-GCM", length: 256 },
    false,
    ["encrypt", "decrypt"],
  );
}

function toBase64Url(bytes: Uint8Array): string {
  let text = "";
  for (const byte of bytes) text += String.fromCharCode(byte);
  return btoa(text).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

function fromBase64Url(value: string): Uint8Array | null {
  if (!/^[A-Za-z0-9_-]{40,400}$/.test(value)) return null;
  try {
    const padded = value.replace(/-/g, "+").replace(/_/g, "/") +
      "=".repeat((4 - (value.length % 4)) % 4);
    return Uint8Array.from(atob(padded), (c) => c.charCodeAt(0));
  } catch {
    return null;
  }
}

/** A code that carries [payload] until [nowSeconds] + the lifetime. */
export async function sealHandoff(
  key: CryptoKey,
  payload: HandoffPayload,
  nowSeconds: number,
): Promise<string> {
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const plain = encoder.encode(JSON.stringify({
    h: payload.tokenHash,
    u: payload.userId,
    e: nowSeconds + handoffLifetimeSeconds,
  }));
  const sealed = new Uint8Array(
    await crypto.subtle.encrypt({ name: "AES-GCM", iv }, key, plain),
  );
  const out = new Uint8Array(iv.length + sealed.length);
  out.set(iv);
  out.set(sealed, iv.length);
  return toBase64Url(out);
}

/** The payload of a code, or null when it is malformed, forged or expired. */
export async function openHandoff(
  key: CryptoKey,
  code: string,
  nowSeconds: number,
): Promise<HandoffPayload | null> {
  const bytes = fromBase64Url(code);
  if (!bytes || bytes.length < 12 + 16 + 1) return null;
  let plain: ArrayBuffer;
  try {
    plain = await crypto.subtle.decrypt(
      { name: "AES-GCM", iv: bytes.slice(0, 12) },
      key,
      bytes.slice(12),
    );
  } catch {
    return null;
  }
  try {
    const value = JSON.parse(decoder.decode(plain));
    if (
      typeof value?.h !== "string" || typeof value?.u !== "string" ||
      typeof value?.e !== "number"
    ) return null;
    if (nowSeconds > value.e) return null;
    return { tokenHash: value.h, userId: value.u };
  } catch {
    return null;
  }
}

/** The request body: create (signed in, from TeamZone) or redeem (Webtools). */
export type HandoffRequest = { action: "create" } | {
  action: "redeem";
  code: string;
};

export function parseHandoffRequest(body: unknown): HandoffRequest | null {
  if (!body || typeof body !== "object" || Array.isArray(body)) return null;
  const { action, code } = body as Record<string, unknown>;
  if (action === "create") return { action };
  if (action === "redeem" && typeof code === "string" && code.length <= 400) {
    return { action, code };
  }
  return null;
}

/** TeamZone's web apps and Webtools, per project. */
export function handoffWebOrigins(
  supabaseUrl: string | undefined,
  extra: string | undefined,
): Set<string> {
  const origins = new Set<string>();
  if (supabaseUrl === "https://zfxcblgnemuenaqjkaic.supabase.co") {
    origins.add("https://app.teamzoneapp.se");
    origins.add("https://teamzoneapp-production.web.app");
    origins.add("https://webtools.teamzoneapp.se");
  }
  if (supabaseUrl === "https://hgcshgunvooyudvrcpig.supabase.co") {
    origins.add("https://test.teamzoneapp.se");
    origins.add(
      "https://teamzoneapp-webtools--teamzoneapp-b02a2.europe-west4.hosted.app",
    );
  }
  for (const value of (extra ?? "").split(",")) {
    const origin = value.trim();
    if (/^https?:\/\/[a-z0-9.-]+(:\d{1,5})?$/i.test(origin)) origins.add(origin);
  }
  return origins;
}
