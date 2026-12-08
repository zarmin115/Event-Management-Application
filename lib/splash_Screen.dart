import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'login.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  late VideoPlayerController _controller;

  bool _isLoading = true;
  bool _hasError = false;

  // Splash screen theme colour
  static const Color splashColor = Color(0xFF3C0C0C);

  @override
  void initState() {
    super.initState();
    _initializeVideo();
  }

  // ==========================================
  // INITIALIZE VIDEO
  // ==========================================

  Future<void> _initializeVideo() async {
    try {
      _controller = VideoPlayerController.asset(
        'assets/videos/splash_video.mp4',
      );

      await _controller.initialize();

      await _controller.setLooping(false);
      await _controller.setVolume(0);

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }

      await _controller.play();

      // Wait until video duration is completed
      final duration = _controller.value.duration;

      await Future.delayed(duration);

      if (mounted) {
        _goToLogin();
      }
    } catch (e) {
      print('Video Error: $e');

      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }

      await Future.delayed(
        const Duration(seconds: 2),
      );

      if (mounted) {
        _goToLogin();
      }
    }
  }

  // ==========================================
  // FADE + SUBTLE ZOOM TO LOGIN
  // ==========================================

  void _goToLogin() {
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        pageBuilder: (
            context,
            animation,
            secondaryAnimation,
            ) {
          return const LoginPage();
        },
        transitionsBuilder: (
            context,
            animation,
            secondaryAnimation,
            child,
            ) {
          final curvedAnimation = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );

          return FadeTransition(
            opacity: curvedAnimation,
            child: ScaleTransition(
              scale: Tween<double>(
                begin: 0.96,
                end: 1.0,
              ).animate(curvedAnimation),
              child: child,
            ),
          );
        },
        transitionDuration: const Duration(
          milliseconds: 900,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // ==========================================
  // SPLASH SCREEN
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: splashColor,
      body: _buildSplashBody(),
    );
  }

  Widget _buildSplashBody() {
    // ==========================================
    // LOADING
    // ==========================================

    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          color: Colors.white,
        ),
      );
    }

    // ==========================================
    // ERROR
    // ==========================================

    if (_hasError) {
      return const Center(
        child: Text(
          'Loading...',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
          ),
        ),
      );
    }

    // ==========================================
    // FULL SCREEN VIDEO
    // ==========================================

    return SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: _controller.value.size.width,
          height: _controller.value.size.height,
          child: VideoPlayer(_controller),
        ),
      ),
    );
  }
}