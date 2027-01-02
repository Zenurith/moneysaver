# Architecture

Model-View-Presenter with repository interfaces.

```
View -> Presenter -> Repository interface <- data/ implementation -> Supabase or device
```

## Folders in `lib/`

| Folder | Contains |
| --- | --- |
| `main.dart` | Entry point, theme, choice between sign-in and home |
| `config/` | Supabase URL and publishable key |
| `composition/` | `createPresenters()`, the only place concrete `data/` classes are created |
| `core/model/` | Types shared by features, such as `AppFailure` |
| `core/presentation/` | `Presenter` base class and `AppPresenters` |
| `core/view/` | `PresenterBuilder` and shared view helpers |
| `models/` | Finance types, plus money and date helpers |
| `features/<name>/model/` | Repository interface and pure rules for one feature |
| `features/<name>/presenter/` | Presenter and its state |
| `data/` | Repository implementations and device adapters |
| `views/` | Screens, panels and editors |
| `widgets/` | Reusable widgets such as charts |

Tests mirror these paths under `test/`.

## Core pieces

- **`Presenter<S>`** holds the current `state`, publishes changes on `states`, and sends one-off events on `effects`. It ignores `emit()` after disposal.
- **`ActionPresenter`** is for simple save and delete actions. `perform()` blocks double submission, sets busy and error, then sends `DataChanged`.
- **`PresenterBuilder`** rebuilds a widget when a presenter's state changes.
- **`AppPresenters`** owns every presenter and handles communication between them. For example, a saved transaction refreshes the overview. Presenters do not call each other directly.

## Conventions

- **Money:** positive `int` minor units. `minorUnits('15.50')` gives `1550`. Income or expense comes from `type`, not the sign.
- **Dates:** `yyyy-MM-dd` for days and `yyyy-MM` for budget periods, using `dateOf()` and `periodOf()`.
- **Validation:** pure static functions that return an error message or `null`, in the feature's `model/`. Presenters check again before saving. The largest amount, amounts that may be zero and dates that may not be in the future are the same everywhere, so `amountError()`, `minorUnitsOrZero()` and `futureDateError()` are in `models/finance.dart`.
- **Input:** pass user input as a typed draft, such as `CategoryDraft`.
- **Stale results:** a presenter with per-user data has `setAccount()` and a generation counter. After each `await`, discard the result if the generation changed.
- **Saved copies:** a state that is `fromCopy` is old data shown offline. It can only be viewed, and `AppPresenters` must not act on it. See `features/offline.md`.
- **Layout:** five tabs: Overview, Transactions, Budgets, Reports and Settings. Money accounts, bills, savings goals, debts, the wishlist and "Can I afford it?" open from cards on the Overview. A bottom bar on narrow screens and a sidebar on wide ones. Screens opened on top of home are closed when the session ends.

## Adding a feature

1. Define the repository interface and rules in `features/<name>/model/`.
2. Write the presenter and immutable state in `features/<name>/presenter/`.
3. Test the presenter with a fake repository.
4. Implement the repository in `data/`.
5. Wire it up in `AppPresenters` and `createPresenters()`.
6. Build the screen in `views/`, covering loading, empty, error and data states.
7. Update `docs/ROADMAP.md`, and record rules the code does not show in `docs/features/`.

## Feature notes

Each file records the rules and reasons the code does not show. Before changing a feature, read its file, and the files of the features it touches.

| File in `docs/features/` | Covers |
| --- | --- |
| `transactions.md` | Typed transactions, scanning, CSV import, deleting and restoring |
| `money-accounts.md` | Balances, transfers, corrections, account history, cash forecast |
| `bills-and-savings.md` | Paying and undoing bills, savings goal totals |
| `debts.md` | Payments, interest, progress, linked bills, the payoff plan |
| `wishlist.md` | Buying, verdicts, item goals, reviews, the chat with Gemini |
| `affordability.md` | "Can I afford it?" and the financial helper (Gemini) |
| `notifications.md` | Reminders, cash review, budget alerts |
| `offline.md` | Waiting transactions, saved copies, opening without a connection |

## Supabase

- `createPresenters()` starts Supabase. Only it and `data/` import the package.
- `guardSupabase()` turns Supabase errors into `AppFailure` messages that are safe to show. Repositories wrap every call in it.
- Sessions are kept in secure storage by `SecureSessionStorage`.
- Row Level Security limits each user to their own rows. The database fills in `user_id`.
- Totals are added up in the database (`monthly_totals`), because the API returns at most 1,000 rows per request.
- A database trigger creates the profile and default categories at sign-up.
- Deleting an account asks for the password again, then calls `delete_account()`. Every table with user data must reference `auth.users`, directly or through a parent row, with `on delete cascade`, so nothing is left behind.
- Password reset uses a code sent by email, so no links have to open the app. The template is in `supabase/templates/`.
- Email confirmation is on, so sign-up may return no account until the link is opened.

## Screens and code style

- **Look:** described in [`DESIGN.md`](../DESIGN.md): colours, type, spacing, shapes, components and motion. Read it before building or changing a screen, and update it when the look changes.
- **Theme:** in `core/view/app_theme.dart`. Read colours with `context.colors`, never as fixed values, so they follow light and dark mode. Use `displayStyle()` for huge text, and `pagePadding()` on screens opened on top of home. Category icons and colours are in `core/view/category_style.dart`. The font files in `assets/fonts/` have small changes described there.
- **Icons:** use `AppIcons`, not `Icons`. To add one, put its name in `tool/build_icons.py` and run it. It makes both the font in `assets/icons/` and `core/view/app_icons.dart`, so never edit those by hand.
- **Light and dark:** `AppearancePresenter` holds the choice of System, Light or Dark, kept on the device and not per account. It loads before the first frame.
- **Motion:** get durations from `motion()`, which is zero when the phone reduces motion.
- **Choices:** use `ChoicePill` when a few options cover most uses. `CategoryChoice` puts the most used categories first, from `RecentChoicesPresenter`, which counts the latest 100 transactions.
- **Feedback:** errors stay in the open form, or use `showProblem()` where there is none.
- **Contracts** live with their feature. Only types used by several features go in `core/model/` or `models/`.
- **Charts:** the income and spending chart is in `widgets/income_spending_chart.dart`.
- **Typed models:** prefer them over raw `Json` maps in state.
