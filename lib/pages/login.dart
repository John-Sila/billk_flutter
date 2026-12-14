import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:billkmotolinkltd/theme/app_theme.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LoginPage extends StatefulWidget {
  final VoidCallback onLogin;
  const LoginPage({super.key, required this.onLogin});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  // Credentials for "Remember me" live in the platform keystore
  // (Android Keystore / iOS Keychain), never in plain SharedPreferences.
  static const FlutterSecureStorage _secure = FlutterSecureStorage();
  static const String _kEmail = 'saved_email';
  static const String _kPassword = 'saved_password';
  static const String _kRemember = 'remember_me';

  bool _isPasswordVisible = false;
  bool _rememberMe = false;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadSavedCredentials();
  }


  /// One-time migration: older builds kept the e-mail and password in plain
  /// SharedPreferences. Move them into secure storage, then wipe the old copy.
  Future<void> _migrateLegacyCredentials() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final legacyEmail = prefs.getString(_kEmail);
      final legacyPassword = prefs.getString(_kPassword);
      final legacyRemember = prefs.getBool(_kRemember);

      if (legacyEmail != null || legacyPassword != null || legacyRemember != null) {
        if (legacyRemember == true && legacyEmail != null) {
          await _secure.write(key: _kEmail, value: legacyEmail);
          if (legacyPassword != null) {
            await _secure.write(key: _kPassword, value: legacyPassword);
          }
          await _secure.write(key: _kRemember, value: 'true');
        }
        await prefs.remove(_kEmail);
        await prefs.remove(_kPassword);
        await prefs.remove(_kRemember);
      }
    } catch (e) {
      debugPrint('Legacy credential migration skipped: $e');
    }
  }

  // Load saved credentials on app start (from secure storage)
  Future<void> _loadSavedCredentials() async {
    try {
      await _migrateLegacyCredentials();

      final savedEmail = await _secure.read(key: _kEmail);
      final savedPassword = await _secure.read(key: _kPassword);
      final rememberMe = (await _secure.read(key: _kRemember)) == 'true';

      if (!mounted || !rememberMe) return;
      setState(() {
        if (savedEmail != null) _emailController.text = savedEmail;
        if (savedPassword != null) _passwordController.text = savedPassword;
        _rememberMe = savedEmail != null || savedPassword != null;
      });
    } catch (e) {
      // A keystore read can fail (e.g. after a restore); just start empty.
      debugPrint('Could not read saved credentials: $e');
    }
  }

  Future<void> _signIn() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final querySnapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('email', isEqualTo: _emailController.text.trim())
          .limit(1)
          .get();

      if (querySnapshot.docs.isEmpty) {
        setState(() {
          _errorMessage = 'User not found. Please register first.';
        });
        return;
      }

      // Check isActive status
      final userDoc = querySnapshot.docs.first;
      final data = userDoc.data();
      final isActive = data['isActive'] as bool? ?? false;

      // BLOCK LOGIN IF NOT ACTIVE
      if (!isActive) {
        setState(() {
          _errorMessage = 'Your account has been deactivated. Contact support.';
        });
        return;
      }

      // NOW sign in with Firebase Auth
      final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      final uid = credential.user?.uid;
      if (uid != null) {
        try {
          await FirebaseFirestore.instance.collection('users').doc(uid).set(
            {'lastLogin': FieldValue.serverTimestamp()},
            SetOptions(merge: true),
          );
        } catch (error) {
          debugPrint('Could not save lastLogin timestamp: $error');
        }
      }

      // Save credentials if "Remember me" checked
      try {
        if (_rememberMe) {
          await _secure.write(key: _kEmail, value: _emailController.text.trim());
          await _secure.write(key: _kPassword, value: _passwordController.text.trim());
          await _secure.write(key: _kRemember, value: 'true');
        } else {
          await _secure.delete(key: _kEmail);
          await _secure.delete(key: _kPassword);
          await _secure.write(key: _kRemember, value: 'false');
        }
      } catch (e) {
        // Never block a successful sign-in because the keystore failed.
        debugPrint('Could not update saved credentials: $e');
      }

      widget.onLogin();
    } on FirebaseAuthException catch (e) {
      setState(() {
        _errorMessage = e.message ?? 'Authentication failed';
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _showForgotPasswordDialog() async {
    final TextEditingController emailController = TextEditingController();
    
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            bool isResetLoading = false;
            
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: Row(
                children: [
                  Icon(Icons.lock_reset, color: Theme.of(context).colorScheme.primary, size: 28),
                  const SizedBox(width: 12),
                  const Text('Reset Password', style: TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Enter your email address and we\'ll send you a reset link.',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: 'Email Address',
                      prefixIcon: Icon(Icons.email_outlined, color: Theme.of(context).colorScheme.onSurfaceVariant),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) return 'Enter your email';
                      if (!RegExp(r"^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$").hasMatch(value)) {
                        return 'Enter valid email';
                      }
                      return null;
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text('Cancel', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                ),
                ElevatedButton(
                  onPressed: () async {
                    if (emailController.text.isEmpty) return;
                    
                    setDialogState(() => isResetLoading = true);
                    
                    try {
                      await FirebaseAuth.instance.sendPasswordResetEmail(
                        email: emailController.text.trim(),
                      );
                      
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Password reset link sent to ${emailController.text.trim()}'),
                            backgroundColor: Colors.green,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                      Navigator.of(context).pop();
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Failed to send reset email. Check email address.'),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    } finally {
                      if (context.mounted) {
                        setDialogState(() => isResetLoading = false);
                      }
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Send Reset Link', style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ],
            );
          },
        );
      },
    );
  }



  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final media = MediaQuery.of(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Light status bar icons over the teal hero, in both themes.
      value: AppTheme.overlayFor(theme.brightness).copyWith(
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: scheme.surface,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final heroHeight = (constraints.maxHeight * 0.38).clamp(250.0, 360.0) + media.padding.top;
            return SingleChildScrollView(
              child: Column(
                children: [
                  _buildHero(heroHeight),
                  // The form sheet rides up over the hero.
                  Transform.translate(
                    offset: const Offset(0, -28),
                    child: Container(
                      width: double.infinity,
                      padding: EdgeInsets.fromLTRB(22, 28, 22, media.padding.bottom),
                      decoration: BoxDecoration(
                        color: scheme.surface,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: AutofillGroup(child: _buildForm(theme)),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHero(double height) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.brand, AppTheme.brandDeep],
        ),
      ),
      child: CustomPaint(
        painter: const _RoadPainter(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 56),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.asset(
                  'assets/logo.png',
                  width: 60,
                  height: 60,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      const Icon(Icons.two_wheeler_rounded, color: Colors.white, size: 48),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'BILLK\nMOTOLINK LTD',
                style: AppTheme.heading(
                  color: Colors.white,
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  height: 1.05,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildForm(ThemeData theme) {
    final scheme = theme.colorScheme;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Sign in', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(
            'Use your work email and password.',
            style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 22),
          _buildTextField(
            controller: _emailController,
            label: 'Email address',
            icon: Icons.alternate_email_rounded,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            validator: (value) {
              if (value == null || value.isEmpty) return 'Please enter your email';
              final valid = RegExp(r"^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$").hasMatch(value.trim());
              return valid ? null : 'Enter a valid email address';
            },
          ),
          const SizedBox(height: 14),
          _buildTextField(
            controller: _passwordController,
            label: 'Password',
            icon: Icons.lock_outline_rounded,
            obscureText: !_isPasswordVisible,
            autofillHints: const [AutofillHints.password],
            onSubmitted: (_) {
              if (!_isLoading) _signIn();
            },
            validator: (value) {
              if (value == null || value.isEmpty) return 'Please enter your password';
              return value.length < 6 ? 'Password must be at least 6 characters' : null;
            },
            suffixIcon: IconButton(
              tooltip: _isPasswordVisible ? 'Hide password' : 'Show password',
              icon: Icon(_isPasswordVisible ? Icons.visibility_off_outlined : Icons.visibility_outlined),
              onPressed: () => setState(() => _isPasswordVisible = !_isPasswordVisible),
            ),
          ),
          const SizedBox(height: 8),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text('Remember me', style: theme.textTheme.bodyMedium),
            value: _rememberMe,
            onChanged: (v) => setState(() => _rememberMe = v),
          ),
          if (_errorMessage != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.errorContainer,
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              ),
              child: Text(_errorMessage!, style: TextStyle(color: scheme.onErrorContainer)),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            height: 56,
            child: FilledButton(
              style: FilledButton.styleFrom(shape: const StadiumBorder()),
              onPressed: _isLoading ? null : _signIn,
              child: _isLoading
                  ? SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(color: scheme.primary, strokeWidth: 2),
                    )
                  : const Text('Sign in'),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: _showForgotPasswordDialog,
              child: const Text('Forgot password?'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    Iterable<String>? autofillHints,
    ValueChanged<String>? onSubmitted,
    bool obscureText = false,
    Widget? suffixIcon,
    String? Function(String?)? validator,
  }) {
    final scheme = Theme.of(context).colorScheme;
    OutlineInputBorder border([Color color = Colors.transparent]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: color, width: 1.6),
        );
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      autofillHints: autofillHints,
      textInputAction: onSubmitted == null ? TextInputAction.next : TextInputAction.done,
      onFieldSubmitted: onSubmitted,
      obscureText: obscureText,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: scheme.surfaceContainerHigh,
        prefixIcon: Icon(icon, color: scheme.primary),
        suffixIcon: suffixIcon,
        border: border(),
        enabledBorder: border(),
        focusedBorder: border(scheme.primary),
        errorBorder: border(scheme.error),
        focusedErrorBorder: border(scheme.error),
      ),
    );
  }
}

/// A winding road with its centre line, the screen's one decoration.
class _RoadPainter extends CustomPainter {
  const _RoadPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final road = Path()
      ..moveTo(w * 0.55, h * 1.05)
      ..cubicTo(w * 1.05, h * 0.75, w * 0.45, h * 0.42, w * 1.1, h * 0.12);

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawPath(
      road,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 74
        ..color = Colors.white.withValues(alpha: 0.09),
    );
    final dash = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.55);
    for (final metric in road.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 30) {
        canvas.drawPath(metric.extractPath(d, d + 14), dash);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RoadPainter oldDelegate) => false;
}