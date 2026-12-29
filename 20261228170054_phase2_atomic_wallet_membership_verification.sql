-- EVA Phase 2: atomic wallet accounting ledgers, duplicate payment-reference
-- protection, and one-statement verification for Vodafone Cash payments.
--
-- Wallet balances can never be changed directly by a client. Every credit or
-- debit is a transaction row; the triggers below validate funds, update the
-- balance, and stamp the true balance-after in the same SQLite transaction.
-- Approval of a top-up or membership payment is therefore all-or-nothing.

-- A wallet transaction must belong to the same user as its wallet, the wallet
-- must not be frozen, and a debit can never take a balance below zero.
drop trigger if exists transactions_guard_before_insert;
create trigger transactions_guard_before_insert
before insert on transactions
begin
  select raise(abort, 'wallet_owner_mismatch')
  where not exists (
    select 1 from wallet_accounts w
    where w.id = new.wallet_account_id and w.user_id = new.user_id
  );

  select raise(abort, 'wallet_frozen')
  where exists (
    select 1 from wallet_accounts w
    where w.id = new.wallet_account_id and w.is_frozen = 1
  );

  select raise(abort, 'insufficient_funds')
  where new.direction = 'debit'
    and exists (
      select 1 from wallet_accounts w
      where w.id = new.wallet_account_id
        and w.balance_piastres < new.amount_piastres
    );
end;

-- Apply the posted ledger row to the wallet and write the resulting balance
-- back onto the transaction. Both writes happen atomically with the insert.
drop trigger if exists transactions_apply_after_insert;
create trigger transactions_apply_after_insert
after insert on transactions
begin
  update wallet_accounts
  set balance_piastres = balance_piastres + case
        when new.direction = 'credit' then new.amount_piastres
        else -new.amount_piastres
      end,
      updated_at = new.created_at
  where id = new.wallet_account_id;

  update transactions
  set balance_after_piastres = (
    select balance_piastres from wallet_accounts where id = new.wallet_account_id
  )
  where id = new.id;
end;

-- The ledger is append-only at the database level.
drop trigger if exists transactions_block_delete;
create trigger transactions_block_delete
before delete on transactions
begin
  select raise(abort, 'ledger_append_only');
end;

-- One Vodafone Cash transfer reference can only be submitted once across both
-- membership payments and wallet top-ups, regardless of letter case/spacing.
drop trigger if exists membership_payments_reference_guard;
create trigger membership_payments_reference_guard
before insert on membership_payments
begin
  select raise(abort, 'duplicate_payment_reference')
  where exists (
    select 1 from membership_payments p
    where p.method = new.method
      and lower(trim(p.reference_number)) = lower(trim(new.reference_number))
  )
  or exists (
    select 1 from wallet_topup_requests r
    where r.method = new.method
      and lower(trim(r.reference_number)) = lower(trim(new.reference_number))
  );
end;

drop trigger if exists wallet_topup_requests_reference_guard;
create trigger wallet_topup_requests_reference_guard
before insert on wallet_topup_requests
begin
  select raise(abort, 'duplicate_payment_reference')
  where exists (
    select 1 from wallet_topup_requests r
    where r.method = new.method
      and lower(trim(r.reference_number)) = lower(trim(new.reference_number))
  )
  or exists (
    select 1 from membership_payments p
    where p.method = new.method
      and lower(trim(p.reference_number)) = lower(trim(new.reference_number))
  );
end;

-- Approving a wallet top-up (a single UPDATE to status = 'verified') creates
-- the wallet account if needed, posts one idempotent ledger credit, and stores
-- the resulting transaction id. Duplicate approval can never double-credit.
drop trigger if exists wallet_topup_requests_credit_on_verify;
create trigger wallet_topup_requests_credit_on_verify
after update of status on wallet_topup_requests
when new.status = 'verified'
  and old.status in ('submitted', 'under_review')
  and new.wallet_transaction_id is null
begin
  insert or ignore into wallet_accounts (user_id, currency, balance_piastres)
  values (new.user_id, 'EGP', 0);

  insert into transactions (
    wallet_account_id,
    user_id,
    type,
    direction,
    amount_piastres,
    balance_after_piastres,
    currency,
    status,
    idempotency_key,
    reference_type,
    reference_id,
    description,
    metadata,
    created_by
  )
  select
    w.id,
    new.user_id,
    'topup',
    'credit',
    new.amount_piastres,
    w.balance_piastres,
    'EGP',
    'posted',
    'topup:wallet_topup_request:' || new.id,
    'wallet_topup_request',
    new.id,
    'Wallet top-up via Vodafone Cash',
    '{}',
    new.verified_by
  from wallet_accounts w
  where w.user_id = new.user_id;

  update wallet_topup_requests
  set wallet_transaction_id = (
    select t.id from transactions t
    where t.idempotency_key = 'topup:wallet_topup_request:' || new.id
  )
  where id = new.id;
end;

-- Approving a membership payment expires any previous active membership and
-- activates the pending membership for 7 or 30 days, all in the same UPDATE.
drop trigger if exists membership_payments_activate_on_verify;
create trigger membership_payments_activate_on_verify
after update of status on membership_payments
when new.status = 'verified'
  and old.status in ('submitted', 'under_review')
  and new.membership_id is not null
begin
  update memberships
  set status = 'expired',
      updated_at = coalesce(
        new.verified_at,
        strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
      )
  where user_id = new.user_id
    and status = 'active'
    and id <> new.membership_id;

  update memberships
  set status = 'active',
      price_paid_piastres = new.amount_piastres,
      starts_at = coalesce(
        new.verified_at,
        strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
      ),
      expires_at = strftime(
        '%Y-%m-%dT%H:%M:%fZ',
        coalesce(new.verified_at, strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
        case (
          select m.billing_cycle from memberships m where m.id = new.membership_id
        )
          when 'weekly' then '+7 days'
          else '+30 days'
        end
      ),
      approved_by = new.verified_by,
      payment_id = new.id,
      updated_at = coalesce(
        new.verified_at,
        strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
      )
  where id = new.membership_id
    and user_id = new.user_id
    and status = 'pending_payment';
end;

-- Rejecting a membership payment also closes its pending membership.
drop trigger if exists membership_payments_reject_on_reject;
create trigger membership_payments_reject_on_reject
after update of status on membership_payments
when new.status = 'rejected'
  and old.status in ('submitted', 'under_review')
  and new.membership_id is not null
begin
  update memberships
  set status = 'rejected',
      updated_at = coalesce(
        new.verified_at,
        strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
      )
  where id = new.membership_id
    and user_id = new.user_id
    and status = 'pending_payment';
end;
