# Offline

- `guardSupabase()` throws `OfflineFailure` when the server could not be reached or did not answer in time. Any other `AppFailure` is an answer from the server.
- A new transaction that fails this way, or takes longer than 6 seconds, goes to `WaitingTransactionPresenter`, which `TransactionPresenter` knows only as a `TransactionKeeper`. It counts as saved. Everything else still needs a connection.
- It is sent under the id it already has, so an attempt that arrived after all never adds it twice. For the same reason, deleting one that waits still asks the server to delete it, even when it arrived just before.
- They are sent one by one: when the app opens or returns to the front, on "Send now", and every 30 seconds while the app is in front and offline. What the server refuses stays with the reason, and does not hold back the others.
- Totals and balances come from the database, so they leave out what waits. `WaitingNotice` says so.
- They are kept per user, so they outlast a session that ends by itself. `AccountLeft` erases them when the user signs out, after a warning, or deletes the account.
- `SavedCopy` keeps the last categories, money accounts, latest transactions and the account itself, so the form works offline. Signing out erases the copies.
- The copies of the Overview, transactions, budgets, money accounts, bills, savings goals, debts and wishlist are also shown, until newer data loads. They are `Loaded`, which adds the time, and `UpdatedLine` shows it. It also shows for data that could not be loaded again. The Overview, transactions and budgets keep the current month only, with its newest 50 transactions. Payments and other histories are not kept. A search or filter never uses the copy.
- While a state is `fromCopy` it can only be viewed: the presenter refuses changes and the views hide them. This includes categories, which do not show the time. The copy may be days old, and a change based on it could undo a newer one. `AppPresenters` must not act on a copy either: reminders stay as they are, linked debts and goals are not checked, and no filter is dropped.
- `AuthPresenter` opens with the account known on this device and checks it with the server afterwards. If that fails, `AppPresenters` checks again every 30 seconds and then loads everything.
- All of this is in secure storage, and Android's backup to Google is turned off.
