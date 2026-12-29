# EVA Founder Initialization & Production Guide

EVA uses a one-time, server-guarded Founder bootstrap. There is no default
password and no public admin-creation endpoint.

## Current workspace status

- The initial Founder account is provisioned for `tywlha3@gmail.com` by the
  one-time owner migration (`20261228215226_provision_owner_founder_account.sql`).
- The bootstrap is marked completed, so `/founder-setup` is closed to further
  initialization. Sign in at `/signin` and open `/founder`.
- Verification accounts, test stores, test products, test orders and test
  payment requests were removed by the production launch cleanup migration
  (`20261228224723_launch_cleanup_remove_test_data.sql`). Only the Founder
  account remains; catalog structure, membership plans and platform settings
  are preserved.

## Before you start (fresh environment only)

1. Generate a random setup secret of at least 32 characters (64 hex characters
   is recommended):

   ```bash
   openssl rand -hex 32
   ```

2. Set it as a **server-only backend secret** named `FOUNDER_BOOTSTRAP_CODE`.
   - It must be available to backend functions (`Deno.env.get(...)`).
   - Never add it to `.env` with a `VITE_` prefix, never put it in client code,
     and never commit it to the repository.
   - The secret must be 32–512 characters. If it is missing or shorter than 32
     characters, setup refuses to run and reports `not_configured`.

3. Create the account that will own the platform. Sign up normally at `/signup`
   or sign in at `/signin` as that account. The account must have a valid email
   address and must still be an active `customer` (or have no profile yet).

## Initialize the Founder account

1. Keep the intended Founder signed in.
2. Open `/founder-setup`.
3. Enter the full name, phone number, and the setup secret.
4. Submit once. The server:
   - requires an authenticated session;
   - refuses to run if any `founder` or `admin` profile already exists;
   - requires the 24-hour setup window to be open;
   - locks setup after five failed secret attempts;
   - compares the secret against `FOUNDER_BOOTSTRAP_CODE` with a timing-safe
     comparison;
   - atomically claims the singleton bootstrap row before promoting the profile
     to `founder`;
   - records the change in `role_change_log` and `activity_log`.

On success, the signed-in account becomes the active `founder`, and the
bootstrap row is permanently marked `completed`.

## After initialization

- Remove `FOUNDER_BOOTSTRAP_CODE` from the backend environment (or rotate it).
  Completed setup rejects all further attempts even if the secret remains set.
- Do not create additional Founder accounts. The Founder account is permanent
  and cannot be demoted, suspended or renamed by any management function.
- Only the Founder can change roles, create customer-service invitations, grant
  or revoke permissions, change platform settings, change membership prices, or
  suspend accounts. Customer-service seats receive only the specific permissions
  listed below; new customer-service seats start with the support-tickets
  permission only, and the Founder can change that at any time.
- The Founder can create **customer-service seats** (Support Agent accounts)
  from `/founder` → Team → Access or `/staff?tab=access`. Invite the email,
  share the one-time link, then open **Permissions** on that seat and choose
  which customer-service powers it has:
  - support tickets and replies;
  - viewing customer accounts;
  - managing all orders;
  - reviewing top-ups and membership payments;
  - reviewing seller/courier applications;
  - reviewing stores;
  - reviewing products;
  - managing delivery assignments;
  - sending platform notifications.
- Support agents can never change roles, permissions, account statuses,
  membership prices, platform settings, or the Founder account. Only the
  Founder grants or revokes their permissions, and revoking all permissions
  immediately removes their access to global customer-service data.
- The Founder can remove a customer-service seat by revoking it or changing
  its role back to customer from the same Access panel.

## Account types and role boundaries

The customer sign-up screen at `/signup` requires only a phone number, email
and password. The profile is created automatically through `complete-profile`
as an active **Customer / Guest** (`customer`) with no approval step, and the
customer is taken straight into EVA. Customer accounts can browse, buy, place
orders, top up the wallet and subscribe to memberships; they cannot sell or
deliver.

Seller and courier sign-up with review is not open on `/signup` yet. Existing
customer accounts may still apply for seller/courier roles at `/apply`; those
applications go to the Founder (or a customer-service seat granted
application-review permission), and approved sellers/couriers keep their own
scoped tools:

- **Seller** (`seller`): one store and products, both still Founder-reviewed.
- **Courier** (`courier`): only deliveries assigned to them.

## Store, product and order flow

1. A seller creates a store at `/seller`; it starts as `pending`.
2. The Founder approves the store at `/staff?tab=stores` (or `/founder` → Seller
   setup). Store location coordinates can be set from the seller's store form.
3. The seller submits a product; it starts as `pending_review`.
4. The Founder approves the product at `/staff?tab=products`. Only approved
   products in approved stores appear in `/marketplace`.
5. A customer adds a delivery address with optional map coordinates, places the
   order, and the seller moves it through confirm → process → ready.
6. The Founder assigns a courier. The courier sees the store location and the
   customer location on their delivery board and can open either in Maps.
7. Every new seller/courier account, store, product, role application, top-up,
   membership payment, order and support ticket notifies the Founder.

## Transfers and payments

- `/transfer`, `/wallet` and the membership payment dialog all require a
  **transfer screenshot** (uploaded to the `payment-receipts` bucket, max 5 MB).
- The **reference number is optional**. When it is left empty, the backend
  stores an internal `NOREF-…` placeholder and staff screens show "No reference".
- The Founder (or a customer-service seat granted payment-review permission)
  reviews the screenshot and approves or rejects the transfer. Approval credits
  the wallet or activates the membership through the ledger; rejection sends
  the reason to the customer.

## Verification

The Founder-only and customer-service permission model, account types, map
locations, transfer screenshot upload and role boundaries are documented in
`TEST_REPORT.md`. All live checks must be run with real accounts after the
platform rebuilds and applies the new migration files.
