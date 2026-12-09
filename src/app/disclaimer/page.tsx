import type { Metadata } from "next";
import Link from "next/link";
import { PublicPageLayout } from "../../components/public-shell";

export const metadata: Metadata = {
  title: "अस्वीकरण — समीक्षा लंबित",
  description: "ShikshaVaani के अस्वीकरण का समीक्षा-लंबित मसौदा।"
};

export default function DisclaimerPage() {
  return (
    <PublicPageLayout>
      <div className="container page-content">
        <div className="page-breadcrumb"><Link href="/">मुखपृष्ठ</Link><span>/</span><strong>अस्वीकरण</strong></div>
        <div className="page-kicker">जानकारी का उपयोग</div>
        <h1 className="page-title">अस्वीकरण</h1>
        <div className="page-callout page-callout-warning"><strong>समीक्षा लंबित — यह अंतिम कानूनी सूचना नहीं है</strong><p>इस मसौदे को वेबसाइट की वास्तविक संचालन व्यवस्था और लागू कानूनी आवश्यकताओं की विशेषज्ञ समीक्षा के बाद ही अंतिम माना जाएगा।</p></div>
        <section className="page-card">
          <h2>स्वतंत्र सूचना पोर्टल</h2>
          <p>ShikshaVaani मध्यप्रदेश स्कूल शिक्षा विभाग या किसी सरकारी प्राधिकरण की आधिकारिक वेबसाइट नहीं है। सरकारी लोगो, मुहर या आधिकारिक समर्थन का दावा नहीं किया जाता।</p>
          <h2>मूल आदेश सर्वोपरि</h2>
          <p>पोर्टल पर प्रकाशित किसी सरल हिंदी व्याख्या या सारांश को जारीकर्ता के मूल आदेश, अधिसूचना या परिपत्र का विकल्प न मानें। निर्णय लेने से पहले मूल दस्तावेज़, उसके संशोधन और संबंधित प्राधिकरण से पुष्टि करें।</p>
          <h2>लागू होने की स्थिति</h2>
          <p>किसी आदेश की प्रयोज्यता पद, संवर्ग, नियुक्ति तिथि, संस्था या अन्य शर्तों पर निर्भर हो सकती है। जहाँ प्रमाण पर्याप्त न हो, स्थिति को अज्ञात या पुष्टि लंबित बताया जाना चाहिए।</p>
          <h2>रिपोर्टेड सामग्री</h2>
          <p>किसी समाचार स्रोत की रिपोर्ट को आधिकारिक विभागीय आदेश नहीं माना जा सकता। रिपोर्ट और आधिकारिक पुष्टि की स्थिति अलग-अलग दिखाई जाएगी।</p>
          <p className="page-muted">यह सामान्य सूचना है, व्यक्तिगत कानूनी, वित्तीय, कर या सेवा-संबंधी सलाह नहीं।</p>
        </section>
      </div>
    </PublicPageLayout>
  );
}
