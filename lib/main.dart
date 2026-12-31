import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'composition/create_presenters.dart';
import 'core/presentation/app_presenters.dart';
import 'core/view/app_theme.dart';
import 'core/view/presenter_builder.dart';
import 'features/appearance/model/appearance_repository.dart';
import 'views/auth_screen.dart';
import 'views/home_screen.dart';
import 'views/start_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final presenters = await createPresenters();
  // Before the first frame, so the app never flashes in the wrong colours.
  await presenters.appearance.load();
  runApp(MoneySaverApp(presenters: presenters));
}

class MoneySaverApp extends StatefulWidget {
  final AppPresenters presenters;
  const MoneySaverApp({super.key, required this.presenters});

  @override
  State<MoneySaverApp> createState() => _MoneySaverAppState();
}

class _MoneySaverAppState extends State<MoneySaverApp> {
  final _navigator = GlobalKey<NavigatorState>();
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  late final StreamSubscription<Object?> _authStates;
  late final AppLifecycleListener _lifecycle;
  bool _signedIn = false;

  @override
  void initState() {
    super.initState();
    // Screens opened on top of home must not outlive the session.
    _authStates = widget.presenters.auth.states.listen((state) {
      final ended = _signedIn && state.account == null;
      _signedIn = state.account != null;
      if (ended) {
        // Such as the offer to bring back a deleted transaction.
        _messenger.currentState?.clearSnackBars();
        _navigator.currentState?.popUntil((route) => route.isFirst);
      }
    });
    _lifecycle = AppLifecycleListener(
      onResume: widget.presenters.resume,
      onHide: widget.presenters.pause,
    );
    widget.presenters.initialize();
  }

  @override
  void dispose() {
    _authStates.cancel();
    _lifecycle.dispose();
    widget.presenters.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PresenterBuilder(
    presenter: widget.presenters.appearance,
    builder: (context, state) => MaterialApp(
      navigatorKey: _navigator,
      scaffoldMessengerKey: _messenger,
      title: appName,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: switch (state.appearance) {
        Appearance.system => ThemeMode.system,
        Appearance.light => ThemeMode.light,
        Appearance.dark => ThemeMode.dark,
      },
      // Keeps the clock and battery readable on screens without an app bar.
      builder: (context, child) => AnnotatedRegion(
        value: Theme.of(context).brightness == Brightness.light
            ? SystemUiOverlayStyle.dark
            : SystemUiOverlayStyle.light,
        child: child!,
      ),
      home: PresenterBuilder(
        presenter: widget.presenters.auth,
        builder: (context, state) {
          final auth = widget.presenters.auth;
          if (state.starting) return StartScreen(presenter: auth);
          final account = state.account;
          return account == null
              ? AuthScreen(presenter: auth)
              // Keyed so nothing on screen carries over between accounts.
              : HomeScreen(
                  key: ValueKey(account.id),
                  presenters: widget.presenters,
                );
        },
      ),
    ),
  );
}
