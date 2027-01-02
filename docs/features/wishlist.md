# Wishlist

## Buying and facts

- `buy_wishlist_item()` adds the transaction and marks the item as bought in one step. It refuses an item that was already bought or skipped. The total of skipped items is money not spent, so it never changes savings goals or transactions.
- `MonthMoneyPresenter` loads the current month whichever month the tabs show, and only when the wishlist is opened.
- What is left is income minus spending minus bills still due this month. A price above that, or one that breaks the budget for all spending, is "Better to wait". Without income recorded there is no verdict.
- Items have no category until they are bought, so the category's budget is checked on the Buy form.
- An item can have one savings goal, linked by `SavingsGoal.wishId` and saved under the item's own id, so a retry never adds a second. Triggers keep its target equal to the price, and make it an ordinary goal once the item is bought, skipped or deleted. `buy_wishlist_item()` and `skip_wishlist_item()` delete it in the same step when asked.
- Money saved for an item before this month comes off its price in the verdict. Savings made this month come from the same income, so they do not. Budgets always count the whole price.
- 14 days after buying, `Wish.needsReview()` puts the item at the top of the wishlist to ask if it was worth it. `buy_wishlist_item()` keeps the day on the item, so it outlasts the transaction.
- `PurchaseReview` sums up the answers in the app, without AI. Regrets count what was paid, or the item's price when its transaction is gone. A mood is named only with 3 answers and 2 regrets.

## Wishlist chat

- "Talk it through" on an undecided item opens a chat with Gemini, through its own Edge Function `wishlist-chat`. It is separate so that `financial-helper` still accepts only percentages.
- `WishChatItem` is all that is sent about the item. It leaves out the price, reason, mood and savings goal. The user types freely, so the chat has its own consent.
- `WishChatPresenter` keeps one chat per item, in memory only. A chat holds 10 messages of the user, up to 300 characters each. The function checks the same limits.
- Every message sends the whole chat, as one text. Sent as separate steps, Gemini also wants its own hidden thoughts back.
