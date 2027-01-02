# Money Saver

Flutter app for tracking spending, budgets and savings. Dart package name: `pratical`.

## Where to look

- `docs/ARCHITECTURE.md`: layers, conventions and how to add a feature. Read it before writing code in `lib/`.
- `docs/features/`: rules and reasons for each feature. Read the file of every feature you change, and update it when a rule changes.
- `DESIGN.md`: how the app looks. Read it before building or changing a screen.
- `PRODUCT.md`: what the app is for, its limits and its terms. Read it before proposing features or writing text for the interface.
- `docs/ROADMAP.md`: what is left, finished and undecided. Update it when a step is finished.
- `supabase/README.md`: migrations, the access check and Edge Functions, and which have been run or deployed. Read it before changing `supabase/`, and update it with each new file.
- `docs/DEVICE_TESTS.md`: read it before running anything in `integration_test/`, because those tests erase the app's data on the device.
- `learning/`: a Docker and Kubernetes course, apart from the app.

## Commands

```
flutter pub get
flutter analyze lib test
flutter test
flutter test test/path/to/file_test.dart
flutter run
```

## Rules

- **Layers (MVP).** Views call presenters, presenters call repository interfaces, and `data/` implements those interfaces. Views never import `data/`. Presenters and models never import Flutter UI.
- **Money** is an `int` in minor units (sen/cents), never a `double`. Parse with `minorUnits()` and display with `money()`.
- **Material import** is `package:material_ui/material_ui.dart`. `package:flutter/material.dart` is deprecated in our Flutter version.
- **State** is immutable and changes only through `emit()`. No state management package.
- **Account changes** must clear per-user state, and results from requests started under the previous account must be discarded.
- **Secrets**: tokens go in secure storage only. Never log tokens, passwords or financial data. The app may contain only the Supabase publishable key, never a secret or `service_role` key.
- **Database**: every table has Row Level Security. Change the schema by adding a new file in `supabase/migrations/`, never by editing one that has been run, and extend `supabase/tests/access_check.sql` for new tables.
- Add a package only when the current step needs it, using `flutter pub add`.
- Build one feature at a time, and leave out hooks for features we have not built.

## Done means

`flutter analyze lib test` is clean, `flutter test` passes, and new presenter logic has tests.
