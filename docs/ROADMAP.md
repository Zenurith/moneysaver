# Roadmap

Proposed build order. Finish and test each step before starting the next.

## Open decisions

- [x] **Where data lives:** Supabase (Postgres, sign-in and API), using email and password. Version 1 needs an internet connection.
- [x] **Version 1 scope:** steps 1 to 6.
- [x] **App name:** Money Saver. The Dart package name stays `pratical`.
- [x] **Platform:** Android for now. iPhone is skipped (decided 24 December 2026), because there is no Mac or iPhone to build and test with. The iPhone code is untested.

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
- [x] Savings goals: a target, an optional date, and money added or taken out. Separate from spending.
- [x] Wishlist: wait 3, 7 or 30 days, then buy an item as a transaction or skip it, with a total of the money not spent.
- [x] Wishlist reminders and facts: a reminder when a wait ends, and what an item means for this month's money and budgets.
- [x] Wishlist extras, one at a time:
  - [x] Mood when adding an item, and "Was it worth it?" 14 days after buying. Tried on the phone.
  - [x] Saving for an item with its own goal: the target follows the price, money saved before this month counts for "Fits this month", and buying or skipping offers to delete the goal. Tried on the phone.
- [x] Bills and commitments: due dates that repeat, paying a bill as a transaction, and undo
- [x] Money accounts: balances for bank, cash and e-wallet, an optional account on transactions, bills and wishlist purchases, and moving money between them
- [x] Correcting the balance of a money account to match the real one, with an undo
- [x] The transactions of one money account, and the account in the CSV export
- [x] Bill reminders on Android: the day before, on the day, and daily while overdue
- [x] Budget alerts: a notification at a budget's warning level and when it is over, tried on the phone
- [x] Cash review: a weekly reminder, on a chosen day, to check that the money accounts match the real money
- [x] Cash forecast: the money left at the end of this month and the next, from account balances, bills due, and the usual income and spending of the last 3 months
- [x] Debt planner: loans, cards, buy now pay later and money owed to people, lowered by paying their bills. Shows the debt-free month, what paying extra each month would change, and whether a usual month leaves enough for it. Tried on the phone.
- [x] Debt planner improvements, one at a time:
  - [x] Estimated interest added to what is owed. Tried on the phone.
  - [x] Recording a payment on the debt itself, for the month's bill or as an extra, with older payments kept on show. Tried on the phone.
  - [x] Easier setup: a new debt can create its monthly bill, and a linked bill sets the monthly amount. Tried on the phone.
  - [x] Progress since the debt was added, and ending its bill once it is paid off. Tried on the phone.
- [x] Debt planner extra: a switch to move the payment of a finished debt to the next one. A "what if", never saved. No database change. Tried on the phone.
- [ ] Scanning a payment screenshot, or a paper receipt with the phone's camera, into the New transaction form. The next step. Android only, no database change.
  - [x] Trial: a throwaway app in `tool/scan_trial/`. It read the amount and date of all 16 real Touch 'n Go screenshots after a fix, and one real receipt. The user ended it before 20 of each, on 29 December 2026.
  - [ ] The feature. The app is done, and combined with offline use. Remaining: try it on the phone, then delete `tool/scan_trial/`.
    - A Scan button picks a picture or takes a photo, and ML Kit reads it on the phone. The app keeps no copy. One scan makes one transaction, saved only when the user confirms.
    - It fills in the amount, the date, the shop as the note, and a suggested category. It chooses the money account only when exactly one name clearly matches. Reference, phone and account numbers are left out.
    - A receipt also gives the name, quantity and price of each product, and says when the prices do not add up. The products go in the note of the one transaction, after the shop, so there is no database change. When they do not fit in 500 characters, the note ends with how many more there are, like "+ 6 more".
    - A payment abroad uses the ringgit amount. When the shop has no name in Latin letters, the note is the foreign amount along with the ringgit amount, like "Overseas payment, CNY 1,099.00 (RM 700.63)", and never a garbled name. Not now: reading Chinese and Japanese, and paper receipts in another currency.
    - An unclear amount is offered as buttons with none chosen. If there is none, the app says so.
    - It never changes a field set by hand. A second scan replaces only what the first filled in.
    - Money received and reloads are recognised but not filled in.
    - It warns about a transaction with the same day, type and amount, which can still be saved.
    - ML Kit sends Google usage data (such as phone model, app version and an installation ID), but not the picture or its text. Tell users before anyone else uses the app.
  - Not now: a bank app, sharing a screenshot to the app, and keeping pictures.
- [x] Financial helper, in three parts:
  - [x] "Can I afford it?": the risk of a new instalment, worked out in the app without AI
  - [x] A Supabase Edge Function that holds the Gemini key, checks who is signed in and limits requests per day
  - [x] Gemini's advice on the result, tried on the phone. It asks for consent, and is sent only percentages and the risk level, never amounts or names. Ready-made questions first, no free typing. Before real users, move to Gemini's paid tier, because Google may use and read what the free tier receives
- [x] CSV import: transactions from a bank, a spreadsheet or the app's own export, checked before saving and undone as a whole.
- [x] Records, one at a time:
  - [x] A page for each money account with its history by month, like a bank statement. Tried on the phone.
  - [x] Getting back a deleted transaction: an Undo button, and a list of those deleted in the last 30 days. Tried on the phone.
- [x] Data export: saving transactions as a CSV file
- [ ] Password reset (skipped for now on 28 December 2026, because only the owner uses the app): the app is done, but "Forgot password?" shows an error until email is set up. Needed before real users. Remaining: connect an email sender (SMTP) in Supabase and set the template, as described in `supabase/README.md`, then test with a real email.
- [x] Account deletion, confirmed with the password
- [x] Dark mode: follows the phone, or set to light or dark in Settings
- [x] Quicker entry: most used categories and recent days in one tap, and a celebration when a savings goal is reached
- [ ] Email confirmation by code, instead of a link to `localhost:3000`. Skipped for now, to be done together with password reset. Suggested sender: a new Gmail account only for the app.
- [x] Typed transactions: a line like "lunch 12.50 yesterday" fills in the New transaction form, read on the phone without AI. It learns categories from the last 100 transactions. No database change. Tried on the phone.
- [x] Wishlist chat: "Talk it through" on an undecided item, with Gemini asking questions that help the user decide. Free typing, with its own consent, only here. The app, the database and the `wishlist-chat` function are done. Tried on the phone.
- [ ] Offline use, in two parts. No database change. Editing everything offline is left out, because nothing records when an item was last changed.
  - [x] Part 1: the app opens without a connection, and new transactions wait on the phone, encrypted, until they can be sent. Tried on the phone.
  - [ ] Part 2: see the last loaded data without a connection, with the time it was updated. It can only be viewed, not changed. Not for reports, older months, search, payment histories and the cash forecast.
    - [x] Overview and money accounts
    - [ ] Transactions and budgets, for the current month
    - [ ] Bills, savings, debts and wishlist. Old data must not change reminders, or the checks of linked debts and goals.
    - [ ] Try it on the phone
