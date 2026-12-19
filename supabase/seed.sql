-- ============================================================================
-- Orbita — demo seed (run AFTER 001_schema.sql, same SQL Editor paste)
--
-- Seeds the showcase data the landing page already promises: Lekki Traders
-- Circle (10 x ₦50,000, cycle 3 of 10, Kemi collects Sat 19 Dec 2026,
-- ₦450,000 + ₦50,000 holdback), School Fees Savers, Yaba Rent Circle.
-- All money is test-mode ledger. Safe to re-run (conflicts do nothing).
--
-- Demo account: create an Auth user with email demo@orbita.test (dashboard
-- -> Authentication -> Add user, or sign up in the app). The schema's
-- trigger links it to the seeded Shem profile below by email, so the demo
-- login opens straight into these circles with trust score 742.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- Demo profiles (auth_user_id null until a real login links by email)
-- ----------------------------------------------------------------------------
insert into public.profiles (id, email, full_name, phone, trust_score, test_balance, payout_bank, payout_account_masked, is_demo) values
  ('a0000000-0000-4000-8000-000000000001', 'demo@orbita.test',        'Shem Obi',       null, 742, 125000, 'GTBank',  '•••4821', true),
  ('a0000000-0000-4000-8000-000000000002', 'kemi@orbita.test',        'Kemi Adebayo',   null, 688, 180000, 'Access',  '•••9034', true),
  ('a0000000-0000-4000-8000-000000000003', 'chiamaka@orbita.test',    'Chiamaka Okafor',null, 715, 210000, 'GTBank',  '•••2210', true),
  ('a0000000-0000-4000-8000-000000000004', 'tochukwu@orbita.test',    'Tochukwu Eze',   null, 640,  95000, 'UBA',     '•••7781', true),
  ('a0000000-0000-4000-8000-000000000005', 'adaeze@orbita.test',      'Adaeze Nwosu',   null, 602, 140000, 'Zenith',  '•••3355', true),
  ('a0000000-0000-4000-8000-000000000006', 'ibrahim@orbita.test',     'Ibrahim Musa',   null, 580, 260000, 'GTBank',  '•••6642', true),
  ('a0000000-0000-4000-8000-000000000007', 'funke@orbita.test',       'Funke Adeyemi',  null, 655, 175000, 'FirstBank','•••1190', true),
  ('a0000000-0000-4000-8000-000000000008', 'emeka@orbita.test',       'Emeka Nwankwo',  null, 590, 110000, 'Access',  '•••5527', true),
  ('a0000000-0000-4000-8000-000000000009', 'blessing@orbita.test',    'Blessing Etim',  null, 565,  85000, 'UBA',     '•••8843', true),
  ('a0000000-0000-4000-8000-000000000010', 'yusuf@orbita.test',       'Yusuf Bello',    null, 540,  70000, 'Zenith',  '•••4416', true),
  ('a0000000-0000-4000-8000-000000000011', 'ngozi@orbita.test',       'Ngozi Obi',      null, 620, 130000, 'GTBank',  '•••9902', true),
  ('a0000000-0000-4000-8000-000000000012', 'tunde@orbita.test',       'Tunde Bakare',   null, 575, 105000, 'Access',  '•••2278', true),
  ('a0000000-0000-4000-8000-000000000013', 'halima@orbita.test',      'Halima Sule',    null, 598, 150000, 'FirstBank','•••6630', true),
  ('a0000000-0000-4000-8000-000000000014', 'segun@orbita.test',       'Segun Ajayi',    null, 552,  90000, 'UBA',     '•••1185', true)
on conflict (id) do nothing;

-- ----------------------------------------------------------------------------
-- Circles
-- ----------------------------------------------------------------------------
insert into public.circles (id, name, owner_id, contribution_amount, frequency, member_cap, invite_code, status, current_cycle, guarantee_pool_balance, start_date) values
  ('c0000000-0000-4000-8000-000000000001', 'Lekki Traders Circle',
   'a0000000-0000-4000-8000-000000000001', 50000, 'monthly', 10, 'LEKKI2026', 'active', 3, 75000, '2026-10-19'),
  ('c0000000-0000-4000-8000-000000000002', 'School Fees Savers',
   'a0000000-0000-4000-8000-000000000007', 25000, 'monthly', 8, 'SCHOOL26', 'active', 5, 30000, '2026-08-15'),
  ('c0000000-0000-4000-8000-000000000003', 'Yaba Rent Circle',
   'a0000000-0000-4000-8000-000000000006', 120000, 'monthly', 8, 'YABA2026', 'active', 2, 120000, '2026-11-25')
on conflict (id) do nothing;

