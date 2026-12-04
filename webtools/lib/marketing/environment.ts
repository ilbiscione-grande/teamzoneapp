// Which Meta dataset this Webtools may use (docs/implementation/meta-conversions.md).
// Meta counts test events in a dataset's ads data, so the block goes both
// ways: production (WEBTOOLS_ENV=production) uses only production's dataset,
// and every other environment never does. The same rule is on the server
// (supabase/functions/_shared/meta_capi.ts, datasetAllowed).

export const productionMetaDatasetId = "1165728329270371";
/** "Teamzone Web - Test", the test environment's own dataset. */
export const testMetaDatasetId = "2734767356957604";

/** The pixel id for /api/config, or null: tracking off, or the wrong environment. */
export function metaPixelId(env: Record<string, string | undefined>): string | null {
  const id = env.META_PIXEL_ID ?? "";
  if (env.META_TRACKING_ENABLED !== "true" || !/^\d{5,20}$/.test(id)) return null;
  const production = env.WEBTOOLS_ENV === "production";
  return (production ? id === productionMetaDatasetId : id !== productionMetaDatasetId) ? id : null;
}

/**
 * Temporary, for the test period: outside production the pixel runs only in a
 * test session of a listed synthetic account (lib/marketing/test-session.ts).
 */
export const metaTestMode = (env: Record<string, string | undefined>) => env.WEBTOOLS_ENV !== "production";
