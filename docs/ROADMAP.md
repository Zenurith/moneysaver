# Roadmap

Proposed build order. Finish and test each step before starting the next.

## Open decisions

- [x] **Where data lives:** Supabase (Postgres, sign-in and API), using email and password. Version 1 needs an internet connection.
- [x] **Version 1 scope:** steps 1 to 6.
- [x] **App name:** Money Saver. The Dart package name stays `pratical`.

## Version 1

- [x] **1. Foundation:** `Presenter`, `PresenterBuilder`, money and date helpers, theme, empty five-tab layout. Replace the counter demo and its test.
- [x] **2. Data layer and account:** Supabase tables, access rules, sign-up, sign-in and sign-out. The schema is live; add new migrations instead of editing the first one.
- [x] **3. Categories:** add, edit and delete, opened from Settings. The database creates the defaults. A category's type is fixed, and one with transactions cannot be deleted.
- [x] **4. Transactions:** add, edit, delete, search notes, and filter by month, type and category.
- [x] **5. Overview:** monthly income, spending and what is left, spending by category, and recent transactions.
- [x] **6. Budgets:** monthly limits for all spending or one category, a warning level, and copying the previous month.

## Later

Ideas for after version 1.

- [x] Reports: income and spending over 6 or 12 months, averages, and spending by category
- [ ] Savings goals, wishlist and funding
- [ ] Planning: bills and commitments
- [ ] Money accounts, transfers and reconciliation
- [ ] Notifications: bills, budgets and cash review
- [ ] Cash forecast
- [ ] Debt planner
- [ ] Financial helper
- [ ] Records: balances, CSV import, history and undo
- [ ] Data export
- [ ] Password reset: the app is done. Remaining: connect an email sender (SMTP) in Supabase and set the template, as described in `supabase/README.md`, then test with a real email.
- [ ] Account deletion
- [ ] Email confirmation by code, instead of a link to `localhost:3000`
- [ ] Offline sync, wishlist chat, reading transactions from typed text
