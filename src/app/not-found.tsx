import Link from "next/link";

export default function NotFound() {
  return <main style={{maxWidth:680,margin:"100px auto",padding:"0 20px",fontFamily:"inherit"}}>
    <p style={{color:"#1e4ed8",fontWeight:700}}>404</p><h1>यह पृष्ठ नहीं मिला</h1><p>हो सकता है कि लिंक बदल गया हो या पृष्ठ अभी उपलब्ध न हो।</p><Link href="/" style={{color:"#1e4ed8"}}>ShikshaVaani के मुख्य पृष्ठ पर जाएँ</Link>
  </main>;
}
