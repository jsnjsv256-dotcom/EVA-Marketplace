-- EVA Phase 1: identity, RBAC, one-time Founder bootstrap, audit and settings.
-- All app tables are unqualified and use integer primary keys.

create table if not exists profiles (
  id integer primary key,
  user_id uuid not null unique default (auth.uid()) references auth.users (id) on delete cascade,
  full_name text not null check (length(trim(full_name)) between 2 and 120),
  email text not null check (length(trim(email)) between 3 and 254),
  phone text check (phone is null or length(trim(phone)) between 7 and 24),
  business_name text,
  city text,
  role text not null default 'customer' check (role in (
    'customer', 'seller', 'support_agent', 'courier',
    'external_delivery_partner', 'admin', 'founder'
  )),
  status text not null default 'active' check (status in ('active', 'suspended', 'revoked')),
  locale text not null default 'ar' check (locale in ('ar', 'en')),
  avatar_url text,
  created_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

-- At most one Founder account can ever exist, even if a later bug tries to insert another.
create unique index if not exists profiles_single_founder_idx
  on profiles (role) where role = 'founder';
create index if not exists profiles_role_idx on profiles (role);
create index if not exists profiles_email_idx on profiles (email);

-- Singleton state machine for the one-time Founder bootstrap.
-- Only a Founder can read its state, and nobody can write it through the API:
-- server functions using the service key are the only writers, so the browser
-- can never reset attempts, reopen the window, or inspect it before initialization.
create table if not exists founder_bootstrap (
  id integer primary key check (id = 1),
  status text not null default 'open' check (status in ('open', 'completed', 'expired', 'locked')),
  window_opened_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  window_expires_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now', '+24 hours')),
  failed_attempts integer not null default 0 check (failed_attempts >= 0 and failed_attempts <= 5),
  max_attempts integer not null default 5 check (max_attempts = 5),
  founder_user_id uuid,
  founder_email text,
  last_attempt_at timestamptz,
  completed_at timestamptz,
  closed_at timestamptz,
  created_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  check (status = 'completed' or founder_user_id is null),
  check (status <> 'completed' or (founder_user_id is not null and completed_at is not null))
);
create unique index if not exists founder_bootstrap_one_founder_idx
  on founder_bootstrap (founder_user_id) where founder_user_id is not null;

insert or ignore into founder_bootstrap (id) values (1);

create table if not exists role_applications (
  id integer primary key,
  user_id uuid not null default (auth.uid()) references profiles (user_id) on delete cascade,
  requested_role text not null check (requested_role in ('seller', 'courier', 'external_delivery_partner')),
  status text not null default 'pending' check (status in ('pending', 'under_review', 'approved', 'rejected', 'withdrawn')),
  full_name text not null check (length(trim(full_name)) between 2 and 120),
  business_name text,
  phone text not null check (length(trim(phone)) between 7 and 24),
  city text not null check (length(trim(city)) between 2 and 80),
  details json not null default ('{}'),
  documents json not null default ('[]'),
  reviewer_note text,
  reviewed_by uuid references profiles (user_id),
  reviewed_at timestamptz,
  withdrawn_at timestamptz,
  created_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  check (requested_role = 'courier' or (business_name is not null and length(trim(business_name)) between 2 and 160))
);
create unique index if not exists role_applications_one_open_idx
  on role_applications (user_id) where status in ('pending', 'under_review');
create index if not exists role_applications_user_idx on role_applications (user_id);
create index if not exists role_applications_status_idx on role_applications (status);

-- Append-only audit trail of every role change. Written only by server functions.
create table if not exists role_change_log (
  id integer primary key,
  actor_id uuid references profiles (user_id),
  target_user_id uuid not null references profiles (user_id),
  action text not null check (action in (
    'bootstrap_founder', 'role_changed', 'admin_role_changed',
    'application_approved', 'application_rejected', 'staff_invite_accepted'
  )),
  old_role text check (old_role is null or old_role in (
    'customer', 'seller', 'support_agent', 'courier',
    'external_delivery_partner', 'admin', 'founder'
  )),
  new_role text check (new_role is null or new_role in (
    'customer', 'seller', 'support_agent', 'courier',
    'external_delivery_partner', 'admin', 'founder'
  )),
  reason text,
  source text not null check (length(source) between 2 and 80),
  created_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);
create index if not exists role_change_log_target_idx on role_change_log (target_user_id);
create index if not exists role_change_log_created_idx on role_change_log (created_at);

-- One-time staff invitations. Only hashes of invite tokens are stored.
create table if not exists staff_invites (
  id integer primary key,
  email text not null check (length(email) between 5 and 254),
  role text not null check (role in ('admin', 'support_agent')),
  full_name text,
  phone text,
  note text,
  token_hash text not null unique check (length(token_hash) = 64),
  status text not null default 'pending' check (status in ('pending', 'accepted', 'revoked', 'expired')),
  invited_by uuid not null references profiles (user_id),
  accepted_by uuid references profiles (user_id),
  expires_at timestamptz not null,
  accepted_at timestamptz,
  created_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);
create unique index if not exists staff_invites_one_pending_email_idx
  on staff_invites (email) where status = 'pending';
create index if not exists staff_invites_invited_by_idx on staff_invites (invited_by);

create table if not exists platform_settings (
  key text primary key check (length(key) between 2 and 80),
  value json not null,
  description text,
  is_public boolean not null default 0,
  updated_by uuid references profiles (user_id),
  updated_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

-- Append-only operational audit log. Written only by server functions.
create table if not exists activity_log (
  id integer primary key,
  actor_id uuid references profiles (user_id),
  action text not null check (length(action) between 2 and 80),
  entity_type text not null check (length(entity_type) between 2 and 80),
  entity_id text,
  details json not null default ('{}'),
  created_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);
create index if not exists activity_log_actor_idx on activity_log (actor_id);
create index if not exists activity_log_entity_idx on activity_log (entity_type, entity_id);
create index if not exists activity_log_created_idx on activity_log (created_at);

-- Policy helpers. These are SECURITY DEFINER so policies can check the caller's
-- role without recursing through the profiles read policy.
create or replace function is_founder() returns boolean
language sql stable security definer
as $$
  select exists (
    select 1 from profiles p
    where p.user_id = auth.uid() and p.role = 'founder' and p.status = 'active'
  )
$$;

create or replace function is_admin() returns boolean
language sql stable security definer
as $$
  select exists (
    select 1 from profiles p
    where p.user_id = auth.uid() and p.role = 'admin' and p.status = 'active'
  )
$$;

create or replace function is_support_agent() returns boolean
language sql stable security definer
as $$
  select exists (
    select 1 from profiles p
    where p.user_id = auth.uid() and p.role = 'support_agent' and p.status = 'active'
  )
$$;

create or replace function is_staff_member() returns boolean
language sql stable security definer
as $$
  select exists (
    select 1 from profiles p
    where p.user_id = auth.uid()
      and p.status = 'active'
      and p.role in ('founder', 'admin', 'support_agent')
  )
$$;

create or replace function is_customer() returns boolean
language sql stable security definer
as $$
  select exists (
    select 1 from profiles p
    where p.user_id = auth.uid() and p.role = 'customer' and p.status = 'active'
  )
$$;

create or replace function is_seller() returns boolean
language sql stable security definer
as $$
  select exists (
    select 1 from profiles p
    where p.user_id = auth.uid() and p.role = 'seller' and p.status = 'active'
  )
$$;

create or replace function is_courier() returns boolean
language sql stable security definer
as $$
  select exists (
    select 1 from profiles p
    where p.user_id = auth.uid() and p.role = 'courier' and p.status = 'active'
  )
$$;

create or replace function is_external_partner() returns boolean
language sql stable security definer
as $$
  select exists (
    select 1 from profiles p
    where p.user_id = auth.uid() and p.role = 'external_delivery_partner' and p.status = 'active'
  )
$$;

-- founder_bootstrap: readable only by the initialized Founder; no API writes.
drop policy if exists "founder_bootstrap_select_founder" on founder_bootstrap;
create policy "founder_bootstrap_select_founder" on founder_bootstrap
  for select to authenticated
  using (is_founder());

-- profiles: users read their own row; staff can read all for support and moderation.
-- A customer can create and edit only their own customer profile. Role and status
-- are locked by the policy, so nobody can self-promote or register as Founder.
-- Role changes happen only through protected server functions.
drop policy if exists "profiles_select_own_or_staff" on profiles;
create policy "profiles_select_own_or_staff" on profiles
  for select to authenticated
  using (user_id = auth.uid() or is_staff_member());

drop policy if exists "profiles_insert_own_customer" on profiles;
create policy "profiles_insert_own_customer" on profiles
  for insert to authenticated
  with check (user_id = auth.uid() and role = 'customer' and status = 'active');

drop policy if exists "profiles_update_own_customer" on profiles;
create policy "profiles_update_own_customer" on profiles
  for update to authenticated
  using (user_id = auth.uid() and role = 'customer' and status = 'active')
  with check (user_id = auth.uid() and role = 'customer' and status = 'active');

-- role_applications: applicants see and withdraw only their own; Founder and Admin
-- read all and review through the review-application function.
drop policy if exists "role_applications_select_own_or_reviewers" on role_applications;
create policy "role_applications_select_own_or_reviewers" on role_applications
  for select to authenticated
  using (user_id = auth.uid() or is_founder() or is_admin());

drop policy if exists "role_applications_insert_own" on role_applications;
create policy "role_applications_insert_own" on role_applications
  for insert to authenticated
  with check (
    user_id = auth.uid()
    and status = 'pending'
    and reviewed_by is null
    and reviewed_at is null
    and reviewer_note is null
    and withdrawn_at is null
    and is_customer()
  );

drop policy if exists "role_applications_withdraw_own" on role_applications;
create policy "role_applications_withdraw_own" on role_applications
  for update to authenticated
  using (user_id = auth.uid() and status in ('pending', 'under_review'))
  with check (
    user_id = auth.uid()
    and status = 'withdrawn'
    and reviewed_by is null
    and reviewed_at is null
    and reviewer_note is null
  );

-- role_change_log: append-only; users can read their own history, Founder/Admin all.
drop policy if exists "role_change_log_select" on role_change_log;
create policy "role_change_log_select" on role_change_log
  for select to authenticated
  using (target_user_id = auth.uid() or is_founder() or is_admin());

-- staff_invites: Founder sees all; Admin sees only support-agent invitations.
-- Rows are created and redeemed only by protected server functions.
drop policy if exists "staff_invites_select" on staff_invites;
create policy "staff_invites_select" on staff_invites
  for select to authenticated
  using (is_founder() or (is_admin() and role = 'support_agent'));

-- platform_settings: public settings are readable by everyone; Founder reads all
-- and is the only account that can edit prices, benefits, or platform settings.
drop policy if exists "platform_settings_select" on platform_settings;
create policy "platform_settings_select" on platform_settings
  for select
  using (is_public = 1 or is_founder() or is_admin());

drop policy if exists "platform_settings_update_founder" on platform_settings;
create policy "platform_settings_update_founder" on platform_settings
  for update to authenticated
  using (is_founder())
  with check (is_founder());

-- activity_log: append-only audit trail, readable only by Founder and Admin.
drop policy if exists "activity_log_select" on activity_log;
create policy "activity_log_select" on activity_log
  for select to authenticated
  using (is_founder() or is_admin());

-- Real EVA public settings only. No secret is stored in this table.
insert or ignore into platform_settings (key, value, description, is_public) values
  ('brand', '{"name":"EVA","tagline":"Shop Smart .. Live Better"}', 'EVA brand identity', 1),
  ('support_phone', '"01132713980"', 'Customer support phone number', 1),
  ('support_whatsapp_url', '"https://wa.me/201132713980"', 'Customer support WhatsApp link', 1),
  ('support_hours', '{"timezone":"Africa/Cairo","opens":"10:00","closes":"22:00"}', 'Daily customer support hours in Egypt time', 1),
  ('vodafone_cash_number', '"01132713980"', 'Vodafone Cash number used for manual wallet top-ups and membership payments', 1),
  ('default_locale', '"ar"', 'Default storefront language', 1),
  ('currency', '"EGP"', 'Marketplace currency', 1);
