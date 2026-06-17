import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import '../services/translation_service.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import 'profile_screen.dart';

class SettingsScreen extends StatefulWidget {
  final bool isDarkTheme;
  final ValueChanged<bool> onThemeChanged;
  final String language;
  final ValueChanged<String> onLanguageChanged;

  const SettingsScreen({
    super.key,
    required this.isDarkTheme,
    required this.onThemeChanged,
    required this.language,
    required this.onLanguageChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late bool _isDark;
  late String _selectedLang;
  bool _isVoiceEnabled = false;

  @override
  void initState() {
    super.initState();
    _isDark = widget.isDarkTheme;
    _selectedLang = widget.language;
    _loadVoicePreference();
  }

  Future<void> _loadVoicePreference() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _isVoiceEnabled = prefs.getBool('aiVoiceEnabled') ?? false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(TranslationService.translate('settings', _selectedLang)),
      ),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.person, color: AppTheme.natureGreen),
            title: const Text('My Profile'),
            subtitle: const Text('Update your roles and personal info'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProfileScreen(language: widget.language),
                ),
              );
            },
          ),
          const Divider(),
          SwitchListTile(
            title: Text(
              TranslationService.translate('dark_mode', _selectedLang),
            ),
            subtitle: Text(
              TranslationService.translate('theme_switch', _selectedLang),
            ),
            value: _isDark,
            activeThumbColor: AppTheme.natureGreen,
            onChanged: (value) {
              setState(() {
                _isDark = value;
              });
              widget.onThemeChanged(value);
            },
          ),
          const Divider(),
          SwitchListTile(
            title: Text(
              TranslationService.translate('voice_assistant', _selectedLang),
            ),
            subtitle: Text(
              TranslationService.translate('voice_assistant_desc', _selectedLang),
            ),
            value: _isVoiceEnabled,
            activeThumbColor: AppTheme.natureGreen,
            onChanged: (value) async {
              setState(() {
                _isVoiceEnabled = value;
              });
              final prefs = await SharedPreferences.getInstance();
              await prefs.setBool('aiVoiceEnabled', value);
            },
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  TranslationService.translate('language', _selectedLang),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  TranslationService.translate(
                    'select_language',
                    _selectedLang,
                  ),
                  style: const TextStyle(fontSize: 14, color: Colors.grey),
                ),
                const SizedBox(height: 12),
                _buildLanguageOption('English', 'en'),
                _buildLanguageOption('हिंदी (Hindi)', 'hi'),
                _buildLanguageOption('తెలుగు (Telugu)', 'te'),
                _buildLanguageOption('ಕನ್ನಡ (Kannada)', 'kn'),
                _buildLanguageOption('മലയാളം (Malayalam)', 'ml'),
              ],
            ),
          ),
          const Divider(),
          // Logout / Account section
          if (Firebase.apps.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.logout_rounded, color: Colors.redAccent),
              title: const Text(
                'Logout',
                style: TextStyle(
                  color: Colors.redAccent,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                AuthService().currentUser?.email ?? 'Guest',
                style: const TextStyle(fontSize: 13),
              ),
              onTap: () => _showLogoutDialog(),
            )
          else
            ListTile(
              leading: Icon(Icons.cloud_off_rounded, color: Colors.grey[500]),
              title: const Text('Local Mode'),
              subtitle: const Text(
                'Firebase not configured. Using local storage.',
                style: TextStyle(fontSize: 13),
              ),
            ),
          const Divider(),
          // App Info
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                Icon(Icons.eco_rounded, size: 40, color: Colors.grey[400]),
                const SizedBox(height: 8),
                Text(
                  'CropXpert v1.0.0',
                  style: TextStyle(color: Colors.grey[500], fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(
                  'Smart Farming Companion',
                  style: TextStyle(color: Colors.grey[400], fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLanguageOption(String title, String code) {
    bool isSelected = _selectedLang == code;
    return ListTile(
      title: Text(title),
      trailing: isSelected
          ? const Icon(Icons.check, color: AppTheme.natureGreen)
          : null,
      onTap: () {
        setState(() {
          _selectedLang = code;
        });
        widget.onLanguageChanged(code);
      },
      contentPadding: EdgeInsets.zero,
    );
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.logout_rounded, color: Colors.redAccent),
            SizedBox(width: 12),
            Text('Logout'),
          ],
        ),
        content: const Text(
          'Are you sure you want to logout? Your local data will be preserved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await AuthService().signOut();
              if (mounted) {
                Navigator.of(context).pushNamedAndRemoveUntil('/', (_) => false);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
            ),
            child: const Text('Logout', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
