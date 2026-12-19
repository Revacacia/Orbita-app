-- ============================================================================
-- Orbita — Supabase schema (proof of concept)
-- Digital ajo / collective saving with trust built in:
--   vouch-to-join circles · payout holdback · guarantee pool · trust score
--
-- TEST MODE ONLY. Every amount in this database is a simulated ledger entry.
-- Orbita never custodies real funds; in production a licensed partner bank /
-- microfinance bank would hold segregated circle accounts. There is no
-- peer-to-peer transfer anywhere in this schema on purpose: ajo members
-- contribute to their circle and collect their payout, they do not send
-- money to each other.
--
-- How to run: Supabase dashboard -> SQL Editor -> paste this whole file -> Run.
-- Then paste seed.sql the same way. Safe to re-run (idempotent-ish).
-- ============================================================================

-- (gen_random_uuid() is built into Postgres 13+, which Supabase runs; no
--  extensions needed.)

-- ----------------------------------------------------------------------------
-- 1. Tables
-- ----------------------------------------------------------------------------

-- A profile is a person in Orbita. Real users link to Supabase Auth via
-- auth_user_id; seeded demo members have auth_user_id = null, which is how
-- the showcase circle can exist before anyone signs up. When a user signs
-- up with an email that matches a seeded profile, the trigger below links
-- the two instead of creating a duplicate (see handle_new_user).
create table if not exists public.profiles (
  id                    uuid primary key default gen_random_uuid(),
  auth_user_id          uuid unique references auth.users (id) on delete set null,
  email                 text unique,
  full_name             text not null,
  phone                 text,
  trust_score           int  not null default 500 check (trust_score between 0 and 1000),
  test_balance          numeric(14,2) not null default 200000,  -- test-mode wallet
  payout_bank           text,
  payout_account_masked text,                                    -- e.g. '•••4821', never a full account number
  is_demo               boolean not null default false,
  created_at            timestamptz not null default now()
);

create table if not exists public.circles (
  id                     uuid primary key default gen_random_uuid(),
  name                   text not null,
  owner_id               uuid not null references public.profiles (id),
  contribution_amount    numeric(14,2) not null check (contribution_amount > 0),
  frequency              text not null default 'monthly'
                           check (frequency in ('weekly','biweekly','monthly')),
  member_cap             int not null check (member_cap between 2 and 50),
  invite_code            text not null unique,
  status                 text not null default 'open'
                           check (status in ('open','active','completed','paused')),
  current_cycle          int not null default 1 check (current_cycle >= 1),
  guarantee_pool_balance numeric(14,2) not null default 0,
  start_date             date not null default current_date,
  created_at             timestamptz not null default now()
);

-- Membership + turn order + who vouched for them. Pending members have no
-- turn yet (turn_order null) until an active member vouches for them.
create table if not exists public.circle_members (
  circle_id   uuid not null references public.circles (id) on delete cascade,
  profile_id  uuid not null references public.profiles (id) on delete cascade,
  turn_order  int check (turn_order > 0),
  vouched_by  uuid references public.profiles (id),
  role        text not null default 'member' check (role in ('owner','member')),
  status      text not null default 'pending'
                check (status in ('pending','active','defaulted','completed')),
  joined_at   timestamptz not null default now(),
  primary key (circle_id, profile_id)
);
create unique index if not exists circle_members_turn_unique
  on public.circle_members (circle_id, turn_order) where turn_order is not null;

create table if not exists public.contributions (
  id         uuid primary key default gen_random_uuid(),
  circle_id  uuid not null references public.circles (id) on delete cascade,
  profile_id uuid not null references public.profiles (id),
  cycle      int not null check (cycle >= 1),
  amount     numeric(14,2) not null check (amount > 0),
  status     text not null default 'paid' check (status in ('paid','late','missed')),
  paid_at    timestamptz,
  created_at timestamptz not null default now(),
  unique (circle_id, profile_id, cycle)   -- double-contribute is impossible
);

