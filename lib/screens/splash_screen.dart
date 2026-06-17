import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import '../theme/app_theme.dart';
import 'main_navigation.dart';
import 'login_screen.dart';

class SplashScreen extends StatefulWidget {
  final bool isDarkTheme;
  final ValueChanged<bool> onThemeChanged;
  final String language;
  final ValueChanged<String> onLanguageChanged;
  final VoidCallback? onInitializationComplete;

  const SplashScreen({
    super.key,
    required this.isDarkTheme,
    required this.onThemeChanged,
    required this.language,
    required this.onLanguageChanged,
    this.onInitializationComplete,
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _scaleAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutBack,
    );
    _fadeAnimation = CurvedAnimation(parent: _controller, curve: Curves.easeIn);
    _controller.forward();

    Future.delayed(const Duration(milliseconds: 1600), () {
      if (!mounted) return;

      Widget nextScreen = LoginScreen(
        isDarkTheme: widget.isDarkTheme,
        onThemeChanged: widget.onThemeChanged,
      );

      // Check if user is already logged in or if Firebase is not yet configured
      try {
        if (Firebase.apps.isEmpty) {
          nextScreen = MainNavigation(
            isDarkTheme: widget.isDarkTheme,
            onThemeChanged: widget.onThemeChanged,
            language: widget.language,
            onLanguageChanged: widget.onLanguageChanged,
          );
          print("Firebase Auth not ready. Bypassing Login for local testing.");
        } else if (FirebaseAuth.instance.currentUser != null) {
          nextScreen = MainNavigation(
            isDarkTheme: widget.isDarkTheme,
            onThemeChanged: widget.onThemeChanged,
            language: widget.language,
            onLanguageChanged: widget.onLanguageChanged,
          );
        }
      } catch (e) {
        // Fallback to login if Firebase isn't properly initialized yet
        print("Firebase Auth not ready: $e");
      }

      if (widget.onInitializationComplete != null) {
        widget.onInitializationComplete!();
      } else {
        Navigator.of(
          context,
        ).pushReplacement(MaterialPageRoute(builder: (_) => nextScreen));
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppTheme.natureGreen, AppTheme.skyBlue],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: ScaleTransition(
                scale: _scaleAnimation,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(32),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black26,
                            blurRadius: 12,
                            offset: Offset(0, 6),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.all(12),
                      child: const Icon(
                        Icons.eco_rounded,
                        color: AppTheme.natureGreen,
                        size: 64,
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'CropXpert',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Smart farming companion',
                      style: TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                    const SizedBox(height: 32),
                    const SizedBox(
                      width: 36,
                      height: 36,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
