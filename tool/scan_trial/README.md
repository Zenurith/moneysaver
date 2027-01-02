# Scan trial

A throwaway app that tested whether payment screenshots and photos of receipts can be read well enough. The trial ended on 29 December 2026, and scanning is now in `lib/features/scan/`. It has its own app id, so it does not touch Money Saver. It keeps only the score, never pictures, amounts or dates.

```
flutter test
flutter test --no-uninstall integration_test   # on a connected phone, with made-up pictures. Without --no-uninstall it erases the score
flutter run
```

Delete this folder once scanning in Money Saver has been tried on the phone.
