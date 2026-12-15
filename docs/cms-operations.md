# ShikshaVaani CMS — Operations & Release Notes

## Connected backend

- Supabase project: `ShikshaVaani-CMS`
- Project ref: `tdvegfpruehjstvxchbk`
- Region: `ap-south-1` (Mumbai)
- Edge Function: `cms-api` (user JWT required)
- Preview CMS: [https://shikshavaani-preview.gauravtripathi-chh.workers.dev/cms/](https://shikshavaani-preview.gauravtripathi-chh.workers.dev/cms/)

The browser uses only the Supabase **publishable** key. Never put a Supabase secret/service-role key in browser code, `.env.example`, GitHub source, or Cloudflare static assets.

## One-time first administrator activation

1. In Supabase Dashboard → Authentication → URL Configuration, add these Redirect URLs:
   - `https://shikshavaani-preview.gauravtripathi-chh.workers.dev/cms/`
   - `http://localhost:3000/cms/` for local development
2. Open the CMS preview, create an account using the owner-controlled email address, and complete the email verification link.
3. Sign in again. The CMS will register the account without granting any role.
4. Enter the one-time bootstrap code supplied privately in the project handoff. The code is stored in the database only as a SHA-256 digest, can be used once, and expires on 2027-01-08.
5. After claiming the first administrator role, assign the required work roles to the appropriate team members. The code must not be committed to this repository or copied into shared documentation.

If Supabase Auth confirmation or the redirect allowlist is not configured, the account may be created but the return to `/cms/` will not complete. Do not disable email verification to bypass this.

## Role separation

| Role | Main responsibility | Important limits |
|---|---|---|
| Contributor | Create and edit own drafts; submit for review | Cannot approve or publish |
| Editor | Editorial review, source registry, document/resource administration | Cannot publish |
| Subject reviewer | Subject and applicability review | Cannot publish |
| Publisher | Publish fully approved records; read audit history | Cannot create or review the same record |
| Administrator | User/role management and configuration | No automatic review or publish authority |

Publication requires separate author, editorial reviewer, subject reviewer, and publisher identities. The same person cannot act as author and reviewer, as both reviewers, or as publisher and reviewer.

## Content publishing checklist enforced by the database

- A verified primary official source and source-authority evidence are attached.
- The source endpoint has been checked live; a stale or conflicting listing is not marked as usable.
- Orders, circulars and notices have a verified original document attached.
- Issuer, issue date, last verification date, validity and applicability are filled in.
- A simple Hindi explanation and key points are supplied.
- Editorial and subject reviews are approved by different people.
- A separate publisher performs the final release.

The CMS does not auto-publish AI drafts, search results, or unverified material.

## Resource rights

A resource can be published as a source link even when download/reproduction rights are unknown or restricted. A download URL is exposed only when the rights status is an allowed category **and** rights evidence plus the download URL are both present. Do not upload or redistribute third-party files without permission.

Editing a published content item or resource creates a new version. The last approved public version stays visible while the new version is drafted and reviewed; only the separate publisher action switches the public snapshot to the new version. Draft and review versions are never included in the public snapshot.

## Source registry

The initial source registry contains 10 authorities and 11 endpoints. Endpoint status is not equivalent to authority identity verification. The initial statuses are conservative (pending/unverified); automated monitoring is disabled for every source. No login-gated portal is to be automated.

## Public correction intake

- The public `/corrections/` form posts to a separate `correction-intake` Edge Function; it does not call the CMS admin API.
- The function validates the URL, report type and description, stores the report as pending, and applies a five-submission-per-hour limit keyed by a SHA-256 network fingerprint. Raw IP addresses are not written to the rate-limit table.
- Contact information is optional. A report never changes or publishes a record automatically.
- CAPTCHA/Turnstile has **not** been configured yet. Add and verify that control before public launch; also add the approved production origin to the correction-intake and CMS API CORS allowlists when the production domain is selected.
- The public correction function is intentionally unauthenticated; it must remain separate from the JWT-protected CMS API and must never expose a secret/service-role key to the browser.

## Build-time public content

The static-site build runs `node scripts/sync-public-content.mjs`. It calls the read-only public snapshot RPC and writes `src/generated/public-content.json`. Only published public records passing source verification are included. Resource records can be listed without a download; the download action remains rights-gated.

Required build environment variables:

```dotenv
NEXT_PUBLIC_SUPABASE_URL=https://tdvegfpruehjstvxchbk.supabase.co
NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY=<Supabase publishable key>
```

The publishable key is public by design; database privileges and RLS remain the security boundary.

## Database recovery and migration parity

- `supabase/schema.sql` is a current schema/configuration snapshot from 15 Dec 2026. It intentionally excludes users, user assignments, bootstrap-token records, audit events, and content rows.
- `supabase/migrations/` retains the initial foundation and hardening migrations. Not all later incremental migration source files have been backfilled yet.
- Therefore a clean `supabase db reset` is **not yet proven to reproduce** the connected database. Migration-source parity remains a release blocker; do not state otherwise.

## Release restrictions

The current environment is a preview only. No main-branch merge, production deployment, custom domain, public launch, or paid Supabase upgrade is authorized by this implementation step. Complete CI, live browser/mobile/accessibility QA, Auth redirect verification, migration parity, real source-verified content, and release/rollback checks before declaring the 8 Jan 2027 target ready.
