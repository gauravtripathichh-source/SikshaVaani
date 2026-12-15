import { mkdir, writeFile } from "node:fs/promises";
import { dirname, resolve } from "node:path";

const projectUrl = process.env.NEXT_PUBLIC_SUPABASE_URL;
const publishableKey = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY;

if (!projectUrl || !publishableKey) {
  throw new Error("Public Supabase configuration is required for the static content sync.");
}

const endpoint = new URL("/rest/v1/rpc/shikshavaani_public_snapshot", projectUrl);
const response = await fetch(endpoint, {
  method: "POST",
  headers: {
    apikey: publishableKey,
    "Content-Type": "application/json",
    Accept: "application/json",
  },
  body: "{}",
  signal: AbortSignal.timeout(20_000),
});

if (!response.ok) {
  const detail = (await response.text()).slice(0, 500);
  throw new Error(\`Public content snapshot failed (\${response.status}): \${detail}\`);
}

const snapshot = await response.json();
if (!snapshot || !Array.isArray(snapshot.content) || !Array.isArray(snapshot.resources)) {
  throw new Error("Public content snapshot returned an invalid structure.");
}

const content = snapshot.content.filter((item) =>
  item &&
  item.editorialStatus === "published" &&
  item.visibility === "public" &&
  item.source?.verificationStatus === "verified" &&
  item.slug &&
  item.title &&
  item.originalDocumentUrl &&
  item.lastVerifiedAt
);

const resources = snapshot.resources.filter((item) =>
  item &&
  item.editorialStatus === "published" &&
  item.visibility === "public" &&
  item.sourceVerificationStatus === "verified" &&
  item.rightsStatus === "allowed" &&
  item.downloadUrl &&
  item.rightsEvidenceUrl &&
  item.slug &&
  item.title
);

const output = resolve("src/generated/public-content.json");
await mkdir(dirname(output), { recursive: true });
await writeFile(output, JSON.stringify({ content, resources }, null, 2) + "\n", "utf8");

console.log(\`Public content snapshot synced: \${content.length} updates, \${resources.length} resources.\`);
