import 'package:safishoe_app/core/widget/app_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../providers/auth_state.dart';
import 'auth_destination.dart';

import 'package:safishoe_app/core/widget/text_field_icon.dart';
import 'package:safishoe_app/core/constants/app_icons.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  static const _navy = Color(0xFF061A3D);

  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _handleLogin() {
    if (_formKey.currentState?.validate() ?? false) {
      ref
          .read(authProvider.notifier)
          .login(_emailController.text.trim(), _passwordController.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);

    ref.listen<AuthState>(authProvider, (_, next) {
      if (next.status == AuthStatus.error && next.errorMessage != null) {
        AppToast.error(next.errorMessage!);
      }

      if (next.status == AuthStatus.success && next.user != null) {
        final destination = destinationForUser(next.user!);

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => destination),
        );
      }
    });

    return Scaffold(
      backgroundColor: Colors.white,
      body: LayoutBuilder(
        builder: (context, c) {
          final wide = c.maxWidth >= 900;
          final formPane = SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(32),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 380),
                        child: _buildForm(authState, showLogo: !wide),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
                  child: Text(
                    'Trouble signing in? Contact your administrator.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Colors.grey.shade500,
                    ),
                  ),
                ),
              ],
            ),
          );
          if (!wide) return formPane;
          return Row(
            children: [
              Expanded(flex: 11, child: _sidePanel()),
              Expanded(flex: 9, child: formPane),
            ],
          );
        },
      ),
    );
  }

  Widget _logo(double height) {
    // Source image ka background halka grey hai; filter usay white karta hai.
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix(<double>[
        1.0494, 0, 0, 0, 0, //
        0, 1.0494, 0, 0, 0, //
        0, 0, 1.0494, 0, 0, //
        0, 0, 0, 1, 0,
      ]),
      child: Image.asset(
        'assets/images/safi.png',
        height: height,
        fit: BoxFit.contain,
      ),
    );
  }

  Widget _sidePanel() {
    return Container(
      color: _navy,
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _BrandPainter())),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 190,
                  height: 190,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.25),
                      width: 8,
                    ),
                  ),
                  child: _logo(130),
                ),
                const SizedBox(height: 30),
                const Text(
                  'Safi Shoes',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Stock  \u00b7  Sales  \u00b7  Branches  \u00b7  Accounts',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.6),
                    fontSize: 14,
                    letterSpacing: 1.1,
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 40,
            bottom: 28,
            child: Text(
              'Safi Shoes Management System',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.75),
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _decoration(String hint, {Widget? prefix, Widget? suffix}) {
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: color, width: width),
        );
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: Colors.grey.shade500),
      prefixIcon: prefix,
      suffixIcon: suffix,
      isDense: true,
      filled: true,
      fillColor: const Color(0xFFF7F8FA),
      suffixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 20),
      contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      enabledBorder: border(Colors.grey.shade300),
      focusedBorder: border(_navy, 1.4),
      errorBorder: border(Colors.red.shade400),
      focusedErrorBorder: border(Colors.red.shade400, 1.4),
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
    ),
  );

  Widget _buildForm(AuthState authState, {required bool showLogo}) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showLogo) ...[
            Center(child: _logo(100)),
            const SizedBox(height: 28),
          ],
          const Text(
            'Sign in',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            'Enter your account details to continue.',
            style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
          ),
          const SizedBox(height: 28),
          _label('Email'),
          TextFormField(
            cursorHeight: 14,
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            decoration: _decoration(
              'name@example.com',
              prefix: TextFieldIcon(
                AppIcons.emailOutlined,
                size: 20,
                color: Colors.grey.shade600,
              ),
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) return 'Email is required';
              if (!RegExp(
                r'^[\w\.\-]+@([\w\-]+\.)+[\w\-]{2,4}$',
              ).hasMatch(v.trim())) {
                return 'Enter a valid email';
              }
              return null;
            },
          ),
          const SizedBox(height: 18),
          _label('Password'),
          TextFormField(
            cursorHeight: 14,
            controller: _passwordController,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) {
              if (!authState.isLoading) _handleLogin();
            },
            decoration: _decoration(
              'Password',
              prefix: TextFieldIcon(
                AppIcons.lockOutline,
                size: 20,
                color: Colors.grey.shade600,
              ),
              suffix: IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 20),
                visualDensity: VisualDensity.compact,
                icon: TextFieldIcon(
                  _obscurePassword
                      ? AppIcons.visibilityOffOutlined
                      : AppIcons.visibilityOutlined,
                  size: 20,
                  color: Colors.grey.shade600,
                ),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
            validator: (v) {
              if (v == null || v.isEmpty) return 'Password is required';
              if (v.length < 6) return 'Password must be at least 6 characters';
              return null;
            },
          ),
          const SizedBox(height: 28),
          SizedBox(
            height: 46,
            child: ElevatedButton(
              onPressed: authState.isLoading ? null : _handleLogin,
              style: ElevatedButton.styleFrom(
                backgroundColor: _navy,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: authState.isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.2,
                      ),
                    )
                  : const Text(
                      'Sign in',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Brand-colour stripes in the corners of the side panel (red + black like the logo).
class _BrandPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final red = Paint()..color = const Color(0xFFE53935);
    final dark = Paint()..color = const Color(0xFF030E24);

    // Dark wedge, bottom right.
    canvas.drawPath(
      Path()
        ..moveTo(size.width, size.height * 0.62)
        ..lineTo(size.width, size.height)
        ..lineTo(size.width * 0.55, size.height)
        ..close(),
      dark,
    );
    // Red stripe along the bottom edge.
    canvas.drawPath(
      Path()
        ..moveTo(0, size.height - 10)
        ..lineTo(size.width * 0.62, size.height - 10)
        ..lineTo(size.width * 0.60, size.height)
        ..lineTo(0, size.height)
        ..close(),
      red,
    );
    // Short red bar, top left.
    canvas.drawRect(const Rect.fromLTWH(40, 40, 56, 5), red);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