-- ----------------------------------------------------------------------------
-- Members + turn order + vouched_by (nobody entered cold)
-- Lekki: Chiamaka collected cycle 1, Tochukwu cycle 2, Kemi collects cycle 3.
-- ----------------------------------------------------------------------------
insert into public.circle_members (circle_id, profile_id, turn_order, vouched_by, role, status) values
  -- Lekki Traders (10)
  ('c0000000-0000-4000-8000-000000000001','a0000000-0000-4000-8000-000000000003', 1, null, 'member', 'active'),
  ('c0000000-0000-4000-8000-000000000001','a0000000-0000-4000-8000-000000000004', 2, 'a0000000-0000-4000-8000-000000000003', 'member', 'active'),
  ('c0000000-0000-4000-8000-000000000001','a0000000-0000-4000-8000-000000000002', 3, 'a0000000-0000-4000-8000-000000000003', 'member', 'active'),
  ('c0000000-0000-4000-8000-000000000001','a0000000-0000-4000-8000-000000000005', 4, 'a0000000-0000-4000-8000-000000000002', 'member', 'active'),
  ('c0000000-0000-4000-8000-000000000001','a0000000-0000-4000-8000-000000000001', 5, 'a0000000-0000-4000-8000-000000000003', 'owner',  'active'),
  ('c0000000-0000-4000-8000-000000000001','a0000000-0000-4000-8000-000000000006', 6, 'a0000000-0000-4000-8000-000000000001', 'member', 'active'),
  ('c0000000-0000-4000-8000-000000000001','a0000000-0000-4000-8000-000000000007', 7, 'a0000000-0000-4000-8000-000000000001', 'member', 'active'),
  ('c0000000-0000-4000-8000-000000000001','a0000000-0000-4000-8000-000000000008', 8, 'a0000000-0000-4000-8000-000000000006', 'member', 'active'),
  ('c0000000-0000-4000-8000-000000000001','a0000000-0000-4000-8000-000000000009', 9, 'a0000000-0000-4000-8000-000000000007', 'member', 'active'),
  ('c0000000-0000-4000-8000-000000000001','a0000000-0000-4000-8000-000000000010',10, 'a0000000-0000-4000-8000-000000000006', 'member', 'active'),
  -- School Fees Savers (8) — Shem collects cycle 5
  ('c0000000-0000-4000-8000-000000000002','a0000000-0000-4000-8000-000000000007', 1, null, 'owner',  'active'),
  ('c0000000-0000-4000-8000-000000000002','a0000000-0000-4000-8000-000000000011', 2, 'a0000000-0000-4000-8000-000000000007', 'member', 'active'),
  ('c0000000-0000-4000-8000-000000000002','a0000000-0000-4000-8000-000000000012', 3, 'a0000000-0000-4000-8000-000000000007', 'member', 'active'),
  ('c0000000-0000-4000-8000-000000000002','a0000000-0000-4000-8000-000000000013', 4, 'a0000000-0000-4000-8000-000000000011', 'member', 'active'),
  ('c0000000-0000-4000-8000-000000000002','a0000000-0000-4000-8000-000000000001', 5, 'a0000000-0000-4000-8000-000000000007', 'member', 'active'),
  ('c0000000-0000-4000-8000-000000000002','a0000000-0000-4000-8000-000000000002', 6, 'a0000000-0000-4000-8000-000000000001', 'member', 'active'),
  ('c0000000-0000-4000-8000-000000000002','a0000000-0000-4000-8000-000000000014', 7, 'a0000000-0000-4000-8000-000000000012', 'member', 'active'),
  ('c0000000-0000-4000-8000-000000000002','a0000000-0000-4000-8000-000000000005', 8, 'a0000000-0000-4000-8000-000000000001', 'member', 'active'),
  -- Yaba Rent Circle (8)
  ('c0000000-0000-4000-8000-000000000003','a0000000-0000-4000-8000-000000000006', 1, null, 'owner',  'active'),
  ('c0000000-0000-4000-8000-000000000003','a0000000-0000-4000-8000-000000000008', 2, 'a0000000-0000-4000-8000-000000000006', 'member', 'active'),
  ('c0000000-0000-4000-8000-000000000003','a0000000-0000-4000-8000-000000000001', 3, 'a0000000-0000-4000-8000-000000000006', 'member', 'active'),
  ('c0000000-0000-4000-8000-000000000003','a0000000-0000-4000-8000-000000000009', 4, 'a0000000-0000-4000-8000-000000000001', 'member', 'active'),
  ('c0000000-0000-4000-8000-000000000003','a0000000-0000-4000-8000-000000000010', 5, 'a0000000-0000-4000-8000-000000000006', 'member', 'active'),
  ('c0000000-0000-4000-8000-000000000003','a0000000-0000-4000-8000-000000000003', 6, 'a0000000-0000-4000-8000-000000000001', 'member', 'active'),
  ('c0000000-0000-4000-8000-000000000003','a0000000-0000-4000-8000-000000000004', 7, 'a0000000-0000-4000-8000-000000000003', 'member', 'active'),
  ('c0000000-0000-4000-8000-000000000003','a0000000-0000-4000-8000-000000000013', 8, 'a0000000-0000-4000-8000-000000000009', 'member', 'active')
