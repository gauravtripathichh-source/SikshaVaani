import type { Metadata } from "next";
import Link from "next/link";
import { PublicPageLayout } from "../../components/public-shell";

export const metadata: Metadata = {
  title: "रिपोर्ट्स और स्रोत",
  description: "पहचाने जा सकने वाले प्रकाशकों की रिपोर्ट, स्पष्ट attribution और अलग आधिकारिक पुष्टि स्थिति के साथ।"
};

export default function ReportsPage() {
  return (
    <PublicPageLayout>
      <div className="container page-content">
        <div className="page-breadcrumb"><Link href="/">मुखपृष्ठ</Link><span>/</span><strong>रिपोर्ट्स और स्रोत</strong></div>
        <div className="page-kicker">मीडिया रिपोर्टिंग · आधिकारिक आदेश से अलग</div>
        <h1 className="page-title">रिपोर्ट्स और स्रोत</h1>
        <p className="page-description">यहाँ पहचाने जा सकने वाले समाचार प्रकाशकों की रिपोर्ट दी जा सकती हैं। रिपोर्ट का उल्लेख उसके मूल स्रोत के नाम से होगा; उसे विभागीय आदेश या सरकारी पुष्टि नहीं माना जाएगा।</p>

        <div className="page-callout page-callout-warning">
          <strong>महत्त्वपूर्ण: रिपोर्टेड सामग्री विभागीय आदेश नहीं है</strong>
          <p>किसी समाचार रिपोर्ट का प्रकाशित होना अपने-आप आधिकारिक पुष्टि नहीं है। पुष्टि, खंडन या बाद में मिली नई जानकारी की स्थिति अलग से दिखाई जाएगी।</p>
        </div>

        <section className="page-card" aria-labelledby="reported-items-heading">
          <div className="page-card-heading">
            <div>
              <h2 id="reported-items-heading">प्रकाशक-स्रोत वाली रिपोर्ट</h2>
              <p>केवल traceable publisher, मूल रिपोर्ट लिंक और संपादकीय जाँच के बाद</p>
            </div>
            <span className="page-status page-status-reported">रिपोर्टेड — पुष्टि लंबित</span>
          </div>
          <div className="page-empty">
            <strong>अभी कोई रिपोर्ट सूचीबद्ध नहीं है</strong>
            <p>जब कोई योग्य रिपोर्ट समीक्षा के बाद जोड़ी जाएगी, तो उसके साथ प्रकाशक, मूल लिंक, प्रकाशन समय और ShikshaVaani द्वारा अंतिम जाँच का समय दिखेगा। अभी कोई रिपोर्ट या स्रोत गढ़कर नहीं दिखाया जा रहा है।</p>
          </div>
        </section>

        <section className="page-card page-card-spaced" aria-labelledby="status-heading">
          <h2 id="status-heading">आधिकारिक पुष्टि की स्थिति कैसे पढ़ें</h2>
          <ul>
            <li><strong>लंबित:</strong> संबंधित विभागीय आदेश या आधिकारिक पुष्टि अभी उपलब्ध नहीं मिली।</li>
            <li><strong>पुष्टि हुई:</strong> संबंधित आधिकारिक स्रोत/आदेश मिला है; उसका लिंक अलग से दिया जाएगा।</li>
            <li><strong>खंडन या सुधार मिला:</strong> आधिकारिक स्पष्टीकरण, खंडन या रिपोर्ट में सुधार उपलब्ध हुआ है।</li>
            <li><strong>नई जानकारी नहीं:</strong> अंतिम जाँच के बाद कोई नई आधिकारिक जानकारी नहीं मिली; जाँच का समय दिखाया जाएगा।</li>
          </ul>
          <p>एक ही मूल रिपोर्ट की नकल करने वाले कई प्रकाशनों को स्वतंत्र पुष्टि नहीं माना जाएगा।</p>
        </section>

        <div className="page-inline-links">
          <Link href="/updates">आधिकारिक अपडेट देखें</Link>
          <Link href="/search">विषय खोजें</Link>
          <Link href="/about">ShikshaVaani के बारे में</Link>
        </div>
      </div>
    </PublicPageLayout>
  );
}
