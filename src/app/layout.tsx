import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: {
    default: "ShikshaVaani — मध्यप्रदेश के शिक्षकों की अपनी सूचना-सेवा",
    template: "%s | ShikshaVaani"
  },
  description: "मध्यप्रदेश के शिक्षकों के लिए शिक्षा विभाग के आदेश, ताज़ा अपडेट, सरल हिंदी व्याख्या और उपयोगी शैक्षणिक संसाधन।",
  metadataBase: new URL(process.env.NEXT_PUBLIC_SITE_URL || "https://shikshavaani.in"),
  openGraph: {
    title: "ShikshaVaani",
    description: "शिक्षकों तक सही सूचना, सरल भाषा में।",
    type: "website",
    locale: "hi_IN"
  }
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="hi">
      <body>{children}</body>
    </html>
  );
}
