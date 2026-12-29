-- Production upgrade: granular customer-service permissions, support-only staff
-- access delegated by the Founder, and map coordinates for addresses, stores and
-- orders. The Founder always bypasses every permission check.

alter table profiles add column perm_support_tickets integer not null default 0;
alter table profiles add column perm_customers_view integer not null default 0;
alter table profiles add column perm_orders_manage integer not null default 0;
alter table profiles add column perm_payments_review integer not null default 0;
alter table profiles add column perm_applications_review integer not null default 0;
alter table profiles add column perm_stores_review integer not null default 0;
alter table profiles add column perm_products_review integer not null default 0;
alter table profiles add column perm_delivery_manage integer not null default 0;
alter table profiles add column perm_broadcast integer not null default 0;

alter table addresses add column latitude real;
alter table addresses add column longitude real;
alter table seller_stores add column latitude real;
alter table seller_stores add column longitude real;
alter table orders add column address_latitude real;
alter table orders add column address_longitude real;

-- Policy helpers. These SECURITY DEFINER functions read the caller's own
-- profile so policies can delegate selected customer-service capabilities.
create or replace function has_permission(p_perm text) returns boolean
language sql stable security definer
as $$
  select exists (
    select 1 from profiles p
    where p.user_id = auth.uid()
      and p.status = 'active'
      and p.role = 'support_agent'
      and (
        (p_perm = 'support_tickets' and p.perm_support_tickets = 1)
        or (p_perm = 'customers_view' and p.perm_customers_view = 1)
        or (p_perm = 'orders_manage' and p.perm_orders_manage = 1)
        or (p_perm = 'payments_review' and p.perm_payments_review = 1)
        or (p_perm = 'applications_review' and p.perm_applications_review = 1)
        or (p_perm = 'stores_review' and p.perm_stores_review = 1)
        or (p_perm = 'products_review' and p.perm_products_review = 1)
        or (p_perm = 'delivery_manage' and p.perm_delivery_manage = 1)
        or (p_perm = 'broadcast' and p.perm_broadcast = 1)
      )
  )
$$;

create or replace function has_staff_access() returns boolean
language sql stable security definer
as $$
  select exists (
    select 1 from profiles p
    where p.user_id = auth.uid()
      and p.status = 'active'
      and p.role = 'support_agent'
      and (
        p.perm_support_tickets = 1
        or p.perm_customers_view = 1
        or p.perm_orders_manage = 1
        or p.perm_payments_review = 1
        or p.perm_applications_review = 1
        or p.perm_stores_review = 1
        or p.perm_products_review = 1
        or p.perm_delivery_manage = 1
        or p.perm_broadcast = 1
      )
  )
$$;

-- Profiles: own row, Founder, or delegated support staff (needed for customer
-- and staff names across the support workspace).
drop policy if exists "profiles_select_own_or_founder" on profiles;
drop policy if exists "profiles_select_own_founder_or_support" on profiles;
create policy "profiles_select_own_founder_or_support" on profiles
  for select to authenticated
  using (user_id = auth.uid() or is_founder() or has_staff_access());

-- Role applications: own rows, Founder, or applications reviewer.
drop policy if exists "role_applications_select_own_or_founder" on role_applications;
drop policy if exists "role_applications_select_scoped" on role_applications;
create policy "role_applications_select_scoped" on role_applications
  for select to authenticated
  using (user_id = auth.uid() or is_founder() or has_permission('applications_review'));

-- Stores: public approved, own seller, Founder, or store reviewer.
drop policy if exists "seller_stores_select" on seller_stores;
create policy "seller_stores_select" on seller_stores
  for select
  using (
    status = 'approved'
    or (owner_id = auth.uid() and is_seller())
    or is_founder()
    or has_permission('stores_review')
  );

-- Products: public approved, own seller, Founder, or product reviewer.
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
    or is_founder()
    or has_permission('products_review')
  );

-- Memberships, payments and wallets: own rows, Founder, or payments reviewer.
drop policy if exists "memberships_select" on memberships;
create policy "memberships_select" on memberships
  for select to authenticated
  using (user_id = auth.uid() or is_founder() or has_permission('payments_review'));

drop policy if exists "membership_payments_select" on membership_payments;
create policy "membership_payments_select" on membership_payments
  for select to authenticated
  using (user_id = auth.uid() or is_founder() or has_permission('payments_review'));

drop policy if exists "wallet_accounts_select" on wallet_accounts;
create policy "wallet_accounts_select" on wallet_accounts
  for select to authenticated
  using (user_id = auth.uid() or is_founder() or has_permission('payments_review'));

drop policy if exists "transactions_select" on transactions;
create policy "transactions_select" on transactions
  for select to authenticated
  using (user_id = auth.uid() or is_founder() or has_permission('payments_review'));

drop policy if exists "wallet_topup_requests_select" on wallet_topup_requests;
create policy "wallet_topup_requests_select" on wallet_topup_requests
  for select to authenticated
  using (user_id = auth.uid() or is_founder() or has_permission('payments_review'));

-- Orders: customer, owning seller, assigned courier, Founder, or delegated
-- order/support/delivery staff.
drop policy if exists "orders_select_permitted" on orders;
create policy "orders_select_permitted" on orders
  for select to authenticated
  using (
    customer_id = auth.uid()
    or exists (
      select 1 from seller_stores s
      where s.id = store_id and s.owner_id = auth.uid() and is_seller()
    )
    or is_assigned_to_order(id)
    or is_founder()
    or has_permission('orders_manage')
    or has_permission('support_tickets')
    or has_permission('delivery_manage')
  );

drop policy if exists "delivery_assignments_select_permitted" on delivery_assignments;
create policy "delivery_assignments_select_permitted" on delivery_assignments
  for select to authenticated
  using (
    (courier_id = auth.uid() and is_courier())
    or (partner_id = auth.uid() and is_external_partner())
    or exists (
      select 1 from orders o
      where o.id = order_id
    )
    or is_founder()
    or has_permission('orders_manage')
    or has_permission('support_tickets')
    or has_permission('delivery_manage')
  );

-- Support tickets: customer owner, Founder, or customer-service staff.
drop policy if exists "support_tickets_select_permitted" on support_tickets;
create policy "support_tickets_select_permitted" on support_tickets
  for select to authenticated
  using (
    customer_id = auth.uid()
    or is_founder()
    or has_permission('support_tickets')
  );

drop policy if exists "support_ticket_messages_select_permitted" on support_ticket_messages;
create policy "support_ticket_messages_select_permitted" on support_ticket_messages
  for select to authenticated
  using (
    exists (
      select 1 from support_tickets t
      where t.id = ticket_id
    )
    and (
      is_internal = 0
      or is_founder()
      or has_permission('support_tickets')
    )
  );
