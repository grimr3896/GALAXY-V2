# GALAXY POS V2

React + TypeScript + Vite point-of-sale platform with Supabase authentication/database and Vercel serverless API.

## Business rules
- ADMIN_1 and ADMIN_2 have separate stock and sales ownership.
- Cashiers process all customer sales but cannot manage stock.
- Waiters do not log in; cashiers record issues, collections, returns and incidents.
- Sealed bottles, shots and unit stock use separate stock quantities.
- Checkout, voiding, waiter issue, collection and return verification use server-side transactional functions.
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

## Current verification status
- TypeScript and production Vite build: passing in GitHub Actions at commit `d42299c`.
- Supabase transactional smoke test: passed for card checkout, idempotent checkout, void stock restoration, waiter shot issuance, return-volume restoration, collection allocation and idempotency. Test data was rolled back.
- Session bootstrap: tested with a temporary auth user inside a rolled-back transaction.
- The production deployment has not yet been verified on the corrected single-function source.
- The user interface still needs full operational screens for inventory, waiter management, stock movements and finance. The current shell displays summary notices for those modules; it is not feature-complete.

Do not use for live business transactions until the latest Vercel deployment and full browser workflows have been verified.
