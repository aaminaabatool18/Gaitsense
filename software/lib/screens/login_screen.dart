import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import 'package:google_fonts/google_fonts.dart';

import 'signup_screen.dart';
import 'forgot_password_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  final AuthService _authService = AuthService();

  bool _isLoading = false;
  bool _hidePassword = true;

  Future<void> _login() async {
    if (!_formKey.currentState!.validate() || _isLoading) {
      return;
    }

    setState(() => _isLoading = true);

    try {
      await _authService.login(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Signed in successfully.')));

      // Role-based routing will be connected later.
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;

      String message;

      switch (error.code) {
        case 'invalid-email':
          message = 'Please enter a valid email address.';
          break;
        case 'invalid-credential':
        case 'wrong-password':
        case 'user-not-found':
          message = 'Incorrect email or password.';
          break;
        case 'too-many-requests':
          message = 'Too many attempts. Try again later.';
          break;
        case 'network-request-failed':
          message = 'Check your internet connection.';
          break;
        case 'user-disabled':
          message = 'This account has been disabled.';
          break;
        default:
          message = 'Unable to sign in. Please try again.';
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Something went wrong. Please try again.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const blue = Color(0xFF496F94);
    final base = Theme.of(context);
    final outline = OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFFD9DEE3)));
    return Theme(
      data: base.copyWith(
        textTheme: GoogleFonts.plusJakartaSansTextTheme(base.textTheme),
        colorScheme: base.colorScheme.copyWith(primary: blue, secondary: blue),
        textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: blue)),
        inputDecorationTheme: base.inputDecorationTheme.copyWith(
          filled: true, fillColor: const Color(0xFFFFFDFA),
          prefixIconColor: blue, suffixIconColor: blue,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          border: outline, enabledBorder: outline,
          focusedBorder: outline.copyWith(borderSide: const BorderSide(color: blue, width: 1.5)),
        ),
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F1EB),
        resizeToAvoidBottomInset: true,
        body: Stack(fit: StackFit.expand, children: [
          const IgnorePointer(child: CustomPaint(painter: _LoginBackgroundPainter())),
          SafeArea(child: LayoutBuilder(builder: (context, constraints) {
            final compact = constraints.maxHeight < 700;
            final padding = constraints.maxWidth < 360 ? 20.0 : 28.0;
            return SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: padding, vertical: compact ? 18 : 36),
                  child: Center(child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const Icon(Icons.monitor_heart_outlined, color: blue, size: 32),
                        const SizedBox(width: 10),
                        Text('GaitSense', style: TextStyle(fontSize: compact ? 26 : 30, fontWeight: FontWeight.w600, color: AppColors.midnight, letterSpacing: -0.8)),
                      ]),
                      SizedBox(height: compact ? 28 : 48),
                      _buildLoginForm(compact: compact),
                    ]),
                  )),
                ),
              ),
            );
          })),
        ]),
      ),
    );
  }

  Widget _buildLoginForm({bool compact = false}) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Welcome Back', textAlign: TextAlign.center,
            style: TextStyle(fontSize: compact ? 28 : 34, fontWeight: FontWeight.w700, color: AppColors.midnight, letterSpacing: -0.8)),
          const SizedBox(height: 8),
          const Text('Sign in to your GaitSense account', textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: AppColors.textSecondary)),
          SizedBox(height: compact ? 24 : 36),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.next,
            enabled: !_isLoading,
            decoration: const InputDecoration(
              labelText: 'Email Address',
              prefixIcon: Icon(Icons.mail_outline_rounded),
            ),
            validator: (value) {
              final email = value?.trim() ?? '';

              if (email.isEmpty) {
                return 'Email address is required.';
              }

              if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
                return 'Enter a valid email address.';
              }

              return null;
            },
          ),

          SizedBox(height: compact ? 12 : 18),

          TextFormField(
            controller: _passwordController,
            obscureText: _hidePassword,
            autofillHints: const [AutofillHints.password],
            textInputAction: TextInputAction.done,
            enabled: !_isLoading,
            onFieldSubmitted: (_) {
              if (!_isLoading) _login();
            },
            decoration: InputDecoration(
              labelText: 'Password',
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              suffixIcon: IconButton(
                tooltip: _hidePassword ? 'Show password' : 'Hide password',
                onPressed: () {
                  setState(() {
                    _hidePassword = !_hidePassword;
                  });
                },
                icon: Icon(
                  _hidePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
            validator: (value) {
              if (value == null || value.isEmpty) {
                return 'Password is required.';
              }

              return null;
            },
          ),

          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _isLoading
                  ? null
                  : () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => const ForgotPasswordScreen(),
                        ),
                      );
                    },
              child: const Text('Forgot password?'),
            ),
          ),

          SizedBox(height: compact ? 6 : 12),

          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(colors: _isLoading ? const [Color(0xFF8295A5), Color(0xFF8295A5)] : const [Color(0xFF496F94), Color(0xFF23445F)]),
            ),
            child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.transparent,
              disabledBackgroundColor: Colors.transparent,
              foregroundColor: Colors.white,
              disabledForegroundColor: Colors.white,
              minimumSize: const Size(88, 54),
            ),
            onPressed: _isLoading ? null : _login,
            child: _isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Log In'),
                      SizedBox(width: 10),
                      Icon(Icons.arrow_forward_rounded, size: 18),
                    ],
                  ),
          ),

          ),
          SizedBox(height: compact ? 20 : 28),
          const Row(children: [
            Expanded(child: Divider(color: AppColors.border)),
            Padding(padding: EdgeInsets.symmetric(horizontal: 10), child: Text("Don't have an account?", style: TextStyle(color: AppColors.textSecondary, fontSize: 13))),
            Expanded(child: Divider(color: AppColors.border)),
          ]),
          const SizedBox(height: 14),
          OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFF345471), minimumSize: const Size(88, 50), side: const BorderSide(color: Color(0xFF496F94)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
            onPressed: _isLoading ? null : () {
              Navigator.of(context).push(MaterialPageRoute(builder: (context) => const SignupScreen()));
            },
            child: const Text('Create Account'),
          ),
        ],
      ),
    );
  }
}

class _LoginBackgroundPainter extends CustomPainter {
  const _LoginBackgroundPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFFCF8), Color(0xFFF5F1EB), Color(0xFFE4ECF3)]).createShader(rect));
    for (var i = 0; i < 3; i++) {
      final d = i * 19.0;
      final bottom = Path()..moveTo(0, h - 90 - d)..cubicTo(w * .30, h - 70 - d, w * .42, h + 30 - d, w * .65, h - 45 - d)..quadraticBezierTo(w * .85, h - 125 - d, w, h - 105 - d)..lineTo(w, h)..lineTo(0, h)..close();
      canvas.drawPath(bottom, Paint()..color = const Color(0xFF496F94).withValues(alpha: .065));
      final top = Path()..moveTo(w * .48 - d, 0)..quadraticBezierTo(w * .73, 95 + d, w, 105 + d)..lineTo(w, 0)..close();
      canvas.drawPath(top, Paint()..color = const Color(0xFF496F94).withValues(alpha: .045));
    }
    final line = Paint()..color = const Color(0xFF496F94).withValues(alpha: .10)..style = PaintingStyle.stroke..strokeWidth = .7;
    for (var i = 0; i < 9; i++) {
      final d = i * 4.0;
      canvas.drawPath(Path()..moveTo(0, h - 75 - d)..cubicTo(w * .32, h - 40 - d, w * .48, h + 15 - d, w, h - 110 - d), line);
    }
  }
  @override
  bool shouldRepaint(covariant _LoginBackgroundPainter oldDelegate) => false;
}
