
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'signup.dart';
import 'home.dart';
import 'admin_home.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool _isPasswordHidden = true;
  bool _isLoggingIn = false;
  bool _isSendingResetEmail = false;

  final TextEditingController _emailController =
  TextEditingController();

  final TextEditingController _passwordController =
  TextEditingController();

  // ADMIN LOGIN
  static const String adminEmail = "admin@gmail.com";

  // LOGIN FUNCTION
  Future<void> _login() async {
    if (_isLoggingIn) return;

    final String email =
    _emailController.text.trim().toLowerCase();
    final String password = _passwordController.text;

    if (email.isEmpty) {
      _showMessage("Please enter your email.");
      return;
    }

    if (password.isEmpty) {
      _showMessage("Please enter your password.");
      return;
    }

    if (!email.endsWith("@gmail.com")) {
      _showMessage("Please enter a valid Gmail address.");
      return;
    }

    setState(() {
      _isLoggingIn = true;
    });

    try {
      // Sign in through Firebase Authentication.
      // Admin and students must both have Firebase accounts.
      final credential = await FirebaseAuth.instance
          .signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      if (!mounted) return;

      final user = credential.user;

      if (user == null) {
        _showMessage("Login failed. Please try again.");
        return;
      }

      debugPrint(
        "Firebase login successful. UID: ${user.uid}",
      );

      // Open Admin Dashboard only after Firebase login.
      if (email == adminEmail) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => const AdminDashboard(),
          ),
        );
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => HomePage(email: email),
          ),
        );
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      String message;

      switch (e.code) {
        case 'user-not-found':
          message =
          "No account found with this email. Please sign up first.";
          break;

        case 'wrong-password':
        case 'invalid-credential':
          message = "Incorrect email or password.";
          break;

        case 'invalid-email':
          message = "Please enter a valid email address.";
          break;

        case 'user-disabled':
          message = "This account has been disabled.";
          break;

        case 'too-many-requests':
          message =
          "Too many login attempts. Please try again later.";
          break;

        case 'network-request-failed':
          message =
          "Network error. Please check your internet connection.";
          break;

        case 'operation-not-allowed':
          message =
          "Email/password login is not enabled in Firebase.";
          break;

        default:
          message = "Unable to login. Please try again.";
      }

      debugPrint("Firebase Login Error: ${e.code}");
      _showMessage(message);
    } catch (e) {
      if (!mounted) return;

      debugPrint("Login Error: $e");
      _showMessage("Unable to login. Please try again.");
    } finally {
      if (mounted) {
        setState(() {
          _isLoggingIn = false;
        });
      }
    }
  }

  // FORGOT PASSWORD
  Future<void> _forgotPassword() async {
    if (_isSendingResetEmail) return;

    final String email =
    _emailController.text.trim().toLowerCase();

    if (email.isEmpty) {
      _showMessage(
        "Please enter your registered Gmail address first.",
      );
      return;
    }

    if (!email.endsWith("@gmail.com")) {
      _showMessage("Please enter a valid Gmail address.");
      return;
    }

    setState(() {
      _isSendingResetEmail = true;
    });

    try {
      final response = await http
          .post(
        Uri.parse(
          'http://localhost:3000/send-password-reset',
        ),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'email': email,
        }),
      )
          .timeout(const Duration(seconds: 20));

      debugPrint(
        'Password reset HTTP status: ${response.statusCode}',
      );
      debugPrint(
        'Password reset response: ${response.body}',
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        String message =
            "If an account exists, a reset email will be sent.";

        try {
          final result =
          jsonDecode(response.body) as Map<String, dynamic>;

          message =
              result['message']?.toString() ?? message;
        } catch (_) {
          // The server may return plain text instead of JSON.
        }

        _showMessage(message);
      } else if (response.statusCode == 401 ||
          response.statusCode == 403) {
        _showMessage(
          "The email server rejected the request. Check backend settings.",
        );
      } else {
        _showMessage(
          "Unable to send reset email. Please try again.",
        );
      }
    } on http.ClientException catch (e) {
      if (!mounted) return;

      _showMessage(
        "Cannot connect to the email server. "
            "Make sure the backend is running.",
      );

      debugPrint("HTTP Client Error: $e");
    } catch (e) {
      if (!mounted) return;

      if (e.toString().contains('TimeoutException')) {
        _showMessage(
          "The email server took too long to respond. Try again.",
        );
      } else {
        _showMessage(
          "Cannot connect to the email server. "
              "Check the terminal for details.",
        );
      }

      debugPrint("Password Reset Error: $e");
    } finally {
      if (mounted) {
        setState(() {
          _isSendingResetEmail = false;
        });
      }
    }
  }

  // PASSWORD VALIDATION
  // PASSWORD VALIDATION
  // PASSWORD VALIDATION

  // MESSAGE
  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  // DISPOSE
  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // UI
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // BACKGROUND
          Positioned.fill(
            child: Image.asset(
              'assets/images/login_background.png',
              fit: BoxFit.cover,
            ),
          ),

          // DARK OVERLAY
          Positioned.fill(
            child: Container(
              color: const Color(0x66000000),
            ),
          ),

          // LOGIN CARD
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(22),
                child: Container(
                  width: 380,
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: const Color(0xfffff8e7),
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.40),
                        blurRadius: 30,
                        offset: const Offset(0, 15),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        "Welcome Back",
                        style: TextStyle(
                          color: Color(0xff43000B),
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 7),

                      const Text(
                        "Sign in to your event account",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.black54,
                          fontSize: 14,
                        ),
                      ),

                      const SizedBox(height: 30),

                      // EMAIL
                      TextField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        inputFormatters: [
                          LengthLimitingTextInputFormatter(50),
                        ],
                        decoration: InputDecoration(
                          hintText: "Email Address",
                          prefixIcon: const Icon(
                            Icons.email_outlined,
                            color: Color(0xff9E1830),
                          ),
                          filled: true,
                          fillColor: const Color(0xffF4E9E3),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: const BorderSide(
                              color: Color(0xff9E1830),
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // PASSWORD
                      TextField(
                        controller: _passwordController,
                        obscureText: _isPasswordHidden,
                        inputFormatters: [
                          LengthLimitingTextInputFormatter(20),
                        ],
                        decoration: InputDecoration(
                          hintText: "Password",
                          prefixIcon: const Icon(
                            Icons.lock_outline,
                            color: Color(0xff9E1830),
                          ),
                          suffixIcon: IconButton(
                            onPressed: () {
                              setState(() {
                                _isPasswordHidden =
                                !_isPasswordHidden;
                              });
                            },
                            icon: Icon(
                              _isPasswordHidden
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              color: const Color(0xff9E1830),
                            ),
                          ),
                          filled: true,
                          fillColor: const Color(0xffF4E9E3),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: const BorderSide(
                              color: Color(0xff9E1830),
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 8),

                      // FORGOT PASSWORD
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _isSendingResetEmail
                              ? null
                              : _forgotPassword,
                          child: _isSendingResetEmail
                              ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xff9E1830),
                            ),
                          )
                              : const Text(
                            "Forgot Password?",
                            style: TextStyle(
                              color: Color(0xff9E1830),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 15),

                      // LOGIN BUTTON
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xff650914),
                            foregroundColor: Colors.white,
                            elevation: 5,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                          ),
                          onPressed: _isLoggingIn ? null : _login,
                          child: _isLoggingIn
                              ? const SizedBox(
                            height: 23,
                            width: 23,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                              : const Text(
                            "LOGIN",
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 2,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 22),

                      // SIGN UP
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            "Don't have an account?",
                            style: TextStyle(
                              color: Colors.black54,
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                  const SignupPage(),
                                ),
                              );
                            },
                            child: const Text(
                              "Sign Up",
                              style: TextStyle(
                                color: Color(0xff9E1830),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
