-- Founder-only control and visibility.
-- Global management data and writes are restricted to the active Founder.
-- Customers, sellers and delivery accounts keep access only to their own rows
-- so the marketplace can still operate; Admin/Support roles lose global access.
-- Direct client writes for role applications, stores and products are removed:
-- those requests must go through server functions that notify the Founder.

-- Profiles: own row or Founder only.
drop policy if exists "profiles_select_own_or_staff" on profiles;
drop policy if exists "profiles_select_own_or_founder" on profiles;
create policy "profiles_select_own_or_founder" on profiles
  for select to authenticated
  using (user_id = auth.uid() or is_founder());

-- Role applications: applicants read/withdraw their own; Founder reads all.
-- Submission goes through submit-application so the Founder is notified.
drop policy if exists "role_applications_select_own_or_reviewers" on role_applications;
drop policy if exists "role_applications_select_own_or_founder" on role_applications;
create policy "role_applications_select_own_or_founder" on role_applications
  for select to authenticated
  using (user_id = auth.uid() or is_founder());

drop policy if exists "role_applications_insert_own" on role_applications;

-- Role change history: own history or Founder only.
drop policy if exists "role_change_log_select" on role_change_log;
create policy "role_change_log_select" on role_change_log
  for select to authenticated
  using (target_user_id = auth.uid() or is_founder());

-- Staff invitations are visible to the Founder only.
drop policy if exists "staff_invites_select" on staff_invites;
create policy "staff_invites_select" on staff_invites
  for select to authenticated
  using (is_founder());

-- Platform settings: public keys for everyone, everything else Founder only.
drop policy if exists "platform_settings_select" on platform_settings;
create policy "platform_settings_select" on platform_settings
  for select
  using (is_public = 1 or is_founder());

-- Audit trail: Founder only.
drop policy if exists "activity_log_select" on activity_log;
create policy "activity_log_select" on activity_log
  for select to authenticated
  using (is_founder());

-- Categories: active categories are public; only Founder manages them.
drop policy if exists "categories_select" on categories;
create policy "categories_select" on categories
  for select
  using (is_active = 1 or is_founder());

drop policy if exists "categories_insert_staff" on categories;
drop policy if exists "categories_insert_founder" on categories;
create policy "categories_insert_founder" on categories
  for insert to authenticated
  with check (is_founder());

drop policy if exists "categories_update_staff" on categories;
drop policy if exists "categories_update_founder" on categories;
create policy "categories_update_founder" on categories
  for update to authenticated
  using (is_founder())
  with check (is_founder());

drop policy if exists "categories_delete_staff" on categories;
drop policy if exists "categories_delete_founder" on categories;
create policy "categories_delete_founder" on categories
  for delete to authenticated
  using (is_founder());

-- Stores: approved stores are public, sellers read their own, Founder reads all.
-- Store creation/resubmission goes through manage-store; moderation is Founder-only.
drop policy if exists "seller_stores_select" on seller_stores;
create policy "seller_stores_select" on seller_stores
  for select
  using (
    status = 'approved'
    or (owner_id = auth.uid() and is_seller())
    or is_founder()
  );

drop policy if exists "seller_stores_insert_own_pending" on seller_stores;

drop policy if exists "seller_stores_update_moderators" on seller_stores;
drop policy if exists "seller_stores_update_founder" on seller_stores;
create policy "seller_stores_update_founder" on seller_stores
  for update to authenticated
  using (is_founder())
  with check (is_founder());

-- Products: approved products in approved stores are public; sellers read their
-- own products; Founder reads all. Product save/submission/deletion goes through
-- submit-product; moderation is Founder-only.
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
  );

drop policy if exists "products_insert_own_draft" on products;
drop policy if exists "products_update_own_unapproved" on products;
drop policy if exists "products_delete_own_unapproved" on products;

drop policy if exists "products_update_moderators" on products;
drop policy if exists "products_update_founder" on products;
create policy "products_update_founder" on products
  for update to authenticated
  using (is_founder())
  with check (is_founder());

-- Membership plans: active plans are public; Founder reads and edits all.
drop policy if exists "membership_plans_select" on membership_plans;
create policy "membership_plans_select" on membership_plans
  for select
  using (is_active = 1 or is_founder());

-- Memberships and payments: own rows or Founder only.
drop policy if exists "memberships_select" on memberships;
create policy "memberships_select" on memberships
  for select to authenticated
  using (user_id = auth.uid() or is_founder());

drop policy if exists "membership_payments_select" on membership_payments;
create policy "membership_payments_select" on membership_payments
  for select to authenticated
  using (user_id = auth.uid() or is_founder());

-- Wallets and ledger: own rows or Founder only.
drop policy if exists "wallet_accounts_select" on wallet_accounts;
create policy "wallet_accounts_select" on wallet_accounts
  for select to authenticated
  using (user_id = auth.uid() or is_founder());

drop policy if exists "transactions_select" on transactions;
create policy "transactions_select" on transactions
  for select to authenticated
  using (user_id = auth.uid() or is_founder());

drop policy if exists "wallet_topup_requests_select" on wallet_topup_requests;
create policy "wallet_topup_requests_select" on wallet_topup_requests
  for select to authenticated
  using (user_id = auth.uid() or is_founder());

-- Orders: customer, owning seller, assigned delivery account, or Founder only.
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
  );

-- Delivery assignments: assigned courier/partner, order participants, or Founder.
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
  );

