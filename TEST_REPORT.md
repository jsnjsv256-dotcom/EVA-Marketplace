# EVA Setup & Test Report

Date: 2026-12-28
Environment: live preview backend (`21aed0e5-794e-430c-94e1-914c1705fe9e.preview.automo.build`)

## Update after Founder provisioning (live end-to-end execution)

The Founder account for `tywlha3@gmail.com` is active, and the following
workflows were executed end to end against the live backend:

- Founder sign-in `200`, profile role `founder` / `active`.
- Seller application `#5` approved by Founder → `200`; profile became `seller`.
- Store `#1` (`EVA Test Store`) saved by seller → `201 pending`; approved by
  Founder → `200 approved`.
- Product `#1` (`EVA Test Product`) submitted → `201 pending_review`; approved
  by Founder → `200 approved`; public marketplace query returned it at `199.00 EGP`.
- Top-up request `#3` (150.00 EGP) approved by Founder → `200 verified`,
  transaction `#1`; buyer wallet balance `0 → 15000` piastres. A second approval
  attempt returned `409 already_reviewed` with no double credit.
- Order `#1` placed (199.00 + 45.00 delivery = 244.00 EGP) → seller confirmed,
  processed and marked ready → courier application `#6` approved → delivery
  assignment `#1` offered → courier accepted, picked up, out for delivery and
  delivered. Final order: `delivered`, `payment_status: paid`, COD `24400`,
  product stock `10 → 9`, 5 tracking events recorded.
- Founder queries for `activity_log`, `role_change_log` and all profiles → `200`.

## Founder-only control verification (live)

Migration `20261228220524_founder_only_control_and_visibility.sql`, the updated
management functions, and the two new request functions (`submit-application`,
`submit-product`) are live and were verified against the preview backend:

- **Management function gates:** Admin, Support Agent, Seller, Buyer and Courier
  accounts were denied (`403`, or expected state/validation codes) on
  `review-application`, `review-payment`, `moderate-product`, `manage-platform`
  (settings, plans, broadcast, account status), `set-user-role`, `create-staff`,
  `assign-delivery`, `manage-store` moderation, `manage-order` staff actions,
  `manage-support` staff actions and `submit-product` staff paths.
- **RLS visibility:** Admin/Support see only their own profile, own role history
  and public rows; `role_applications`, `activity_log`, `staff_invites`, orders,
  wallets, top-ups, memberships, tickets, messages and delivery assignments
  returned empty for them. Seller sees only own profile/applications/store/orders;
  Buyer sees own orders/wallet; Courier sees only assigned orders/assignments.
- **Tamper attempts blocked:** direct product price `PATCH` (price stayed
  `19900`), direct product insert as seller (`403` RLS), direct store `PATCH`
  (name unchanged), direct role-application insert (`403` RLS), direct order
  `PATCH` (status stayed `delivered`), direct notification insert (`403` RLS),
  and admin/support self-promotion to Founder (role unchanged).
- **New request flows live:** `submit-product` created pending product `#2`
  (Founder notified) → Founder approved `200`, and deleted draft product `#3`;
  `submit-application` created customer application `#7` (Founder notified) →
  buyer withdrew it; `submit-product` direct price tamper on pending product `#2`
  did not change `29900`.
- **Founder operations:** `update_settings` `200`, suspend then reactivate test
  admin `200/200`, all queue/audit reads `200`, `assign-delivery` reached the
  transition check (`409 invalid_transition` on the delivered order, not `403`).
- **Frontend guard:** `isStaff` is true only for the active Founder, so `/staff`
  and its navigation entries are Founder-only; customer/seller/courier screens
  remain scoped to their own data.
- **Cleanup:** the two temporary Admin/Support verification accounts were demoted
  to `customer` by the Founder after the checks; no non-Founder staff accounts
  remain active.

## Summary

- **Real execution completed:** build checks, backend type checks, bootstrap
  authorization gates, test seller registration and application submission,
  pre-approval permission checks, wallet top-up request submission, duplicate
  reference rejection, direct-client tamper rejection, and Founder/staff
  authorization gates.
- **Failure found and fixed:** store approval was broken because the UI sent
  `action: "approve"` while `manage-store` read `body.decision`. Fixed in
  `backend/functions/manage-store/index.ts` by accepting `body.decision ?? body.action`.
