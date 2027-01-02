# Transactions

## Other currencies

- The app never converts, so an amount in another currency is never taken as the account's own. `models/currency.dart` has the markers of each currency. `$` is both US and Singapore dollars, and `¥` is never the user's own. An amount without a marker is in the user's currency.
- In a typed line, a foreign amount leaves the amount empty and stays in the note. An own amount beside it is used, as in "hotel $12 RM50". When a marker could belong to either of two numbers, there is no amount. Of two markers before a number, the nearer one decides, as in "angpow CNY RM50". Only with a bare `$` both must be the user's own, so "USD $12" is foreign in Singapore dollars. Names like baht, dollars and euro count too. "baju cny 120" has no amount, because CNY can also be the currency.
- Only common currency codes count in a typed line, because any three letters can be a word, like "kfc 12". In a CSV file, any two or three letters beside an amount that are not the user's own make the row a problem, except CR and DR. They may be another currency or an unknown mark, so the message only says that it is not clearly an amount in the user's currency.

## Editing a payment

- The payment of a bill or debt cannot be changed to income, because it would still lower the debt. The database refuses it with MS010, and the user has to undo the payment instead. Income can become an expense, to correct older records.

## Typed transactions

- `readTransaction()` turns a line like "lunch 12.50 yesterday" into the parts of a transaction, with rules in the app and without AI. Nothing typed leaves the phone until the user saves the form.
- It takes out the account, then the date, then the amount, because account names and dates contain numbers too. What is left is the note. When several numbers could be the amount, it gives none. A currency between two numbers belongs to the second one, as in "kopi 3 rm 9.60", unless the spaces say otherwise, as in "12rm 3 kopi". When it could be either, as in "12 rm 3 kopi", there is no amount.
- The category comes from a category's name in the note, then from the notes of the latest 100 transactions in `RecentChoicesPresenter`, then from a short list of common words for the default categories.
- `TransactionEditor` fills in the form as the user types, and never changes a field they set by hand. A category chosen by hand also settles the type.

## Scanning

- The form of a new transaction can be filled in from a photo of a receipt, or from a picture of a receipt or a Touch 'n Go payment. `DevicePictureReader` reads the text on the phone with ML Kit and deletes the copy of the picture. Nothing is saved until the user saves the form.
- ML Kit sends Google usage data, such as the phone model, the app version and an installation ID, but not the picture or its text. Users must be told before anyone else uses the app.
- `readScan()` works without any UI. It straightens the lines, because paper curves and photos are crooked, and joins those beside each other into rows. A picture with at least three labels of a Touch 'n Go payment is read as one, and everything else as a receipt.
- It would rather leave something out than guess it. The total of a receipt needs a label, or must be confirmed by the card payment or the products. Only a total below the rounding counts when there is one. Otherwise the amounts are offered with none chosen. Amounts without sen are never filled in, because the point may have been lost.
- The note is the shop and the products with their quantities and prices, up to 500 characters. When they do not fit, it ends with how many more there are, like "+ 6 more". Reference, phone and account numbers are left out. A payment abroad uses the ringgit amount. Without a shop in Latin letters, its note has the foreign and the ringgit amount.
- Touch 'n Go pays in ringgit. In an account with another currency its amounts are shown but never filled in, and the user enters their own.
- Money received and reloads fill in nothing. A payment screen chooses the money account only when one name means Touch 'n Go.
- `TransactionEditor` uses what the typed line says first, and then what the picture says. Neither changes a field set by hand. An amount chosen from those of a scan is replaced by the next scan. `ScanPresenter.isRecorded()` looks for the same spending on that day, also among what waits to be sent, which is only a warning.
- `test/features/scan/curved_receipt.txt` has the positions of a real photo, with made-up words and numbers. Never add a real receipt.
- `integration_test/scan_test.dart` scans made-up pictures with the real ML Kit on a device. See [Tests on a device](../DEVICE_TESTS.md).

## CSV import

- The steps are start, columns and review, all in `CsvImportState` and on one screen. `ImportFile` holds a chosen file and how its columns are read, and `ImportReview` what will be imported. Both work without any UI, and nothing is saved until the user confirms.
- `ImportFile` guesses the columns from their names, below any lines about the account. It asks only what the file does not tell: the order of a date like 03/04/2026, and what amounts are when none has a minus, brackets, CR or DR. The app's own exports skip this step, unless a spreadsheet changed their dates.
- When some amounts have CR and none is negative, those with CR are income and the rest is spending.
- A row with an amount in another currency, or with an unknown mark, is a problem and is not imported, but its sign and CR still count for how the file is read. Zero in the unused column for money in or out may have any currency. A heading like "Amount (USD)" in another currency stops the import until the user chooses another column. A currency column makes each row in another currency a problem, unless the heading of the amount names the user's own.
- A row is a duplicate when a transaction has the same day, type, amount and note. Each transaction makes only one row a duplicate, and the user can still import it.
- `import_transactions()` saves the import, its new categories and all rows together or not at all. Repeating it with the same id replaces the first attempt. Each row has an `import_id`, and deleting the import deletes its transactions, which is how it is undone.
- `DeviceFileOpener` deletes the copy that Android puts in the app's cache, because it may be a bank file.

## CSV export

- `DeviceFileSharer` writes the file to the app's cache, where other apps cannot look by themselves. The receiving app may still read it after the share menu closes, so it is deleted before the next export and when the user signs out or deletes the account.

## Deleted transactions

- Deleting a transaction calls `delete_transaction()`, which moves it to `deleted_transactions` with its category and links. It counts nowhere from then on. Undoing a payment or an import deletes the rows directly, so those cannot be restored.
- `restore_transaction()` brings it back under the same id and links it again to its account, import, wishlist item, bill payment and debt, where they still exist. A deleted category is added again. A debt payment keeps its original time, so a balance entered since then is not lowered twice.
- Nothing runs on a schedule. `recently_deleted_transactions()` erases what is older than 30 days, and the app calls it when it opens, when it returns to the front, and for the list in Settings.
- Because of the Undo button, this is the only delete that does not ask first.
