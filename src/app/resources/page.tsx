import type { Metadata } from "next";
import Link from "next/link";
import { PublicPageLayout } from "../../components/public-shell";

export const metadata: Metadata = {
  title: "संसाधन पुस्तकालय",
  description: "शिक्षकों के लिए चुनी हुई अध्ययन और शिक्षण सामग्री।"
};

export default function ResourcesPage() {
  return (
    <PublicPageLayout>
      <div className="container page-content">
        <div className="page-breadcrumb"><Link href="/">मुखपृष्ठ</Link><span>/</span><strong>संसाधन पुस्तकालय</strong></div>
        <div className="page-kicker">पढ़ने और पढ़ाने के लिए</div>
        <h1 className="page-title">संसाधन पुस्तकालय</h1>
        <p className="page-description">नोट्स, कार्यपत्रक, प्रश्नपत्र और शिक्षण सामग्री को विषय, स्तर और सामग्री के प्रकार के अनुसार व्यवस्थित किया जाएगा।</p>
        <section className="page-card">
          <div className="page-empty"><strong>संसाधन संग्रह तैयार किया जा रहा है</strong><p>कोई भी सामग्री तभी उपलब्ध कराई जाएगी जब उसका मूल स्रोत, उपयोग-अधिकार/लाइसेंस और संस्करण स्पष्ट हो।</p></div>
        </section>
        <div className="page-inline-links"><Link href="/category/learning-resources">नोट्स एवं अधिगम संसाधन</Link><Link href="/search">विषय खोजें</Link></div>
      </div>
    </PublicPageLayout>
  );
}
