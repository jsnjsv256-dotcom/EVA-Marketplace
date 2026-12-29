-- Owner-requested provisioning of the initial Founder account.
-- This closes the one-time bootstrap and promotes the already-created auth
-- profile for tywlha3@gmail.com. It is narrowly scoped, idempotent, and only
-- applies while no Founder exists and the bootstrap is not already completed.
-- Runtime policies, role checks, and the bootstrap endpoint remain unchanged.

insert into role_change_log (
  actor_id,
  target_user_id,
  action,
  old_role,
  new_role,
  reason,
  source
)
select
  p.user_id,
  p.user_id,
  'bootstrap_founder',
  'customer',
  'founder',
  'Owner-requested initial Founder provisioning',
  'owner-provisioning'
from profiles p
where p.user_id = '953a74ee-2a88-4c1e-9fc4-16b316c48115'
  and lower(p.email) = 'tywlha3@gmail.com'
  and p.role = 'customer'
  and p.status = 'active'
  and exists (
    select 1 from founder_bootstrap b
    where b.id = 1 and b.status in ('open', 'locked', 'expired') and b.founder_user_id is null
  )
  and not exists (select 1 from profiles f where f.role = 'founder')
  and not exists (
    select 1 from role_change_log l
    where l.target_user_id = p.user_id and l.action = 'bootstrap_founder'
  );

update profiles
set
  role = 'founder',
  status = 'active',
  full_name = 'EVA Founder',
  updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
where user_id = '953a74ee-2a88-4c1e-9fc4-16b316c48115'
  and lower(email) = 'tywlha3@gmail.com'
  and role = 'customer'
  and status = 'active'
  and exists (
    select 1 from founder_bootstrap b
    where b.id = 1 and b.status in ('open', 'locked', 'expired') and b.founder_user_id is null
  )
  and not exists (select 1 from profiles f where f.role = 'founder');

update founder_bootstrap
set
  status = 'completed',
  founder_user_id = '953a74ee-2a88-4c1e-9fc4-16b316c48115',
  founder_email = 'tywlha3@gmail.com',
  failed_attempts = 0,
  completed_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now'),
  closed_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now'),
  last_attempt_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
where id = 1
  and status in ('open', 'locked', 'expired')
  and founder_user_id is null
  and exists (
    select 1 from profiles p
    where p.user_id = '953a74ee-2a88-4c1e-9fc4-16b316c48115'
      and p.role = 'founder'
      and p.status = 'active'
  );

insert into activity_log (actor_id, action, entity_type, entity_id, details)
select
  p.user_id,
  'founder_bootstrapped',
  'profile',
  p.user_id,
  '{"email":"tywlha3@gmail.com","source":"owner-provisioning"}'
from profiles p
where p.user_id = '953a74ee-2a88-4c1e-9fc4-16b316c48115'
  and p.role = 'founder'
  and p.status = 'active'
  and not exists (
    select 1 from activity_log a
    where a.entity_id = p.user_id and a.action = 'founder_bootstrapped'
  );
