import 'package:flutter/material.dart';

import '../core/api_client.dart';
import '../core/config.dart';
import '../core/session.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.session});

  final Session session;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _email = TextEditingController(text: widget.session.lastEmail ?? '');
  final TextEditingController _password = TextEditingController();
  late final TextEditingController _server = TextEditingController(text: widget.session.baseUrl);

  bool _busy = false;
  bool _hidePassword = true;
  bool _showServer = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _server.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await widget.session.signIn(
        server: _server.text,
        email: _email.text.trim(),
        password: _password.text,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        if (e.isConnectionProblem) _showServer = true;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Puts the test account from AppConfig into the fields.
  void _fillTestLogin() {
    setState(() {
      _email.text = AppConfig.testEmail;
      _password.text = AppConfig.testPassword;
      _error = null;
    });
    if (AppConfig.testPassword.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Email filled. Add the password as testPassword in lib/core/config.dart.')),
      );
    }
  }

  /// Puts the Station Master account from AppConfig into the fields.
  void _fillStationMaster() {
    setState(() {
      _email.text = AppConfig.stationMasterEmail;
      _password.text = AppConfig.stationMasterPassword;
      _error = null;
    });
  }

  String? _validateServer(String? value) {
    final text = Session.normaliseServer(value ?? '');
    final uri = Uri.tryParse(text);
    if (uri == null || uri.host.isEmpty || !(uri.scheme == 'http' || uri.scheme == 'https')) {
      return 'Enter the portal address, e.g. http://192.168.18.79:8002';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      body: SingleChildScrollView(
        child: Column(
          children: [
            RedBand(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const BrandLogo(width: 160),
                  const SizedBox(height: 24),
                  Text(
                    AppConfig.appName,
                    style: theme.textTheme.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Sign in with your FMS portal account',
                    style: theme.textTheme.bodyMedium?.copyWith(color: Brand.onRedMuted),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Form(
                key: _formKey,
                child: AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.username, AutofillHints.email],
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Email',
                          prefixIcon: Icon(Icons.email_outlined),
                          border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
                        ),
                        validator: (value) {
                          final text = (value ?? '').trim();
                          if (text.isEmpty) return 'Enter your email';
                          if (!text.contains('@')) return 'Enter a valid email';
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _password,
                        obscureText: _hidePassword,
                        autofillHints: const [AutofillHints.password],
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _busy ? null : _submit(),
                        decoration: InputDecoration(
                          labelText: 'Password',
                          prefixIcon: const Icon(Icons.lock_outline),
                          border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
                          suffixIcon: IconButton(
                            tooltip: _hidePassword ? 'Show password' : 'Hide password',
                            icon: Icon(_hidePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                            onPressed: () => setState(() => _hidePassword = !_hidePassword),
                          ),
                        ),
                        validator: (value) => (value ?? '').isEmpty ? 'Enter your password' : null,
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () => setState(() => _showServer = !_showServer),
                          icon: Icon(_showServer ? Icons.expand_less : Icons.expand_more),
                          label: const Text('Server'),
                        ),
                      ),
                      if (_showServer) ...[
                        TextFormField(
                          controller: _server,
                          keyboardType: TextInputType.url,
                          autocorrect: false,
                          decoration: const InputDecoration(
                            labelText: 'Portal address (your PC)',
                            helperText: 'Same Wi-Fi as the PC: http://<PC address>:8002 (shown in the Wi-Fi window on the PC)',
                            helperMaxLines: 2,
                            prefixIcon: Icon(Icons.dns_outlined),
                            border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
                          ),
                          validator: _validateServer,
                        ),
                        const SizedBox(height: 8),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: scheme.errorContainer,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(_error!, style: TextStyle(color: scheme.onErrorContainer)),
                        ),
                      ],
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: _busy ? null : _submit,
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                        child: _busy
                            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                            : const Text('Sign in'),
                      ),
                      if (AppConfig.showTestLoginButtons) ...[
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : _fillTestLogin,
                          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                          icon: const Icon(Icons.key_outlined),
                          label: const Text('Fill test login'),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : _fillStationMaster,
                          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                          icon: const Icon(Icons.badge_outlined),
                          label: const Text('Fill station master'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
