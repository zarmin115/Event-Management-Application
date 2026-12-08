import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'login.dart';

class SignupPage extends StatefulWidget {
  const SignupPage({super.key});

  @override
  State<SignupPage> createState() => _SignupPageState();
}

class _SignupPageState extends State<SignupPage> {
  bool _isPasswordHidden = true;
  bool _isConfirmPasswordHidden = true;
  bool _isSigningUp = false;

  final TextEditingController _nameController =
  TextEditingController();

  final TextEditingController _enrollmentController =
  TextEditingController();

  final TextEditingController _emailController =
  TextEditingController();

  final TextEditingController _phoneController =
  TextEditingController();

  final TextEditingController _passwordController =
  TextEditingController();

  final TextEditingController _confirmPasswordController =
  TextEditingController();

  String? _selectedDepartment;
  String? _selectedSemester;

  final List<String> _departments = [
    "BCA",
    "BBA",
    "B.Com",
    "IMCA",
    "MCA",
  ];

  final List<String> _semesters = [
    "Semester 1",
    "Semester 2",
    "Semester 3",
    "Semester 4",
    "Semester 5",
    "Semester 6",
  ];

  // ================= SIGN UP =================

  Future<void> _signup() async {
    if (_isSigningUp) return;

    final String name =
    _nameController.text.trim();

    final String enrollment =
    _enrollmentController.text.trim();

    final String email =
    _emailController.text.trim().toLowerCase();

    final String phone =
    _phoneController.text.trim();

    final String password =
        _passwordController.text;

    final String confirmPassword =
        _confirmPasswordController.text;

    // ================= VALIDATION =================

    if (name.isEmpty) {
      _showMessage("Please enter your full name.");
      return;
    }

    if (enrollment.isEmpty) {
      _showMessage(
        "Please enter your enrollment number.",
      );
      return;
    }

    if (enrollment.length < 6) {
      _showMessage(
        "Enrollment number must contain at least 6 characters.",
      );
      return;
    }

    if (email.isEmpty) {
      _showMessage("Please enter your email.");
      return;
    }

    if (!email.endsWith("@gmail.com")) {
      _showMessage(
        "Please enter a valid Gmail address.",
      );
      return;
    }

    if (phone.isEmpty) {
      _showMessage(
        "Please enter your phone number.",
      );
      return;
    }

    if (!RegExp(r'^[0-9]{10}$').hasMatch(phone)) {
      _showMessage(
        "Phone number must contain exactly 10 digits.",
      );
      return;
    }

    if (_selectedDepartment == null) {
      _showMessage(
        "Please select your department.",
      );
      return;
    }

    if (_selectedSemester == null) {
      _showMessage(
        "Please select your semester.",
      );
      return;
    }

    if (!_isValidPassword(password)) {
      _showMessage(
        "Password must contain capital letter, small letter, number and special character.",
      );
      return;
    }

    if (password != confirmPassword) {
      _showMessage(
        "Passwords do not match.",
      );
      return;
    }

    setState(() {
      _isSigningUp = true;
    });

    try {
      // ================= CHECK ENROLLMENT =================

      final QuerySnapshot enrollmentCheck =
      await FirebaseFirestore.instance
          .collection('students')
          .where(
        'enrollmentNo',
        isEqualTo: enrollment,
      )
          .limit(1)
          .get();

      if (enrollmentCheck.docs.isNotEmpty) {
        if (!mounted) return;

        setState(() {
          _isSigningUp = false;
        });

        _showMessage(
          "This enrollment number is already registered.",
        );

        return;
      }

      // ================= CREATE FIREBASE AUTH ACCOUNT =================

      final UserCredential userCredential =
      await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final User? user =
          userCredential.user;

      if (user == null) {
        throw Exception(
          "Unable to create user account.",
        );
      }

      // ================= SAVE STUDENT PROFILE =================
      //
      // Password is NOT stored in Firestore.
      // Firebase Authentication handles the password.

      await FirebaseFirestore.instance
          .collection('students')
          .doc(user.uid)
          .set({
        'uid': user.uid,
        'name': name,
        'enrollmentNo': enrollment,
        'email': email,
        'phone': phone,
        'department': _selectedDepartment,
        'semester': _selectedSemester,
        'createdAt':
        FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      setState(() {
        _isSigningUp = false;
      });

      _showMessage(
        "Account created successfully!",
      );

      // ================= GO TO LOGIN =================

      await Future.delayed(
        const Duration(milliseconds: 800),
      );

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (context) =>
          const LoginPage(),
        ),
            (route) => false,
      );
    }

    // ================= FIREBASE AUTH ERRORS =================

    on FirebaseAuthException catch (e) {
      if (!mounted) return;

      setState(() {
        _isSigningUp = false;
      });

      String message;

      switch (e.code) {
        case 'email-already-in-use':
          message =
          "An account already exists with this email.";
          break;

        case 'weak-password':
          message =
          "The password is too weak.";
          break;

        case 'invalid-email':
          message =
          "Please enter a valid email address.";
          break;

        case 'operation-not-allowed':
          message =
          "Email/Password authentication is not enabled in Firebase.";
          break;

        case 'network-request-failed':
          message =
          "Network error. Please check your internet connection.";
          break;

        default:
          message =
          "Unable to create account. Please try again.";
      }

      _showMessage(message);

      debugPrint(
        "Firebase Signup Error: ${e.code} - ${e.message}",
      );
    }

    // ================= OTHER ERRORS =================

    catch (e) {
      if (!mounted) return;

      setState(() {
        _isSigningUp = false;
      });

      _showMessage(
        "Unable to create account. Please try again.",
      );

      debugPrint(
        "Signup Error: $e",
      );
    }
  }

