import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2.57.4";
import {
  correlationId,
  sanitizedLog,
  withCorrelation,
} from "../_shared/observability.ts";
import {
  handoffKey,
  handoffWebOrigins,
  openHandoff,
  parseHandoffRequest,
  sealHandoff,
} from "../_shared/session_handoff.ts";

// TeamZone → Webtools sign-in (see _shared/session_handoff.ts). Neither the
// code nor the Auth token is ever logged.
const allowedOrigins = handoffWebOrigins(
  Deno.env.get("SUPABASE_URL"),
  Deno.env.get("TEAMZONE_EXTRA_WEB_ORIGINS"),
);

function corsHeaders(origin: string | null): Record<string, string> {
  const headers: Record<string, string> = {
    "access-control-allow-headers":
      "authorization, apikey, content-type, x-client-info",
    "access-control-allow-methods": "POST, OPTIONS",
    "cache-control": "no-store",
    "vary": "Origin",
  };
  if (origin && allowedOrigins.has(origin)) {
    headers["access-control-allow-origin"] = origin;
  }
  return headers;
}

Deno.serve(async (request) => {
  const requestId = correlationId(request);
  const origin = request.headers.get("origin");
  const headers = corsHeaders(origin);
  const respond = (body: unknown, status: number) =>
    withCorrelation(
      new Response(JSON.stringify(body), {
        status,
        headers: { ...headers, "content-type": "application/json" },
      }),
      requestId,
    );

  // The Android app sends no Origin; a browser elsewhere is turned away.
  if (origin && !allowedOrigins.has(origin)) {
    return respond({ error: "request_rejected" }, 403);
  }
  if (request.method === "OPTIONS") return new Response("ok", { headers });
  if (request.method !== "POST") {
    return respond({ error: "method_not_allowed" }, 405);
  }

  const url = Deno.env.get("SUPABASE_URL");
  const secretKeys = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") ?? "{}");
  const serviceSecret = secretKeys.default ??
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !serviceSecret) {
    sanitizedLog("session_handoff.unavailable", "error", requestId, {
      component: "session_handoff",
      error_type: "configuration",
    });
    return respond({ error: "unavailable" }, 503);
  }

  let parsed;
  try {
    parsed = parseHandoffRequest(await request.json());
  } catch {
    parsed = null;
  }
  if (!parsed) return respond({ error: "invalid_request" }, 400);

  const admin = createClient(url, serviceSecret, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const key = await handoffKey(serviceSecret);
  const now = Math.floor(Date.now() / 1000);

  if (parsed.action === "redeem") {
    const payload = await openHandoff(key, parsed.code, now);
    if (!payload) {
      sanitizedLog("session_handoff.redeem_rejected", "info", requestId, {
        component: "session_handoff",
      });
      return respond({ error: "invalid_or_expired" }, 410);
    }
    // The browser trades the token for a session with verifyOtp; Auth
    // accepts it once.
    return respond(
      { token_hash: payload.tokenHash, user_id: payload.userId },
      200,
    );
  }

  const authorization = request.headers.get("authorization") ?? "";
  const jwt = authorization.replace(/^Bearer\s+/i, "");
  if (!jwt) return respond({ error: "not_signed_in" }, 401);
  const { data: user } = await admin.auth.getUser(jwt);
  const email = user?.user?.email;
  if (!user?.user || user.user.is_anonymous || !email) {
    return respond({ error: "not_signed_in" }, 401);
  }
  const { data: link, error } = await admin.auth.admin.generateLink({
    type: "magiclink",
    email,
  });
  const tokenHash = link?.properties?.hashed_token;
  if (error || !tokenHash) {
    sanitizedLog("session_handoff.create_failed", "warning", requestId, {
      component: "session_handoff",
      error_type: error?.code ?? "no_token",
    });
    return respond({ error: "unavailable" }, 503);
  }
  const code = await sealHandoff(
    key,
    { tokenHash, userId: user.user.id },
    now,
  );
  return respond({ code }, 200);
});
