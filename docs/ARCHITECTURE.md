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
- **Returning to the app:** `AppPresenters.resume()` loads everything on show again, because another device may have changed it. Tabs that showed the current month move on when a new one has begun, and a month the user chose stays. An open budget form keeps the month it was started for.

## Conventions

- **Money:** positive `int` minor units. `minorUnits('15.50')` gives `1550`. Income or expense comes from `type`, not the sign.
- **Dates:** `yyyy-MM-dd` for days and `yyyy-MM` for budget periods, using `dateOf()` and `periodOf()`.
- **Validation:** pure static functions that return an error message or `null`, in the feature's `model/`. Presenters check again before saving. The largest amount, amounts that may be zero and dates that may not be in the future are the same everywhere, so `amountError()`, `minorUnitsOrZero()` and `futureDateError()` are in `models/finance.dart`.
- **Input:** pass user input as a typed draft, such as `CategoryDraft`.
- **Stale results:** a presenter with per-user data has `setAccount()` and a generation counter. After each `await`, discard the result if the generation changed.
- **Layout:** five tabs: Overview, Transactions, Budgets, Reports and Settings. Money accounts, bills, savings goals, debts, the wishlist and "Can I afford it?" open from cards on the Overview. A bottom bar on narrow screens and a sidebar on wide ones. Screens opened on top of home are closed when the session ends.

## Supabase

- `createPresenters()` starts Supabase. Only it and `data/` import the package.
- `guardSupabase()` turns Supabase errors into `AppFailure` messages that are safe to show. Repositories wrap every call in it.
- Sessions are kept in secure storage by `SecureSessionStorage`.
- Row Level Security limits each user to their own rows. The database fills in `user_id`.
- Totals are added up in the database (`monthly_totals`), because the API returns at most 1,000 rows per request.
- `savings_goals.saved_amount` is kept by a trigger on `savings_entries`, and a check stops it going below zero. Savings are separate from transactions, so they never change the Overview, budgets or reports.
- `pay_bill()` adds the transaction, records the payment and moves the due date in one step. It refuses a bill whose due date has changed since the user saw it. `undo_bill_payment()` reverses the latest payment.
- `buy_wishlist_item()` adds the transaction and marks the item as bought in one step. It refuses an item that was already bought or skipped. The total of skipped items is money not spent, so it never changes savings goals or transactions.
- A database trigger creates the profile and default categories at sign-up.
- Deleting an account asks for the password again, then calls `delete_account()`. Every table with user data must reference `auth.users`, directly or through a parent row, with `on delete cascade`, so nothing is left behind.
- Password reset uses a code sent by email, so no links have to open the app. The template is in `supabase/templates/`.
- Email confirmation is on, so sign-up may return no account until the link is opened.

## Money accounts

- A money account is a bank, cash or e-wallet. It is not the account the user signs in with, so the code always says `moneyAccount`. `setAccount()` is still about the signed-in user.
- A balance is what was in the account when it was added, plus everything recorded for it since. `money_account_balances()` adds it up in the database, so nothing stored can drift. Transactions from before accounts existed have none and change no balance.
- The account on a transaction is optional. Forms preselect the one used last, or the only one there is, and show nothing to people without accounts.
- A transfer is not a transaction, so it never counts as income or spending. Deleting an account keeps its transactions, and its transfers keep the other side, so no other balance changes.
- A correction makes a balance match the real one. `correct_money_balance()` is given the real balance and works out the difference itself, because another device may have changed it. Like a transfer, it is not a transaction. Deleting it undoes it.
- Each account has a page with its history, like a bank statement. `money_account_history()` returns transactions, transfers and corrections together, a page at a time, with the balance after each one and the totals of its month. The database works these out, so they are right before the whole history is loaded.
- `AccountHistoryPresenter` loads only while that page is open. `MoneyAccountPresenter` sends `BalancesChanged` when accounts, transfers or corrections change, so the history follows.
- `pay_bill()` and `buy_wishlist_item()` take the account as an optional last value.

## Reminders