  // ================= PASSWORD VALIDATION =================

  bool _isValidPassword(String password) {
    return password.length >= 8 &&
        RegExp(r'[A-Z]').hasMatch(password) &&
        RegExp(r'[a-z]').hasMatch(password) &&
        RegExp(r'[0-9]').hasMatch(password) &&
        RegExp(
          r'[!@#$%^&*(),.?":{}|<>_\-]',
        ).hasMatch(password);
  }

  // ================= MESSAGE =================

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

  // ================= DISPOSE =================

  @override
  void dispose() {
    _nameController.dispose();
    _enrollmentController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  // ================= FIELD DECORATION =================

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      hintText: hint,

      prefixIcon: Icon(
        icon,
        color: const Color(0xff9E1830),
      ),

      filled: true,

      fillColor: const Color(0xffF4E9E3),

      border: OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(15),
        borderSide: BorderSide.none,
      ),

      focusedBorder:
      OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(15),
        borderSide: const BorderSide(
          color: Color(0xff9E1830),
          width: 1.5,
        ),
      ),
    );
  }

  // ================= UI =================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [

          // ================= BACKGROUND =================

          Positioned.fill(
            child: Image.asset(
              'assets/images/login_background.png',
              fit: BoxFit.cover,
            ),
          ),

          // ================= DARK OVERLAY =================

          Positioned.fill(
            child: Container(
              color: const Color(0x66000000),
            ),
          ),

          // ================= SIGNUP CARD =================

          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding:
                const EdgeInsets.all(22),

                child: Container(
                  width: 380,

                  padding:
                  const EdgeInsets.all(28),

                  decoration: BoxDecoration(
                    color:
                    const Color(0xfffff8e7),

                    borderRadius:
                    BorderRadius.circular(28),

                    boxShadow: [
                      BoxShadow(
                        color:
                        Colors.black.withValues(
                          alpha: 0.40,
                        ),
                        blurRadius: 30,
                        offset:
                        const Offset(0, 15),
                      ),
                    ],
                  ),

                  child: Column(
                    mainAxisSize:
                    MainAxisSize.min,

                    children: [

                      // ================= TITLE =================

                      const Text(
                        "Create Account",
                        style: TextStyle(
                          color:
                          Color(0xff43000B),
                          fontSize: 28,
                          fontWeight:
                          FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 7),

                      const Text(
                        "Create your event account",
                        textAlign:
                        TextAlign.center,
                        style: TextStyle(
                          color:
                          Colors.black54,
                          fontSize: 14,
                        ),
                      ),

                      const SizedBox(height: 30),

                      // ================= NAME =================

                      TextField(
                        controller:
                        _nameController,

                        textCapitalization:
                        TextCapitalization
                            .words,

                        inputFormatters: [
                          LengthLimitingTextInputFormatter(
                            50,
                          ),
                        ],

                        decoration:
                        _inputDecoration(
                          hint: "Full Name",
                          icon:
                          Icons.person_outline,
                        ),
                      ),

                      const SizedBox(height: 16),

                      // ================= ENROLLMENT =================

                      TextField(
                        controller:
                        _enrollmentController,

                        inputFormatters: [
                          LengthLimitingTextInputFormatter(
                            20,
                          ),
                        ],

                        decoration:
                        _inputDecoration(
                          hint:
                          "Enrollment Number",
                          icon:
                          Icons.badge_outlined,
                        ),
                      ),

                      const SizedBox(height: 16),

                      // ================= EMAIL =================

                      TextField(
                        controller:
                        _emailController,

                        keyboardType:
                        TextInputType
                            .emailAddress,

                        inputFormatters: [
                          LengthLimitingTextInputFormatter(
                            50,
                          ),
                        ],

                        decoration:
                        _inputDecoration(
                          hint:
                          "Email Address",
                          icon:
                          Icons.email_outlined,
                        ),
                      ),

                      const SizedBox(height: 16),

                      // ================= PHONE =================

                      TextField(
                        controller:
                        _phoneController,

                        keyboardType:
                        TextInputType.phone,

                        inputFormatters: [
                          FilteringTextInputFormatter
                              .digitsOnly,

                          LengthLimitingTextInputFormatter(
                            10,
                          ),
                        ],

                        decoration:
                        _inputDecoration(
                          hint:
                          "Phone Number",
                          icon:
                          Icons.phone_outlined,
                        ),
                      ),

                      const SizedBox(height: 16),

                      // ================= DEPARTMENT =================

                      DropdownButtonFormField<
                          String>(
                        initialValue:
                        _selectedDepartment,

                        decoration:
                        _inputDecoration(
                          hint:
                          "Department",
                          icon:
                          Icons.school_outlined,
                        ),

                        items: _departments
                            .map(
                              (department) =>
                              DropdownMenuItem<
                                  String>(
                                value:
                                department,
                                child:
                                Text(
                                  department,
                                ),
                              ),
                        )
                            .toList(),

                        onChanged:
                            (value) {
                          setState(() {
                            _selectedDepartment =
                                value;
                          });
                        },
                      ),

                      const SizedBox(height: 16),

                      // ================= SEMESTER =================

                      DropdownButtonFormField<
                          String>(
                        initialValue:
                        _selectedSemester,

                        decoration:
                        _inputDecoration(
                          hint:
                          "Semester",
                          icon:
                          Icons
                              .menu_book_outlined,
                        ),

                        items: _semesters
                            .map(
                              (semester) =>
                              DropdownMenuItem<
                                  String>(
                                value:
                                semester,
                                child:
                                Text(
                                  semester,
                                ),
                              ),
                        )
                            .toList(),

                        onChanged:
                            (value) {
                          setState(() {
                            _selectedSemester =
                                value;
                          });
                        },
                      ),

                      const SizedBox(height: 16),

                      // ================= PASSWORD =================

                      TextField(
                        controller:
                        _passwordController,

                        obscureText:
                        _isPasswordHidden,

                        inputFormatters: [
                          LengthLimitingTextInputFormatter(
                            20,
                          ),
                        ],

                        decoration:
                        InputDecoration(
                          hintText:
                          "Password",

                          prefixIcon:
                          const Icon(
                            Icons.lock_outline,
                            color:
                            Color(0xff9E1830),
                          ),

                          suffixIcon:
                          IconButton(
                            onPressed: () {
                              setState(() {
                                _isPasswordHidden =
                                !_isPasswordHidden;
                              });
                            },

                            icon: Icon(
                              _isPasswordHidden
                                  ? Icons
                                  .visibility_outlined
                                  : Icons
                                  .visibility_off_outlined,

                              color:
                              const Color(
                                0xff9E1830,
                              ),
                            ),
                          ),

                          filled: true,

                          fillColor:
                          const Color(
                            0xffF4E9E3,
                          ),

                          border:
                          OutlineInputBorder(
                            borderRadius:
                            BorderRadius
                                .circular(
                              15,
                            ),
                            borderSide:
                            BorderSide.none,
                          ),

                          focusedBorder:
                          OutlineInputBorder(
                            borderRadius:
                            BorderRadius
                                .circular(
                              15,
                            ),
                            borderSide:
                            const BorderSide(
                              color:
                              Color(
                                0xff9E1830,
                              ),
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // ================= CONFIRM PASSWORD =================

                      TextField(
                        controller:
                        _confirmPasswordController,

                        obscureText:
                        _isConfirmPasswordHidden,

                        inputFormatters: [
                          LengthLimitingTextInputFormatter(
                            20,
                          ),
                        ],

                        decoration:
                        InputDecoration(
                          hintText:
                          "Confirm Password",

                          prefixIcon:
                          const Icon(
                            Icons
                                .lock_reset_outlined,
                            color:
                            Color(0xff9E1830),
                          ),

                          suffixIcon:
                          IconButton(
                            onPressed: () {
                              setState(() {
                                _isConfirmPasswordHidden =
                                !_isConfirmPasswordHidden;
                              });
                            },

                            icon: Icon(
                              _isConfirmPasswordHidden
                                  ? Icons
                                  .visibility_outlined
                                  : Icons
                                  .visibility_off_outlined,

                              color:
                              const Color(
                                0xff9E1830,
                              ),
                            ),
                          ),

                          filled: true,

                          fillColor:
                          const Color(
                            0xffF4E9E3,
                          ),

                          border:
                          OutlineInputBorder(
                            borderRadius:
                            BorderRadius
                                .circular(
                              15,
                            ),
                            borderSide:
                            BorderSide.none,
                          ),

                          focusedBorder:
                          OutlineInputBorder(
                            borderRadius:
                            BorderRadius
                                .circular(
                              15,
                            ),
                            borderSide:
                            const BorderSide(
                              color:
                              Color(
                                0xff9E1830,
                              ),
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 25),

                      // ================= SIGN UP BUTTON =================

                      SizedBox(
                        width:
                        double.infinity,

                        height: 54,

                        child:
                        ElevatedButton(
                          style:
                          ElevatedButton
                              .styleFrom(
                            backgroundColor:
                            const Color(
                              0xff650914,
                            ),

                            foregroundColor:
                            Colors.white,

                            elevation: 5,

                            shape:
                            RoundedRectangleBorder(
                              borderRadius:
                              BorderRadius
                                  .circular(
                                15,
                              ),
                            ),
                          ),

                          onPressed:
                          _isSigningUp
                              ? null
                              : _signup,

                          child:
                          _isSigningUp
                              ? const SizedBox(
                            height: 23,
                            width: 23,

                            child:
                            CircularProgressIndicator(
                              strokeWidth:
                              2.5,
                              color:
                              Colors.white,
                            ),
                          )
                              : const Text(
                            "SIGN UP",
                            style:
                            TextStyle(
                              fontSize:
                              16,
                              fontWeight:
                              FontWeight
                                  .bold,
                              letterSpacing:
                              2,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 22),

                      // ================= LOGIN LINK =================

                      Row(
                        mainAxisAlignment:
                        MainAxisAlignment
                            .center,

                        children: [

                          const Text(
                            "Already have an account?",
                            style: TextStyle(
                              color:
                              Colors.black54,
                            ),
                          ),

                          TextButton(
                            onPressed: () {
                              Navigator.pushReplacement(
                                context,
                                MaterialPageRoute(
                                  builder:
                                      (context) =>
                                  const LoginPage(),
                                ),
                              );
                            },

                            child: const Text(
                              "Login",
                              style:
                              TextStyle(
                                color:
                                Color(
                                  0xff9E1830,
                                ),
                                fontWeight:
                                FontWeight
                                    .bold,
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