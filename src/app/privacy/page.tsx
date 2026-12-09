import type { Metadata } from "next";
import Link from "next/link";
import { PublicPageLayout } from "../../components/public-shell";

export const metadata: Metadata = {
  title: "गोपनीयता सूचना — समीक्षा लंबित",
  description: "ShikshaVaani की गोपनीयता सूचना का समीक्षा-लंबित मसौदा।"
};

export default function PrivacyPage() {
  return (
    <PublicPageLayout>
      <div className="container page-content">
        <div className="page-breadcrumb"><Link href="/">मुखपृष्ठ</Link><span>/</span><strong>गोपनीयता सूचना</strong></div>
        <div className="page-kicker">नीति दस्तावेज़</div>
        <h1 className="page-title">गोपनीयता सूचना</h1>
        <div className="page-callout page-callout-warning"><strong>समीक्षा लंबित — यह अंतिम गोपनीयता नीति नहीं है</strong><p>इस पृष्ठ को कानूनी और तकनीकी समीक्षा के बाद ही अंतिम नीति के रूप में प्रकाशित किया जा सकता है।</p></div>
        <section className="page-card">
          <h2>वर्तमान स्थिति</h2>
          <p>ShikshaVaani का सार्वजनिक पोर्टल अभी विकासाधीन है। डेटा संग्रह, होस्टिंग/लॉगिंग, संपर्क माध्यम, किसी भविष्य के फॉर्म और डेटा-संरक्षण की वास्तविक व्यवस्था की पुष्टि किए बिना इस पृष्ठ पर अंतिम गोपनीयता संबंधी वादे नहीं किए जा रहे हैं।</p>
          <h2>अंतिम नीति से पहले आवश्यक समीक्षा</h2>
          <ul className="page-list">
            <li>कौन-सा व्यक्तिगत डेटा एकत्र होगा और किस उद्देश्य से।</li>
            <li>होस्टिंग, सुरक्षा लॉग, cookies और analytics का वास्तविक उपयोग।</li>
            <li>डेटा तक पहुँच, संरक्षण अवधि, हटाने और शिकायत प्रक्रिया।</li>
            <li>लागू भारतीय कानूनों और आवश्यक सूचनाओं की विशेषज्ञ समीक्षा।</li>
          </ul>
          <p className="page-muted">कृपया इस समीक्षा-लंबित मसौदे को कानूनी नीति या डेटा-संग्रह की पूर्ण जानकारी न मानें।</p>
        </section>
      </div>
    </PublicPageLayout>
  );
}
