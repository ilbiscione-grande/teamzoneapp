// Meta's standard events for Tacticsboard as the pixel sends them. The same
// names, ids and content values as the server (supabase/functions/_shared/meta_capi.ts),
// so Meta can match each pixel event with its server event by event_id.

export const content = {
  content_name: "Tacticsboard",
  content_category: "Football coaching software",
  ids: { product: "tacticsboard", month: "tacticsboard_monthly", year: "tacticsboard_yearly" },
} as const;

export type PixelEvent = "PageView" | "ViewContent" | "CompleteRegistration" | "InitiateCheckout" | "StartTrial";

/** A new event id in the server's format (tz_ and 32 hex digits). */
export const newEventId = () => `tz_${crypto.randomUUID().replace(/-/g, "")}`;
export const validEventId = (value: unknown): value is string => typeof value === "string" && /^tz_[0-9a-f]{32}$/.test(value);

export const viewContentData = () => ({
  content_type: "product",
  content_category: content.content_category,
  content_name: content.content_name,
  content_ids: [content.ids.product],
});

export const registrationData = () => ({ content_name: content.content_name, status: "completed" });
export const trialData = () => ({ content_name: content.content_name, content_ids: [content.ids.product] });

export function checkoutData(interval: "month" | "year", value: number | null, currency: string | null) {
  return {
    content_type: "product",
    content_name: content.content_name,
    content_ids: [content.ids[interval]],
    num_items: 1,
    ...(value && currency ? { value, currency } : {}),
  };
}
