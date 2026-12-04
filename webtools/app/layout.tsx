import { Barlow_Condensed, Inter } from "next/font/google";
import "./globals.css";
import { AccountProvider } from "../components/account";
import { LanguageProvider } from "../components/language";
import { MarketingProvider } from "../components/marketing/marketing.tsx";
import { Footer, Header } from "../components/shell";
import { UsageTracker } from "../components/usage-tracker";
import { englishOpen, serverLocale, serverT } from "../lib/i18n/server";

const display = Barlow_Condensed({ subsets: ["latin"], weight: ["600", "700", "800"], variable: "--wt-display", display: "swap" });
const body = Inter({ subsets: ["latin"], variable: "--wt-body", display: "swap" });

export async function generateMetadata() {
  const t = await serverT();
  return {
    title: { default: "TeamZone Webtools", template: "%s | TeamZone Webtools" },
    description: t("Verktyg för lag och klubbar: taktiktavla, videoanalys, bokningar och turneringar, med ditt TeamZone-konto."),
    // Only the product page is for search engines; it says so itself.
    robots: { index: false, follow: false },
  };
}

export default async function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  const locale = await serverLocale();
  return (
    <html lang={locale} className={`${display.variable} ${body.variable}`} suppressHydrationWarning>
      <body>
        <LanguageProvider locale={locale} switchable={englishOpen()}>
          <AccountProvider>
            <MarketingProvider>
              <UsageTracker />
              <div className="wt-shell">
                <Header />
                <main className="wt-main">{children}</main>
                <Footer />
              </div>
            </MarketingProvider>
          </AccountProvider>
        </LanguageProvider>
      </body>
    </html>
  );
}
