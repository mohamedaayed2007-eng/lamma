import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core.dart';
import '../theme.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool signup = false, busy = false, hide = true;
  String? error;
  final user = TextEditingController();
  final name = TextEditingController();
  final pass = TextEditingController();

  String _ar(String m) {
    final s = m.toLowerCase();
    if (s.contains('already') || s.contains('database error')) {
      return 'اسم المستخدم ده متاخد، جرب اسم تاني';
    }
    if (s.contains('invalid login')) return 'اسم المستخدم أو الباسورد غلط';
    return m;
  }

  Future<void> submit() async {
    final u = user.text.trim().toLowerCase();
    if (!RegExp(r'^[a-z0-9_]{3,20}$').hasMatch(u)) {
      setState(() => error = 'اسم المستخدم من 3 ل 20 حرف إنجليزي صغير أو أرقام أو _');
      return;
    }
    if (signup && name.text.trim().isEmpty) {
      setState(() => error = 'اكتب اسمك اللي هيظهر للناس');
      return;
    }
    if (pass.text.length < 6) {
      setState(() => error = 'الباسورد لازم 6 حروف على الأقل');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final email = '$u@lamma.app';
      if (signup) {
        await sb.auth.signUp(
          email: email,
          password: pass.text,
          data: {'username': u, 'display_name': name.text.trim()},
        );
      } else {
        await sb.auth.signInWithPassword(email: email, password: pass.text);
      }
    } on AuthException catch (e) {
      setState(() => error = _ar(e.message));
    } catch (_) {
      setState(() => error = 'في مشكلة في الاتصال، جرب تاني');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    gradient: kGradient,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                          color: kViolet.withAlpha(90),
                          blurRadius: 30,
                          offset: const Offset(0, 14))
                    ],
                  ),
                  child: const Icon(Icons.forum_rounded, color: Colors.white, size: 46),
                ),
                const SizedBox(height: 18),
                Text('لمّة',
                    style: Theme.of(context)
                        .textTheme
                        .displaySmall
                        ?.copyWith(fontWeight: FontWeight.w900)),
                const SizedBox(height: 4),
                Text('الكلام معانا أحلى',
                    style: TextStyle(color: cs.onSurface.withAlpha(150))),
                const SizedBox(height: 32),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: signup
                      ? Padding(
                          key: const ValueKey('n'),
                          padding: const EdgeInsets.only(bottom: 14),
                          child: _field(name, 'اسمك', Icons.person_rounded),
                        )
                      : const SizedBox(key: ValueKey('e')),
                ),
                _field(user, 'اسم المستخدم (إنجليزي)', Icons.alternate_email_rounded,
                    ltr: true),
                const SizedBox(height: 14),
                _field(pass, 'الباسورد', Icons.lock_rounded, ltr: true, obscure: hide,
                    suffix: IconButton(
                      icon: Icon(hide
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded),
                      onPressed: () => setState(() => hide = !hide),
                    )),
                if (error != null) ...[
                  const SizedBox(height: 12),
                  Text(error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: cs.error, fontWeight: FontWeight.w600)),
                ],
                const SizedBox(height: 22),
                GradButton(
                    label: signup ? 'إنشاء حساب' : 'دخول', busy: busy, onTap: submit),
                const SizedBox(height: 14),
                TextButton(
                  onPressed: () => setState(() {
                    signup = !signup;
                    error = null;
                  }),
                  child: Text(signup
                      ? 'عندك حساب؟ سجل دخول'
                      : 'معندكش حساب؟ اعمل واحد جديد'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(TextEditingController c, String hint, IconData icon,
      {bool ltr = false, bool obscure = false, Widget? suffix}) {
    final cs = Theme.of(context).colorScheme;
    return TextField(
      controller: c,
      obscureText: obscure,
      textDirection: ltr ? TextDirection.ltr : null,
      textAlign: ltr ? TextAlign.left : TextAlign.start,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon),
        suffixIcon: suffix,
        filled: true,
        fillColor: cs.surfaceContainerHighest.withAlpha(110),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      ),
    );
  }
}
