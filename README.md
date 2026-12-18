# GALAXY POS V2

React + TypeScript + Vite point-of-sale platform with Supabase authentication/database and a consolidated Vercel serverless API.

## Business rules
- ADMIN_1 and ADMIN_2 have separate stock and sales ownership.
- Cashiers process sales and waiter accountability, but cannot manage inventory or void sales.
- Waiters do not log in; cashiers record issues, collections, returns and incidents.
- Sealed bottles, open-bottle shot volume and unit stock use separate quantities.
- Checkout, voiding, waiter issue, collection, stock receipt, bottle opening, reconciliation and return verification use server-side transactional functions.
- POS supports cash, M-Pesa and card records, printable receipts and held orders.
- Offline transaction synchronization is intentionally excluded. Transactions require a live connection.

## Environment variables
Browser: `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`.
Server: `SUPABASE_URL`, `SUPABASE_SECRET_KEY`.
The secret key must never be exposed to browser code.

## Development
```sh
npm install
npm run typecheck
npm run build
npm run dev
```

## Deployment architecture
Vercel Hobby supports a maximum of 12 serverless functions per deployment. All API paths are dispatched through the single `api/[...path].ts` function. Handler modules are stored under `server/api-handlers/`, outside the Vercel function-discovery directory.

## Implemented screens
- Overview and point of sale, including held orders and printable receipts.
- Inventory: product creation, stock receipt, bottle opening, physical reconciliation and product image upload.
- Waiter accounts: registration, stock issue, collections, returns, return verification, incident logging and balances.
- Stock movement ledger.
- Reports, expenses and cashier cash-up.
- Sales history and administrator void controls.
- Staff invitations, cashier activation/deactivation, business settings and audit log.
- Allowlisted administrator self-registration.

## Verification and remaining release gates
- GitHub Actions runs TypeScript checks and the production Vite build on every push.
- Supabase transactional tests have passed for checkout, card payment, duplicate checkout prevention, void stock restoration, waiter issue, return restoration, collections, stock receipt, bottle opening and reconciliation. Test data is rolled back.
- The corrected single-function API architecture has produced a READY Vercel production deployment.
- Vercel's deployment API has since returned `api-deployments-free-per-day` (100 deployment requests/day; 24-hour cooldown). The latest GitHub source commits cannot be deployed until Vercel permits another deployment.
- The deployed Vercel commit is behind the current `main` branch. The newest frontend and API changes therefore still require deployment and browser testing.
- The Supabase project currently has no auth users, profiles, products, inventory or waiter records. An allowlisted administrator must register and the business must be populated before real POS transactions can be tested.
- Vercel SSO protection is enabled. Browser testing must use an authorised Vercel session.

Do not use for live business transactions until the latest commit is deployed, the administrator accounts and initial inventory are configured, and full browser workflows are verified.
