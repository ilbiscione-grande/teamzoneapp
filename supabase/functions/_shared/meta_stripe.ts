// invoice.paid for Tacticsboard, for Meta's Subscribe and Purchase only
// (docs/implementation/meta-conversions.md). The database decides whether it
// is a first payment, a renewal, a 0 kr trial invoice or a test payment, and
// whether the person allows it; this only picks the fields out of Stripe's
// invoice. Errors are logged by type and swallowed.
import type { SupabaseClient } from "npm:@supabase/supabase-js@2.57.4";
import { invoiceSubscription, metaConfig } from "./meta_capi.ts";
import { tacticsboardProduct } from "./tacticsboard_billing.ts";
import { sanitizedLog } from "./observability.ts";

export type TacticsboardInvoice = {
  invoice_ref: string;
  subscription_ref: string;
  checkout_request_id: string | null;
  price_ref: string | null;
  amount_paid: number;
  currency: string;
  billing_reason: string | null;
  paid_at: number;
};

/// The paid invoice of a Tacticsboard subscription, or null for anything else.
export function tacticsboardInvoice(event: { type?: string; created?: number; data?: { object?: unknown } }): TacticsboardInvoice | null {
  if (event.type !== "invoice.paid") return null;
  const invoice = event.data?.object as Record<string, unknown> | undefined;
  if (!invoice || typeof invoice.id !== "string") return null;
  const { subscription, metadata } = invoiceSubscription(invoice);
  if (!subscription || metadata.teamzone_product !== tacticsboardProduct) return null;
  const line = ((invoice.lines as { data?: Record<string, unknown>[] } | undefined)?.data ?? [])[0];
  const pricing = line?.pricing as { price_details?: { price?: unknown } } | undefined;
  const price = pricing?.price_details?.price ?? (line?.price as { id?: unknown } | undefined)?.id;
  const paidAt = (invoice.status_transitions as { paid_at?: unknown } | undefined)?.paid_at;
  return {
    invoice_ref: invoice.id,
    subscription_ref: subscription,
    checkout_request_id: typeof metadata.checkout_request_id === "string" ? metadata.checkout_request_id : null,
    price_ref: typeof price === "string" ? price : null,
    amount_paid: typeof invoice.amount_paid === "number" ? invoice.amount_paid : 0,
    currency: typeof invoice.currency === "string" ? invoice.currency : "",
    billing_reason: typeof invoice.billing_reason === "string" ? invoice.billing_reason : null,
    paid_at: typeof paidAt === "number" ? paidAt : event.created ?? 0,
  };
}

/// Stripe retries for up to three days. A database error within the first
/// day asks for a retry, so a short outage loses no conversion; after that
/// the event is given up (Meta takes at most 7 days anyway), so the endpoint
/// that billing depends on never keeps failing over marketing.
export const retryWindowSeconds = 24 * 3600;

/// True when the webhook should answer 500 so that Stripe tries again.
export async function recordTacticsboardInvoice(
  client: SupabaseClient,
  invoice: TacticsboardInvoice,
  livemode: boolean,
  requestId: string,
  eventCreated: number,
  now = Date.now(),
): Promise<boolean> {
  // Called even with tracking off, so the first payment of each subscription
  // is known when it is turned on; the worker cancels what is queued then.
  const config = metaConfig((name) => Deno.env.get(name));
  try {
    const { error } = await client.schema("api").rpc("record_tacticsboard_invoice_paid", {
      ...invoice,
      livemode,
      track_renewals: config.trackRenewals,
      allow_test: config.testEventCode !== null,
      source_url: "https://webtools.teamzoneapp.se/konto",
    });
    if (error) throw new Error(error.code ?? "database");
    return false;
  } catch (error) {
    const retry = now / 1000 - eventCreated < retryWindowSeconds;
    sanitizedLog("meta.invoice_failed", "error", requestId, {
      component: "meta",
      error_type: error instanceof Error ? error.message : "unknown",
      result: retry ? "retry" : "given_up",
    });
    return retry;
  }
}
