import Link from "next/link";

export default async function SearchPage({ searchParams }: { searchParams: Promise<{ q?: string }> }) {
  const { q = "" } = await searchParams;
  return <main style={{maxWidth:760,margin:"80px auto",padding:"0 20px",fontFamily:"inherit"}}>
    <Link href="/" style={{color:"#1e4ed8"}}>← ShikshaVaani पर वापस जाएँ</Link>
    <h1>खोज परिणाम</h1>
    <p>आपकी खोज: <strong>{q || "कोई विषय नहीं"}</strong></p>
    <p>खोज सुविधा का डेटा-संचालित संस्करण तैयार किया जा रहा है। अभी कोई अपुष्ट या नमूना सरकारी सूचना परिणाम के रूप में नहीं दिखाई जाएगी।</p>
  </main>;
}
