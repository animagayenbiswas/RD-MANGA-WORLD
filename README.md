# BL MANGA WORLD OFFICIAL

Professional mobile-friendly manga reading and creator publishing website.

## Files
- `index.html` — website frontend (Vercel static deployment entry point).
- `supabase/schema.sql` — database tables and Row Level Security policies.

## Setup before accepting real users
1. Create a Supabase project.
2. Open SQL Editor and run `supabase/schema.sql`.
3. In `index.html`, replace `YOUR_SUPABASE_PROJECT_URL` and `YOUR_SUPABASE_ANON_KEY` with the project's Project URL and anon/public key.
4. Configure email authentication and verify the site's redirect URLs in Supabase Auth.
5. Create your own owner account, verify its email, then run the owner promotion SQL at the bottom of schema.sql with your exact account email.
6. Deploy this repository on Vercel with the project root set to the repository root.

## Security notes
- Never put a Supabase `service_role` key in browser code or GitHub.
- Creator email and UPI ID are stored in a protected table with Row Level Security. A creator can read their own payout details; only an authenticated admin role can read all creators' payout details.
- Do not grant admin role through public signup metadata. Promote the owner account manually using the SQL Editor only.
- Payment is manual/off-platform in this first version. Admin must verify the real transfer before setting payout status to Paid. This site does not initiate UPI transfers or claim a payment succeeded automatically.
- Review privacy, consent, age/guardian requirements, moderation, storage policies, backups, and applicable laws before public launch.

## Current build status
The frontend and initial database schema are a starter implementation. Supabase credentials, email verification, storage buckets and policies, manga page/cover upload UI, moderation workflow, creator payout/earnings UI, and final production security review still need setup/implementation before real users or financial details are collected.
