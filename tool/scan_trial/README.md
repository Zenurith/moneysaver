# Scan trial

A throwaway app that tests whether payment screenshots and photos of receipts can be read well enough. The pass mark is in `docs/ROADMAP.md`. It has its own app id, so it does not touch Money Saver. It keeps only the score, never pictures, amounts or dates.

```
flutter test
flutter test --no-uninstall integration_test   # on a connected phone, with made-up pictures. Without --no-uninstall it erases the score
flutter run
```

Delete this folder after the trial. If it passes, move the reading rules into `lib/` first.
