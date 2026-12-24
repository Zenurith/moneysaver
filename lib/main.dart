import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'composition/create_presenters.dart';
import 'core/presentation/app_presenters.dart';
import 'core/view/app_theme.dart';
import 'core/view/presenter_builder.dart';
import 'views/auth_screen.dart';
import 'views/home_screen.dart';
import 'views/start_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(MoneySaverApp(presenters: await createPresenters()));
}

class MoneySaverApp extends StatefulWidget {
  final AppPresenters presenters;
  const MoneySaverApp({super.key, required this.presenters});

  @override
  State<MoneySaverApp> createState() => _MoneySaverAppState();
}

class _MoneySaverAppState extends State<MoneySaverApp> {
  final _navigator = GlobalKey<NavigatorState>();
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
        _navigator.currentState?.popUntil((route) => route.isFirst);
      }
    });
    _lifecycle = AppLifecycleListener(onResume: widget.presenters.resume);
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
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: _navigator,
    title: appName,
    debugShowCheckedModeBanner: false,
    theme: buildAppTheme(),
    // Light status bar icons, also on screens without an app bar.
    builder: (context, child) =>
        AnnotatedRegion(value: SystemUiOverlayStyle.light, child: child!),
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
  );
}
