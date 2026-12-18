import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:team_flo_app/services/validation_service.dart';
import '../config/app_brand.dart';
import '../config/colors.dart';
import '../services/auth_service.dart';
import '../utils/log.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final AuthService _authService = AuthService();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();

  bool _isLogin = true; // Toggle between logging in and signup
  bool _isLoading = false;
  String? _errorMessage;
  String? _nameError;
  String? _emailError;
  String? _passwordError;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    String? error = await _authService.login(
      email: _emailController.text.trim(),
      password: _passwordController.text,
    );

    // Signing in makes main.dart swap this screen for the app, so this
    // screen may already be gone by now.
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (error == null) {
      if (kDebugMode) {
        log('Login Successful!');
      }

      // COMMUNITY RULES: the Privacy Policy and Community Rules check now
      // lives in one place, MainHomeScreen._checkPrivacyPolicy(), which runs
      // every time the app opens. The copy that was here used
      // Navigator.pushReplacement, which replaced the app's root screen
      // (the one that switches between login and the app); agreeing then
      // closed the only screen left. It rarely ran, because this screen is
      // usually gone before the user data loads.
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Login successful!')),
      );
    } else {
      setState(() => _errorMessage = error);
    }
  }

  Future<void> _handleSignup() async {
    if (_nameController.text.isEmpty) {
      setState(() => _errorMessage = 'Name is required');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    String? error = await _authService.signup(
      email: ValidationService.sanitizeEmail(_emailController.text.trim()),
      password: _passwordController.text,
      name: ValidationService.sanitizeName(_nameController.text),
    );

    if (!mounted) return;

    setState(() => _isLoading = false);

    if (error == null) {
      setState(() => _errorMessage = 'Account created! Please log in.');
      _switchToLogin();
    } else {
      setState(() => _errorMessage = error);
    }
  }

  void _switchToLogin() {
    setState(() {
      _isLogin = true;
      _nameController.clear();
      _errorMessage = null;
    });
  }

  void _switchToSignup() {
    setState(() {
      _isLogin = false;
      _errorMessage = null;
    });
  }

  bool _canSubmit() {
    if (_isLoading) return false;

    if (_isLogin) {
      return _emailError == null && _passwordError == null;
    } else {
      return _nameError == null &&
          _emailError == null &&
          _passwordError == null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppBrand.current.appName)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // App Logo
            Image.asset(
              AppBrand.current.logoAsset,
              width: 120,
              height: 120,
            ),
            const SizedBox(height: 24),

            // Title
            Text(
              _isLogin ? 'Welcome Back' : 'Create Account',
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _isLogin ? 'Login to your account' : 'Sign up to get started',
              style: TextStyle(
                fontSize: 14,
                color: context.colors.textMuted,
              ),
            ),
            const SizedBox(height: 32),

            // Error Message
            if (_errorMessage != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade100,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _errorMessage!,
                  style: TextStyle(color: context.colors.onErrorContainer),
                ),
              ),
            if (_errorMessage != null) const SizedBox(height: 16),

            // Name field (signup only)
            if (!_isLogin) ...[
              TextField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: 'Full Name',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onChanged: (value) {
                  setState(() {
                    _nameError = ValidationService.validateName(value);
                  });
                },
              ),
              const SizedBox(height: 16),
            ],

            // Email field
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: 'Email',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onChanged: (value) {
                setState(() {
                  _emailError = ValidationService.validateEmail(value);
                });
              },
            ),
            const SizedBox(height: 16),

            // Password Field
            TextField(
              controller: _passwordController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: 'Password',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onChanged: (value) {
                setState(() {
                  _passwordError =
                      ValidationService.validatePasswordLogin(value);
                });
              },
            ),
            const SizedBox(height: 24),

            // Login/Signup button
            ElevatedButton(
              onPressed: _canSubmit()
                  ? (_isLogin ? _handleLogin : _handleSignup)
                  : null,
              child: _isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(_isLogin ? 'Login' : 'Sign Up'),
            ),
            const SizedBox(height: 16),

            // Toggle between login and signup
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  _isLogin
                      ? "Don't have an account? "
                      : 'Already have an account? ',
                ),
                GestureDetector(
                  onTap: _isLogin ? _switchToSignup : _switchToLogin,
                  child: Text(
                    _isLogin ? 'Sign Up' : 'Login',
                    style: TextStyle(
                      color: context.colors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
