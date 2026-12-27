# JEBA Digital ZONE

A Netlify + Supabase starter project for a prepaid digital-services portal.

## Included
- Responsive React/Vite interface (Bengali + English)
- Supabase email/password signup and login
- Customer profile and wallet balance display
- Manual deposit request form
- Service catalog
- Atomic prepaid order RPC
- Deposit approval RPC (Master Admin only)
- Database schema, RLS policies, starter seed data
- Netlify build/deploy configuration

## Important implementation status
This is a deployable starter foundation, not a fully audited production payment platform. The UI contains working Supabase paths for auth, deposit submission, service listing and atomic order submission once configured. Admin CRUD screens, full dynamic form editor, staff/reseller workflows, signed file delivery UI, API provider adapters, refund workflow and comprehensive reporting still require implementation and testing before accepting customer funds. Do not advertise unfinished modules as live.

Sensitive identity, telecom, financial and government data services must only be offered through lawful, authorized channels with data-subject consent. Do not add unauthorized personal-data lookup, OTP interception, covert location, call-record extraction, CAPTCHA bypass or document forgery.

## 1. Requirements
- Node.js 20+
- A Supabase project
- A Netlify account
- GitHub account (recommended)

## 2. Configure Supabase
1. Create a Supabase project.
2. Open SQL Editor.
3. Run `supabase/migrations/001_initial_schema.sql`.
4. Run `supabase/seed.sql`.
5. In Authentication settings, enable Email provider.
6. Create a private Storage bucket named `order-deliverables`.
7. Add Storage policies so users can only access their own order files; admin upload/download should be performed through a trusted server function after role verification.

## 3. Bootstrap the first Master Admin
Public signup always creates a `customer`. Never expose role selection to users.
1. Register your own account through the site.
2. In Supabase SQL Editor, verify the exact user UUID from Authentication > Users.
3. Run the following SQL with your own UUID:
   `update public.profiles set role='master_admin' where id='YOUR_AUTH_USER_UUID';`
4. Confirm this account is controlled by you and enable MFA in Supabase Auth.
5. Do not share your admin password or service-role key.

## 4. Environment variables
Copy `.env.example` to `.env` for local development and set:
- `VITE_SUPABASE_URL`
- `VITE_SUPABASE_ANON_KEY`

In Netlify Site configuration > Environment variables, add the same two VITE variables.
For server functions only, add:
- `SUPABASE_URL`
- `SUPABASE_SERVICE_ROLE_KEY`

Never prefix the service role key with `VITE_`. Never commit `.env`.

## 5. Run locally
```bash
npm install
cp .env.example .env
npm run dev
```

## 6. Deploy to Netlify
1. Push this folder to a GitHub repository.
2. In Netlify choose Add new site > Import an existing project.
3. Select the repository.
4. Build command: `npm run build` (this is a Vite app, not Remix or Hydrogen)
5. Publish directory: `dist`
6. Add environment variables.
7. Deploy.

## 7. Payment setup
The requested default display number is `01921032162`. The seed does not activate any payment provider. Admin must only activate providers for which the owner has a verified account and appropriate permission. The same number may not be eligible for every provider/account type. Manual requests are not proof of payment; independently verify each transaction in the provider's official channel before approving.

## 8. Wallet safety
- Wallet changes must happen only through trusted SQL functions/server-side operations.
- Do not add direct client-side updates to `wallets`.
- `place_service_order` locks the wallet row and deducts the current service price atomically.
- `review_deposit` is admin-only and only processes pending requests once.
- Test concurrent requests, duplicate transaction IDs, refunds and failure cases before production.

## 9. Current starter limitations
The supplied UI is an initial working foundation. The following require completion before production:
- Full Admin CRUD for categories/services/prices/forms/payment methods
- Dynamic form rendering and validation from service form schema
- Admin order queue and staff assignment screens
- Private file upload/download via authenticated signed URLs
- Refund RPC and auditable adjustment workflow
- Reseller commission calculation and settlement
- Production-grade rate limiting, monitoring, backups and security review
- Provider-specific merchant API integrations (only after contracts/credentials)

Do not accept live customer payments until these items and applicable legal/compliance requirements are completed and tested.
