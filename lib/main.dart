import 'package:flutter/material.dart';

import 'core/config.dart';
import 'core/session.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(FmsApp(session: Session()));
}

class FmsApp extends StatefulWidget {
  const FmsApp({super.key, required this.session});

  final Session session;

  @override
  State<FmsApp> createState() => _FmsAppState();
}

class _FmsAppState extends State<FmsApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final GlobalKey<ScaffoldMessengerState> _messengerKey = GlobalKey<ScaffoldMessengerState>();
  late final Future<void> _restoring = widget.session.restore();
  bool _wasSignedIn = false;

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_onSessionChanged);
  }

  @override
  void dispose() {
    widget.session.removeListener(_onSessionChanged);
    super.dispose();
  }

  /// When the session ends (signed out, or the portal turned the token away)
  /// close every open page so the sign-in screen shows.
  void _onSessionChanged() {
    final signedIn = widget.session.isSignedIn;
    if (_wasSignedIn && !signedIn) {
      _navigatorKey.currentState?.popUntil((route) => route.isFirst);
      final message = widget.session.endedMessage;
      if (message != null) {
        _messengerKey.currentState?.showSnackBar(SnackBar(content: Text(message)));
        widget.session.endedMessage = null;
      }
    }
    _wasSignedIn = signedIn;
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigatorKey,
      scaffoldMessengerKey: _messengerKey,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFC62828)),
      ),
      home: FutureBuilder<void>(
        future: _restoring,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const _Splash();
          }
          return AnimatedBuilder(
            animation: widget.session,
            builder: (context, _) {
              _wasSignedIn = widget.session.isSignedIn;
              return widget.session.isSignedIn
                  ? HomeScreen(session: widget.session)
                  : LoginScreen(session: widget.session);
            },
          );
        },
      ),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.local_shipping_outlined, size: 64, color: scheme.primary),
            const SizedBox(height: 16),
            Text(AppConfig.appName, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 24),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
