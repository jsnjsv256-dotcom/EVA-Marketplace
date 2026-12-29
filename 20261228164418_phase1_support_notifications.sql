-- EVA Phase 1: customer support tickets, ticket messages and in-app notifications.

create table if not exists support_tickets (
  id integer primary key,
  ticket_number text not null unique check (length(ticket_number) between 6 and 40),
  customer_id uuid not null references profiles (user_id),
  order_id integer references orders (id) on delete set null,
  subject text not null check (length(trim(subject)) between 3 and 160),
  category text not null default 'general' check (category in (
    'general', 'order', 'delivery', 'payment', 'membership', 'account', 'seller', 'other'
  )),
  priority text not null default 'normal' check (priority in ('low', 'normal', 'high', 'urgent')),
  status text not null default 'open' check (status in ('open', 'in_progress', 'waiting_customer', 'resolved', 'closed')),
  assigned_to uuid references profiles (user_id),
  resolved_at timestamptz,
  closed_at timestamptz,
  created_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);
create index if not exists support_tickets_customer_idx on support_tickets (customer_id);
create index if not exists support_tickets_assignee_idx on support_tickets (assigned_to);
create index if not exists support_tickets_status_idx on support_tickets (status);
create index if not exists support_tickets_created_idx on support_tickets (created_at);

create table if not exists support_ticket_messages (
  id integer primary key,
  ticket_id integer not null references support_tickets (id) on delete cascade,
  sender_id uuid not null references profiles (user_id),
  body text not null check (length(trim(body)) between 1 and 4000),
  is_internal boolean not null default 0,
  created_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);
create index if not exists support_ticket_messages_ticket_idx on support_ticket_messages (ticket_id, created_at);

create table if not exists notifications (
  id integer primary key,
  user_id uuid not null default (auth.uid()) references profiles (user_id) on delete cascade,
  type text not null check (length(type) between 2 and 80),
  title_ar text not null,
  title_en text not null,
  body_ar text not null,
  body_en text not null,
  link text,
  is_read boolean not null default 0,
  read_at timestamptz,
  created_at timestamptz not null default (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);
create index if not exists notifications_user_idx on notifications (user_id, is_read, created_at);

-- support_tickets: customers read their own tickets; Founder, Admin and Support
-- Agents read all. Creation, replies and status changes use protected workflows
-- added with the support UI, so ticket numbers and assignments cannot be forged.
drop policy if exists "support_tickets_select_permitted" on support_tickets;
create policy "support_tickets_select_permitted" on support_tickets
  for select to authenticated
  using (customer_id = auth.uid() or is_staff_member());

-- support_ticket_messages: visible when the parent ticket is visible. Internal
-- notes are visible only to Founder, Admin and Support Agents, never customers.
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
      or is_admin()
      or is_support_agent()
    )
  );

-- notifications: a user reads and marks only their own notifications. Inserts are
-- server-side only, so nobody can send notifications to another account.
drop policy if exists "notifications_select_own" on notifications;
create policy "notifications_select_own" on notifications
  for select to authenticated
  using (user_id = auth.uid());

drop policy if exists "notifications_update_own" on notifications;
create policy "notifications_update_own" on notifications
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());
