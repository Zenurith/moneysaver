# Product

<!-- impeccable:product-schema 1 -->

## Platform

android

## Users

The main user is the app's own developer, managing their personal money. It is a personal project first.

The app supports separate accounts, but no wider audience has been chosen. Do not assume one, such as students or families.

## Product Purpose

Money Saver is a budget and financial planner. It records income and spending, sets monthly budgets, and tracks bills and savings goals. It also helps the user decide whether to buy something or take on a new instalment.

It succeeds when the user makes a better decision before the money is spent, not only when past spending is recorded.

## Positioning

Money Saver helps before you spend. Two features carry this:

- **Wishlist:** an item waits 3, 7 or 30 days, then the user buys it as a transaction or skips it. The app shows what the item means for this month's money and budgets, and keeps a total of the money not spent.
- **"Can I afford it?":** shows the risk of a new instalment from income, living costs and loan repayments. The app works this out itself, without AI.

Tracking, budgets, bills, goals and reports support these decisions.

## Operating Context

- Used on an Android phone. Without an internet connection, new transactions can be added and the last loaded data can be viewed. Everything else needs one.
- The user adds every transaction, by form, typed line, scan or CSV file; there is no bank connection.
- Budgets run by calendar month.
- Notifications bring the user back for bills, budget limits and finished wishlist waits. They can appear on the lock screen.

## Capabilities and Constraints

**Available:** transactions (entered in a form, typed as one line, scanned or imported from CSV), restoring deleted transactions, categories, monthly budgets with a warning level, an overview, reports over 6 or 12 months, money accounts, a cash forecast, savings goals, bills, a debt planner, a wishlist with an optional AI chat, "Can I afford it?" with optional AI advice, reminders, budget alerts, CSV export, light and dark mode, and account deletion. `docs/ROADMAP.md` records what is finished, still being tested or only an idea.

**Constraints:**

- Built with Flutter and Supabase. iPhone is skipped for now, and its code is untested.
- Five tabs: Overview, Transactions, Budgets, Reports and Settings. Money accounts, bills, savings goals, debts, the wishlist and "Can I afford it?" open from the Overview.
- The user chooses a currency at sign-up. Ringgit amounts are shown as `RM 15.50`.
- Reminders leave out amounts, because they can appear on the lock screen.
- AI advice on "Can I afford it?" needs consent and is sent only percentages and the risk level, never amounts or names. Questions are ready-made; there is no free typing.
- The wishlist chat needs its own consent, because the user types freely. It is also sent the item's name, need or want, the days waited, if it fits the month, and the price as a percentage of what is left. Never the price, reason, mood, savings, balances or transactions.
- English only for now.

**Terms that must stay distinct:**

- Savings goals are separate from transactions, so adding money to a goal is not spending.
- The wishlist total is money not spent. It is not savings.

**Undecided:**

- Whether the app will be released to other people. `docs/ROADMAP.md` lists what must be ready before it is.

## Brand Commitments

- The app is called Money Saver. `pratical` is only the Dart package name and should not appear in the interface.
- No other brand commitments are confirmed.

## Evidence on Hand

- There are no testimonials, user numbers, reviews or press. Do not invent any.
- The repository has no logo artwork, photos or illustrations made for the app. Its only bundled brand asset is the League Spartan font in `assets/fonts/`.

## Product Principles

1. **Help before the spend.** Put the information needed for a decision ahead of the record of past spending.
2. **Show the effect on real plans.** Relate a purchase to this month's money, budgets and commitments.
3. **Keep kinds of money separate.** Spending, savings and money not spent must never look like the same total.
4. **The user decides.** The app explains risk and consequences; the user makes the choice.
5. **Keep financial details private.** Share or show only what the task needs.

## Accessibility & Inclusion

Strong accessibility is a firm requirement:

- Every task works with a screen reader.
- Layouts hold up at large text sizes.
- Text and controls have good contrast in light and dark mode.
- Motion respects the phone's setting to remove animations.

No formal standard, such as a WCAG level, has been chosen.
