# Bills and savings goals

- `pay_bill()` adds the transaction, records the payment and moves the due date in one step. It refuses a bill whose due date has changed since the user saw it. `undo_bill_payment()` reverses the latest payment. The transaction of a payment cannot be changed to income.
- `savings_goals.saved_amount` is kept by a trigger on `savings_entries`, and a check stops it going below zero. Savings are separate from transactions, so they never change the Overview, budgets or reports.
