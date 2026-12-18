# GALAXY POS V2

React + TypeScript + Vite point-of-sale platform with Supabase as the database/authentication layer and Vercel as the deployment target.

## Core business rules
- ADMIN_1 and ADMIN_2 have separate inventory and sales ledgers.
- Cashiers process all customer sales but cannot manage inventory.
- Waiters do not log into the system; cashier records waiter issues, collections, returns and outstanding balances.
- Bottle, sealed-unit and shot sales deduct the correct stock volume.
- Checkout is atomic and idempotent using a client transaction ID.
- Voids/refunds restore stock through audited compensating movements.
- Owner-level reporting reconciles till, cash, expenses and both inventory ledgers.

## Environment
Browser: VITE_SUPABASE_URL, VITE_SUPABASE_ANON_KEY.
Server only: SUPABASE_URL, SUPABASE_PUBLISHABLE_KEY, SUPABASE_SECRET_KEY. Never expose the secret key to the browser.

## Commands
npm install; npm run dev; npm run typecheck; npm run build.

## Status
Initial responsive shell and domain contracts committed. Authentication, secure API routes, transactional POS, stock accounting, waiter ledgers, finance, audit and offline synchronization are still being implemented. This is not yet production-ready.

## Online-only operation

Offline transaction synchronization is intentionally not included. Sales, inventory changes, waiter ledgers and cashups require a live connection to the server. Do not record transactions while disconnected; reconnect before continuing operations.

## Deployment note

Vercel Hobby allows up to 12 serverless functions per deployment. The API is consolidated behind `api/[...path].ts`; route modules live under `api/_handlers/` and are imported by that single function.
