# Money accounts and cash forecast

## Money accounts

- A money account is a bank, cash or e-wallet. It is not the account the user signs in with, so the code always says `moneyAccount`. `setAccount()` is still about the signed-in user.
- A balance is what was in the account when it was added, plus everything recorded for it since. `money_account_balances()` adds it up in the database, so nothing stored can drift. Transactions from before accounts existed have none and change no balance.
- The account on a transaction is optional. Forms preselect the one used last, or the only one there is, and show nothing to people without accounts.
- A transfer is not a transaction, so it never counts as income or spending. Deleting an account keeps its transactions, and its transfers keep the other side, so no other balance changes.
- A correction makes a balance match the real one. `correct_money_balance()` is given the real balance and works out the difference itself, because another device may have changed it. Like a transfer, it is not a transaction. Deleting it undoes it.
- Each account has a page with its history, like a bank statement. `money_account_history()` returns transactions, transfers and corrections together, a page at a time, with the balance after each one and the totals of its month. The database works these out, so they are right before the whole history is loaded.
- `AccountHistoryPresenter` loads only while that page is open. `MoneyAccountPresenter` sends `BalancesChanged` when accounts, transfers or corrections change, so the history follows.
- `pay_bill()` and `buy_wishlist_item()` take the account as an optional last value.

## Cash forecast

- `CashForecast` works in the app, without AI, and opens from the Money accounts screen. It starts from the total of the money accounts and ends with the next month. It loads only when opened, and nothing is saved.
- What is usual is the average of up to 3 full months. Usual spending leaves out what was paid through bills, because bills are counted by their due dates with `billsDueBefore()`. Otherwise they would count twice.
- For the rest of this month, only income that has not come in yet is added, and spending for the days after today.
