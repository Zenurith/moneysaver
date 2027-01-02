# Roadmap

Finish and test each step before starting the next. How finished features work is in `docs/features/`.

## Next

- [ ] **Scanning** a payment screenshot or a paper receipt into the New transaction form. The app is done. Remaining: try it on the phone, then delete `tool/scan_trial/`.
  - The trial read the amount and date of all 16 real Touch 'n Go screenshots after a fix, and one real receipt. The user ended it before 20 of each, on 29 December 2026.
  - Not now: a bank app, sharing a screenshot to the app, keeping pictures, reading Chinese and Japanese, and paper receipts in another currency.

## Before real users

Skipped for now, because only the owner uses the app.

- [ ] **Password reset** (skipped on 28 December 2026): the app is done, but "Forgot password?" shows an error until email is set up. Remaining: connect an email sender (SMTP) in Supabase and set the template, as described in `supabase/README.md`, then test with a real email. Suggested sender: a new Gmail account only for the app.
- [ ] **Email confirmation by code**, instead of a link to `localhost:3000`. To be done together with password reset.
- [ ] **Gemini's paid tier**, because Google may use and read what the free tier receives.
- [ ] **Tell users about ML Kit**, which sends Google usage data when scanning.

## Decisions

- **Where data lives:** Supabase (Postgres, sign-in and API), using email and password.
- **App name:** Money Saver. The Dart package name stays `pratical`.
- **Platform:** Android for now. iPhone is skipped (decided 24 December 2026), because there is no Mac or iPhone to build and test with. The iPhone code is untested.
- **Offline:** editing everything offline is left out, because nothing records when an item was last changed.
- **Open:** whether the app will be released to other people.

## Finished

Version 1:

- [x] Foundation, data layer and account
- [x] Categories. A category's type is fixed, and one with transactions cannot be deleted.
- [x] Transactions, with search and filters
- [x] Overview
- [x] Budgets, with a warning level and copying the previous month

After version 1:

- [x] Reports over 6 or 12 months
- [x] Savings goals
- [x] Wishlist: waiting, reminders, facts, mood and "Was it worth it?", saving for an item, and the chat
- [x] Bills that repeat
- [x] Money accounts: balances, transfers, corrections and history
- [x] Cash forecast
- [x] Reminders, budget alerts and the weekly cash review
- [x] Debt planner: interest, payments, easier setup, progress, and moving a finished debt's payment to the next
- [x] "Can I afford it?" and the financial helper
- [x] CSV import and export
- [x] Restoring deleted transactions
- [x] Typed transactions, and quicker entry with the most used categories and recent days
- [x] Offline use: adding transactions, and viewing the last loaded data
- [x] Account deletion
- [x] Dark mode
