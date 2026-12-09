import type { Metadata } from "next";
import Link from "next/link";
import { PublicPageLayout } from "../../components/public-shell";

export const metadata: Metadata = {
  title: "हमारे बारे में",
  description: "ShikshaVaani के उद्देश्य और सूचना-संपादकीय सिद्धांत।"
};

export default function AboutPage() {
  return (
    <PublicPageLayout>
      <div className="container page-content">
        <div className="page-breadcrumb"><Link href="/">मुखपृष्ठ</Link><span>/</span><strong>हमारे बारे में</strong></div>
        <div className="page-kicker">हमारा उद्देश्य</div>
        <h1 className="page-title">शिक्षकों तक सही सूचना, सरल भाषा में</h1>
        <p className="page-description">ShikshaVaani मध्यप्रदेश के शिक्षकों के लिए एक हिंदी-प्रथम सूचना एवं संसाधन पोर्टल के रूप में विकसित किया जा रहा है।</p>
        <section className="page-card">
          <h2>हम क्या करना चाहते हैं</h2>
          <p>शिक्षा विभाग के आदेशों, परिपत्रों और उपयोगी शैक्षणिक सामग्री को व्यवस्थित रूप में प्रस्तुत करना; कठिन सरकारी भाषा को सरल हिंदी में समझाना; और पाठक को मूल स्रोत तक पहुँच देना।</p>
          <h2>हमारी संपादकीय प्रतिबद्धता</h2>
          <ul className="page-list">
            <li>महत्त्वपूर्ण दावों के साथ मूल/पहचाने जा सकने वाले स्रोत का संदर्भ।</li>
            <li>आधिकारिक आदेश और मीडिया रिपोर्ट को अलग-अलग पहचान।</li>
            <li>किस पर सूचना लागू है और कौन-सी बात अभी स्पष्ट नहीं—यह साफ बताना।</li>
            <li>सुधार मिलने पर सामग्री की समीक्षा करना और बदलाव का इतिहास बनाए रखना।</li>
          </ul>
          <p className="page-muted">ShikshaVaani सरकारी विभाग की आधिकारिक वेबसाइट नहीं है और विभाग की ओर से जारी आदेश का विकल्प नहीं है।</p>
        </section>
        <div className="page-inline-links"><Link href="/disclaimer">अस्वीकरण पढ़ें</Link><Link href="/corrections">सुधार अनुरोध</Link></div>
      </div>
    </PublicPageLayout>
  );
}
