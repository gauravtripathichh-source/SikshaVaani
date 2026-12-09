import type { Metadata } from "next";
import Link from "next/link";
import { PublicPageLayout } from "../../components/public-shell";

export const metadata: Metadata = {
  title: "संपर्क",
  description: "ShikshaVaani की संपर्क सुविधा की वर्तमान स्थिति।"
};

export default function ContactPage() {
  return (
    <PublicPageLayout>
      <div className="container page-content">
        <div className="page-breadcrumb"><Link href="/">मुखपृष्ठ</Link><span>/</span><strong>संपर्क</strong></div>
        <div className="page-kicker">संपर्क एवं सुझाव</div>
        <h1 className="page-title">ShikshaVaani से संपर्क</h1>
        <p className="page-description">संपर्क सुविधा अभी तैयार की जा रही है।</p>
        <section className="page-card">
          <div className="page-callout"><strong>संपर्क चैनल अभी सक्रिय नहीं है</strong><p>इस समय इस वेबसाइट पर कोई सत्यापित ईमेल, फोन नंबर या संदेश-फॉर्म उपलब्ध नहीं कराया गया है। इसलिए कोई काल्पनिक संपर्क विवरण प्रकाशित नहीं किया गया है।</p></div>
          <p className="page-muted">आधिकारिक संपर्क माध्यम उपलब्ध होने और सत्यापित किए जाने के बाद इसी पृष्ठ पर प्रकाशित किया जाएगा।</p>
          <p><Link href="/corrections">सामग्री में गलती दिखे तो सुधार अनुरोध पृष्ठ की स्थिति देखें।</Link></p>
        </section>
      </div>
    </PublicPageLayout>
  );
}