- **Blocked live workflows:** Founder approval, store approval, product
  submission/approval, wallet top-up approval, delivery execution, and positive
  Founder operations require a signed-in Founder. No Founder session or setup
  secret was available to the test runner, so these were **not** executed and
  are not reported as passing.

## Setup instructions

Full step-by-step instructions are in [`FOUNDER_SETUP.md`](./FOUNDER_SETUP.md).
The required order is:

1. **Setup secret:** generate a random 32–512 character secret (for example
   `openssl rand -hex 32`) and set it as the server-only backend secret
   `FOUNDER_BOOTSTRAP_CODE`. Never use a `VITE_` prefix or commit it.
2. **Bootstrap Founder:** sign up/sign in as the intended Founder, open
   `/founder-setup`, enter the secret, and submit once. The endpoint refuses if
   any Founder/Admin already exists, expires after 24 hours, and locks after
   five failed attempts. Remove/rotate the secret after success.
3. **Approve seller:** as Founder, open `/founder` → **Seller setup** → **Seller
   applications** and approve the pending `EVA Test Seller` / `EVA Test Store`
   application. The seller then signs in, opens `/seller`, and creates
   `EVA Test Store`.
4. **Approve store:** as Founder, return to **Seller setup** → **Seller stores**
   and approve `EVA Test Store`.
5. **Create product:** the approved seller opens `/seller` → **Products** and
   submits `EVA Test Product` / `منتج اختبار EVA`, price 199 EGP, stock 10,
   SKU `EVA-TEST-001`.
6. **Approve product:** as Founder, approve it under **Products pending review**.
   Verify it appears at `/marketplace`.

## Exact tests and actual results

### 1. Static and build checks

| Test | Result |
| --- | --- |
| `deno check backend/functions/*/index.ts` (all 23 functions) | **Passed**, exit 0 |
| `tsc --noEmit` | **Passed**, exit 0 |
| `npm run build` | **Passed**, exit 0 |

### 2. Bootstrap and authorization gates

| Test | Actual result |
| --- | --- |
| Unauthenticated `POST /functions/v1/bootstrap-founder` | `401 unauthorized` |
| `GET /functions/v1/bootstrap-founder` | `405 method_not_allowed` |
| Customer calls `review-application` | `403 forbidden` |
| Customer calls `manage-store` (`action: approve`) | `403 forbidden` |
| Customer calls `moderate-product` | `403 forbidden` |
| Customer calls `manage-platform` (`update_settings`) | `403 forbidden` |
| Customer calls `manage-platform` (`update_plan`) | `403 forbidden` |
| Customer calls `manage-platform` (`broadcast_notification`) | `403 forbidden` |
| Customer calls `create-staff` | `403 forbidden` |
| Customer calls `set-user-role` | `403 forbidden` |
| Customer calls `assign-delivery` | `403 forbidden` |
| Customer calls `update-delivery` | `404 not_found` (no assignment exists; unauthenticated staff path not reached) |
| Public `GET /rest/v1/seller_stores` | `200 []` |
| Public `GET /rest/v1/products` | `200 []` |
| Public `GET /rest/v1/categories` | `200`, 5 active categories returned |

### 3. Test seller account and application

| Test | Actual result |
| --- | --- |
| Sign up `eva.seller.test.1798484516@example.com` | `200`, auth user created |
| Insert own customer profile | `201`, profile created (`role: customer`, `status: active`) |
| Submit seller application | `201`, application id `5`, `status: pending`, `requested_role: seller` |
| Seller reads own application | `200`, id `5`, pending |
| Seller profile before approval | `200`, `role: customer`, `status: active` |
| Seller calls `manage-store` before approval | `403`, "Only approved sellers can manage a store." |
| Seller calls `review-application` on own application | `403`, "Only the Founder or an Admin can review role applications." |
| Seller inserts product directly before approval | `403`, RLS policy violation (`42501`) |

### 4. Wallet top-up workflow (request side only)

| Test | Actual result |
| --- | --- |
| Buyer sign-in | `200` |
| Wallet before submission | `200`, balance `0` piastres |
| Submit top-up 150.00 EGP with fresh reference `QCP31798484889` | `201`, request id `3`, `status: submitted` |
| Submit same reference again | `409 duplicate_reference` |
| Buyer calls `review-payment` (`approve`) on own request | `403 forbidden`, "Only authorized staff can review payments." |
| Buyer directly PATCHes top-up request status to `verified` | `200 []` (RLS returned no updated rows) |
| Top-up request after tamper attempt | `200`, still `status: submitted`, `wallet_transaction_id: null` |
| Wallet after tamper attempt | `200`, balance still `0` piastres |

