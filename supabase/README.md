# Database files

The SQL behind Money Saver. Run these in the Supabase **SQL Editor**: paste in the whole file, then press Run.

## Migrations

These build the database. Run each one **once**, in this order. They contain no user data.

| File | What it does | Run on the live project |
| --- | --- | --- |
| `migrations/20261224000000_version_1.sql` | Tables, access rules, and the profile and default categories for new accounts | Yes, December 2026 |
| `migrations/20261224100000_monthly_totals.sql` | Monthly totals for the Overview | Yes, December 2026 |
| `migrations/20261224200000_delete_account.sql` | Lets users delete their own account | Yes, December 2026 |
| `migrations/20261224300000_savings_goals.sql` | Savings goals, and money added or taken out | Yes, December 2026 |
| `migrations/20261224400000_bills.sql` | Bills, and paying them as transactions | Yes, December 2026 |
| `migrations/20261225000000_advice_limit.sql` | The daily limit for the financial helper | Yes, December 2026 |
| `migrations/20261225100000_wishlist.sql` | Wishlist items, and buying them as transactions | Yes, December 2026 |
| `migrations/20261226000000_delete_account_password.sql` | Deleting an account needs a password sign-in from the last 5 minutes | Yes, December 2026 |
| `migrations/20261226100000_money_accounts.sql` | Money accounts, balances and transfers, and paying bills or buying wishlist items from an account | Yes, December 2026 |
| `migrations/20261226200000_money_corrections.sql` | Correcting the balance of a money account to match the real one | Yes, December 2026 |
| `migrations/20261227000000_debts.sql` | Debts, lowered by paying their bills | Yes, December 2026 |
| `migrations/20261228000000_debt_interest.sql` | Estimated interest added to debts every month | Yes, December 2026 |
| `migrations/20261229000000_debt_payments.sql` | Payments kept with the debt, and extra payments outside its bill | Yes, December 2026 |
| `migrations/20261230000000_debt_setup.sql` | Adding a debt together with its monthly bill, which sets its payment | Yes, December 2026 |
| `migrations/20261231000000_debt_progress.sql` | What a debt started with, for its progress, and bills that have ended | Yes, December 2026 |
| `migrations/20261231100000_transaction_imports.sql` | Importing transactions from a file, and undoing an import | Yes, December 2026 |
| `migrations/20270101000000_account_history.sql` | The history of a money account, with its balance after each record | Yes, December 2026 |
| `migrations/20270102000000_deleted_transactions.sql` | Restoring deleted transactions for 30 days | Yes, December 2026 |
| `migrations/20270103000000_wishlist_reflection.sql` | The mood when adding a wishlist item, the day it was bought, and if it was worth it | Yes, December 2026 |
| `migrations/20270104000000_wishlist_goals.sql` | Saving for a wishlist item with its own goal | Yes, December 2026 |
| `migrations/20270105000000_chat_limit.sql` | A daily limit of 20 for the financial helper and the wishlist chat together | Yes, December 2026 |
| `migrations/20270106000000_payment_type.sql` | Keeps the payment of a bill or debt an expense | Yes, January 2027 |

- Never edit a file that has been run. Add a new one, so this folder always matches the live database.
- To set up a new Supabase project, run them all from top to bottom, then run the access check.

## Access check

`tests/access_check.sql` checks that users can only reach their own data. It is safe to run at any time, because it undoes everything it does. Run it after every new migration.

Expected result: `PASS: users can only reach their own data`

## Edge Functions

Code that runs on Supabase's servers, so it can use keys the app must not hold.

| Function | What it does | Secret it needs | Deployed |
| --- | --- | --- | --- |
| `financial-helper` | Asks Gemini to explain a "Can I afford it?" result | `GEMINI_API_KEY` | Yes, December 2026 |
| `wishlist-chat` | Talks through a wishlist item with Gemini | `GEMINI_API_KEY` | Yes, December 2026 |

- **Deploy:** run its migration first. Then Edge Functions -> Deploy a new function -> Via Editor. Name it exactly as above, replace the code with its `index.ts`, and press Deploy function. The dashboard keeps no history, so always change the file here first.
- **Secrets:** Edge Functions -> Secrets. Never save them in this project.
- **Test on this computer:** `node --test supabase/tests/financial_helper.test.mjs supabase/tests/wishlist_chat.test.mjs`. It does not call Supabase or Gemini.

## Emails

New free projects can edit email templates only after connecting an email sender (custom SMTP). The built-in sender also only reaches members of your Supabase team.

1. **Connect a sender:** Authentication -> Emails -> SMTP Settings. Enter the details from your email provider there. Never save the SMTP password in this project.
2. **Set the reset email:** Authentication -> Emails -> Templates -> Reset password. Use the subject `Your Money Saver reset code` and paste in `templates/reset_password.html`.

| Template | Used for | Set on the live project |
| --- | --- | --- |
| `templates/reset_password.html` | The code for "Forgot password?" | Not yet |
