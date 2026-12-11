import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2.57.4";
import {
  correlationId,
  sanitizedLog,
  withCorrelation,
} from "../_shared/observability.ts";
import { allowedWebOrigins as webOrigins } from "../_shared/sign_in_limits.ts";
import { passwordProblem } from "../_shared/invitation_mail.ts";

// Konto direkt från inbjudan (migration 20270603090000). The code of a mailed
// invitation was made by TeamZone and only sent to the recipient's address,
// so whoever has it reads mail to that address: the account is created
// already verified, for that address only. The app then signs in and the
// invitation is accepted as usual. Codes a leader could see never get here
// (api.invitation_signup_target answers invalid), and an address that
// already has an account is refused. The code, the address and the password
// are never logged.

const allowedOrigins = webOrigins(
  Deno.env.get("TEAMZONE_EXTRA_WEB_ORIGINS"),
  ["https://app.teamzoneapp.se"],
);
if (Deno.env.get("SUPABASE_URL") === "https://hgcshgunvooyudvrcpig.supabase.co") {
  allowedOrigins.add("https://test.teamzoneapp.se");
}

function corsHeaders(origin: string | null): Record<string, string> {
  const headers: Record<string, string> = {
    "access-control-allow-headers": "authorization, apikey, content-type, x-client-info",
    "access-control-allow-methods": "POST, OPTIONS",
    "cache-control": "no-store",
    "vary": "Origin",
  };
  if (origin && allowedOrigins.has(origin)) headers["access-control-allow-origin"] = origin;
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
  // The mobile app sends no Origin; a browser must come from the app.
  if (origin && !allowedOrigins.has(origin)) return respond({ status: "not_allowed" }, 403);
  if (request.method === "OPTIONS") return new Response("ok", { headers });
  if (request.method !== "POST") return respond({ status: "invalid" }, 405);

  const url = Deno.env.get("SUPABASE_URL");
  const secretKeys = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") ?? "{}");
  const serviceSecret = secretKeys.default ?? Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !serviceSecret) {
    sanitizedLog("invitation.signup.unavailable", "error", requestId, {
      component: "invitation_signup",
      error_type: "configuration",
    });
    return respond({ status: "unavailable" }, 503);
  }

  let input: Record<string, unknown> | null = null;
  try {
    const parsed = await request.json();
    input = parsed && typeof parsed === "object" && !Array.isArray(parsed) ? parsed : null;
  } catch {
    input = null;
  }
  const token = typeof input?.token === "string" ? input.token.trim() : "";
  const password = typeof input?.password === "string" ? input.password : "";
  if (token.length < 32 || token.length > 512 || password.length > 200) {
    return respond({ status: "invalid" }, 400);
  }
  if (passwordProblem(password)) return respond({ status: "weak_password" }, 400);

  const service = createClient(url, serviceSecret, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: target, error: targetError } = await service.schema("api").rpc(
    "invitation_signup_target",
    { raw_token: token },
  );
  const email = !targetError && target && typeof target === "object" &&
      (target as Record<string, unknown>).status === "valid"
    ? String((target as Record<string, unknown>).email ?? "")
    : "";
  if (!email) {
    sanitizedLog("invitation.signup.refused", "warning", requestId, {
      component: "invitation_signup",
      error_type: targetError?.code ?? "invalid",
    });
    return respond({ status: "invalid" }, 404);
  }

  const { error } = await service.auth.admin.createUser({
    email,
    password,
    email_confirm: true,
    user_metadata: { invited: true },
  });
  if (error) {
    const code = (error as { code?: string }).code ?? "";
    const status = code === "email_exists" || code === "user_already_exists"
      ? "account_exists"
      : code === "weak_password"
      ? "weak_password"
      : "failed";
    sanitizedLog("invitation.signup.failed", status === "failed" ? "error" : "warning", requestId, {
      component: "invitation_signup",
      error_type: code || "unknown",
    });
    return respond(
      { status },
      status === "account_exists" ? 409 : status === "weak_password" ? 400 : 500,
    );
  }
  sanitizedLog("invitation.signup.created", "info", requestId, {
    component: "invitation_signup",
    result: "created",
  });
  return respond({ status: "created" }, 200);
});
