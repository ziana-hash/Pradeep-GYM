# Pradeep Gym

Premium, mobile-first gym website and member management app for Pradeep Gym.
Built with Muse as a hosted web app (Space slug: `momentum-gym-website`),
in a black-and-white bare-minimal style.

## Membership plans

| Plan | Price |
| --- | --- |
| Monthly | ₹700 |
| Quarterly (3 months) | ₹1,800 |
| Half-yearly (6 months) | ₹3,300 |
| One-time admission fee | ₹200 |

## Timings

- Monday–Saturday: 4–11 AM and 4–10 PM
- Sunday: closed

## Features

- Member sign-up with phone number, email and PIN
- Payment by QR (transaction ID required, screenshot optional) or cash
- Membership activates only after owner approval of sign-up and payment,
  and starts the day after the owner confirms payment
- Members see only their own membership, payments, attendance and streak
- Daily check-in via entrance QR/code, once per day
- Streaks: Sundays do not count; missing an open day resets the streak
- Expired members cannot check in, but their records are kept
- Private owner dashboard: pending approvals, members, plans, renewals,
  attendance, payments, today's check-ins and reports

## Notes

- Sign-in currently uses phone + PIN (no OTP yet)
- QR payments are verified manually by the owner (no payment gateway yet)
- Gym address, contact details and UPI ID are placeholders in the app
  until the owner fills them in under Plans & settings
- Design reference (editable Canva template):
  https://canva.link/7kvpg5hvkh1qyzv

---

## This repository: GitHub Pages website + Supabase backend

This repo also contains a public website version that runs outside Muse:

- `index.html` — the whole website in one file (hero, hours, pricing,
  how joining works, join form, member sign-in). It talks to Supabase
  from the browser using the Supabase JavaScript client.
- `supabase/schema.sql` — the database setup: `plans`, `members`,
  `payments` and `checkins` tables, Row Level Security policies, the
  3 seeded plans, and a `member_signin(phone, pin)` function.

### Setup, step by step

**1. Create the Supabase project**

- Go to [supabase.com](https://supabase.com), sign in, and create a new
  project (any name, e.g. `pradeep-gym`). Wait for it to finish setting up.

**2. Create the database tables**

- In the Supabase dashboard, open **SQL Editor → New query**.
- Paste the entire contents of `supabase/schema.sql` and click **Run**.
- You should now see `plans`, `members`, `payments` and `checkins`
  under **Table Editor**, with the 3 plans already filled in.

**3. Connect the website to Supabase**

- In Supabase, go to **Project Settings → API** and copy:
  - **Project URL**
  - **anon public** key
- Open `index.html`, find the `CONFIG` object near the top of the
  `<script>` at the bottom, and paste both values in place of the
  `PASTE_YOUR_...` placeholders.
- Never paste the `service_role` key into the website — it bypasses all
  security rules. The anon key is the only one that belongs in a public page.

**4. Publish the website on GitHub Pages**

- Push this repository to GitHub.
- On GitHub, open the repository → **Settings → Pages**.
- Under "Build and deployment", choose **Deploy from a branch**,
  branch **main**, folder **/ (root)**, then **Save**.
- After a minute or two, the site is live at
  `https://<your-github-username>.github.io/<repository-name>/`.

Until step 3 is done, the join and sign-in forms politely say the
backend is not connected yet — nothing breaks.

### How joining works with this setup

1. A visitor fills the join form. A row is added to `members` with
   status `pending`, and a row to `payments` with status `pending`
   (plan price + ₹200 admission).
2. The owner opens the Supabase **Table Editor**, checks the QR
   transaction ID (or collects the cash), and sets
   `payments.status` to `verified`.
3. The owner approves the member: set `members.status` to `active`,
   `start_date` to **tomorrow's date** (membership starts the day
   after approval), and `end_date` to start date + plan duration
   (30 / 90 / 180 days).
4. Members sign in on the website with phone + PIN to see their
   status, dates and total check-ins.

### Honest limitations of this starter version

- **No owner dashboard in this static version yet.** Approving members
  and verifying payments is done by hand in the Supabase Table Editor.
  (The full dashboard exists in the Muse app version.)
- **Payments are verified manually.** There is no payment gateway;
  QR payments are checked by transaction ID, cash is collected in person.
- **PIN sign-in is simple, not strong.** PINs are stored hashed
  (bcrypt via pgcrypto) and members can only ever see their own record,
  but a 4–8 digit PIN can be guessed. The Row Level Security policies
  in `schema.sql` are permissive starter policies: anyone can submit a
  pending joining request and a pending payment. **Tighten RLS and
  consider Supabase Auth (OTP) before relying on this for real members.**
- **Check-ins are not wired up on the website yet.** The `checkins`
  table exists (one row per member per day), but the entrance QR
  check-in flow still needs to be built.
- Address, phone/WhatsApp and the UPI QR in `index.html` are clearly
  marked placeholders — replace them with the real details.
