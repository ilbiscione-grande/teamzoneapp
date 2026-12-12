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

// Inbjudan via e-post (migration 20270529090000). Two modes:
// - issue (20270603090000): the app sends who and the address; this makes the
//   code, issues the invitation as the signed-in leader and mails it. The
//   leader never sees the code, so an account made from it needs no
//   verification e-mail (invitation-signup).
// - remind (20270608090000): the app sends a waiting invitation; this mails
//   a new code to the same address, at the earliest 24 hours after the last.
// - the app sends a code it made itself (club register, older apps).
// The checks run as the leader (the right to invite, the address belongs to
// the invitation, send limits). The code and the address are never logged.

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
  const reminding = input?.mode === "remind";
  const issuing = input?.mode === "issue" || reminding;
  const previousInviteId = typeof input?.invite_id === "string" ? input.invite_id : "";
  let recipient = typeof input?.email === "string" ? input.email.trim().toLowerCase() : "";
  const uuidPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
  const kind = input?.kind === "guardian" ? "guardian" : "targeted";
  const personId = typeof input?.person_id === "string" ? input.person_id : "";
  const childId = typeof input?.child_person_id === "string" ? input.child_person_id : null;
  // A new code: two random UUIDs, like the ones the app makes.
  const token = issuing
    ? `${crypto.randomUUID()}${crypto.randomUUID()}`
    : typeof input?.token === "string" ? input.token.trim() : "";
  if (
    token.length < 32 || token.length > 512 ||
    (reminding
      ? !uuidPattern.test(previousInviteId)
      : !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(recipient)) ||
    (issuing && !reminding && (!uuidPattern.test(personId) ||
      (kind === "guardian" ? childId === null || !uuidPattern.test(childId) : childId !== null)))
  ) {
    return respond({ status: "invalid" }, 400);
  }

  const userClient = createClient(url, publishableKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const service = createClient(url, serviceSecret, { auth: { persistSession: false } });
  let prepared: unknown = null;
  let error: { code?: string } | null = null;
  if (issuing) {
    const { data: userData, error: userError } = await userClient.auth.getUser();
    if (userError || !userData?.user) return respond({ status: "not_signed_in" }, 401);
    const result = reminding
      ? await service.schema("api").rpc("issue_reminder_invitation", {
        actor_profile_id: userData.user.id,
        previous_invite_id: previousInviteId,
        raw_token: token,
      })
      : await service.schema("api").rpc("issue_mailed_invitation", {
        actor_profile_id: userData.user.id,
        invite_kind: kind,
        target_person_id: personId,
        child_person_id: childId,
        recipient_email: recipient,
        raw_token: token,
      });
    prepared = result.data;
    error = result.error;
  } else {
    const result = await userClient.schema("api").rpc("prepare_invitation_email", {
      raw_token: token,
      recipient_email: recipient,
    });
    prepared = result.data;
    error = result.error;
  }
  if (error || !prepared || typeof prepared !== "object") {
    const status = error?.code === "PT429"
      ? "too_many"
      : error?.code === "42501"
      ? "not_found"
      : (error as { message?: string } | null)?.message === "too_soon"
      ? "too_soon"
      : "failed";
    sanitizedLog("invitation.email.refused", "warning", requestId, {
      component: "invitation_email",
      operation: "prepare",
      error_type: error?.code ?? "invalid",
    });
    return respond(
      { status },
      status === "too_many" ? 429 : status === "not_found" ? 404 : status === "too_soon" ? 409 : 500,
    );
  }

  const item = prepared as Record<string, unknown>;
  if (reminding) {
    recipient = typeof item.recipient_email === "string" ? item.recipient_email.trim().toLowerCase() : "";
    if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(recipient)) return respond({ status: "failed" }, 500);
  }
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
    // The six-character code; the long one only if it has none.
    code: typeof item.short_code === "string" ? item.short_code : token,
    reminder: reminding,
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
