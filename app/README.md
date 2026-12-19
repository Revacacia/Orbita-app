# Orbita web app

Collective Saving. Greater Together. Ajo turns backed by vouching, with published payout cover.

Working proof of concept: real accounts and a real Postgres database
(Supabase), test-mode money. Static frontend, no build step, no SDK — plain
`fetch` to Supabase Auth + PostgREST + RPCs. Deploy: import this repo in
Vercel, root directory `app`, framework Other.

- `/` — landing page (dark-green hero, split feature, how it works, trust stack, CTA, footer)
- `/#create` — open a test account; `/#circle`, `/#discover`, `/#activity`,
  `/#profile`, `/#vouch` deep-link views; `/#auth` sign-in
- No shared demo account (retired 2026-12-19 at Shem's call): every visitor
  opens their own test account and runs the real flows. Anyone still signed
  into the old shared account is signed out locally on load.
- Real flows: open a test account (instant, ₦200,000 test balance), create a
  circle, refer a person with your personal referral link, share a circle
  invite link (the invitee opens a test account, their join request is sent
  automatically and lands pending), a member vouches them in, contribute
  (ledger + trust score move), release payout with holdback, owner-only
  default simulation covered by the guarantee pool. Referral attribution is
  recorded in the new account's auth metadata (`referred_by`); a referral
  brings someone to Orbita, only a vouch lets them into a circle.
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
- Test-account entry (2026-12-19): landing and auth lead with "Open a test
  account". Refer & vouch screen holds the personal referral link, pending
  vouch requests, and per-circle invite links (native share sheet with copy
  fallback). Invite links prefill/auto-send the join request after signup;
  the request stays pending until a member vouches.
- Turn queue (2026-12-19): circle page steps round by round through the
  locked payout order — collected members step out of the queue but keep
  contributing, everyone behind moves up one place (↑ chips), live round
  marked, preview rounds labelled. Home shows your place in line.
- Default cover (2026-12-19): explanatory "What if someone defaults?" page
  (case 1 miss-before-collecting vs case 2 collect-early-then-stop, 4-layer
  stack, solvency card, risk Q&A). The interactive simulation lives in
  Profile → Help & FAQ as a settings-only FAQ simulation — off the dashboard and
  out of onboarding — stress-testing 1–3 missed contributions against the
  circle's real guarantee pool (Lekki: ₦75,000 covers one ₦50,000 miss,
  ₦25,000 left; two misses show the honest ₦25,000 gap beyond cap), with the
  owner-only member-level simulate tool for live test accounts.
- Readiness pass (2026-12-19): natural onboarding card at the bottom of
  Home ("More than a look around — run it for real" — refer, invite/vouch,
  contribute; balance and next payout stay at the top), solvency card (published cover, target 2 contributions, funding,
  cap behaviour), payout claims qualified to published cover everywhere,
  dynamic landing dates, consistent Lekki numbers, Analytics tab and fake
  OTP/KYC/selfie/PIN/biometric/support-ticket theatre removed, Join +
  Activity navigation, in-app confirm modal instead of native dialogs.
- Brand mark (2026-12-19, Shem's pick): green O-orbit logo — thick O ring
  with a top-right gap and signal-green dot, tapered green swoosh, the O
  doubling as the first letter of "Orbita" with a green i-dot, kerned tight
  to the "rbita" so it reads as one word (no gap after the O). Vector set in
  `assets/`: `orbita-logo-on-dark.svg`, `orbita-logo-on-light.svg`
  (wordmark outlined, no font needed), `orbita-mark.svg`,
  `orbita-mark-on-dark.svg`, `orbita-app-icon.svg`, `favicon.svg`, PNG icons
  (`icon-32/192/512.png`, `apple-touch-icon.png`) wired via
  `../app/manifest.webmanifest` + head links. Ring is white on dark, deep
  green `#063B32` on light; swoosh/dots signal green `#1FC24B` both ways.
- Loading motion (2026-12-19): the logo stays static. A separate loading icon — a small lime diamond shape travelling
  around a dashed orbit ring with a gold trail and core (1.5s loop) — runs
  under the logo on the splash screen and in the live-data loading state;
  `prefers-reduced-motion` disables it. Shareable video asset:
  `assets/orbita-logo-motion.mp4` (1080×1080, 3.0s, new green O-orbit logo with the
  orbiting-shape loader, loops) with `assets/orbita-logo-motion-poster.png`.