on conflict (circle_id, profile_id) do nothing;

-- Vouch records mirroring vouched_by
insert into public.vouches (voucher_id, vouchee_id, circle_id, status)
select vouched_by, profile_id, circle_id, 'accepted'
  from public.circle_members where vouched_by is not null
on conflict (circle_id, vouchee_id) do nothing;

-- ----------------------------------------------------------------------------
-- Contributions
-- Lekki cycles 1-2: everyone paid. Cycle 3: 8/10 paid — Shem and Yusuf
-- have not, so the demo Contribute button does real work on first tap.
-- ----------------------------------------------------------------------------
insert into public.contributions (circle_id, profile_id, cycle, amount, status, paid_at)
select m.circle_id, m.profile_id, cy.cycle, 50000, 'paid',
       (date '2026-10-19' + ((cy.cycle - 1) || ' months')::interval)::timestamptz
  from public.circle_members m
  cross join (values (1), (2)) as cy(cycle)
 where m.circle_id = 'c0000000-0000-4000-8000-000000000001'
on conflict (circle_id, profile_id, cycle) do nothing;

insert into public.contributions (circle_id, profile_id, cycle, amount, status, paid_at)
select m.circle_id, m.profile_id, 3, 50000, 'paid', timestamptz '2026-12-18 09:00+01'
  from public.circle_members m
 where m.circle_id = 'c0000000-0000-4000-8000-000000000001'
   and m.profile_id not in ('a0000000-0000-4000-8000-000000000001',   -- Shem (demo tap)
                            'a0000000-0000-4000-8000-000000000010')   -- Yusuf
on conflict (circle_id, profile_id, cycle) do nothing;

-- School Fees cycles 1-4 all paid; cycle 5: 6/8 (Shem + Segun outstanding)
insert into public.contributions (circle_id, profile_id, cycle, amount, status, paid_at)
select m.circle_id, m.profile_id, cy.cycle, 25000, 'paid',
       (date '2026-08-15' + ((cy.cycle - 1) || ' months')::interval)::timestamptz
  from public.circle_members m
  cross join (values (1), (2), (3), (4)) as cy(cycle)
 where m.circle_id = 'c0000000-0000-4000-8000-000000000002'
on conflict (circle_id, profile_id, cycle) do nothing;

insert into public.contributions (circle_id, profile_id, cycle, amount, status, paid_at)
select m.circle_id, m.profile_id, 5, 25000, 'paid', timestamptz '2026-12-17 10:00+01'
  from public.circle_members m
 where m.circle_id = 'c0000000-0000-4000-8000-000000000002'
   and m.profile_id not in ('a0000000-0000-4000-8000-000000000001',
                            'a0000000-0000-4000-8000-000000000014')
on conflict (circle_id, profile_id, cycle) do nothing;

-- Yaba cycle 1 all paid; cycle 2: 5/8 paid
insert into public.contributions (circle_id, profile_id, cycle, amount, status, paid_at)
select m.circle_id, m.profile_id, 1, 120000, 'paid', timestamptz '2026-11-25 09:00+01'
  from public.circle_members m
 where m.circle_id = 'c0000000-0000-4000-8000-000000000003'
on conflict (circle_id, profile_id, cycle) do nothing;

insert into public.contributions (circle_id, profile_id, cycle, amount, status, paid_at)
select m.circle_id, m.profile_id, 2, 120000, 'paid', timestamptz '2026-12-16 09:00+01'
  from public.circle_members m
 where m.circle_id = 'c0000000-0000-4000-8000-000000000003' and m.turn_order <= 5
on conflict (circle_id, profile_id, cycle) do nothing;

