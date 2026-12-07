import type { Metadata } from "next";
import "./globals.css";
import { SITE, THEME_KEY } from "@/lib/site";

const siteUrl = process.env.NEXT_PUBLIC_SITE_URL ?? "http://localhost:3000";

export const metadata: Metadata = {
  metadataBase: new URL(siteUrl),
  title: `${SITE.name} · ${SITE.tagline}`,
  description: SITE.description,
  applicationName: SITE.name,
  icons: {
    icon: "/icon.png",
    apple: "/apple-icon.png",
  },
  openGraph: {
    type: "website",
    locale: "zh_CN",
    title: `${SITE.name} · ${SITE.tagline}`,
    description: SITE.description,
    siteName: SITE.name,
    images: [
      {
        url: "/og.jpg",
        width: 1200,
        height: 630,
        type: "image/jpeg",
        alt: `${SITE.name} · ${SITE.tagline}`,
      },
    ],
  },
  twitter: {
    card: "summary_large_image",
    title: `${SITE.name} · ${SITE.tagline}`,
    description: SITE.description,
    images: ["/og.jpg"],
  },
};

const themeScript = `(() => {
  const root = document.documentElement;
  root.dataset.systemTheme = matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light";
  try {
    const theme = localStorage.getItem(${JSON.stringify(THEME_KEY)});
    if (theme === "light" || theme === "dark") {
      root.dataset.theme = theme;
    }
  } catch {}
})();`;

const jsonLd = {
  "@context": "https://schema.org",
  "@type": "SoftwareApplication",
  name: SITE.name,
  applicationCategory: "DeveloperApplication",
  operatingSystem: "macOS 14+",
  description: SITE.description,
  offers: {
    "@type": "Offer",
    price: "0",
    priceCurrency: "CNY",
  },
};

export default function RootLayout({ children }: LayoutProps<"/">) {
  return (
    <html lang="zh-CN" suppressHydrationWarning>
      <head>
        <script dangerouslySetInnerHTML={{ __html: themeScript }} />
        <script
          type="application/ld+json"
          dangerouslySetInnerHTML={{ __html: JSON.stringify(jsonLd) }}
        />
      </head>
      <body>
        <a href="#content" className="skip-link">
          跳到内容
        </a>
        {children}
      </body>
    </html>
  );
}
