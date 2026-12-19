# Orbita — Supabase backend (proof of concept)

Digital ajo / collective saving with trust built in: **vouch-to-join circles,
payout holdback, a guarantee pool, and a portable trust score.**

This is a working proof of concept, not a concept mock. Real accounts, a real
Postgres database, real row-level security, and the trust mechanics enforced
by database functions — a second person can sign up, request to join your
circle with an invite code, wait pending until you vouch for them, then
contribute and watch the ledger and trust score move.

## Test-mode honesty (read this before pitching it)

- **Every amount is simulated.** `profiles.test_balance` and
  `ledger_entries` are a test-mode ledger. No real money moves, ever, in
  this build. The UI must keep its "test mode / simulated" labelling.
- **Orbita never custodies funds.** In production, a licensed partner bank /
  microfinance bank would hold segregated circle accounts; Orbita would be
  the trust and coordination layer on top. Unlicensed deposit-taking is an
  offence under BOFIA 2020 — this design stays on the right side of it.
- **No peer-to-peer transfer.** Ajo members contribute to their circle and
  collect their payout; they do not send money to each other. There is
  deliberately no transfer table, RPC, or UI entry point.
- `simulate_default` is a demo tool (circle owner only) that shows the
  guarantee pool and vouch penalties working. It is labelled as a simulation
  in the UI.

## Files

| File | What it is |
|---|---|
| `001_schema.sql` | Tables, helpers, auth trigger, RPCs, views, RLS, grants. One paste into the Supabase SQL Editor. |
| `seed.sql` | Demo data: Lekki Traders Circle (10 × ₦50,000, cycle 3/10, Kemi collects Sat 19 Dec 2026, ₦450,000 + ₦50,000 holdback), School Fees Savers, Yaba Rent Circle. Re-runnable. |

## Setup (5 minutes)

1. Create a free Supabase project (any region; `eu-west` is closest to Lagos
   on the free tier).
2. Dashboard → **SQL Editor** → paste `001_schema.sql` → Run.
3. Paste `seed.sql` → Run.
4. Dashboard → **Authentication → Add user**: create `demo@orbita.test` with
   a password, tick "Auto Confirm User". The schema's trigger links this
   login to the seeded Shem profile by email, so the demo account opens
   straight into the seeded circles (trust score 742, balance ₦125,000).
5. Dashboard → **Project Settings → API**: copy the Project URL and the
   `anon` public key into the frontend config. The anon key is safe to ship
   in the browser — RLS is what protects the data. Never ship the
   `service_role` key.

Both SQL files are idempotent-ish: re-running them does not duplicate data
or break policies.

## Architecture

```
Browser (single-file app, no SDK — plain fetch)
  │  Authorization: Bearer <user JWT>   apikey: <anon key>
  ▼
Supabase Auth ──trigger──► profiles (linked by email on signup)
PostgREST  ──reads (RLS-scoped)──► tables + views
           ──writes──► RPCs only (security definer, auth.uid() checked)
```

**Reads** go straight to tables/views; RLS scopes them (members see their
circles, you see only your own ledger/trust/notifications, anon sees
nothing). **Writes** have no table policies at all — the only write path is
the RPCs below, each of which resolves the caller from `auth.uid()` and
enforces the rules server-side. The frontend cannot forge a contribution,
skip a vouch, or edit a trust score.

### Tables

- `profiles` — person + trust score + test balance. `auth_user_id` links to
  Supabase Auth; seeded demo members have it null until a login claims the
  profile by email.
- `circles` — amount, frequency, cap, invite code, current cycle,
  guarantee pool balance.
- `circle_members` — turn order, `vouched_by`, role,
  status (`pending → active → defaulted/completed`). Nobody gets a turn
  without a voucher.
- `contributions` — one row per member per cycle;
  `unique(circle_id, profile_id, cycle)` makes double-contributing
  impossible at the database level.
- `payouts` — gross / holdback / net per cycle. Holdback = one
  contribution, held as refundable security, released when the circle
  completes.
- `vouches`, `ledger_entries` (signed test-mode money audit trail with
  running balance), `trust_events` (every score change, with reason),
  `notifications`.

### Trust mechanics, as enforced