-- ----------------------------------------------------------------------------
-- Payouts (gross = pool, holdback = one contribution, net = paid now)
-- ----------------------------------------------------------------------------
insert into public.payouts (circle_id, profile_id, cycle, gross_amount, holdback_amount, net_amount, status, scheduled_date, released_at) values
  -- Lekki: Chiamaka + Tochukwu collected; Kemi collects Sat 19 Dec 2026
  ('c0000000-0000-4000-8000-000000000001','a0000000-0000-4000-8000-000000000003', 1, 500000, 50000, 450000, 'released',  '2026-10-19', timestamptz '2026-10-19 12:00+01'),
  ('c0000000-0000-4000-8000-000000000001','a0000000-0000-4000-8000-000000000004', 2, 500000, 50000, 450000, 'released',  '2026-11-19', timestamptz '2026-11-19 12:00+01'),
  ('c0000000-0000-4000-8000-000000000001','a0000000-0000-4000-8000-000000000002', 3, 500000, 50000, 450000, 'scheduled', '2026-12-19', null),
  -- School Fees: cycles 1-4 released, Shem's turn (5) scheduled
  ('c0000000-0000-4000-8000-000000000002','a0000000-0000-4000-8000-000000000007', 1, 200000, 25000, 175000, 'released',  '2026-08-15', timestamptz '2026-08-15 12:00+01'),
  ('c0000000-0000-4000-8000-000000000002','a0000000-0000-4000-8000-000000000011', 2, 200000, 25000, 175000, 'released',  '2026-09-15', timestamptz '2026-09-15 12:00+01'),
  ('c0000000-0000-4000-8000-000000000002','a0000000-0000-4000-8000-000000000012', 3, 200000, 25000, 175000, 'released',  '2026-10-15', timestamptz '2026-10-15 12:00+01'),
  ('c0000000-0000-4000-8000-000000000002','a0000000-0000-4000-8000-000000000013', 4, 200000, 25000, 175000, 'released',  '2026-11-15', timestamptz '2026-11-15 12:00+01'),
  ('c0000000-0000-4000-8000-000000000002','a0000000-0000-4000-8000-000000000001', 5, 200000, 25000, 175000, 'scheduled', '2026-12-20', null),
  -- Yaba: Ibrahim collected cycle 1
  ('c0000000-0000-4000-8000-000000000003','a0000000-0000-4000-8000-000000000006', 1, 960000, 120000, 840000, 'released', '2026-11-25', timestamptz '2026-11-25 12:00+01')
on conflict (circle_id, cycle) do nothing;

-- ----------------------------------------------------------------------------
-- Shem's ledger + trust history (ends at the ₦125,000 the app shows)
-- ----------------------------------------------------------------------------
insert into public.ledger_entries (id, profile_id, circle_id, type, amount, balance_after, note, created_at) values
  ('d0000000-0000-4000-8000-000000000001','a0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000001','contribution', -50000, 225000, 'Contribution · Lekki Traders Circle · cycle 1', timestamptz '2026-10-19 09:00+01'),
  ('d0000000-0000-4000-8000-000000000002','a0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000002','contribution', -25000, 200000, 'Contribution · School Fees Savers · cycle 3',    timestamptz '2026-10-15 09:00+01'),
  ('d0000000-0000-4000-8000-000000000003','a0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000001','contribution', -50000, 150000, 'Contribution · Lekki Traders Circle · cycle 2', timestamptz '2026-11-19 09:00+01'),
  ('d0000000-0000-4000-8000-000000000004','a0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000002','contribution', -25000, 125000, 'Contribution · School Fees Savers · cycle 4',    timestamptz '2026-11-15 09:00+01')
on conflict (id) do nothing;

insert into public.trust_events (id, profile_id, circle_id, delta, reason, created_at) values
  ('e0000000-0000-4000-8000-000000000001','a0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000001', 6, 'On-time contribution', timestamptz '2026-10-19 09:00+01'),
  ('e0000000-0000-4000-8000-000000000002','a0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000001', 6, 'On-time contribution', timestamptz '2026-11-19 09:00+01'),
  ('e0000000-0000-4000-8000-000000000003','a0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000002', 6, 'On-time contribution', timestamptz '2026-11-15 09:00+01')
on conflict (id) do nothing;

insert into public.notifications (id, profile_id, circle_id, title, body, created_at) values
  ('f0000000-0000-4000-8000-000000000001','a0000000-0000-4000-8000-000000000001','c0000000-0000-4000-8000-000000000001',
   'Contribution due', 'Lekki Traders Circle · ₦50,000 · Kemi collects Sat 19 Dec.', timestamptz '2026-12-18 08:00+01'),
  ('f0000000-0000-4000-8000-000000000002','a0000000-0000-4000-8000-000000000002','c0000000-0000-4000-8000-000000000001',
   'Your payout is scheduled', 'Kemi, your turn is Sat 19 Dec 2026: ₦450,000 paid out, ₦50,000 refundable holdback.', timestamptz '2026-12-18 08:00+01')
on conflict (id) do nothing;
