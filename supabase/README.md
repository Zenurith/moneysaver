# Database files

The SQL behind Money Saver. Run these in the Supabase **SQL Editor**: paste in the whole file, then press Run.

## Migrations

These build the database. Run each one **once**, in this order. They contain no user data.

| File | What it does | Run on the live project |
| --- | --- | --- |
| `migrations/20261224000000_version_1.sql` | Tables, access rules, and the profile and default categories for new accounts | Yes, December 2026 |
| `migrations/20261224100000_monthly_totals.sql` | Monthly totals for the Overview | Yes, December 2026 |

- Never edit a file that has been run. Add a new one, so this folder always matches the live database.
- To set up a new Supabase project, run them all from top to bottom, then run the access check.

## Access check

`tests/access_check.sql` checks that users can only reach their own data. It is safe to run at any time, because it undoes everything it does. Run it after every new migration.

Expected result: `PASS: users can only reach their own data`
