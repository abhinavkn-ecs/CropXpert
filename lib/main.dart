import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'theme/app_theme.dart';
import 'screens/splash_screen.dart';
import 'screens/main_navigation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'services/firebase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp();
  } catch (e) {
    print(
      "Firebase Initialization Error. Please run 'flutterfire configure' or ensure google-services.json is added. Error: $e",
    );
  }

  try {
    await FirebaseService.initDeviceId();
  } catch (e) {
    print("Error initializing device ID: $e");
  }

  try {
    await dotenv.load(fileName: ".env");
  } catch (e) {
    print("Error loading .env file: $e");
  }

  final prefs = await SharedPreferences.getInstance();
  final isDark = prefs.getBool('isDarkTheme') ?? false;
  final language = prefs.getString('appLanguage') ?? 'en';

  runApp(CropXpertApp(initialIsDark: isDark, initialLanguage: language));
}

class CropXpertApp extends StatefulWidget {
  final bool initialIsDark;
  final String initialLanguage;

  const CropXpertApp({
    super.key,
    required this.initialIsDark,
    required this.initialLanguage,
  });

  @override
  State<CropXpertApp> createState() => _CropXpertAppState();
}

class _CropXpertAppState extends State<CropXpertApp> {
  late ThemeMode _themeMode;
  late String _language;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    _themeMode = widget.initialIsDark ? ThemeMode.dark : ThemeMode.light;
    _language = widget.initialLanguage;
  }

  Future<void> _setDarkMode(bool isDark) async {
    setState(() {
      _themeMode = isDark ? ThemeMode.dark : ThemeMode.light;
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isDarkTheme', isDark);
  }

  Future<void> _setLanguage(String lang) async {
    setState(() {
      _language = lang;
      _isInitialized =
          true; // Once they change language, we are definitely initialized
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('appLanguage', lang);
  }

  void _onInitializationComplete() {
    setState(() {
      _isInitialized = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CropXpert',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: _themeMode,
      home: _isInitialized
          ? MainNavigation(
              isDarkTheme: _themeMode == ThemeMode.dark,
              onThemeChanged: _setDarkMode,
              language: _language,
              onLanguageChanged: _setLanguage,
            )
          : SplashScreen(
              isDarkTheme: _themeMode == ThemeMode.dark,
              onThemeChanged: _setDarkMode,
              language: _language,
              onLanguageChanged: _setLanguage,
              onInitializationComplete: _onInitializationComplete,
            ),
      debugShowCheckedModeBanner: false,
    );
  }
}
