-- Profiles are only visible to support staff whose granted permissions need
-- customer or staff identity data. Product reviewers, application reviewers and
-- broadcasters do not receive the full customer directory.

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
        or p.perm_stores_review = 1
        or p.perm_delivery_manage = 1
      )
  )
$$;
