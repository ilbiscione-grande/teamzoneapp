import type { NextConfig } from "next";

// Webtools signs in against TeamZone's Supabase from the browser, and live
// lessons use its Realtime over a WebSocket; nothing else may be reached
// from the page.
const accountApiOrigin = process.env.SUPABASE_URL && /^https:\/\/[a-z0-9]+\.supabase\.co$/.test(process.env.SUPABASE_URL)
  ? process.env.SUPABASE_URL : "";
const realtimeOrigin = accountApiOrigin.replace(/^https:/, "wss:");
// The Meta Pixel (docs/implementation/meta-conversions.md), allowed only when
// its id is set at build time. It still loads only after consent.
const meta = /^\d{5,20}$/.test(process.env.META_PIXEL_ID ?? "");
const metaScript = meta ? " https://connect.facebook.net" : "";
const metaImage = meta ? " https://www.facebook.com" : "";
const metaConnect = meta ? " https://www.facebook.com https://connect.facebook.net" : "";

const securityHeaders = [
  { key: "X-Content-Type-Options", value: "nosniff" },
  { key: "Referrer-Policy", value: "strict-origin-when-cross-origin" },
  { key: "X-Frame-Options", value: "DENY" },
  { key: "Strict-Transport-Security", value: "max-age=31536000; includeSubDomains" },
  { key: "Cross-Origin-Opener-Policy", value: "same-origin" },
  { key: "Permissions-Policy", value: "camera=(), microphone=(), geolocation=()" },
  {
    key: "Content-Security-Policy",
    // Development needs eval for React's debugging; production never does.
    value: `default-src 'self'; img-src 'self' data:${metaImage}; style-src 'self' 'unsafe-inline'; base-uri 'none'; frame-ancestors 'none'; form-action 'self'; object-src 'none'; script-src 'self' 'unsafe-inline'${metaScript}${process.env.NODE_ENV === "production" ? "" : " 'unsafe-eval'"}; connect-src 'self' ${accountApiOrigin} ${realtimeOrigin}${metaConnect}${process.env.NODE_ENV === "production" ? "" : " ws:"}`,
  },
];

const nextConfig: NextConfig = {
  poweredByHeader: false,
  // The title and preview picture always in <head>, never streamed in later: a chat's link
  // preview (WhatsApp) reads only the start of a page, and telling its fetch apart by its
  // user agent missed every other time on the hosting.
  htmlLimitedBots: /.*/,
  async headers() {
    return [
      { source: "/:path*", headers: securityHeaders },
      { source: "/api/:path*", headers: [{ key: "Cache-Control", value: "no-store" }] },
    ];
  },
};

export default nextConfig;
