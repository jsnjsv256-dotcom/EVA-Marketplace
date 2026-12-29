-- EVA Phase 3: marketplace categories, secure checkout safeguards, order
-- idempotency, stock reservation/restock triggers, and delivery fee settings.

-- Categories shown in the marketplace. Icons are names resolved by the storefront.
insert or ignore into categories (slug, name_ar, name_en, description_ar, description_en, icon, sort_order, is_active) values
  ('fashion', 'الأزياء', 'Fashion', 'ملابس وإكسسوارات مختارة بعناية', 'Clothing and accessories chosen with care', 'shirt', 10, 1),
  ('electronics', 'الإلكترونيات', 'Electronics', 'هواتف وسماعات وأجهزة ذكية', 'Phones, audio and smart devices', 'smartphone', 20, 1),
  ('home-kitchen', 'المنزل والمطبخ', 'Home & Kitchen', 'كل ما يجعل منزلك أدفأ وأسهل', 'Everything that makes home warmer and easier', 'cooking-pot', 30, 1),
  ('beauty', 'الجمال والعناية', 'Beauty & Care', 'عناية شخصية ومستحضرات مختارة', 'Personal care and selected beauty essentials', 'sparkles', 40, 1),
  ('groceries', 'البقالة', 'Groceries', 'احتياجات البيت اليومية بجودة موثوقة', 'Everyday household essentials from trusted sellers', 'shopping-basket', 50, 1),
  ('baby-kids', 'الأطفال', 'Baby & Kids', 'مستلزمات الأطفال والألعاب', 'Baby essentials and toys', 'baby', 60, 1),
  ('sports', 'الرياضة', 'Sports & Fitness', 'مستلزمات الرياضة واللياقة', 'Sport and fitness gear', 'dumbbell', 70, 1),
  ('books', 'الكتب والمكتبة', 'Books & Stationery', 'كتب وقرطاسية وأدوات مكتبية', 'Books, stationery and desk essentials', 'book-open', 80, 1),
  ('handmade', 'مصنوعات يدوية', 'Handmade', 'منتجات حرفية من صنّاع محليين', 'Crafted pieces from local makers', 'palette', 90, 1),
  ('auto', 'السيارات', 'Automotive', 'إكسسوارات ومستلزمات السيارة', 'Car accessories and essentials', 'car', 100, 1);

-- Public delivery pricing. Checkout always reads these on the server.
insert or ignore into platform_settings (key, value, description, is_public) values
  ('delivery_fee_piastres', '4500', 'Flat Cash on Delivery fee per store order in piastres', 1),
  ('free_delivery_threshold_piastres', '50000', 'Subtotal threshold for free delivery in piastres', 1),
  ('cod_enabled', 'true', 'Cash on Delivery availability', 1);

-- Client checkout token makes order placement idempotent under retries.
alter table orders add column client_token text check (client_token is null or length(client_token) between 8 and 120);
create unique index if not exists orders_customer_token_idx
  on orders (customer_id, client_token) where client_token is not null;

-- Reserve stock atomically as each order item is written. A failed check aborts
-- the insert so checkout can never oversell or sell an unapproved product.
drop trigger if exists order_items_reserve_stock;
create trigger order_items_reserve_stock
before insert on order_items
when new.product_id is not null
begin
  select raise(abort, 'product_unavailable')
  where not exists (
    select 1 from products p
    where p.id = new.product_id and p.status = 'approved'
  );

  select raise(abort, 'insufficient_stock')
  where not exists (
    select 1 from products p
    where p.id = new.product_id
      and p.status = 'approved'
      and p.stock_quantity >= new.quantity
  );

  update products
  set stock_quantity = stock_quantity - new.quantity,
      updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
  where id = new.product_id;
end;

-- Rolling back an order (deleting it during a failed multi-store checkout)
-- returns reserved stock to the catalog.
drop trigger if exists order_items_restock_on_delete;
create trigger order_items_restock_on_delete
after delete on order_items
when old.product_id is not null
begin
  update products
  set stock_quantity = stock_quantity + old.quantity
  where id = old.product_id;
end;

-- Cancelling or returning a live order restocks every product once.
drop trigger if exists orders_restock_on_cancel;
create trigger orders_restock_on_cancel
after update of status on orders
when new.status in ('cancelled', 'returned', 'refunded')
  and old.status not in ('cancelled', 'returned', 'refunded')
begin
  update products
  set stock_quantity = stock_quantity + coalesce((
    select sum(oi.quantity)
    from order_items oi
    where oi.order_id = new.id and oi.product_id = products.id
  ), 0)
  where id in (
    select product_id from order_items
    where order_id = new.id and product_id is not null
  );
end;
