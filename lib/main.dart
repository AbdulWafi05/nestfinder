import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart' show Stripe;
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import 'auth_pages.dart';
import 'auth_service.dart';
import 'config.dart';
import 'home_pages.dart';
import 'notification_service.dart' show appMessenger, appNavKey;
import 'settings.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, publishableKey: supabaseKey);
  await settings.load(); // saved theme + language
  // Stripe publishable key (safe to ship; the secret key stays on the server).
  // Not on web: the phone SDK crashes there (web uses Stripe's hosted pages).
  if (!kIsWeb && stripePublishableKey.startsWith('pk_')) {
    Stripe.publishableKey = stripePublishableKey;
  }
  runApp(const NestFinderApp());
}

class NestFinderApp extends StatelessWidget {
  const NestFinderApp({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: settings,
    builder:
        (_, __) => MaterialApp(
          title: 'NestFinder',
          navigatorKey: appNavKey,
          scaffoldMessengerKey: appMessenger,
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: settings.mode,
          builder:
              (context, child) => AppScope(
                notifier: settings,
                child: child ?? const SizedBox.shrink(),
              ),
          home: const StartGate(),
        ),
  );
}

/// Keeps users signed in: if a saved session exists, open their role home directly.
class StartGate extends StatefulWidget {
  const StartGate({super.key});
  @override
  State<StartGate> createState() => _StartGateState();
}

class _StartGateState extends State<StartGate> {
  late final Future<AppUser?> _user = auth.currentUser().catchError(
    (_) => null,
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<AppUser?>(
    future: _user,
    builder: (_, s) {
      if (s.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final u = s.data;
      return u == null ? const LoginPage() : RoleHome(u);
    },
  );
}
