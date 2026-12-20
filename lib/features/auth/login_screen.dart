import 'package:flutter/material.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Pure UI: all behaviour is injected, so it can be widget-tested without Supabase.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.onSignIn, required this.onReset});
  final Future<String?> Function(String email, String password) onSignIn;
  final Future<String?> Function(String email) onReset;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _hide = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.onSignIn(_email.text, _password.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  Future<void> _reset() async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      setState(
        () =>
            _error = 'اكتب بريدك الإلكتروني أولًا ثم اضغط «نسيت كلمة المرور».',
      );
      return;
    }
    final error = await widget.onReset(email);
    if (!mounted) return;
    snack(
      context,
      error ?? 'أُرسل رابط استعادة كلمة المرور إن كان الحساب موجودًا.',
      error: error != null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Gap.l),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(28),
                      child: Image.asset(
                        'assets/brand/app_icon_1024.png',
                        height: 112,
                        width: 112,
                        errorBuilder: (_, __, ___) =>
                            const SizedBox(height: 112),
                      ),
                    ),
                    const SizedBox(height: Gap.m),
                    Text(
                      Config.appNameAr,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: Gap.xs),
                    Text(
                      Config.taglineAr,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: Gap.l),
                    TextFormField(
                      key: const Key('email'),
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      textDirection: TextDirection.ltr,
                      decoration: fieldDecoration(context, 'البريد الإلكتروني'),
                      validator: (v) => (v == null || !v.contains('@'))
                          ? 'أدخل بريدًا إلكترونيًا صحيحًا'
                          : null,
                    ),
                    const SizedBox(height: Gap.m),
                    TextFormField(
                      key: const Key('password'),
                      controller: _password,
                      obscureText: _hide,
                      autofillHints: const [AutofillHints.password],
                      textDirection: TextDirection.ltr,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: fieldDecoration(
                        context,
                        'كلمة المرور',
                        suffix: IconButton(
                          icon: Icon(
                            _hide ? Icons.visibility : Icons.visibility_off,
                          ),
                          onPressed: () => setState(() => _hide = !_hide),
                        ),
                      ),
                      validator: (v) =>
                          (v == null || v.isEmpty) ? 'أدخل كلمة المرور' : null,
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: Gap.m),
                      Text(
                        _error!,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ],
                    const SizedBox(height: Gap.l),
                    SubmitButton(
                      label: 'تسجيل الدخول',
                      busy: _busy,
                      onPressed: _submit,
                    ),
                    TextButton(
                      onPressed: _busy ? null : _reset,
                      child: const Text('نسيت كلمة المرور؟'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