The top-up request is intentionally left pending. Approval and wallet credit were
**not** executed because no Founder/Admin/Support account exists to review it.

### 5. Workflows blocked by missing Founder session

The following were **not executed** and are therefore **not passing**:

- Founder bootstrap and Founder login.
- Founder approval of seller application id `5`.
- Seller store creation after approval.
- Founder store approval (including the fixed `manage-store` path).
- Seller product creation and product management as an approved seller.
- Founder product approval and marketplace listing verification.
- Wallet top-up approval and resulting ledger credit.
- Delivery workflow: order placement, seller confirmation, delivery assignment,
  courier acceptance, pickup, out-for-delivery, and delivery completion.
- Positive Founder operations: platform settings, membership plans, staff
  invitations, role changes, account status changes, and broadcasts.

Reason: the preview database has no Founder/Admin, and the one-time setup secret
is server-side and was not available to this test runner. No payment
confirmation, approval, or workflow success was simulated.

## Files changed in this phase

- `backend/functions/manage-store/index.ts` — fixed store moderation to accept
  the `action` field sent by the UI (with `decision` fallback).
- `TEST_REPORT.md` — this report.
- `FOUNDER_SETUP.md` — complete setup instructions from the earlier phases.

---

# Production upgrade verification (latest phase)

## Live checks before launch cleanup

Scripted against the preview backend with temporary accounts (all removed by the
launch cleanup migration afterwards):

| Area | Result |
| --- | --- |
| `complete-profile` creates customer, seller and courier profiles with phone | **Pass** — 201/200; repeated call does not change the role |
| Role boundaries | **Pass** — seller and courier rejected by `place-order` (`403 forbidden`); only customers can order |
| Store map location | **Pass** — seller saved `latitude`/`longitude`; stored and visible to the assigned courier |
| Customer address map location | **Pass** — address saved with coordinates; new order copied `address_latitude`/`address_longitude` |
| Delivery navigation data | **Pass** — assigned courier saw own assignment, customer coordinates on the order and store coordinates; unrelated seller saw no order |
| Optional transfer reference | **Pass** — top-up with no reference stored `NOREF-…` and notified the Founder |
| Customer-service seats | **Pass** — Founder promoted a support account; `support_tickets` default granted; access limited to tickets/orders/profiles needed for support |
| Customer-service permissions | **Pass** — granted `payments_review`, `applications_review`, `products_review`, `orders_manage` opened those reads and function gates; `manage-platform`, `set-user-role`, `set-staff-permissions`, `manage-support` remained Founder-only/denied as appropriate |
| Permission revocation | **Pass** — after all permissions were revoked, the account saw only its own customer rows and was denied `manage-support` (`403`) |
| Ownership isolation | **Pass** — revoked support saw only its own order/top-ups; other customers' order/top-ups were not visible |

## Transfer screenshot enforcement

- `submit-topup` and `submit-membership` now reject missing/empty screenshots
  with `400 receipt_required` (backend source and Deno checks pass).
- `/transfer`, `/wallet` and the membership payment dialog use the shared
  `ReceiptUpload` component: image-only, max 5 MB, uploaded to the
  `payment-receipts` public bucket under the user's own folder.
- The reference number is optional everywhere and displayed as “No reference”
  when the internal `NOREF-…` placeholder is stored.
- The bucket migration (`20261228223353_payment_receipts_bucket.sql`) and the
  receipt-required backend edits are included in this turn; they deploy with
  the next platform rebuild. Live upload and missing-screenshot rejection were
  not testable before that rebuild because the bucket did not exist yet.

## Production cleanup

`20261228224723_launch_cleanup_remove_test_data.sql` removes all verification
accounts and transactional test data, leaving only the Founder account,
categories, membership plans, platform settings and Founder bootstrap state.

## Static checks

| Command | Result |
| --- | --- |
| `deno check backend/functions/*/index.ts` (with dependency tree linked) | **Passed** after fixing nullable assignee check |
| `tsc --noEmit` | **Passed**, exit 0 |
