-- EVA Phase 1: customer addresses, cash-on-delivery orders, delivery assignments and tracking.

create table if not exists addresses (
  id integer primary key,
  user_id uuid not null default (auth.uid()) references profiles (user_id) on delete cascade,
  label text not null default 'home' check (length(trim(label)) between 1 and 40),
  recipient_name text not null check (length(trim(recipient_name)) between 2 and 120),
  phone text not null check (length(trim(phone)) between 7 and 24),
  governorate text not null check (length(trim(governorate)) between 2 and 80),
  city text not null check (length(trim(city)) between 2 and 80),
  address_line text not null check (length(trim(address_line)) between 5 and 300),
  building text,
  apartment text,
  notes text,
  is_default boolean not null default 0,
  created_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);
create index if not exists addresses_user_idx on addresses (user_id);

-- Orders are created only by the protected checkout workflow (Phase 3), so prices,
-- totals, stock and statuses cannot be forged by a browser insert or update.
-- Phase 1 ships with Cash on Delivery only.
create table if not exists orders (
  id integer primary key,
  order_number text not null unique check (length(order_number) between 6 and 40),
  customer_id uuid not null references profiles (user_id),
  store_id integer not null references seller_stores (id),
  status text not null default 'pending' check (status in (
    'pending', 'confirmed', 'processing', 'ready_for_delivery', 'assigned',
    'out_for_delivery', 'delivered', 'cancelled', 'returned', 'refunded'
  )),
  payment_method text not null default 'cash_on_delivery' check (payment_method = 'cash_on_delivery'),
  payment_status text not null default 'unpaid' check (payment_status in ('unpaid', 'paid', 'refunded', 'failed')),
  currency text not null default 'EGP' check (currency = 'EGP'),
  subtotal_piastres integer not null check (subtotal_piastres >= 0),
  delivery_fee_piastres integer not null default 0 check (delivery_fee_piastres >= 0),
  discount_piastres integer not null default 0 check (discount_piastres >= 0),
  total_piastres integer not null check (total_piastres >= 0),
  recipient_name text not null check (length(trim(recipient_name)) between 2 and 120),
  recipient_phone text not null check (length(trim(recipient_phone)) between 7 and 24),
  governorate text not null check (length(trim(governorate)) between 2 and 80),
  city text not null check (length(trim(city)) between 2 and 80),
  address_line text not null check (length(trim(address_line)) between 5 and 300),
  address_notes text,
  cancelled_at timestamptz,
  cancel_reason text,
  delivered_at timestamptz,
  created_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  check (total_piastres = subtotal_piastres + delivery_fee_piastres - discount_piastres)
);
create index if not exists orders_customer_idx on orders (customer_id);
create index if not exists orders_store_idx on orders (store_id);
create index if not exists orders_status_idx on orders (status);
create index if not exists orders_created_idx on orders (created_at);

create table if not exists order_items (
  id integer primary key,
  order_id integer not null references orders (id) on delete cascade,
  product_id integer references products (id) on delete set null,
  product_name_ar text not null,
  product_name_en text not null,
  sku text,
  unit_price_piastres integer not null check (unit_price_piastres > 0),
  quantity integer not null check (quantity > 0 and quantity <= 1000),
  line_total_piastres integer not null check (line_total_piastres = unit_price_piastres * quantity),
  created_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);
create index if not exists order_items_order_idx on order_items (order_id);
create index if not exists order_items_product_idx on order_items (product_id);

-- One delivery assignment per order; reassignment updates the same row and is audited
-- by server functions. Supports EVA couriers and external delivery partners.
create table if not exists delivery_assignments (
  id integer primary key,
  order_id integer not null unique references orders (id) on delete cascade,
  provider_type text not null check (provider_type in ('eva_courier', 'external_partner')),
  courier_id uuid references profiles (user_id),
  partner_id uuid references profiles (user_id),
  company_name text,
  status text not null default 'pending' check (status in (
    'pending', 'offered', 'accepted', 'picked_up', 'out_for_delivery',
    'delivered', 'failed', 'cancelled', 'rejected'
  )),
  assigned_by uuid references profiles (user_id),
  delivery_fee_piastres integer not null default 0 check (delivery_fee_piastres >= 0),
  cod_collected_piastres integer check (cod_collected_piastres is null or cod_collected_piastres >= 0),
  notes text,
  assigned_at timestamptz,
  accepted_at timestamptz,
  picked_up_at timestamptz,
  delivered_at timestamptz,
  created_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  check (
    (provider_type = 'eva_courier' and partner_id is null)
    or (provider_type = 'external_partner' and courier_id is null)
  ),
  check (
    status in ('pending', 'cancelled')
    or (provider_type = 'eva_courier' and courier_id is not null)
    or (provider_type = 'external_partner' and partner_id is not null)
  )
);
create index if not exists delivery_assignments_courier_idx on delivery_assignments (courier_id);
create index if not exists delivery_assignments_partner_idx on delivery_assignments (partner_id);
create index if not exists delivery_assignments_status_idx on delivery_assignments (status);

create table if not exists delivery_tracking_events (
  id integer primary key,
  order_id integer not null references orders (id) on delete cascade,
  assignment_id integer references delivery_assignments (id) on delete set null,
  status text not null check (status in (
    'pending', 'offered', 'accepted', 'picked_up', 'out_for_delivery',
    'delivered', 'failed', 'cancelled', 'rejected'
  )),
  description text,
  location_text text,
  created_by uuid references profiles (user_id),
  created_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);
create index if not exists delivery_tracking_events_order_idx on delivery_tracking_events (order_id);
create index if not exists delivery_tracking_events_created_idx on delivery_tracking_events (created_at);

-- Security-definer helper breaks the orders <-> delivery_assignments policy cycle.
-- A courier or external partner sees an order only while holding an active role and
-- a non-cancelled/rejected assignment.
create or replace function is_assigned_to_order(_order_id integer) returns boolean
language sql stable security definer
as $$
  select exists (
    select 1
    from delivery_assignments d
    join profiles p on p.user_id = auth.uid()
    where d.order_id = _order_id
      and d.status not in ('cancelled', 'rejected')
      and p.status = 'active'
      and (
        (p.role = 'courier' and d.courier_id = p.user_id)
        or (p.role = 'external_delivery_partner' and d.partner_id = p.user_id)
      )
  )
$$;

-- addresses: customers manage only their own delivery addresses.
drop policy if exists "addresses_own_all" on addresses;
create policy "addresses_own_all" on addresses
  for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

-- orders: visible to the customer, the owning seller, assigned delivery accounts,
-- and staff. Writes are server-side only.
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
    or is_admin()
    or is_support_agent()
  );

-- order_items: follow the parent order's visibility.
drop policy if exists "order_items_select_via_order" on order_items;
create policy "order_items_select_via_order" on order_items
  for select to authenticated
  using (exists (
    select 1 from orders o
    where o.id = order_id
  ));

-- delivery_assignments: visible to the assigned active courier/partner, the order's
-- customer/seller, and staff. Writes are server-side only.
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
    or is_admin()
    or is_support_agent()
  );

-- delivery_tracking_events: follow the parent order's visibility.
drop policy if exists "delivery_tracking_events_select_via_order" on delivery_tracking_events;
create policy "delivery_tracking_events_select_via_order" on delivery_tracking_events
  for select to authenticated
  using (exists (
    select 1 from orders o
    where o.id = order_id
  ));