create table if not exists public.payouts (
  id              uuid primary key default gen_random_uuid(),
  circle_id       uuid not null references public.circles (id) on delete cascade,
  profile_id      uuid not null references public.profiles (id),
  cycle           int not null check (cycle >= 1),
  gross_amount    numeric(14,2) not null,
  holdback_amount numeric(14,2) not null default 0,
  net_amount      numeric(14,2) not null,
  status          text not null default 'scheduled'
                    check (status in ('scheduled','released','held')),
  scheduled_date  date,
  released_at     timestamptz,
  created_at      timestamptz not null default now(),
  unique (circle_id, cycle)
);

create table if not exists public.vouches (
  id         uuid primary key default gen_random_uuid(),
  voucher_id uuid not null references public.profiles (id),
  vouchee_id uuid not null references public.profiles (id),
  circle_id  uuid not null references public.circles (id) on delete cascade,
  status     text not null default 'accepted'
               check (status in ('pending','accepted','revoked')),
  created_at timestamptz not null default now(),
  unique (circle_id, vouchee_id)
);

-- Test-mode money audit trail. amount is signed: credits positive, debits
-- negative, balance_after is the profile's test_balance after the entry.
create table if not exists public.ledger_entries (
  id            uuid primary key default gen_random_uuid(),
  profile_id    uuid not null references public.profiles (id),
  circle_id     uuid references public.circles (id) on delete set null,
  type          text not null check (type in
                  ('contribution','payout','holdback_lock','holdback_release','guarantee_cover')),
  amount        numeric(14,2) not null,
  balance_after numeric(14,2) not null,
  note          text,
  created_at    timestamptz not null default now()
);

