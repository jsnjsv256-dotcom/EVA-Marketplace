-- EVA Phase 1: catalog, seller stores, memberships, wallet accounts and ledger.

create table if not exists categories (
  id integer primary key,
  slug text not null unique check (length(slug) between 2 and 80),
  name_ar text not null check (length(trim(name_ar)) between 2 and 120),
  name_en text not null check (length(trim(name_en)) between 2 and 120),
  description_ar text,
  description_en text,
  icon text,
  image_url text,
  parent_id integer references categories (id) on delete set null,
  sort_order integer not null default 0,
  is_active boolean not null default 1,
  created_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);
create index if not exists categories_parent_idx on categories (parent_id);
create index if not exists categories_active_idx on categories (is_active, sort_order);

create table if not exists seller_stores (
  id integer primary key,
  owner_id uuid not null unique default (auth.uid()) references profiles (user_id) on delete cascade,
  name_ar text not null check (length(trim(name_ar)) between 2 and 120),
  name_en text not null check (length(trim(name_en)) between 2 and 120),
  slug text not null unique check (length(slug) between 2 and 100),
  description_ar text,
  description_en text,
  logo_url text,
  banner_url text,
  phone text,
  whatsapp text,
  city text,
  address text,
  status text not null default 'pending' check (status in ('pending', 'approved', 'suspended', 'rejected', 'closed')),
  is_verified boolean not null default 0,
  rejection_reason text,
  approved_by uuid references profiles (user_id),
  approved_at timestamptz,
  created_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);
create index if not exists seller_stores_status_idx on seller_stores (status);
create index if not exists seller_stores_city_idx on seller_stores (city);

create table if not exists products (
  id integer primary key,
  store_id integer not null references seller_stores (id) on delete cascade,
  category_id integer references categories (id) on delete set null,
  name_ar text not null check (length(trim(name_ar)) between 2 and 200),
  name_en text not null check (length(trim(name_en)) between 2 and 200),
  slug text not null check (length(slug) between 2 and 140),
  description_ar text,
  description_en text,
  price_piastres integer not null check (price_piastres > 0),
  compare_at_price_piastres integer check (compare_at_price_piastres is null or compare_at_price_piastres > price_piastres),
  stock_quantity integer not null default 0 check (stock_quantity >= 0),
  sku text,
  images json not null default ('[]'),
  status text not null default 'draft' check (status in ('draft', 'pending_review', 'approved', 'rejected', 'suspended', 'archived')),
  moderation_note text,
  moderated_by uuid references profiles (user_id),
  moderated_at timestamptz,
  is_featured boolean not null default 0,
  created_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  unique (store_id, slug)
);
create index if not exists products_store_idx on products (store_id);
create index if not exists products_category_idx on products (category_id);
create index if not exists products_status_idx on products (status);
create index if not exists products_featured_idx on products (is_featured, created_at);

-- Founder-editable membership catalog. Paid tiers start inactive with zero price
-- so no invented prices are published; the Founder sets real prices and benefits.
create table if not exists membership_plans (
  id integer primary key,
  tier text not null check (tier in ('normal', 'vip', 'gold')),
  billing_cycle text not null check (billing_cycle in ('weekly', 'monthly')),
  name_ar text not null,
  name_en text not null,
  price_piastres integer not null default 0 check (price_piastres >= 0),
  benefits json not null default ('[]'),
  is_active boolean not null default 0,
  sort_order integer not null default 0,
  updated_by uuid references profiles (user_id),
  created_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  unique (tier, billing_cycle),
  check (is_active = 0 or tier = 'normal' or price_piastres > 0)
);

insert or ignore into membership_plans (tier, billing_cycle, name_ar, name_en, price_piastres, benefits, is_active, sort_order) values
  ('normal', 'weekly', 'عادي / مجاني - أسبوعي', 'Free / Normal - Weekly', 0, '[]', 1, 10),
  ('normal', 'monthly', 'عادي / مجاني - شهري', 'Free / Normal - Monthly', 0, '[]', 1, 11),
  ('vip', 'weekly', 'VIP - أسبوعي', 'VIP - Weekly', 0, '[]', 0, 20),
  ('vip', 'monthly', 'VIP - شهري', 'VIP - Monthly', 0, '[]', 0, 21),
  ('gold', 'weekly', 'Gold - أسبوعي', 'Gold - Weekly', 0, '[]', 0, 30),
  ('gold', 'monthly', 'Gold - شهري', 'Gold - Monthly', 0, '[]', 0, 31);

create table if not exists memberships (
  id integer primary key,
  user_id uuid not null default (auth.uid()) references profiles (user_id) on delete cascade,
  plan_id integer not null references membership_plans (id),
  tier text not null check (tier in ('normal', 'vip', 'gold')),
  billing_cycle text not null check (billing_cycle in ('weekly', 'monthly')),
  status text not null default 'pending_payment' check (status in ('pending_payment', 'active', 'expired', 'cancelled', 'rejected')),
  price_paid_piastres integer not null default 0 check (price_paid_piastres >= 0),
  starts_at timestamptz,
  expires_at timestamptz,
  approved_by uuid references profiles (user_id),
  payment_id integer,
  cancelled_at timestamptz,
  created_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);
