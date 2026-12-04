// Paid invoices that the webhook could not save (Stripe gives up retrying
// after a day with us, docs/implementation/meta-conversions.md) are read
// again from Stripe once a day. Each goes through the same database function
// as the webhook, so nothing already known is made twice (the same unique
// keys), consent and blocks are checked as always, and Meta's 7-day limit
// holds. Only Tacticsboard's invoice.paid events from the last six days.
import type { SupabaseClient } from "npm:@supabase/supabase-js@2.57.4";
import Stripe from "npm:stripe@22.0.0";
import type { MetaConfig } from "../_shared/meta_capi.ts";
import { recordTacticsboardInvoice, tacticsboardInvoice } from "../_shared/meta_stripe.ts";
import { stripeKeyIsLive } from "../_shared/tacticsboard_billing.ts";
import { sanitizedLog } from "../_shared/observability.ts";

export const recoveryWindowSeconds = 6 * 24 * 3600;

type EventPage = { data: { type?: string; created?: number; livemode?: boolean; data?: { object?: unknown } }[]; has_more: boolean };
type ListEvents = (params: Record<string, unknown>) => Promise<EventPage>;

/// Walks Stripe's invoice.paid events and saves Tacticsboard's again.
export async function recoverInvoicesWith(
  listEvents: ListEvents,
  admin: SupabaseClient,
  requestId: string,
  now = Date.now(),
): Promise<{ seen: number; saved: number }> {
  let seen = 0, saved = 0, startingAfter: string | undefined;
  for (let page = 0; page < 20; page++) {
    const result = await listEvents({
      type: "invoice.paid",
      created: { gte: Math.floor(now / 1000) - recoveryWindowSeconds },
      limit: 100,
      ...(startingAfter ? { starting_after: startingAfter } : {}),
    });
    for (const event of result.data) {
      const invoice = tacticsboardInvoice(event);
      if (!invoice) continue;
      seen++;
      // Past the retry window by definition: a failure is logged, not retried here.
      const retry = await recordTacticsboardInvoice(admin, invoice, event.livemode === true, requestId, 0, now);
      if (!retry) saved++;
    }
    if (!result.has_more || result.data.length === 0) break;
    startingAfter = (result.data.at(-1) as { id?: string }).id;
  }
  return { seen, saved };
}

export async function recoverInvoices(admin: SupabaseClient, config: MetaConfig, requestId: string) {
  const stripeKey = Deno.env.get("STRIPE_SECRET_KEY") ?? "";
  if (!config.enabled || stripeKeyIsLive(stripeKey) === null) return { seen: 0, saved: 0, skipped: true };
  try {
    const stripe = new Stripe(stripeKey);
    const result = await recoverInvoicesWith(
      (params) => stripe.events.list(params as Stripe.EventListParams) as unknown as Promise<EventPage>,
      admin,
      requestId,
    );
    sanitizedLog("meta.recovery_completed", "info", requestId, { component: "meta", result: `seen_${result.seen}` });
    return result;
  } catch (error) {
    sanitizedLog("meta.recovery_failed", "error", requestId, {
      component: "meta",
      error_type: error instanceof Error ? error.name : "unknown",
    });
    return { seen: 0, saved: 0, failed: true };
  }
}
