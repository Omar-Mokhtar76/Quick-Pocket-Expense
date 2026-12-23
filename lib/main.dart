import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_options.dart';
import 'core/ui.dart';
import 'features/auth.dart';
import 'features/home.dart';
import 'features/device.dart';
import 'data/store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Startup());
}

class Startup extends StatefulWidget {
  const Startup({super.key});
  @override
  State<Startup> createState() => _StartupState();
}

class _StartupState extends State<Startup> {
  late Future<FirebaseAuth> ready = initialize();
  Future<FirebaseAuth> initialize() async {
    prefs = await SharedPreferences.getInstance();
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    final auth = FirebaseAuth.instance;
    if (!(prefs.getBool('remember') ?? true)) {
      await auth.signOut();
    }
    return auth;
  }

  void retry() => setState(() {
    ready = initialize();
  });

  Widget status(bool error) {
    final arabic =
        WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'ar';
    return MaterialApp(
      builder: themedBars,
      debugShowCheckedModeBanner: false,
      theme: theme(false),
      home: Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.account_balance_wallet_rounded,
                color: purple,
                size: 68,
              ),
              const SizedBox(height: 16),
              title('Quick Pocket Expense'),
              const SizedBox(height: 20),
              if (error) ...[
                Text(
                  arabic
                      ? 'تعذر بدء التطبيق. تحقق من الاتصال.'
                      : 'Unable to start. Check your connection.',
                ),
                FilledButton(
                  onPressed: retry,
                  child: Text(arabic ? 'إعادة المحاولة' : 'Retry'),
                ),
              ] else
                const CircularProgressIndicator(),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<FirebaseAuth>(
    future: ready,
    builder: (_, startup) {
      if (startup.connectionState != ConnectionState.done || !startup.hasData) {
        return status(startup.hasError);
      }
      return StreamBuilder<User?>(
        stream: startup.requireData.userChanges(),
        builder: (_, session) {
          if (session.hasError ||
              session.connectionState == ConnectionState.waiting) {
            return status(session.hasError);
          }
          final user = session.data;
          if (user == null || !user.emailVerified) {
            alertCall('clear');
            return Pocket(Access(user), key: ValueKey(('access', user?.uid)));
          }
          // A change of identity disposes the whole navigator, including dialogs.
          return Pocket(
            Home(Store(user.uid, user.email ?? '', user.displayName ?? '')),
            key: ValueKey(user.uid),
          );
        },
      );
    },
  );
}

class Pocket extends StatelessWidget {
  final Widget home;
  const Pocket(this.home, {super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: appearance,
    builder: (_, _, _) => MaterialApp(
      builder: themedBars,
      debugShowCheckedModeBanner: false,
      title: 'Quick Pocket Expense',
      theme: theme(false),
      darkTheme: theme(true),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      locale: Locale(ar ? 'ar' : 'en'),
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    ),
  );
}