- `DeviceReminderRepository` schedules notifications on the phone, on Android and iPhone only. There is no server.
- `ReminderPresenter` follows the bills and the wishlist, under one switch and time. It waits for both to load, but a wishlist that fails to load does not hold back the bills. A wishlist item gets one reminder on the day its wait is over, and one 14 days after it is bought unless it has an answer. Any change schedules the current ones in place of the earlier ones, and signing out clears them.
- Android may deliver up to an hour late, so a reminder can still be waiting after its time. The phone is asked what is waiting, and one from today that is still wanted is left alone. Cancelling it would lose it, because its time has passed.
- Reminders that are still right are left alone, because Android's list of them is written again with every change. Once a day, and in another time zone, everything is scheduled again. This restores alarms that Android dropped when the app was forced to stop.
- Overdue bills share one reminder a day, scheduled 30 days ahead and renewed whenever the app opens. At most 60 reminders wait at a time, because of an iPhone limit.
- The weekly cash review has its own switch and day, shares the time, and works even when the bills cannot load. It is scheduled 8 weeks ahead and renewed whenever the app opens.
- They leave out amounts, because they can appear on the lock screen.
- The settings are kept on the device in secure storage.

## Budget alerts

- `BudgetAlertPresenter` checks the current month's budgets after every change to spending or budgets, and when the app opens or returns to the front. Nothing is checked while the app is closed.
- Each budget alerts once at its warning level and once over its limit. The last known levels are kept on the device for one account, so a restart does not repeat them. Falling back below a level hides the alert, and crossing it again shows a new one.
- They have their own switch in Reminders and their own Android channel. `DeviceReminderRepository` shows them too, with ids from 1000, so rescheduling reminders leaves them alone. They leave out amounts.

## Affordability

- `Affordability` holds the rules, in the app and without AI. Repayments under 40% of income are low risk, 40% and up is moderate, and 60% and up is high. Having less than nothing left is always high.
- Percentages are whole tenths, rounded down, so a figure never shows a limit it has not reached.
- The form starts with the averages from the last months in Reports. What the user enters is not saved or sent.

## Wishlist facts

- `MonthMoneyPresenter` loads the current month whichever month the tabs show, and only when the wishlist is opened.
- What is left is income minus spending minus bills still due this month. A price above that, or one that breaks the budget for all spending, is "Better to wait". Without income recorded there is no verdict.
- Items have no category until they are bought, so the category's budget is checked on the Buy form.
- An item can have one savings goal, linked by `SavingsGoal.wishId` and saved under the item's own id, so a retry never adds a second. Triggers keep its target equal to the price, and make it an ordinary goal once the item is bought, skipped or deleted. `buy_wishlist_item()` and `skip_wishlist_item()` delete it in the same step when asked.
- Money saved for an item before this month comes off its price in the verdict. Savings made this month come from the same income, so they do not. Budgets always count the whole price.
- 14 days after buying, `Wish.needsReview()` puts the item at the top of the wishlist to ask if it was worth it. `buy_wishlist_item()` keeps the day on the item, so it outlasts the transaction.
- `PurchaseReview` sums up the answers in the app, without AI. Regrets count what was paid, or the item's price when its transaction is gone. A mood is named only with 3 answers and 2 regrets.

## Cash forecast

- `CashForecast` works in the app, without AI, and opens from the Money accounts screen. It starts from the total of the money accounts and ends with the next month. It loads only when opened, and nothing is saved.
- What is usual is the average of up to 3 full months. Usual spending leaves out what was paid through bills, because bills are counted by their due dates with `billsDueBefore()`. Otherwise they would count twice.
- For the rest of this month, only income that has not come in yet is added, and spending for the days after today.

## Debt planner

