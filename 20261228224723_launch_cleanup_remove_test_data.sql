-- Production launch cleanup: remove every verification account and test record,
-- keeping only the permanent Founder account, catalog structure, membership plans,
-- platform settings and Founder setup state.

delete from support_ticket_messages;
delete from support_tickets;
delete from delivery_tracking_events;
delete from delivery_assignments;
delete from order_items;
delete from orders;
delete from products;
delete from seller_stores;
delete from role_applications;
delete from wallet_topup_requests;
delete from membership_payments;
delete from memberships;

-- The wallet ledger is append-only during normal operation. Lift the delete
-- guard only for this one-time launch cleanup, then restore it exactly.
drop trigger if exists transactions_block_delete;
delete from transactions;
create trigger transactions_block_delete
before delete on transactions
begin
  select raise(abort, 'ledger_append_only');
end;

delete from wallet_accounts;
delete from addresses;
delete from cart_items;
delete from notifications;
delete from staff_invites;
delete from activity_log;
delete from role_change_log;

delete from profiles where role <> 'founder';
