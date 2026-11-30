import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_page_frame.dart';

class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key});
  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  bool _sending = false;
  bool _checking = false;

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _sendVerification() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _sending) return;
    setState(() => _sending = true);
    try {
      await user.sendEmailVerification();
      if (!mounted) return;
      _message('Verification email sent. Check your inbox.');
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      if (error.code == 'too-many-requests') {
        _message('Please wait before requesting another email.');
      } else {
        _message('Could not send verification email.');
      }
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  Future<void> _checkVerification() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || _checking) return;
    setState(() => _checking = true);
    try {
      await user.reload();
      final refreshedUser = FirebaseAuth.instance.currentUser;
      if (!mounted) return;
      if (refreshedUser?.emailVerified == true) {
        await refreshedUser!.getIdToken(true);
        if (!mounted) return;
        await FirebaseAuth.instance.signOut();
        if (!mounted) return;
        _message('Email verified! Sign in to continue.');
      } else {
        _message('Email is not verified yet. Check your inbox.');
      }
    } on FirebaseAuthException {
      if (!mounted) return;
      _message('Unable to check verification. Try again.');
    } finally {
      if (mounted) {
        setState(() => _checking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) =>
      AuthPageFrame(child: _verificationCard());

  Widget _verificationCard() {
    final email = FirebaseAuth.instance.currentUser?.email ?? '';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(
          Icons.mark_email_unread_outlined,
          size: 50,
          color: Color(0xFF496F94),
        ),
        const SizedBox(height: 18),
        const Text(
          'Verify your email',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: AppColors.midnight,
          ),
        ),
        const SizedBox(height: 10),
        const Text(
          'We need to confirm that you have access to your email address.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            color: AppColors.textSecondary,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFE4ECF3),
            borderRadius: BorderRadius.circular(14),
          ),
          child: SelectableText(
            email,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: Color(0xFF345471),
            ),
          ),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _checking ? null : _checkVerification,
          child: _checking
              ? const SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
              : const Text("I've Verified My Email"),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: _sending ? null : _sendVerification,
          child: _sending
              ? const Text('Sending...')
              : const Text('Resend Verification Email'),
        ),
        const SizedBox(height: 14),
        TextButton(
          onPressed: () async {
            await FirebaseAuth.instance.signOut();
          },
          child: const Text('Sign Out'),
        ),
      ],
    );
  }
}