- `debt_payments` holds the payments of a debt. A trigger adds one whenever the linked bill is paid, and `pay_debt()` records an extra payment outside the bill. Each belongs to one transaction and is deleted with it. They stay when the bill is changed or deleted.
- `debt_balances()` works out what is owed on reading, so paying, undoing and editing a payment all count and nothing stored can drift. A payment counts if it was recorded after the amount was entered (`owed_set_at`) and made on that day or later (`entered_on`, the user's own day). Anything earlier is already part of the amount.
- `undo_debt_payment()` undoes any extra payment, but only the latest of a bill, because that also brings the bill's due date back.
- A linked monthly bill sets the debt's `monthly_payment`, through triggers on both tables. The amount is stored in the debt too, so it stays when the bill is unlinked, deleted or no longer monthly. `save_debt_with_bill()` saves a debt and a new bill together, both or neither.
- Progress compares what is owed with `started_owed`, set by a trigger when the debt is added. A new balance on that same day corrects it, and later ones leave it alone. `paid_total` is everything paid since then, which is more than what was cleared when there is interest.
- `DebtPresenter` sends `DebtPaidOff` when what the user just did, on the debt or its bill, ended it. Cards are left out, because many people clear them every month. `HomeScreen` shows the celebration, so it works from any page, and the user decides whether the bill ends.
- An ended bill repeats but has no due date. It keeps its payments, and is left out of reminders, the forecast and the monthly total. A new due date, or undoing its latest payment, starts it again.
- There are four types: loan, credit card, buy now pay later, and money owed to a person. Only loans and cards have a rate. A loan with a rate of zero has its interest already included in the instalments, so paying extra may not save any. Only money owed to a person may have no monthly payment, and it is then left out of the dates.
- `DebtPlan` works in the app, month by month. The extra goes to the debt with the highest rate, or the one the user chooses, and then to the next. The payment of a finished debt stays with the user, unless they turn on the switch that moves it to the next debt from the month after, in the same order as the extra. Interest is a twelfth of the yearly rate.
- The extra is compared with what a usual month leaves: average income minus spending over the same months as Reports. It is a "what if", so it, the switch and the chosen debt are never saved.
- It also adds estimated interest to loans and cards with a rate: a twelfth of the yearly rate for every full month since the amount was entered, after the payments made before that day. It is worked out on reading and never stored. Lenders work it out differently, so the app says "about", and "Update balance" matches it to the statement. Changing the rate keeps the interest so far in `interest_before`, so earlier months and payments stay as they were.
- The debts load with the account, for the card on the Overview. The usual month loads only when the planner opens.

## Typed transactions

- `readTransaction()` turns a line like "lunch 12.50 yesterday" into the parts of a transaction, with rules in the app and without AI. Nothing typed leaves the phone until the user saves the form.
- It takes out the account, then the date, then the amount, because account names and dates contain numbers too. What is left is the note. When several numbers could be the amount, it gives none.
- The category comes from a category's name in the note, then from the notes of the latest 100 transactions in `RecentChoicesPresenter`, then from a short list of common words for the default categories.
- `TransactionEditor` fills in the form as the user types, and never changes a field they set by hand. A category chosen by hand also settles the type.

## Offline

- `guardSupabase()` throws `OfflineFailure` when the server could not be reached or did not answer in time. Any other `AppFailure` is an answer from the server.
- A new transaction that fails this way, or takes longer than 6 seconds, goes to `WaitingTransactionPresenter`, which `TransactionPresenter` knows only as a `TransactionKeeper`. It counts as saved. Everything else still needs a connection.
- It is sent under the id it already has, so an attempt that arrived after all never adds it twice. For the same reason, deleting one that waits still asks the server to delete it.
- They are sent one by one: when the app opens or returns to the front, on "Send now", and every 30 seconds while the app is in front and offline. What the server refuses stays with the reason, and does not hold back the others.
- Totals and balances come from the database, so they leave out what waits. `WaitingNotice` says so.
- They are kept per user, so they outlast a session that ends by itself. `AccountLeft` erases them when the user signs out, after a warning, or deletes the account.
- `SavedCopy` keeps the last categories, money accounts, latest transactions and the account itself, so the form works offline. Signing out erases the copies.
- The copies of the Overview, transactions, budgets, money accounts, bills, savings goals, debts and wishlist are also shown, until newer data loads. They are `Loaded`, which adds the time, and `UpdatedLine` shows it. It also shows for data that could not be loaded again. The Overview, transactions and budgets keep the current month only, with its newest 50 transactions. Payments and other histories are not kept. A search or filter never uses the copy.
- While a state is `fromCopy` it can only be viewed: the presenter refuses changes and the views hide them. This includes categories, which do not show the time. The copy may be days old, and a change based on it could undo a newer one. `AppPresenters` must not act on a copy either: reminders stay as they are, linked debts and goals are not checked, and no filter is dropped.
- `AuthPresenter` opens with the account known on this device and checks it with the server afterwards. If that fails, `AppPresenters` checks again every 30 seconds and then loads everything.
- All of this is in secure storage, and Android's backup to Google is turned off.

## Scanning

- The form of a new transaction can be filled in from a photo of a receipt, or from a picture of a receipt or a Touch 'n Go payment. `DevicePictureReader` reads the text on the phone with ML Kit and deletes the copy of the picture. Nothing is saved until the user saves the form.
- ML Kit sends Google usage data, such as the phone model, the app version and an installation ID, but not the picture or its text. Users must be told before anyone else uses the app.
- `readScan()` works without any UI. It straightens the lines, because paper curves and photos are crooked, and joins those beside each other into rows. A picture with at least three labels of a Touch 'n Go payment is read as one, and everything else as a receipt.
- It would rather leave something out than guess it. The total of a receipt needs a label, or must be confirmed by the card payment or the products. Only a total below the rounding counts when there is one. Otherwise the amounts are offered with none chosen. Amounts without sen are never filled in, because the point may have been lost.
- The note is the shop and the products, up to 500 characters. A payment abroad uses the ringgit amount. Without a shop in Latin letters, its note has the foreign and the ringgit amount.
- Money received and reloads fill in nothing. A payment screen chooses the money account only when one name means Touch 'n Go.
- `TransactionEditor` uses what the typed line says first, and then what the picture says. Neither changes a field set by hand. An amount chosen from those of a scan is replaced by the next scan. `ScanPresenter.isRecorded()` looks for the same spending on that day, also among what waits to be sent, which is only a warning.
- `test/features/scan/curved_receipt.txt` has the positions of a real photo, with made-up words and numbers. Never add a real receipt.
- `integration_test/scan_test.dart` scans made-up pictures with the real ML Kit on a device. See [Tests on a device](#tests-on-a-device).

## Tests on a device

`flutter test` on the computer runs every test and is the check for every change. Three files also run on Android, and none of them uses a server:

| File in `integration_test/` | What it adds |
|---|---|
| `scan_test.dart` | The whole app with the real ML Kit and made-up pictures |
| `phone_test.dart` | The real secure storage, and scheduling reminders |
| `screens_test.dart` | Every test of `test/views/` on a device. Takes 20 minutes, so only before a release |

- **They erase the data of the app on the device**, including transactions that wait to be sent, because Flutter may uninstall it. Use an emulator: `flutter test integration_test/scan_test.dart -d emulator-5554`.
- For a phone with the real app on it, run them from a copy of the project with another `applicationId` in `android/app/build.gradle.kts`. Keep the phone unlocked: behind the lock screen nothing is drawn, and the tests wait forever.
- `openTestApp()` replaces what differs between devices: the screen, its bars, the keyboard, the clock format and how far a finger moves before it drags.
- Not covered: the real server and the AI functions, the camera and gallery, showing a notification, and the app really going to the background.

## Deleted transactions

- Deleting a transaction calls `delete_transaction()`, which moves it to `deleted_transactions` with its category and links. It counts nowhere from then on. Undoing a payment or an import deletes the rows directly, so those cannot be restored.
- `restore_transaction()` brings it back under the same id and links it again to its account, import, wishlist item, bill payment and debt, where they still exist. A deleted category is added again. A debt payment keeps its original time, so a balance entered since then is not lowered twice.
- Nothing runs on a schedule. `recently_deleted_transactions()` erases what is older than 30 days, and the app calls it when it opens, when it returns to the front, and for the list in Settings.
- Because of the Undo button, this is the only delete that does not ask first.

## CSV import

- The steps are start, columns and review, all in `CsvImportState` and on one screen. `ImportFile` holds a chosen file and how its columns are read, and `ImportReview` what will be imported. Both work without any UI, and nothing is saved until the user confirms.
- `ImportFile` guesses the columns from their names, below any lines about the account. It asks only what the file does not tell: the order of a date like 03/04/2026, and what amounts without a minus are. The app's own exports skip this step, unless a spreadsheet changed their dates.
- A row is a duplicate when a transaction has the same day, type, amount and note. Each transaction makes only one row a duplicate, and the user can still import it.
- `import_transactions()` saves the import, its new categories and all rows together or not at all. Repeating it with the same id replaces the first attempt. Each row has an `import_id`, and deleting the import deletes its transactions, which is how it is undone.
- `DeviceFileOpener` deletes the copy that Android puts in the app's cache, because it may be a bank file.

## Financial helper

- The Edge Function `supabase/functions/financial-helper/` holds the Gemini key. It accepts only percentages, a risk level and one of three ready-made questions, and builds the text for Gemini itself, so nobody can use it to send anything else.
- `count_advice_request()` allows each user 20 requests a day, shared with the wishlist chat. Calling it with the user's own token is also the check that they are signed in.
- `AdvicePresenter` sends nothing until the user agrees. The agreement is kept on the device, per account. `AppPresenters` passes it each new result, which clears the old answers.
- The function asks Google not to store the request, and logs only status codes. Errors are the codes `signed_out`, `invalid`, `daily_limit` and `unavailable`.

## Wishlist chat

- "Talk it through" on an undecided item opens a chat with Gemini, through its own Edge Function `wishlist-chat`. It is separate so that `financial-helper` still accepts only percentages.
- `WishChatItem` is all that is sent about the item. It leaves out the price, reason, mood and savings goal. The user types freely, so the chat has its own consent.
- `WishChatPresenter` keeps one chat per item, in memory only. A chat holds 10 messages of the user, up to 300 characters each. The function checks the same limits.
- Every message sends the whole chat, as one text. Sent as separate steps, Gemini also wants its own hidden thoughts back.

## Adding a feature

1. Define the repository interface and rules in `features/<name>/model/`.
2. Write the presenter and immutable state in `features/<name>/presenter/`.
3. Test the presenter with a fake repository.
4. Implement the repository in `data/`.
5. Wire it up in `AppPresenters` and `createPresenters()`.
6. Build the screen in `views/`, covering loading, empty, error and data states.
7. Update `docs/ROADMAP.md`.

## Design choices

- **Material import:** `package:material_ui/material_ui.dart`.
- **Look:** described in [`DESIGN.md`](../DESIGN.md): colours, type, spacing, shapes, components and motion. Read it before building or changing a screen, and update it when the look changes.
- **Theme:** in `core/view/app_theme.dart`. Read colours with `context.colors`, never as fixed values, so they follow light and dark mode. Use `displayStyle()` for huge text, and `pagePadding()` on screens opened on top of home. Category icons and colours are in `core/view/category_style.dart`. The font files in `assets/fonts/` have small changes described there.
- **Icons:** use `AppIcons`, not `Icons`. To add one, put its name in `tool/build_icons.py` and run it. It makes both the font in `assets/icons/` and `core/view/app_icons.dart`, so never edit those by hand.
- **Light and dark:** `AppearancePresenter` holds the choice of System, Light or Dark, kept on the device and not per account. It loads before the first frame.
- **Motion:** get durations from `motion()`, which is zero when the phone reduces motion.
- **Choices:** use `ChoicePill` when a few options cover most uses. `CategoryChoice` puts the most used categories first, from `RecentChoicesPresenter`, which counts the latest 100 transactions.
- **Feedback:** errors stay in the open form, or use `showProblem()` where there is none.
- **Contracts** live with their feature. Only types used by several features go in `core/model/` or `models/`.
- **Charts:** the income and spending chart is in `widgets/income_spending_chart.dart`.
- **Small screen files:** each tab has its own file.
- **Typed models:** prefer them over raw `Json` maps in state.

## Packages

| Package | Used for |
| --- | --- |
| `supabase_flutter` | Database and sign-in |
| `flutter_secure_storage` | Saved session, and everything kept for offline use |
| `intl` | Money and date formatting |
| `flutter_local_notifications` | Reminders. Needs `compileSdk` 37 and desugaring on Android |
| `timezone` | Times for scheduled notifications |
| `share_plus` | The share menu for exported files |
| `file_selector` | Choosing a CSV file to import |
| `image_picker` | Taking a photo or choosing a picture to scan |
| `google_mlkit_text_recognition` | Reading the text in it on the phone |
| `http` (tests only) | Fake server responses |