create table if not exists public.trust_events (
  id         uuid primary key default gen_random_uuid(),
  profile_id uuid not null references public.profiles (id),
  circle_id  uuid references public.circles (id) on delete set null,
  delta      int not null,
  reason     text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.notifications (
  id         uuid primary key default gen_random_uuid(),
  profile_id uuid not null references public.profiles (id),
  circle_id  uuid references public.circles (id) on delete set null,
  title      text not null,
  body       text,
  is_read    boolean not null default false,
  created_at timestamptz not null default now()
);

create index if not exists contributions_circle_cycle_idx on public.contributions (circle_id, cycle);
create index if not exists ledger_profile_idx             on public.ledger_entries (profile_id, created_at desc);
create index if not exists trust_profile_idx              on public.trust_events (profile_id, created_at desc);
create index if not exists notifications_profile_idx      on public.notifications (profile_id, created_at desc);
create index if not exists members_profile_idx            on public.circle_members (profile_id);

-- ----------------------------------------------------------------------------
-- 2. Helpers (security definer so RLS policies can use them without recursion)
-- ----------------------------------------------------------------------------

-- The profile belonging to the signed-in user, or null.
create or replace function public.current_profile_id()
returns uuid language sql stable security definer set search_path = public as $$
  select id from public.profiles where auth_user_id = auth.uid()
$$;

create or replace function public.is_circle_member(p_circle_id uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.circle_members
    where circle_id = p_circle_id
      and profile_id = public.current_profile_id()
      and status in ('active','defaulted','completed')
  ) or exists (
    select 1 from public.circles
    where id = p_circle_id and owner_id = public.current_profile_id()
  )
$$;

create or replace function public.trust_tier(p_score int)
returns text language sql immutable as $$
  select case
    when p_score >= 900 then 'Elite'
    when p_score >= 800 then 'Trusted'
    when p_score >= 700 then 'Behaviour'
    when p_score >= 550 then 'Building'
    else 'New'
  end
$$;

-- Apply a trust delta, clamp 0..1000, and log it. Internal use by RPCs.
create or replace function public.apply_trust(p_profile_id uuid, p_circle_id uuid, p_delta int, p_reason text)
returns int language plpgsql security definer set search_path = public as $$
declare v_score int;
begin
  update public.profiles
     set trust_score = least(1000, greatest(0, trust_score + p_delta))
   where id = p_profile_id
   returning trust_score into v_score;
  insert into public.trust_events (profile_id, circle_id, delta, reason)
  values (p_profile_id, p_circle_id, p_delta, p_reason);
  return v_score;
end $$;

-- Move test-mode money and write the ledger entry in one step. Internal.
create or replace function public.apply_ledger(
  p_profile_id uuid, p_circle_id uuid, p_type text, p_amount numeric, p_note text)
returns numeric language plpgsql security definer set search_path = public as $$
declare v_balance numeric;
begin
  update public.profiles
     set test_balance = test_balance + p_amount
   where id = p_profile_id
   returning test_balance into v_balance;
  insert into public.ledger_entries (profile_id, circle_id, type, amount, balance_after, note)
  values (p_profile_id, p_circle_id, p_type, p_amount, v_balance, p_note);
  return v_balance;
end $$;

-- If every member has resolved this cycle (paid or missed), schedule the
-- payout to this cycle's turn holder. Holdback = one contribution, held as
-- refundable security until the circle completes. Internal.
create or replace function public.maybe_schedule_payout(p_circle_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare
  v_circle public.circles%rowtype;
  v_members int; v_resolved int; v_holder uuid;
  v_gross numeric; v_holdback numeric;
begin
  select * into v_circle from public.circles where id = p_circle_id;
  select count(*) into v_members from public.circle_members
   where circle_id = p_circle_id and status in ('active','defaulted');
  select count(*) into v_resolved from public.contributions
   where circle_id = p_circle_id and cycle = v_circle.current_cycle;
  if v_members = 0 or v_resolved < v_members then return; end if;

  select profile_id into v_holder from public.circle_members
   where circle_id = p_circle_id and turn_order = v_circle.current_cycle;
  if v_holder is null then return; end if;

  v_gross    := v_circle.contribution_amount * v_members;
  v_holdback := least(v_circle.contribution_amount, v_gross / 2);
  insert into public.payouts (circle_id, profile_id, cycle, gross_amount,
                              holdback_amount, net_amount, status, scheduled_date)
  values (p_circle_id, v_holder, v_circle.current_cycle, v_gross,
          v_holdback, v_gross - v_holdback, 'scheduled', current_date)
  on conflict (circle_id, cycle) do nothing;

  insert into public.notifications (profile_id, circle_id, title, body)
  values (v_holder, p_circle_id, 'Your payout is scheduled',
          'Everyone has contributed for cycle ' || v_circle.current_cycle ||
          '. Your turn is ready to release.');
end $$;

-- ----------------------------------------------------------------------------
-- 3. Auth trigger: new Supabase Auth user -> profile (links seeded demo
--    profile when the email matches, so the demo account inherits its data)
-- ----------------------------------------------------------------------------
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  update public.profiles set auth_user_id = new.id
   where email = new.email and auth_user_id is null;
  if not found then
    insert into public.profiles (auth_user_id, email, full_name)
    values (new.id, new.email,
            coalesce(new.raw_user_meta_data ->> 'full_name',
                     split_part(new.email, '@', 1)))
    on conflict (auth_user_id) do nothing;
  end if;
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ----------------------------------------------------------------------------
-- 4. RPCs — the only write path. Each checks auth.uid() via current_profile_id.
--    Called from the frontend as POST /rest/v1/rpc/<name> (see README).
-- ----------------------------------------------------------------------------

-- Create a circle; caller becomes owner + turn 1. Returns the circle row.
create or replace function public.create_circle(
  p_name text, p_amount numeric, p_frequency text default 'monthly', p_cap int default 10)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_me uuid := public.current_profile_id();
  v_circle public.circles%rowtype;
  v_code text;
begin
  if v_me is null then raise exception 'Sign in first'; end if;
  if p_amount <= 0 then raise exception 'Contribution amount must be positive'; end if;
  loop
    v_code := upper(substr(md5(random()::text || clock_timestamp()::text), 1, 8));
    exit when not exists (select 1 from public.circles where invite_code = v_code);
  end loop;
  insert into public.circles (name, owner_id, contribution_amount, frequency, member_cap, invite_code, status)
  values (p_name, v_me, p_amount, p_frequency, p_cap, v_code, 'active')
  returning * into v_circle;
  insert into public.circle_members (circle_id, profile_id, turn_order, role, status)
  values (v_circle.id, v_me, 1, 'owner', 'active');
  return to_jsonb(v_circle);
end $$;

-- Ask to join a circle by invite code. Lands as 'pending' — nobody enters
-- a circle cold; an active member must vouch before they get a turn.
create or replace function public.request_join(p_invite_code text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_me uuid := public.current_profile_id();
  v_circle public.circles%rowtype;
  v_count int;
begin
  if v_me is null then raise exception 'Sign in first'; end if;
  select * into v_circle from public.circles where invite_code = upper(trim(p_invite_code));
  if not found then raise exception 'Invite code not found'; end if;
  if exists (select 1 from public.circle_members
              where circle_id = v_circle.id and profile_id = v_me) then
    raise exception 'You are already in this circle';
  end if;
  select count(*) into v_count from public.circle_members
   where circle_id = v_circle.id and status in ('active','pending');
  if v_count >= v_circle.member_cap then raise exception 'This circle is full'; end if;
  insert into public.circle_members (circle_id, profile_id, status)
  values (v_circle.id, v_me, 'pending');
  insert into public.notifications (profile_id, circle_id, title, body)
  select cm.profile_id, v_circle.id, 'Vouch request waiting',
         (select full_name from public.profiles where id = v_me) ||
         ' wants to join ' || v_circle.name || '. Your reputation, your call.'
    from public.circle_members cm
   where cm.circle_id = v_circle.id and cm.status = 'active';
  return jsonb_build_object('circle_id', v_circle.id, 'circle_name', v_circle.name,
                            'status', 'pending',
                            'message', 'Request sent. A member must vouch for you before you get a turn.');
end $$;

-- An active member vouches for a pending member: activates them, assigns
-- the next turn, records who stands behind them.
create or replace function public.vouch_member(p_circle_id uuid, p_profile_id uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_me uuid := public.current_profile_id();
  v_turn int;
begin
  if v_me is null then raise exception 'Sign in first'; end if;
  if not exists (select 1 from public.circle_members
                  where circle_id = p_circle_id and profile_id = v_me and status = 'active') then
    raise exception 'Only an active member can vouch';
  end if;
  if v_me = p_profile_id then raise exception 'You cannot vouch for yourself'; end if;
  select coalesce(max(turn_order), 0) + 1 into v_turn
    from public.circle_members where circle_id = p_circle_id;
  update public.circle_members
     set status = 'active', turn_order = v_turn, vouched_by = v_me
   where circle_id = p_circle_id and profile_id = p_profile_id and status = 'pending';
  if not found then raise exception 'That person is not waiting to join this circle'; end if;
  insert into public.vouches (voucher_id, vouchee_id, circle_id, status)
  values (v_me, p_profile_id, p_circle_id, 'accepted')
  on conflict (circle_id, vouchee_id) do update set voucher_id = excluded.voucher_id, status = 'accepted';
  insert into public.notifications (profile_id, circle_id, title, body)
  values (p_profile_id, p_circle_id, 'You are in',
          'You were vouched into the circle. Your turn is number ' || v_turn || '.');
  return jsonb_build_object('circle_id', p_circle_id, 'profile_id', p_profile_id,
                            'turn_order', v_turn, 'status', 'active');
end $$;

-- Contribute for the current cycle: ledger debit + trust +6. The unique
-- constraint makes a second contribution in the same cycle impossible.
create or replace function public.contribute(p_circle_id uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_me uuid := public.current_profile_id();
  v_circle public.circles%rowtype;
  v_balance numeric; v_score int;
begin
  if v_me is null then raise exception 'Sign in first'; end if;
  select * into v_circle from public.circles where id = p_circle_id;
  if not found then raise exception 'Circle not found'; end if;
  if not exists (select 1 from public.circle_members
                  where circle_id = p_circle_id and profile_id = v_me and status = 'active') then
    raise exception 'You are not an active member of this circle';
  end if;
  if (select test_balance from public.profiles where id = v_me) < v_circle.contribution_amount then
    raise exception 'Insufficient test balance for this contribution';
  end if;
  begin
    insert into public.contributions (circle_id, profile_id, cycle, amount, status, paid_at)
    values (p_circle_id, v_me, v_circle.current_cycle, v_circle.contribution_amount, 'paid', now());
  exception when unique_violation then
    raise exception 'Already contributed for cycle %', v_circle.current_cycle;
  end;
  v_balance := public.apply_ledger(v_me, p_circle_id, 'contribution',
                 -v_circle.contribution_amount,
                 'Contribution · ' || v_circle.name || ' · cycle ' || v_circle.current_cycle);
  v_score := public.apply_trust(v_me, p_circle_id, 6, 'On-time contribution');
  perform public.maybe_schedule_payout(p_circle_id);
  return jsonb_build_object('circle_id', p_circle_id, 'cycle', v_circle.current_cycle,
                            'amount', v_circle.contribution_amount,
                            'test_balance', v_balance, 'trust_score', v_score);
end $$;

-- Release this cycle's scheduled payout to the turn holder: gross credit,
-- holdback locked as refundable security, cycle advances. When the last
-- turn is paid the circle completes and every holdback is released.
create or replace function public.release_payout(p_circle_id uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_me uuid := public.current_profile_id();
  v_circle public.circles%rowtype;
  v_payout public.payouts%rowtype;
  v_member_count int; v_completed boolean := false;
  r record;
begin
  if v_me is null then raise exception 'Sign in first'; end if;
  select * into v_circle from public.circles where id = p_circle_id;
  if not found then raise exception 'Circle not found'; end if;
  if v_circle.owner_id <> v_me and not exists (
       select 1 from public.circle_members
        where circle_id = p_circle_id and profile_id = v_me and turn_order = v_circle.current_cycle) then
    raise exception 'Only the circle owner or this cycle''s turn holder can release the payout';
  end if;
  perform public.maybe_schedule_payout(p_circle_id);
  select * into v_payout from public.payouts
   where circle_id = p_circle_id and cycle = v_circle.current_cycle and status = 'scheduled';
  if not found then
    raise exception 'Payout is not ready — every member must contribute first';
  end if;

  perform public.apply_ledger(v_payout.profile_id, p_circle_id, 'payout',
            v_payout.gross_amount,
            'Payout · ' || v_circle.name || ' · cycle ' || v_payout.cycle);
  perform public.apply_ledger(v_payout.profile_id, p_circle_id, 'holdback_lock',
            -v_payout.holdback_amount,
            'Refundable holdback locked · ' || v_circle.name);
  update public.payouts set status = 'released', released_at = now() where id = v_payout.id;
  perform public.apply_trust(v_payout.profile_id, p_circle_id, 10, 'Completed a payout turn');
  insert into public.notifications (profile_id, circle_id, title, body)
  values (v_payout.profile_id, p_circle_id, 'Payout released',
          'Your turn paid out. Part is held as refundable security until the circle completes.');

  select count(*) into v_member_count from public.circle_members
   where circle_id = p_circle_id and status in ('active','defaulted');
  if v_circle.current_cycle >= v_member_count then
    v_completed := true;
    update public.circles set status = 'completed' where id = p_circle_id;
    update public.circle_members set status = 'completed'
     where circle_id = p_circle_id and status = 'active';
    for r in select * from public.payouts
              where circle_id = p_circle_id and status = 'released' and holdback_amount > 0 loop
      perform public.apply_ledger(r.profile_id, p_circle_id, 'holdback_release',
                r.holdback_amount, 'Holdback released · ' || v_circle.name || ' completed');
    end loop;
  else
    update public.circles set current_cycle = current_cycle + 1 where id = p_circle_id;
  end if;

  return jsonb_build_object('circle_id', p_circle_id, 'cycle', v_payout.cycle,
                            'paid_to', v_payout.profile_id,
                            'gross_amount', v_payout.gross_amount,
                            'holdback_amount', v_payout.holdback_amount,
                            'net_amount', v_payout.net_amount,
                            'circle_completed', v_completed);
end $$;

-- DEMO ONLY: show what happens when a member defaults. Contribution marked
-- missed, defaulter trust -40, their voucher -15 (vouching has teeth), and
-- the guarantee pool covers the shortfall so the payout date still holds.
create or replace function public.simulate_default(p_circle_id uuid, p_profile_id uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_me uuid := public.current_profile_id();
  v_circle public.circles%rowtype;
  v_voucher uuid; v_covered numeric;
begin
  if v_me is null then raise exception 'Sign in first'; end if;
  select * into v_circle from public.circles where id = p_circle_id;
  if not found then raise exception 'Circle not found'; end if;
  if v_circle.owner_id <> v_me then
    raise exception 'Only the circle owner can run the default simulation';
  end if;
  select vouched_by into v_voucher from public.circle_members
   where circle_id = p_circle_id and profile_id = p_profile_id and status = 'active';
  if not found then raise exception 'That person is not an active member of this circle'; end if;

  begin
    insert into public.contributions (circle_id, profile_id, cycle, amount, status)
    values (p_circle_id, p_profile_id, v_circle.current_cycle, v_circle.contribution_amount, 'missed');
  exception when unique_violation then
    raise exception 'This member already has a contribution record for cycle %', v_circle.current_cycle;
  end;
  update public.circle_members set status = 'defaulted'
   where circle_id = p_circle_id and profile_id = p_profile_id;

  v_covered := least(v_circle.guarantee_pool_balance, v_circle.contribution_amount);
  update public.circles
     set guarantee_pool_balance = guarantee_pool_balance - v_covered
   where id = p_circle_id;
  perform public.apply_ledger(p_profile_id, p_circle_id, 'guarantee_cover', 0,
            'Guarantee pool covered the missed contribution so the payout date holds');
  perform public.apply_trust(p_profile_id, p_circle_id, -40, 'Missed contribution (simulated default)');
  if v_voucher is not null then
    perform public.apply_trust(v_voucher, p_circle_id, -15, 'Someone you vouched for defaulted');
    insert into public.notifications (profile_id, circle_id, title, body)
    values (v_voucher, p_circle_id, 'Your vouchee defaulted',
            'The guarantee pool covered the payout, but your trust score took a hit.');
  end if;
  perform public.maybe_schedule_payout(p_circle_id);
  return jsonb_build_object('circle_id', p_circle_id, 'defaulter', p_profile_id,
                            'voucher', v_voucher, 'guarantee_covered', v_covered,
                            'trust_delta_defaulter', -40, 'trust_delta_voucher', -15);
end $$;

-- ----------------------------------------------------------------------------
-- 5. Views (security_invoker: the caller's RLS applies)
-- ----------------------------------------------------------------------------
create or replace view public.circle_overview
with (security_invoker = true) as
select
  c.id, c.name, c.owner_id, c.contribution_amount, c.frequency, c.member_cap,
  c.invite_code, c.status, c.current_cycle, c.guarantee_pool_balance, c.start_date,
  (select count(*) from public.circle_members m
    where m.circle_id = c.id and m.status in ('active','defaulted'))        as member_count,
  (select count(*) from public.circle_members m
    where m.circle_id = c.id and m.status = 'pending')                       as pending_count,
  (select count(*) from public.contributions ct
    where ct.circle_id = c.id and ct.cycle = c.current_cycle
      and ct.status in ('paid','late'))                                      as paid_this_cycle,
  c.contribution_amount *
  (select count(*) from public.circle_members m
    where m.circle_id = c.id and m.status in ('active','defaulted'))        as pool_amount,
  (select p.full_name from public.circle_members m
     join public.profiles p on p.id = m.profile_id
    where m.circle_id = c.id and m.turn_order = c.current_cycle)             as next_payout_name,
  (select po.scheduled_date from public.payouts po
    where po.circle_id = c.id and po.cycle = c.current_cycle)                as next_payout_date,
  (select po.net_amount from public.payouts po
    where po.circle_id = c.id and po.cycle = c.current_cycle)                as next_payout_net,
  (select po.holdback_amount from public.payouts po
    where po.circle_id = c.id and po.cycle = c.current_cycle)                as next_payout_holdback
from public.circles c;

create or replace view public.member_trust
with (security_invoker = true) as
select p.id, p.full_name, p.trust_score, public.trust_tier(p.trust_score) as tier,
       (select count(*) from public.contributions ct
         where ct.profile_id = p.id and ct.status in ('paid','late'))  as contributions_paid,
       (select count(*) from public.contributions ct
         where ct.profile_id = p.id and ct.status = 'missed')          as contributions_missed,
       (select count(*) from public.vouches v
         where v.voucher_id = p.id and v.status = 'accepted')          as vouches_given
from public.profiles p;

-- ----------------------------------------------------------------------------
-- 6. Row-level security. Reads are scoped; writes happen only through the
--    RPCs above (security definer), except updating your own profile.
--    Anon gets nothing.
-- ----------------------------------------------------------------------------
alter table public.profiles       enable row level security;
alter table public.circles        enable row level security;
alter table public.circle_members enable row level security;
alter table public.contributions  enable row level security;
alter table public.payouts        enable row level security;
alter table public.vouches        enable row level security;
alter table public.ledger_entries enable row level security;
alter table public.trust_events   enable row level security;
alter table public.notifications  enable row level security;

-- Profiles: any signed-in user can see names + trust scores (needed to
-- render circles and vouch requests); only you can edit yours.
drop policy if exists profiles_read on public.profiles;
create policy profiles_read on public.profiles
  for select to authenticated using (true);
drop policy if exists profiles_update_own on public.profiles;
create policy profiles_update_own on public.profiles
  for update to authenticated
  using (auth_user_id = auth.uid()) with check (auth_user_id = auth.uid());

-- Circles: members + owner only. Invite-code lookup happens inside
-- request_join, so codes are never listable.
drop policy if exists circles_read_members on public.circles;
create policy circles_read_members on public.circles
  for select to authenticated using (public.is_circle_member(id));

drop policy if exists members_read on public.circle_members;
create policy members_read on public.circle_members
  for select to authenticated
  using (public.is_circle_member(circle_id) or profile_id = public.current_profile_id());

drop policy if exists contributions_read on public.contributions;
create policy contributions_read on public.contributions
  for select to authenticated using (public.is_circle_member(circle_id));

drop policy if exists payouts_read on public.payouts;
create policy payouts_read on public.payouts
  for select to authenticated using (public.is_circle_member(circle_id));

drop policy if exists vouches_read on public.vouches;
create policy vouches_read on public.vouches
  for select to authenticated using (public.is_circle_member(circle_id));

-- Ledger + trust + notifications: strictly your own rows.
drop policy if exists ledger_read_own on public.ledger_entries;
create policy ledger_read_own on public.ledger_entries
  for select to authenticated using (profile_id = public.current_profile_id());

drop policy if exists trust_read_own on public.trust_events;
create policy trust_read_own on public.trust_events
  for select to authenticated using (profile_id = public.current_profile_id());

drop policy if exists notifications_read_own on public.notifications;
create policy notifications_read_own on public.notifications
  for select to authenticated using (profile_id = public.current_profile_id());
drop policy if exists notifications_update_own on public.notifications;
create policy notifications_update_own on public.notifications
  for update to authenticated
  using (profile_id = public.current_profile_id())
  with check (profile_id = public.current_profile_id());

-- No insert/update/delete policies anywhere else: the RPCs are the write path.

-- ----------------------------------------------------------------------------
-- 7. Grants. RPCs executable by signed-in users only; internal helpers not.
-- ----------------------------------------------------------------------------
revoke all on function public.apply_trust(uuid, uuid, int, text)        from public, anon, authenticated;
revoke all on function public.apply_ledger(uuid, uuid, text, numeric, text) from public, anon, authenticated;
revoke all on function public.maybe_schedule_payout(uuid)               from public, anon, authenticated;
grant execute on function public.create_circle(text, numeric, text, int)   to authenticated;
grant execute on function public.request_join(text)                        to authenticated;
grant execute on function public.vouch_member(uuid, uuid)                  to authenticated;
grant execute on function public.contribute(uuid)                          to authenticated;
grant execute on function public.release_payout(uuid)                      to authenticated;
grant execute on function public.simulate_default(uuid, uuid)              to authenticated;
