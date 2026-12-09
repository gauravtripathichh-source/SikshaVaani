import type { Metadata } from "next";
import Link from "next/link";
import { PublicPageLayout } from "../../components/public-shell";

export const metadata: Metadata = {
  title: "सुधार अनुरोध",
  description: "ShikshaVaani पर प्रकाशित सामग्री में त्रुटि या पुराने संदर्भ की सूचना देने की प्रक्रिया।"
};

export default function CorrectionsPage() {
  return (
    <PublicPageLayout>
      <div className="container page-content">
        <div className="page-breadcrumb"><Link href="/">मुखपृष्ठ</Link><span>/</span><strong>सुधार अनुरोध</strong></div>
        <div className="page-kicker">विश्वसनीयता और सुधार</div>
        <h1 className="page-title">सुधार अनुरोध</h1>
        <p className="page-description">गलत तारीख, टूटा हुआ मूल स्रोत, संशोधित आदेश या सामग्री की अन्य त्रुटि की समीक्षा आवश्यक है।</p>
        <section className="page-card">
          <div className="page-callout"><strong>सुधार जमा करने की सुविधा अभी सक्रिय नहीं है</strong><p>कोई ऐसा फॉर्म अभी उपलब्ध नहीं है जो आपकी सूचना सुरक्षित रूप से प्राप्त और दर्ज कर सके।</p></div>
          <h2>सुधार की समीक्षा कैसे होगी</h2>
          <ul className="page-list">
            <li>हर सूचना को संबंधित प्रकाशित सामग्री और उसके मूल स्रोत से मिलाया जाएगा।</li>
            <li>स्वीकृत सुधार संपादकीय समीक्षा के बाद नए संस्करण के रूप में दर्ज होगा।</li>
            <li>पुराने प्रकाशित संस्करण और सुधार का इतिहास सुरक्षित रखा जाएगा।</li>
          </ul>
          <p className="page-muted">कृपया इस असक्रिय पृष्ठ पर या किसी अनौपचारिक माध्यम से संवेदनशील व्यक्तिगत, कर्मचारी या छात्र जानकारी साझा न करें।</p>
          <p><Link href="/contact">संपर्क सुविधा की वर्तमान स्थिति देखें।</Link></p>
        </section>
      </div>
    </PublicPageLayout>
  );
}
