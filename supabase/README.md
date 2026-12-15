# Supabase database artifacts

## Current schema snapshot

`schema.sql` is a full schema/configuration snapshot exported from the connected ShikshaVaani-CMS project on 15 December 2026. It includes:

- The private CMS, private helper, and read-only public snapshot schemas.
- Tables, enum types, foreign keys, indexes, RLS settings, policies, triggers and function definitions.
- The editorial role/permission matrix, categories, registered authority directory and source registry.
- The public snapshot cache and the least-privilege grants needed by the Edge Function.

It intentionally excludes Auth users, user role assignments, CMS content/drafts, correction submissions, audit rows, and the one-time bootstrap-token row. The bootstrap credential must be generated separately and is never stored in Git.

**This is a fresh-database recovery snapshot, not an incremental migration.** Apply it only to a new Supabase database with the standard Supabase `auth`, `storage`, and built-in roles already provisioned. Do not apply it over an existing database or after replaying the migration files below.

## Incremental migration history

The repository retains the initial private CMS foundation and RLS hardening migrations plus selected later hardening patches. The connected project has additional applied migrations recorded in Supabase migration history. Their complete incremental source files are not yet all backfilled into this repository. Until that is reconciled, use `schema.sql` as the structural recovery reference, and treat migration-source parity as a release blocker. Do not claim that a clean `supabase db reset` reproduces the connected project yet.

## Security notes

- The `cms` schema is not exposed to browser roles; CMS access goes through the authenticated `cms-api` Edge Function.
- The public site build calls `public.shikshavaani_public_snapshot()`, which reads a read-only cache containing only approved public records.
- The public publishable API key is not a secret. Service/secret keys, first-admin tokens, Auth users and private role assignments must never be committed.
