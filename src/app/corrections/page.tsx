"use client";

import { FormEvent, useState } from "react";
import { submitCorrection } from "@/lib/correction-client";

type ReportType = "incorrect_information" | "broken_link" | "outdated" | "rights_concern" | "other";

export default function CorrectionsPage() {
  const [targetUrl, setTargetUrl] = useState("");
  const [reportType, setReportType] = useState<ReportType>("incorrect_information");
  const [description, setDescription] = useState("");
  const [evidenceUrl, setEvidenceUrl] = useState("");
  const [reporterContact, setReporterContact] = useState("");
  const [companyWebsite, setCompanyWebsite] = useState("");
  const [status, setStatus] = useState<"idle" | "submitting" | "success">("idle");
  const [error, setError] = useState("");

  async function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setStatus("submitting");
    setError("");
    try {
      await submitCorrection({
        targetUrl: targetUrl.trim(),
        reportType,
        description: description.trim(),
        evidenceUrl: evidenceUrl.trim() || undefined,
        reporterContact: reporterContact.trim() || undefined,
        companyWebsite,
      });
      setStatus("success");
      setTargetUrl("");
      setReportType("incorrect_information");
      setDescription("");
      setEvidenceUrl("");
      setReporterContact("");
      setCompanyWebsite("");
    } catch (caught) {
      setError(caught instanceof Error ? caught.message : "रिपोर्ट दर्ज नहीं हो सकी। कृपया बाद में प्रयास करें।");
      setStatus("idle");
    }
  }

  return (
    <main className="correction-page">
      <div className="correction-page__inner">
        <div className="correction-page__intro">
          <p className="correction-page__eyebrow">सामग्री की शुद्धता</p>
          <h1>सुधार या त्रुटि की सूचना दें</h1>
          <p>किसी आदेश, सूचना, हिंदी व्याख्या या संसाधन में गलती दिखे तो उसका लिंक और विवरण भेजें। रिपोर्ट पहले संपादकीय जाँच में जाएगी; भेजने से सामग्री अपने-आप नहीं बदलेगी।</p>
        </div>

        {status === "success" ? (
          <section className="correction-success" role="status" aria-live="polite">
            <span className="correction-success__mark" aria-hidden="true">✓</span>
            <h2>रिपोर्ट दर्ज हो गई</h2>
            <p>धन्यवाद। आपकी सूचना समीक्षा सूची में जोड़ दी गई है। सत्यापन के बाद आवश्यक सुधार किया जाएगा।</p>
            <button className="correction-button correction-button--secondary" type="button" onClick={() => setStatus("idle")}>एक और रिपोर्ट भेजें</button>
          </section>
        ) : (
          <form className="correction-form" onSubmit={handleSubmit}>
            <div className="correction-form__field">
              <label htmlFor="correction-target">जिस पेज में त्रुटि है उसका लिंक <span aria-hidden="true">*</span></label>
              <input id="correction-target" type="url" value={targetUrl} onChange={(e) => setTargetUrl(e.target.value)} placeholder="https://..." required maxLength={2000} />
            </div>

            <div className="correction-form__field">
              <label htmlFor="correction-type">रिपोर्ट का प्रकार <span aria-hidden="true">*</span></label>
              <select id="correction-type" value={reportType} onChange={(e) => setReportType(e.target.value as ReportType)} required>
                <option value="incorrect_information">गलत जानकारी / तथ्य</option>
                <option value="broken_link">लिंक या दस्तावेज़ नहीं खुल रहा</option>
                <option value="outdated">पुरानी / superseded सूचना</option>
                <option value="rights_concern">कॉपीराइट / उपयोग-अधिकार संबंधी चिंता</option>
                <option value="other">अन्य</option>
              </select>
            </div>

            <div className="correction-form__field">
              <label htmlFor="correction-description">त्रुटि का विवरण <span aria-hidden="true">*</span></label>
              <textarea id="correction-description" value={description} onChange={(e) => setDescription(e.target.value)} minLength={10} maxLength={5000} rows={5} placeholder="कृपया बताएं कि क्या गलत है और सही जानकारी का आधार क्या है।" required />
              <small>{description.length}/5000 अक्षर</small>
            </div>

            <div className="correction-form__field">
              <label htmlFor="correction-evidence">सहायक प्रमाण का लिंक <span className="correction-optional">वैकल्पिक</span></label>
              <input id="correction-evidence" type="url" value={evidenceUrl} onChange={(e) => setEvidenceUrl(e.target.value)} placeholder="आधिकारिक आदेश या प्रमाण का लिंक" maxLength={2000} />
            </div>

            <div className="correction-form__field">
              <label htmlFor="correction-contact">संपर्क जानकारी <span className="correction-optional">वैकल्पिक</span></label>
              <input id="correction-contact" type="text" value={reporterContact} onChange={(e) => setReporterContact(e.target.value)} placeholder="ईमेल या फोन — केवल जरूरत पड़ने पर संपर्क के लिए" maxLength={200} />
              <small>इसे खाली छोड़ सकते हैं। संवेदनशील निजी जानकारी न भेजें।</small>
            </div>

            <div className="correction-form__honeypot" aria-hidden="true">
              <label htmlFor="correction-company">Company website</label>
              <input id="correction-company" type="text" tabIndex={-1} autoComplete="off" value={companyWebsite} onChange={(e) => setCompanyWebsite(e.target.value)} />
            </div>

            {error && <p className="correction-form__error" role="alert">{error}</p>}
            <button className="correction-button correction-button--primary" type="submit" disabled={status === "submitting"}>
              {status === "submitting" ? "रिपोर्ट भेजी जा रही है..." : "रिपोर्ट भेजें"}
            </button>
            <p className="correction-form__privacy">भेजी गई रिपोर्ट निजी संपादकीय समीक्षा के लिए रखी जाएगी। संपर्क जानकारी देना आवश्यक नहीं है।</p>
          </form>
        )}
      </div>
    </main>
  );
}
