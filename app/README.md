# Orbita web app

Collective Saving. Greater Together. Ajo turns backed by vouching, with published payout cover.

Working proof of concept: real accounts and a real Postgres database
(Supabase), test-mode money. Static frontend, no build step, no SDK — plain
`fetch` to Supabase Auth + PostgREST + RPCs. Deploy: import this repo in
Vercel, root directory `app`, framework Other.

- `/` — landing page (dark-green hero, split feature, how it works, trust stack, CTA, footer)
- `/#demo` — into the app (sign-in screen with one-tap demo account if signed out);
  `/#circle`, `/#discover`, `/#activity`, `/#profile` deep-link views; `/#auth` sign-in
- Demo: name-only entry into the seeded Lekki Traders Circle, 8/10 paid.
  The shared demo is preview-only so one visitor cannot change the demo
  circle for the next; create a test account to run live mutations.
- Real flows: sign up (instant, ₦200,000 test balance), create a circle
  (invite code), request to join by code, a member vouches you in, contribute
  (ledger + trust score move), release payout with holdback, owner-only
  default simulation covered by the guarantee pool
- Backend schema, seed and architecture: `../supabase/README.md`
- Desktop: sidebar app layout. Mobile: bottom-nav app. Test mode throughout —
  no real money moves; Orbita never custodies funds, a licensed partner bank
  would hold segregated accounts.
- Live engine verified 2026-12-19 with two fresh accounts and a 2-member
  ₦1,000 weekly circle: sign-up → create → join pending → vouch → both
  members contributed in both cycles (available balance deducted, pool
  locked) → payout scheduled at 2/2 → release paid net and locked the
  ₦1,000 holdback → circle completed and both holdbacks released. Final
  test balances reconciled to ₦200,000 each; ledger and circle transfer
  history recorded every movement. Test mode only, no real custody.
- Demo entry (2026-12-19): no sign-up — "Try the demo" asks only your name
  (kept in localStorage on that device) and uses it across the dashboard,
  sidebar, profile and your circle seat/queue place instead of the seeded
  demo profile name. Change it any time from Profile.
- Turn queue (2026-12-19): circle page steps round by round through the
  locked payout order — collected members step out of the queue but keep
  contributing, everyone behind moves up one place (↑ chips), live round
  marked, preview rounds labelled. Home shows your place in line.
- Default cover (2026-12-19): explanatory "What if someone defaults?" page
  (case 1 miss-before-collecting vs case 2 collect-early-then-stop, 4-layer
  stack, solvency card, risk Q&A). The interactive simulation lives in
  Profile → Help & FAQ as a settings-only FAQ demo — off the dashboard and
  out of onboarding — stress-testing 1–3 missed contributions against the
  circle's real guarantee pool (Lekki: ₦75,000 covers one ₦50,000 miss,
  ₦25,000 left; two misses show the honest ₦25,000 gap beyond cap), with the
  owner-only member-level simulate tool for live test accounts.
- Readiness pass (2026-12-19): natural onboarding card at the bottom of
  demo Home ("New here? See how Orbita protects your turn" — queue place,
  rounds, contribution preview; balance and next payout
  stay at the top), solvency card (published cover, target 2 contributions, funding,
  cap behaviour), payout claims qualified to published cover everywhere,
  dynamic landing dates, consistent Lekki numbers, Analytics tab and fake
  OTP/KYC/selfie/PIN/biometric/support-ticket theatre removed, Join +
  Activity navigation, in-app confirm modal instead of native dialogs.
- Loading motion (2026-12-19): the original logo is left untouched and
  static. A separate loading icon — a small lime diamond shape travelling
  around a dashed orbit ring with a gold trail and core (1.5s loop) — runs
  under the logo on the splash screen and in the live-data loading state;
  `prefers-reduced-motion` disables it. Shareable video asset:
  `assets/orbita-logo-motion.mp4` (1080×1080, 3.0s, static logo with the
  orbiting-shape loader, loops) with `assets/orbita-logo-motion-poster.png`.
