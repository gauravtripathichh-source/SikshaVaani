import Link from "next/link";
import { ArrowUpRight, BookOpen, BriefcaseBusiness, GraduationCap, Landmark, Lightbulb, Monitor, Search, ShieldCheck, Sparkles, Wallet, Bell } from "lucide-react";
import { portalCategories } from "../lib/categories";
import { getPublishedContent, getPublishedResources } from "../lib/content-registry";

const categoryIcons = {
  "department-orders": Landmark,
  "important-notices": Bell,
  "digital-systems": Monitor,
  "teacher-service-rules": BriefcaseBusiness,
  "salary-finance-tax": Wallet,
  "academic-exams": GraduationCap,
  "learning-resources": BookOpen,
  "hindi-explainers": Lightbulb
};

export default function HomePage() {
  const latestContent = getPublishedContent().slice(0, 4);
  const latestResources = getPublishedResources().slice(0, 3);

  return (
    <>
      <div className="topline"><div className="container topline-inner"><span>मध्यप्रदेश के शिक्षकों के लिए सूचना एवं संसाधन मंच</span><span>सही जानकारी • सरल भाषा • मूल स्रोत के साथ</span></div></div>
      <header className="header"><div className="container header-inner">
        <Link className="brand" href="/" aria-label="ShikshaVaani Home"><span className="brand-mark">शि</span><span><span className="brand-name">ShikshaVaani</span><span className="brand-tag">शिक्षकों तक सही सूचना, सरल भाषा में</span></span></Link>
        <nav className="nav" aria-label="मुख्य नेविगेशन"><Link href="/updates">ताज़ा अपडेट</Link><Link href="/reports">रिपोर्ट्स</Link><Link href="#categories">श्रेणियाँ</Link><Link href="/resources">संसाधन</Link><Link href="/about">हमारे बारे में</Link></nav>
        <Link className="header-cta" href="/search">खोजें <ArrowUpRight size={15} /></Link>
      </div></header>

      <main>
        <section className="hero"><div className="container hero-grid">
          <div><span className="eyebrow"><span className="dot" /> मध्यप्रदेश शिक्षक सूचना मंच</span>
            <h1>शिक्षा विभाग की हर ज़रूरी बात, <span>अब सरल भाषा में।</span></h1>
            <p className="hero-copy">सरकारी आदेश, ताज़ा शिक्षा अपडेट और उपयोगी संसाधन—एक ही जगह। मूल स्रोत के साथ स्पष्ट जानकारी, ताकि आप समझ सकें कि क्या नया है और आपके लिए इसका क्या अर्थ है।</p>
            <form className="search" action="/search" method="get"><Search size={20} color="#7b8799" style={{alignSelf:"center",marginLeft:10}}/><input name="q" placeholder="आदेश, वेतन, अवकाश, परीक्षा या कोई विषय खोजें…" aria-label="जानकारी खोजें"/><button type="submit">खोजें</button></form>
            <div className="hero-note">हर प्रकाशित अपडेट के साथ स्रोत और सत्यापन की जानकारी दी जाएगी।</div>
          </div>
          <aside className="hero-card"><div className="hero-card-label">ShikshaVaani का उद्देश्य</div><h2>सिर्फ खबर नहीं, काम की जानकारी।</h2>
            <div className="signal-row"><span className="signal-icon"><ShieldCheck size={18}/></span><span><strong>मूल स्रोत पर आधारित</strong><small>जहाँ संभव हो, आधिकारिक आदेश और लिंक साथ में</small></span></div>
            <div className="signal-row"><span className="signal-icon"><BookOpen size={18}/></span><span><strong>सरल और स्पष्ट व्याख्या</strong><small>जटिल सरकारी भाषा को शिक्षक-केंद्रित रूप में</small></span></div>
            <div className="signal-row"><span className="signal-icon"><Sparkles size={18}/></span><span><strong>अपडेट और रिपोर्ट अलग-अलग</strong><small>पुष्ट सूचना और मीडिया रिपोर्ट की स्पष्ट पहचान</small></span></div>
          </aside>
        </div></section>

        <section className="section" id="categories"><div className="container">
          <div className="section-head"><div><div className="section-kicker">अपनी ज़रूरत की जानकारी चुनें</div><h2 className="section-title">शिक्षकों के लिए प्रमुख विषय</h2><p className="section-desc">शिक्षा और शिक्षक सेवा से जुड़ी जानकारी, व्यवस्थित श्रेणियों में।</p></div><Link className="text-link" href="/updates">सभी अपडेट देखें →</Link></div>
          <div className="category-grid">{portalCategories.map((category) => { const Icon = categoryIcons[category.slug as keyof typeof categoryIcons]; return <Link className="category" href={`/category/${category.slug}`} key={category.slug}><span className="category-icon"><Icon size={19}/></span><strong>{category.title}</strong><small>{category.description}</small></Link>; })}</div>
        </div></section>

        <section className="section updates" id="updates"><div className="container">
          <div className="section-head"><div><div className="section-kicker">ताज़ा जानकारी</div><h2 className="section-title">नवीनतम अपडेट</h2><p className="section-desc">पुष्ट सरकारी सूचना और रिपोर्टेड खबरें अलग-अलग दिखाई जाएँगी।</p></div><Link className="text-link" href="/updates">अपडेट पृष्ठ देखें →</Link></div>
          <div className="columns">
            <article className="panel"><div className="panel-head"><h3>आधिकारिक अपडेट</h3><span className="status-pill">स्रोत से पुष्ट</span></div>{latestContent.length ? <div className="home-update-list">{latestContent.map((record) => <Link className="home-update-item" href={`/content/${record.slug}/`} key={record.id}><span className="home-update-meta">{record.issuer} • {record.issueDate ?? "दिनांक उपलब्ध नहीं"}</span><strong>{record.title}</strong><span>{record.summary}</span><span className="text-link">पूरी जानकारी पढ़ें →</span></Link>)}</div> : <div className="empty-state"><strong>पहली सत्यापित सूचना शीघ्र</strong><p>यहाँ विभागीय आदेश, परिपत्र और आधिकारिक घोषणाएँ मूल स्रोत के लिंक के साथ प्रकाशित होंगी।</p></div>}</article>
            <article className="panel"><div className="panel-head"><h3>रिपोर्ट्स और सूत्रों के अनुसार</h3><span className="status-pill reported">रिपोर्टेड</span></div><div className="empty-state"><strong>विश्वसनीय रिपोर्ट की प्रतीक्षा</strong><p>यहाँ पहचाने जा सकने वाले समाचार स्रोतों की रिपोर्ट स्पष्ट attribution और पुष्टि की स्थिति के साथ दी जाएगी।</p></div><div style={{padding:"0 20px 18px"}}><Link className="text-link" href="/reports">रिपोर्ट्स और स्रोत देखें →</Link></div></article>
          </div>
          <div className="trust-strip"><div className="trust-item"><strong>मूल स्रोत का संदर्भ</strong><span>पाठक मूल आदेश या रिपोर्ट तक पहुँच सकेंगे।</span></div><div className="trust-item"><strong>सत्यापन की स्पष्ट स्थिति</strong><span>पुष्ट और रिपोर्टेड जानकारी में साफ अंतर।</span></div><div className="trust-item"><strong>सरल हिंदी में समझ</strong><span>तथ्य, अर्थ और जरूरी अगला कदम।</span></div></div>
        </div></section>

        <section className="section" id="resources"><div className="container"><div className="section-head"><div><div className="section-kicker">सीखने और पढ़ाने के लिए</div><h2 className="section-title">शैक्षणिक संसाधन</h2><p className="section-desc">नोट्स, अध्ययन सामग्री और शिक्षण उपयोगी दस्तावेज़ों के लिए समर्पित स्थान।</p></div><Link className="text-link" href="/resources">संसाधन पुस्तकालय →</Link></div><div className="panel">{latestResources.length ? <div className="home-update-list">{latestResources.map((resource) => <Link className="home-update-item" href={`/resource/${resource.slug}/`} key={resource.id}><span className="home-update-meta">{[resource.classLevel, resource.subject, resource.resourceType].filter(Boolean).join(" • ")}</span><strong>{resource.title}</strong><span>{resource.description}</span><span className="text-link">संसाधन का विवरण देखें →</span></Link>)}</div> : <div className="empty-state"><strong>संसाधन पुस्तकालय तैयार किया जा रहा है</strong><p>सत्यापित और उपयोगी सामग्री व्यवस्थित रूप से उपलब्ध कराई जाएगी।</p></div>}</div></div></section>

        <section className="section updates" id="about"><div className="container"><div className="section-head"><div><div className="section-kicker">हमारी प्रतिबद्धता</div><h2 className="section-title">शिक्षकों के समय और भरोसे का सम्मान</h2><p className="section-desc">ShikshaVaani का उद्देश्य सूचनाओं को केवल दोहराना नहीं, बल्कि उन्हें समझने योग्य और उपयोगी बनाना है।</p></div><Link className="text-link" href="/about">हमारे बारे में →</Link></div></div></section>
      </main>
      <footer className="footer"><div className="container"><div className="footer-grid"><div><Link className="brand" href="/"><span className="brand-mark">शि</span><span className="brand-name" style={{color:"#fff"}}>ShikshaVaani</span></Link><p>मध्यप्रदेश के शिक्षकों के लिए शिक्षा विभाग की सूचनाएँ, सरल हिंदी व्याख्या और शैक्षणिक संसाधन।</p></div><nav className="footer-links" aria-label="सहायक लिंक"><Link href="/about">हमारे बारे में</Link><Link href="/contact">संपर्क</Link><Link href="/corrections">सुधार अनुरोध</Link><Link href="/cms">संपादकीय CMS</Link><Link href="/privacy">गोपनीयता</Link><Link href="/disclaimer">अस्वीकरण</Link></nav></div><div className="footer-bottom">© {new Date().getFullYear()} ShikshaVaani. यह पोर्टल सरकारी विभाग की आधिकारिक वेबसाइट नहीं है।</div></div></footer>
    </>
  );
}