-- Support tickets: the ticket owner or Founder only.
drop policy if exists "support_tickets_select_permitted" on support_tickets;
create policy "support_tickets_select_permitted" on support_tickets
  for select to authenticated
  using (customer_id = auth.uid() or is_founder());

-- Ticket messages: visible with the parent ticket; internal notes Founder-only.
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
    )
  );

-- Backfill one unread Founder notification for request queues that already
-- contain pending rows when this migration is applied.
insert into notifications (user_id, type, title_ar, title_en, body_ar, body_en, link)
select
  p.user_id,
  'founder_role_application',
  'طلبات انضمام بانتظار المراجعة',
  'Role applications awaiting review',
  'لديك ' || (select count(*) from role_applications where status in ('pending', 'under_review')) || ' طلب انضمام بانتظار مراجعتك.',
  'You have ' || (select count(*) from role_applications where status in ('pending', 'under_review')) || ' role application(s) awaiting your review.',
  '/staff?tab=access'
from profiles p
where p.role = 'founder' and p.status = 'active'
  and exists (select 1 from role_applications where status in ('pending', 'under_review'))
  and not exists (
    select 1 from notifications n
    where n.user_id = p.user_id and n.type = 'founder_role_application' and n.is_read = 0
  );

insert into notifications (user_id, type, title_ar, title_en, body_ar, body_en, link)
select
  p.user_id,
  'founder_store_submitted',
  'متاجر بانتظار المراجعة',
  'Stores awaiting review',
  'لديك ' || (select count(*) from seller_stores where status = 'pending') || ' متجر بانتظار مراجعتك.',
  'You have ' || (select count(*) from seller_stores where status = 'pending') || ' store(s) awaiting your review.',
  '/staff?tab=stores'
from profiles p
where p.role = 'founder' and p.status = 'active'
  and exists (select 1 from seller_stores where status = 'pending')
  and not exists (
    select 1 from notifications n
    where n.user_id = p.user_id and n.type = 'founder_store_submitted' and n.is_read = 0
  );

insert into notifications (user_id, type, title_ar, title_en, body_ar, body_en, link)
select
  p.user_id,
  'founder_product_submitted',
  'منتجات بانتظار المراجعة',
  'Products awaiting review',
  'لديك ' || (select count(*) from products where status = 'pending_review') || ' منتج بانتظار مراجعتك.',
  'You have ' || (select count(*) from products where status = 'pending_review') || ' product(s) awaiting your review.',
  '/staff?tab=products'
from profiles p
where p.role = 'founder' and p.status = 'active'
  and exists (select 1 from products where status = 'pending_review')
  and not exists (
    select 1 from notifications n
    where n.user_id = p.user_id and n.type = 'founder_product_submitted' and n.is_read = 0
  );

insert into notifications (user_id, type, title_ar, title_en, body_ar, body_en, link)
select
  p.user_id,
  'founder_topup_request',
  'طلبات شحن بانتظار المراجعة',
  'Top-up requests awaiting review',
  'لديك ' || (select count(*) from wallet_topup_requests where status in ('submitted', 'under_review')) || ' طلب شحن محفظة بانتظار مراجعتك.',
  'You have ' || (select count(*) from wallet_topup_requests where status in ('submitted', 'under_review')) || ' wallet top-up request(s) awaiting your review.',
  '/staff?tab=payments'
from profiles p
where p.role = 'founder' and p.status = 'active'
  and exists (select 1 from wallet_topup_requests where status in ('submitted', 'under_review'))
  and not exists (
    select 1 from notifications n
    where n.user_id = p.user_id and n.type = 'founder_topup_request' and n.is_read = 0
  );

insert into notifications (user_id, type, title_ar, title_en, body_ar, body_en, link)
select
  p.user_id,
  'founder_membership_payment',
  'مدفوعات عضويات بانتظار المراجعة',
  'Membership payments awaiting review',
  'لديك ' || (select count(*) from membership_payments where status in ('submitted', 'under_review')) || ' دفعة عضوية بانتظار مراجعتك.',
  'You have ' || (select count(*) from membership_payments where status in ('submitted', 'under_review')) || ' membership payment(s) awaiting your review.',
  '/staff?tab=payments'
from profiles p
where p.role = 'founder' and p.status = 'active'
  and exists (select 1 from membership_payments where status in ('submitted', 'under_review'))
  and not exists (
    select 1 from notifications n
    where n.user_id = p.user_id and n.type = 'founder_membership_payment' and n.is_read = 0
  );

insert into notifications (user_id, type, title_ar, title_en, body_ar, body_en, link)
select
  p.user_id,
  'founder_support_ticket',
  'تذاكر دعم مفتوحة',
  'Open support tickets',
  'لديك ' || (select count(*) from support_tickets where status in ('open', 'in_progress', 'waiting_customer')) || ' تذكرة دعم تحتاج إلى متابعة.',
  'You have ' || (select count(*) from support_tickets where status in ('open', 'in_progress', 'waiting_customer')) || ' support ticket(s) needing attention.',
  '/staff?tab=support'
from profiles p
where p.role = 'founder' and p.status = 'active'
  and exists (select 1 from support_tickets where status in ('open', 'in_progress', 'waiting_customer'))
  and not exists (
    select 1 from notifications n
    where n.user_id = p.user_id and n.type = 'founder_support_ticket' and n.is_read = 0
  );
