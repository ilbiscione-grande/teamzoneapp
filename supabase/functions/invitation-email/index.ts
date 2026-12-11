import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2.57.4";
import {
  correlationId,
  sanitizedLog,
  withCorrelation,
} from "../_shared/observability.ts";
import { allowedWebOrigins as webOrigins } from "../_shared/sign_in_limits.ts";
import {
  appBaseUrl,
  displayName,
  invitationHtml,
  invitationSubject,
  invitationText,
  invitationUrl,
} from "../_shared/invitation_mail.ts";

// Inbjudan via e-post (migration 20270529090000): the app sends the code it
// just created and the address; this mails the invitation link. The leader's
// own session makes the checks (api.prepare_invitation_email: the right to
// invite, the address belongs to the invitation, send limits). The code and
// the address are never stored or logged.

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
  const publishableKey = Deno.env.get("SUPABASE_PUBLISHABLE_KEY") ?? Deno.env.get("SUPABASE_ANON_KEY");
  const secretKeys = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") ?? "{}");
  const serviceSecret = secretKeys.default ?? Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const resendKey = Deno.env.get("RESEND_API_KEY");
  const fromAddress = Deno.env.get("INVITATION_EMAIL_FROM_ADDRESS") ?? "inbjudan@teamzoneapp.se";
  const authorization = request.headers.get("authorization");
  if (!url || !publishableKey || !serviceSecret || !resendKey) {
    sanitizedLog("invitation.email.unavailable", "error", requestId, {
      component: "invitation_email",
      error_type: "configuration",
    });
    return respond({ status: "unavailable" }, 503);
  }
  if (!authorization) return respond({ status: "not_signed_in" }, 401);

  let input: Record<string, unknown> | null = null;
  try {
    const parsed = await request.json();
    input = parsed && typeof parsed === "object" && !Array.isArray(parsed) ? parsed : null;
  } catch {
    input = null;
  }
  const token = typeof input?.token === "string" ? input.token.trim() : "";
  const recipient = typeof input?.email === "string" ? input.email.trim().toLowerCase() : "";
  if (token.length < 32 || token.length > 512 || !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(recipient)) {
    return respond({ status: "invalid" }, 400);
  }

  const userClient = createClient(url, publishableKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: prepared, error } = await userClient.schema("api").rpc("prepare_invitation_email", {
    raw_token: token,
    recipient_email: recipient,
  });
  if (error || !prepared || typeof prepared !== "object") {
    const status = error?.code === "PT429" ? "too_many" : error?.code === "42501" ? "not_found" : "failed";
    sanitizedLog("invitation.email.refused", "warning", requestId, {
      component: "invitation_email",
      operation: "prepare",
      error_type: error?.code ?? "invalid",
    });
    return respond({ status }, status === "too_many" ? 429 : status === "not_found" ? 404 : 500);
  }

  const item = prepared as Record<string, unknown>;
  const emailId = String(item.email_id);
  const clubName = String(item.club_name ?? "");
  const teamName = typeof item.team_name === "string" ? item.team_name : null;
  const mail = {
    kind: item.kind === "guardian" ? "guardian" as const : "targeted" as const,
    clubName,
    teamName,
    personName: String(item.person_name ?? ""),
    childName: typeof item.child_name === "string" ? item.child_name : null,
    inviterName: typeof item.inviter_name === "string" ? item.inviter_name : null,
    expiresAt: String(item.expires_at ?? ""),
    link: invitationUrl(appBaseUrl(url), token),
    token,
  };

  let providerId: string | null = null;
  let errorCode: string | null = null;
  try {
    const response = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: {
        authorization: `Bearer ${resendKey}`,
        "content-type": "application/json",
        "idempotency-key": `teamzone-invitation-${emailId}`,
      },
      body: JSON.stringify({
        from: `"${displayName(`${teamName ?? clubName} via TeamZone`)}" <${fromAddress}>`,
        to: [recipient],
        subject: invitationSubject(mail),
        text: invitationText(mail),
        html: invitationHtml(mail),
      }),
    });
    if (response.ok) {
      const payload = await response.json().catch(() => ({}));
      providerId = typeof payload?.id === "string" ? payload.id : "sent";
    } else {
      const problem = await response.json().catch(() => ({})) as { name?: unknown; message?: unknown };
      const reason = [problem.name, problem.message]
        .filter((part): part is string => typeof part === "string")
        .join(": ")
        .replace(/[^\s<>"]+@[^\s<>"]+/g, "<adress>");
      errorCode = `provider_http_${response.status}${reason ? ` ${reason}` : ""}`.slice(0, 80);
    }
  } catch {
    errorCode = "provider_network_error";
  }

  const service = createClient(url, serviceSecret, { auth: { persistSession: false } });
  await service.schema("api").rpc("finish_invitation_email", {
    target_email_id: emailId,
    sent: providerId !== null,
    provider_id: providerId,
    error_code: errorCode,
  });
  sanitizedLog("invitation.email.completed", providerId ? "info" : "error", requestId, {
    component: "invitation_email",
    result: providerId ? "sent" : "failed",
    error_type: errorCode ?? undefined,
  });
  return providerId ? respond({ status: "sent" }, 200) : respond({ status: "failed" }, 502);
});
