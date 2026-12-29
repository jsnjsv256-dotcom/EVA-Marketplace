-- Persistent customer carts. Signed-in shoppers keep one row per product;
-- guest carts stay in memory for the visit and merge into this table on sign-in.

create table if not exists cart_items (
  id integer primary key,
  user_id uuid not null default (auth.uid()) references profiles (user_id) on delete cascade,
  product_id integer not null references products (id) on delete cascade,
  quantity integer not null check (quantity between 1 and 99),
  created_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

create unique index if not exists cart_items_user_product_idx
  on cart_items (user_id, product_id);
create index if not exists cart_items_user_idx
  on cart_items (user_id, created_at);

-- cart_items: shoppers read and manage only their own cart rows.
drop policy if exists "cart_items_own_all" on cart_items;
create policy "cart_items_own_all" on cart_items
  for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());
