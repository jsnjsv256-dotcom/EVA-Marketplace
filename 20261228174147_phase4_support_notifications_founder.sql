-- EVA Phase 4: support inbox, notification center and Founder dashboard indexes.
-- Ticket creation/replies and platform broadcasts run through protected server
-- functions, so no new browser write policies are opened here.

create index if not exists support_tickets_updated_idx
  on support_tickets (updated_at desc);

create index if not exists support_tickets_number_idx
  on support_tickets (ticket_number);

create index if not exists support_ticket_messages_sender_idx
  on support_ticket_messages (sender_id);

create index if not exists notifications_user_created_idx
  on notifications (user_id, created_at desc);

create index if not exists activity_log_action_idx
  on activity_log (action, created_at desc);

-- Ensure the public support contact details are present even on a database
-- initialized before the Phase 1 defaults were seeded.
insert or ignore into platform_settings (key, value, description, is_public) values
  ('support_phone', '"01132713980"', 'Customer support phone number', 1),
  ('support_whatsapp_url', '"https://wa.me/201132713980"', 'Customer support WhatsApp link', 1),
  ('support_hours', '{"timezone":"Africa/Cairo","opens":"10:00","closes":"22:00"}', 'Daily customer support hours in Egypt time', 1);