create unique index if not exists memberships_one_active_idx
  on memberships (user_id) where status = 'active';
create index if not exists memberships_user_idx on memberships (user_id);
create index if not exists memberships_status_idx on memberships (status);

-- Manual Vodafone Cash membership payments. A receipt screenshot is only a claim;
-- rows are created and verified by server-side workflows, never credited directly.
create table if not exists membership_payments (
  id integer primary key,
  user_id uuid not null default (auth.uid()) references profiles (user_id),
  plan_id integer not null references membership_plans (id),
  membership_id integer references memberships (id) on delete set null,
  amount_piastres integer not null check (amount_piastres > 0),
  currency text not null default 'EGP' check (currency = 'EGP'),
  method text not null default 'vodafone_cash' check (method = 'vodafone_cash'),
  payer_phone text not null check (length(trim(payer_phone)) between 7 and 24),
  reference_number text not null check (length(trim(reference_number)) between 3 and 120),
  receipt_url text,
  status text not null default 'submitted' check (status in ('submitted', 'under_review', 'verified', 'rejected')),
  verified_by uuid references profiles (user_id),
  verified_at timestamptz,
  rejection_reason text,
  created_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);
create unique index if not exists membership_payments_reference_idx
  on membership_payments (method, reference_number);
create index if not exists membership_payments_user_idx on membership_payments (user_id);
create index if not exists membership_payments_status_idx on membership_payments (status);

-- Wallet balances are stored in integer piastres to avoid floating-point money errors.
-- No authenticated role has insert/update/delete policies here; every balance change
-- goes through protected server-side accounting that writes a ledger row too.
create table if not exists wallet_accounts (
  id integer primary key,
  user_id uuid not null unique default (auth.uid()) references profiles (user_id) on delete cascade,
  currency text not null default 'EGP' check (currency = 'EGP'),
  balance_piastres integer not null default 0 check (balance_piastres >= 0),
  is_frozen boolean not null default 0,
  created_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);
create index if not exists wallet_accounts_user_idx on wallet_accounts (user_id);

-- Append-only wallet ledger. idempotency_key is unique, and reference-level
-- uniqueness blocks double-crediting one top-up, membership payment, or order payment.
create table if not exists transactions (
  id integer primary key,
  wallet_account_id integer not null references wallet_accounts (id) on delete cascade,
  user_id uuid not null references profiles (user_id),
  type text not null check (type in (
    'topup', 'membership_payment', 'order_payment', 'order_refund',
    'order_settlement', 'payout', 'manual_adjustment', 'reversal'
  )),
  direction text not null check (direction in ('credit', 'debit')),
  amount_piastres integer not null check (amount_piastres > 0),
  balance_after_piastres integer not null check (balance_after_piastres >= 0),
  currency text not null default 'EGP' check (currency = 'EGP'),
  status text not null default 'posted' check (status in ('posted', 'reversed')),
  idempotency_key text not null unique check (length(idempotency_key) between 8 and 160),
  reference_type text,
  reference_id integer,
  description text,
  metadata json not null default ('{}'),
  created_by uuid references profiles (user_id),
  created_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);
create unique index if not exists transactions_reference_unique_idx
  on transactions (type, reference_type, reference_id)
  where reference_id is not null and type in ('topup', 'membership_payment', 'order_payment');
create index if not exists transactions_wallet_idx on transactions (wallet_account_id);
create index if not exists transactions_user_idx on transactions (user_id);
create index if not exists transactions_created_idx on transactions (created_at);

create table if not exists wallet_topup_requests (
  id integer primary key,
  user_id uuid not null default (auth.uid()) references profiles (user_id),
  amount_piastres integer not null check (amount_piastres > 0),
  currency text not null default 'EGP' check (currency = 'EGP'),
  method text not null default 'vodafone_cash' check (method = 'vodafone_cash'),
  payer_phone text not null check (length(trim(payer_phone)) between 7 and 24),
  reference_number text not null check (length(trim(reference_number)) between 3 and 120),
  receipt_url text,
  status text not null default 'submitted' check (status in ('submitted', 'under_review', 'verified', 'rejected')),
  verified_by uuid references profiles (user_id),
  verified_at timestamptz,
  rejection_reason text,
  wallet_transaction_id integer references transactions (id) on delete set null,
  created_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);
create unique index if not exists wallet_topup_requests_reference_idx
  on wallet_topup_requests (method, reference_number);
create index if not exists wallet_topup_requests_user_idx on wallet_topup_requests (user_id);
create index if not exists wallet_topup_requests_status_idx on wallet_topup_requests (status);

-- categories: active categories are public; Founder/Admin manage the catalog.
drop policy if exists "categories_select" on categories;
create policy "categories_select" on categories
  for select
  using (is_active = 1 or is_founder() or is_admin());

drop policy if exists "categories_insert_staff" on categories;
create policy "categories_insert_staff" on categories
  for insert to authenticated
  with check (is_founder() or is_admin());

