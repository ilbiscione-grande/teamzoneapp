// InitiateCheckout for Meta once Stripe has made the Checkout session
// (docs/implementation/meta-conversions.md). The value is the first payment
// as Stripe's price and coupon give it, never anything from the browser. It
// is read alongside the session and bounded in time, and any failure only
// means no event: the checkout itself never waits on Meta.
import type { SupabaseClient } from "npm:@supabase/supabase-js@2.57.4";
import type Stripe from "npm:stripe@22.0.0";
import { checkoutValue, cleanContext, metaConfig } from "../_shared/meta_capi.ts";
import { clientAddress } from "../_shared/sign_in_limits.ts";

const withTimeout = <T>(promise: Promise<T>, ms: number) =>
  Promise.race([promise, new Promise<null>((resolve) => setTimeout(() => resolve(null), ms))]);

/// Starts reading the price and coupon, or nothing when tracking is off.
export function readCheckoutValue(stripe: Stripe, priceRef: string, couponRef: string | null) {
  if (!metaConfig((name) => Deno.env.get(name)).enabled) return Promise.resolve(null);
  return withTimeout(
    Promise.all([
      stripe.prices.retrieve(priceRef),
      couponRef ? stripe.coupons.retrieve(couponRef) : Promise.resolve(null),
    ]).then(([price, coupon]) => checkoutValue(price, coupon)),
    2500,
  ).catch(() => null);
}

/// Queues the event when the person allows it; returns the pixel's event_id.
export async function recordCheckoutEvent(
  admin: SupabaseClient,
  request: Request,
  checkoutRequestId: string,
  value: { value: number; currency: string } | null,
  origin: string,
  livemode: boolean,
): Promise<string | null> {
  if (!value) return null;
  try {
    const { data } = await withTimeout(
      Promise.resolve(admin.schema("api").rpc("record_tacticsboard_checkout_event", {
        target_checkout_request_id: checkoutRequestId,
        value: value.value,
        currency: value.currency,
        source_url: `${origin}/konto`,
        context: cleanContext({
          client_ip_address: clientAddress(request.headers),
          client_user_agent: request.headers.get("user-agent"),
        }),
        livemode,
      })),
      1500,
    ) ?? { data: null };
    return typeof data === "string" ? data : null;
  } catch {
    return null;
  }
}
