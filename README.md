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