| Mechanic | Rule in code |
|---|---|
| Vouch-to-join | `request_join` lands you `pending` with no turn. Only an active member's `vouch_member` activates you and assigns the next turn. |
| Holdback | `release_payout` credits the gross, then locks one contribution as `holdback_lock`. All holdbacks release when the circle completes. |
| Guarantee pool | Each circle carries `guarantee_pool_balance`. A default draws from it so the payout date still holds. |
| Trust score | On-time contribution **+6**, completing a payout turn **+10**, defaulting **−40**, and **−15** to whoever vouched for the defaulter. Clamped 0–1000, every change logged in `trust_events`. Tiers: New <550, Building <700, Behaviour <800, Trusted <900, Elite ≥900. |
| Payout guarantee | When every member has resolved the cycle (paid or missed-and-covered), `maybe_schedule_payout` schedules the turn holder's payout automatically. |

## How the frontend calls it

No SDK needed — the app is a single light file, so it talks to PostgREST
with `fetch`. Base: `https://<project-ref>.supabase.co`, headers on every
call: `apikey: <anon key>`, `Authorization: Bearer <access_token>`,
`Content-Type: application/json`.

**Auth** (email + password):

```js
// Sign up (profile is auto-created by trigger; full_name goes to metadata)
POST /auth/v1/signup
{ "email": "...", "password": "...", "data": { "full_name": "..." } }

// Sign in -> { access_token, refresh_token, user }
POST /auth/v1/token?grant_type=password
{ "email": "demo@orbita.test", "password": "..." }
```

**Reads:**

```js
GET /rest/v1/profiles?auth_user_id=eq.<user.id>&select=*            // my profile
GET /rest/v1/circle_overview?select=*                               // my circles + paid count, pool, next payout
GET /rest/v1/circle_members?circle_id=eq.<id>&select=*,profiles(full_name,trust_score)&order=turn_order
GET /rest/v1/contributions?circle_id=eq.<id>&cycle=eq.3&select=*
GET /rest/v1/ledger_entries?select=*&order=created_at.desc&limit=20 // my activity (RLS: own rows only)
GET /rest/v1/notifications?select=*&order=created_at.desc
GET /rest/v1/member_trust?id=eq.<profile_id>&select=*               // score, tier, paid/missed, vouches given
```

**Writes (RPCs):**

```js
POST /rest/v1/rpc/create_circle     { "p_name": "Market Women Ajo", "p_amount": 20000, "p_frequency": "weekly", "p_cap": 8 }
POST /rest/v1/rpc/request_join      { "p_invite_code": "LEKKI2026" }        // -> pending, needs a vouch
POST /rest/v1/rpc/vouch_member      { "p_circle_id": "...", "p_profile_id": "..." }
POST /rest/v1/rpc/contribute        { "p_circle_id": "..." }                // -> balance + trust after
POST /rest/v1/rpc/release_payout    { "p_circle_id": "..." }                // owner or turn holder
POST /rest/v1/rpc/simulate_default  { "p_circle_id": "...", "p_profile_id": "..." }  // demo only, owner only
```

RPC errors come back as `{ "message": "Already contributed for cycle 3" }` —
show that message in the toast as-is; the wording is written for users.

**Demo script for judges (2 minutes):** sign in as the demo account →
Lekki Traders shows 8/10 paid, Kemi collects Sat 19 Dec → tap Contribute
(balance and trust score move, 9/10) → sign up a second account in another
browser, join with invite code `LEKKI2026` (lands pending) → back in the
demo account, vouch them in (they get turn 11… cap permitting, use a fresh
circle if Lekki is full) → run Simulate default on Yusuf and watch the
guarantee pool cover the payout while his and his voucher's scores drop.

## Security notes

- RLS is enabled on every table; anon has no policies and sees nothing.
- Invite codes are never listable: circle reads are members-only, and code
  lookup happens inside `request_join`.
- Internal helpers (`apply_ledger`, `apply_trust`, `maybe_schedule_payout`)
  are revoked from all API roles; only the six public RPCs are executable,
  and only by signed-in users.
- Payout account is stored masked (`•••4821`) only. BVN/NIN KYC tiers are a
  production concern, deliberately out of this proof of concept.
- Known limits (hackathon scope): no realtime subscriptions (refetch after
  each action), no email confirmation flow tuning, guarantee pool is seeded
  rather than fee-funded, and cycle dates are owner-driven rather than
  cron-driven. All fine for a proof of concept; none affect the trust
  mechanics being demonstrated.