drop policy if exists "categories_update_staff" on categories;
create policy "categories_update_staff" on categories
  for update to authenticated
  using (is_founder() or is_admin())
  with check (is_founder() or is_admin());

drop policy if exists "categories_delete_staff" on categories;
create policy "categories_delete_staff" on categories
  for delete to authenticated
  using (is_founder() or is_admin());

-- seller_stores: approved stores are public. Sellers create one pending store and
-- can read their own; Founder/Admin moderate and Support reads for customer help.
-- Store profile edits after approval run through protected functions in Phase 3.
drop policy if exists "seller_stores_select" on seller_stores;
create policy "seller_stores_select" on seller_stores
  for select
  using (
    status = 'approved'
    or (owner_id = auth.uid() and is_seller())
    or is_staff_member()
  );

drop policy if exists "seller_stores_insert_own_pending" on seller_stores;
create policy "seller_stores_insert_own_pending" on seller_stores
  for insert to authenticated
  with check (
    owner_id = auth.uid()
    and is_seller()
    and status = 'pending'
    and is_verified = 0
    and rejection_reason is null
    and approved_by is null
    and approved_at is null
  );

drop policy if exists "seller_stores_update_moderators" on seller_stores;
create policy "seller_stores_update_moderators" on seller_stores
  for update to authenticated
  using (is_founder() or is_admin())
  with check (is_founder() or is_admin());

-- products: approved products in approved stores are public. Sellers can create
-- drafts, edit only drafts/rejected rows, and resubmit for review. They cannot
-- self-approve, feature, or moderate. Founder/Admin moderate.
drop policy if exists "products_select" on products;
create policy "products_select" on products
  for select
  using (
    (status = 'approved' and exists (
      select 1 from seller_stores s
      where s.id = store_id and s.status = 'approved'
    ))
    or exists (
      select 1 from seller_stores s
      where s.id = store_id and s.owner_id = auth.uid() and is_seller()
    )
    or is_staff_member()
  );

drop policy if exists "products_insert_own_draft" on products;
create policy "products_insert_own_draft" on products
  for insert to authenticated
  with check (
    status in ('draft', 'pending_review')
    and moderation_note is null
    and moderated_by is null
    and moderated_at is null
    and is_featured = 0
    and is_seller()
    and exists (
      select 1 from seller_stores s
      where s.id = store_id and s.owner_id = auth.uid() and s.status = 'approved'
    )
  );

drop policy if exists "products_update_own_unapproved" on products;
create policy "products_update_own_unapproved" on products
  for update to authenticated
  using (
    status in ('draft', 'rejected')
    and is_seller()
    and exists (
      select 1 from seller_stores s
      where s.id = store_id and s.owner_id = auth.uid()
    )
  )
  with check (
    status in ('draft', 'pending_review')
    and moderated_by is null
    and moderated_at is null
    and is_featured = 0
    and is_seller()
    and exists (
      select 1 from seller_stores s
      where s.id = store_id and s.owner_id = auth.uid()
    )
  );

drop policy if exists "products_update_moderators" on products;
create policy "products_update_moderators" on products
  for update to authenticated
  using (is_founder() or is_admin())
  with check (is_founder() or is_admin());

drop policy if exists "products_delete_own_unapproved" on products;
create policy "products_delete_own_unapproved" on products
  for delete to authenticated
  using (
    status in ('draft', 'rejected')
    and is_seller()
    and exists (
      select 1 from seller_stores s
      where s.id = store_id and s.owner_id = auth.uid()
    )
  );

-- membership_plans: active plans are public. Only the Founder edits prices/benefits.
drop policy if exists "membership_plans_select" on membership_plans;
create policy "membership_plans_select" on membership_plans
  for select
  using (is_active = 1 or is_founder() or is_admin());

drop policy if exists "membership_plans_update_founder" on membership_plans;
create policy "membership_plans_update_founder" on membership_plans
  for update to authenticated
  using (is_founder())
  with check (is_founder());

-- memberships and membership_payments: read-only to users and staff via RLS;
-- activation and verification are server-side workflows.
drop policy if exists "memberships_select" on memberships;
create policy "memberships_select" on memberships
  for select to authenticated
  using (user_id = auth.uid() or is_staff_member());

drop policy if exists "membership_payments_select" on membership_payments;
create policy "membership_payments_select" on membership_payments
  for select to authenticated
  using (user_id = auth.uid() or is_staff_member());

-- wallet_accounts, transactions and top-up requests are read-only via RLS.
-- No authenticated role can credit a balance or forge a ledger entry directly.
drop policy if exists "wallet_accounts_select" on wallet_accounts;
create policy "wallet_accounts_select" on wallet_accounts
  for select to authenticated
  using (user_id = auth.uid() or is_staff_member());

drop policy if exists "transactions_select" on transactions;
create policy "transactions_select" on transactions
  for select to authenticated
  using (user_id = auth.uid() or is_staff_member());

drop policy if exists "wallet_topup_requests_select" on wallet_topup_requests;
create policy "wallet_topup_requests_select" on wallet_topup_requests
  for select to authenticated
  using (user_id = auth.uid() or is_staff_member());
