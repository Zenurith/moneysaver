# Reminders and budget alerts

## Reminders

- `DeviceReminderRepository` schedules notifications on the phone, on Android and iPhone only. There is no server. `flutter_local_notifications` needs `compileSdk` 37 and desugaring on Android.
- `ReminderPresenter` follows the bills and the wishlist, under one switch and time. It waits for both to load, but a wishlist that fails to load does not hold back the bills. A wishlist item gets one reminder on the day its wait is over, and one 14 days after it is bought unless it has an answer. Any change schedules the current ones in place of the earlier ones, and signing out clears them.
- Android may deliver up to an hour late, so a reminder can still be waiting after its time. The phone is asked what is waiting, and one from today that is still wanted is left alone. Cancelling it would lose it, because its time has passed.
- Reminders that are still right are left alone, because Android's list of them is written again with every change. Once a day, and in another time zone, everything is scheduled again. This restores alarms that Android dropped when the app was forced to stop.
- Overdue bills share one reminder a day, scheduled 30 days ahead and renewed whenever the app opens. At most 60 reminders wait at a time, because of an iPhone limit.
- The weekly cash review has its own switch and day, shares the time, and needs no bills. When reminders for bills are on too, it waits for them to load, because both are scheduled together. It is scheduled 8 weeks ahead and renewed whenever the app opens.
- They leave out amounts, because they can appear on the lock screen.
- The settings are kept on the device in secure storage. When they cannot be read, reminders stay as they are, and the app tries again when it returns to the front. Signing out clears the reminders even then.

## Budget alerts

- `BudgetAlertPresenter` checks the current month's budgets after every change to spending or budgets, and when the app opens or returns to the front. Nothing is checked while the app is closed.
- Each budget alerts once at its warning level and once over its limit. The last known levels are kept on the device for one account, so a restart does not repeat them. Falling back below a level hides the alert, and crossing it again shows a new one.
- They have their own switch in Reminders and their own Android channel. `DeviceReminderRepository` shows them too, with ids from 1000, so rescheduling reminders leaves them alone. They leave out amounts.
