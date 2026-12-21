import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'application/app_controller.dart';
import 'core/config.dart';
import 'core/theme.dart';
import 'features/auth/initial_data_screen.dart';
import 'features/auth/login_screen.dart';
import 'features/home/home_shell.dart';

/// Gives every screen access to the controller without extra packages.
class AppScope extends InheritedNotifier<AppController> {
  const AppScope({
    super.key,
    required AppController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

class DukkanatiApp extends StatefulWidget {
  const DukkanatiApp({super.key, required this.controller});
  final AppController controller;

  @override
  State<DukkanatiApp> createState() => _DukkanatiAppState();
}

class _DukkanatiAppState extends State<DukkanatiApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.controller.signedIn) {
      widget.controller.sync();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      controller: widget.controller,
      child: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) => MaterialApp(
          title: Config.appNameAr,
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: buildTheme(
            Brightness.light,
            background: widget.controller.background,
          ),
          darkTheme: buildTheme(
            Brightness.dark,
            background: widget.controller.background,
          ),
          themeMode: widget.controller.themeMode,
          home: const _AuthGate(),
        ),
      ),
    );
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    if (!c.signedIn) {
      return LoginScreen(onSignIn: c.signIn, onReset: c.sendPasswordReset);
    }
    if (!c.hasTrustedSnapshot) {
      return InitialDataScreen(
        loading: c.loading,
        offline: c.offline,
        error: c.loadError,
        onRetry: c.sync,
      );
    }
    return const HomeShell();
  }
}
