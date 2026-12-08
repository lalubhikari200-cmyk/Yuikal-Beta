import 'package:material_ui/material_ui.dart';

import '../auth/auth_service.dart';
import '../theme.dart';
import '../widgets/auth_field.dart';

/// Email/password login and sign-up screen.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.auth});

  final AuthService? auth;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _isSignUp = false;
  bool _busy = false;
  String? _error;
  String? _info;

  AuthService get _auth => widget.auth ?? authService;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _switchMode(bool signUp) {
    if (_busy || _isSignUp == signUp) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _isSignUp = signUp;
      _error = null;
      _info = null;
      _confirmController.clear();
    });
  }

  String? _validate() {
    final emailError = AuthService.validateEmail(_emailController.text);
    if (emailError != null) return emailError;

    final passwordError = AuthService.validatePassword(
      _passwordController.text,
      isSignUp: _isSignUp,
    );
    if (passwordError != null) return passwordError;

    if (_isSignUp) {
      final confirmError = AuthService.validateConfirmPassword(
        _passwordController.text,
        _confirmController.text,
      );
      if (confirmError != null) return confirmError;
    }
    return null;
  }

  Future<void> _submit() async {
    if (_busy) return;
    FocusManager.instance.primaryFocus?.unfocus();

    final validationError = _validate();
    if (validationError != null) {
      setState(() {
        _error = validationError;
        _info = null;
      });
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });

    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (_isSignUp) {
      final result = await _auth.signUp(email: email, password: password);
      if (!mounted) return;

      if (!result.isSuccess) {
        setState(() {
          _busy = false;
          _error = result.error;
        });
        return;
      }

      if (result.needsEmailConfirmation) {
        setState(() {
          _busy = false;
          _isSignUp = false;
          _passwordController.clear();
          _confirmController.clear();
          _info = 'Account created! Please check $email for a confirmation '
              'link before signing in.';
        });
      } else {
        setState(() => _busy = false);
      }
    } else {
      final error = await _auth.signIn(email: email, password: password);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _BrandHeader(),
                  const SizedBox(height: 28),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: palette.card,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: palette.cardBorder),
                      boxShadow: palette.cardShadow,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _ModeToggle(
                          isSignUp: _isSignUp,
                          onChanged: _switchMode,
                        ),
                        const SizedBox(height: 20),
                        AuthField(
                          label: 'Email',
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          maxLength: 254,
                        ),
                        const SizedBox(height: 14),
                        AuthField(
                          label: 'Password',
                          controller: _passwordController,
                          isPassword: true,
                          textInputAction: _isSignUp
                              ? TextInputAction.next
                              : TextInputAction.done,
                          autofillHints: [
                            _isSignUp
                                ? AutofillHints.newPassword
                                : AutofillHints.password,
                          ],
                          onSubmitted: _isSignUp ? null : _submit,
                        ),
                        if (_isSignUp) ...[
                          const SizedBox(height: 14),
                          AuthField(
                            label: 'Confirm password',
                            controller: _confirmController,
                            isPassword: true,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [AutofillHints.newPassword],
                            onSubmitted: _submit,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Use at least 8 characters.',
                            style: TextStyle(
                              fontSize: 12,
                              color: palette.mutedText,
                            ),
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 16),
                          _MessageBanner(
                            message: _error!,
                            isError: true,
                          ),
                        ],
                        if (_info != null) ...[
                          const SizedBox(height: 16),
                          _MessageBanner(
                            message: _info!,
                            isError: false,
                          ),
                        ],
                        const SizedBox(height: 20),
                        SizedBox(
                          height: 50,
                          child: FilledButton(
                            onPressed: _busy ? null : _submit,
                            style: FilledButton.styleFrom(
                              backgroundColor: palette.purple,
                              disabledBackgroundColor:
                                  palette.purple.withValues(alpha: 0.5),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: _busy
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    _isSignUp ? 'Create Account' : 'Sign In',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      children: [
        Text.rich(
          TextSpan(
            text: 'YUI',
            children: [
              TextSpan(text: 'KAL', style: TextStyle(color: palette.violet)),
            ],
          ),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w800,
            letterSpacing: 6,
            color: palette.text,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Your Anime World, Connected.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: palette.mutedText),
        ),
      ],
    );
  }
}

class _ModeToggle extends StatelessWidget {
  const _ModeToggle({required this.isSignUp, required this.onChanged});

  final bool isSignUp;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ModeTab(
              label: 'Sign In',
              active: !isSignUp,
              onTap: () => onChanged(false),
            ),
          ),
          Expanded(
            child: _ModeTab(
              label: 'Create Account',
              active: isSignUp,
              onTap: () => onChanged(true),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: active ? palette.navPill : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: active ? palette.text : palette.mutedText,
          ),
        ),
      ),
    );
  }
}

class _MessageBanner extends StatelessWidget {
  const _MessageBanner({required this.message, required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bg = isError ? palette.errorSurface : palette.infoSurface;
    final border = isError ? palette.errorBorder : palette.infoBorder;
    final fg = isError ? palette.errorText : palette.infoText;
    final icon =
        isError ? Icons.error_outline_rounded : Icons.mark_email_read_outlined;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 13, color: fg, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}
