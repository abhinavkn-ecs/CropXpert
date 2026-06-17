import 'package:flutter/material.dart';
import 'chat_screen.dart';
import 'community_screen.dart';
import 'home_screen.dart';
import 'plant_scan_screen.dart';
import 'sensors_screen.dart';
import 'market_screen.dart';
import 'job_board_screen.dart';
import 'marketplace_screen.dart';
import '../services/ai_service.dart';
import '../services/translation_service.dart';
import '../theme/app_theme.dart';

class MainNavigation extends StatefulWidget {
  final String language;
  final Function(String) onLanguageChanged;
  final bool isDarkTheme;
  final Function(bool) onThemeChanged;

  const MainNavigation({
    super.key,
    required this.language,
    required this.onLanguageChanged,
    required this.isDarkTheme,
    required this.onThemeChanged,
  });

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _selectedIndex = 0;
  final AIService _aiService = AIService();
  String? _pendingChatQuery;

  void _jumpToTab(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> screens = [
      HomeScreen(
        onNavigateToChat: () => _jumpToTab(1),
        onNavigateToCamera: () => _jumpToTab(2),
        onNavigateToMarketplace: () => _jumpToTab(3),
        onNavigateToCommunity: () => _jumpToTab(4),
        onNavigateToJobs: () => _jumpToTab(5),
        onNavigateToSensors: () => _jumpToTab(6),
        onNavigateToMarket: () => _jumpToTab(7),
        isDarkTheme: widget.isDarkTheme,
        onThemeChanged: widget.onThemeChanged,
        language: widget.language,
        onLanguageChanged: widget.onLanguageChanged,
      ),
      ChatScreen(
        key: ValueKey('chat_${_pendingChatQuery ?? ""}'),
        aiService: _aiService,
        language: widget.language,
        initialQuery: _pendingChatQuery,
        onNavigate: (target) {
          _pendingChatQuery = null;
          if (target == 'DASHBOARD') _jumpToTab(0);
          if (target == 'SCAN') _jumpToTab(2);
          if (target == 'MARKETPLACE') _jumpToTab(3);
          if (target == 'COMMUNITY') _jumpToTab(4);
          if (target == 'JOBS') _jumpToTab(5);
          if (target == 'SENSORS') _jumpToTab(6);
          if (target == 'MARKET_DATA') _jumpToTab(7);
        },
      ),
      PlantScanScreen(
        onAskAI: (query) {
          setState(() {
            _pendingChatQuery = query;
            _selectedIndex = 1; // Switch to chat tab
          });
        },
      ),
      MarketplaceScreen(language: widget.language),
      CommunityScreen(
        language: widget.language,
        isDarkTheme: widget.isDarkTheme,
      ),
      JobBoardScreen(language: widget.language),
      SensorsScreen(language: widget.language),
      MarketScreen(language: widget.language),
    ];

    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: screens),
      bottomNavigationBar: Container(
        height: 70,
        decoration: BoxDecoration(
          color: widget.isDarkTheme ? Colors.grey[900] : Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(8, (index) {
              final isSelected = _selectedIndex == index;
              final color = isSelected ? AppTheme.natureGreen : Colors.grey;
              late String label;
              late IconData icon;

              switch (index) {
                case 0:
                  label = TranslationService.translate(
                    'nav_home',
                    widget.language,
                  );
                  icon = Icons.grid_view_rounded;
                  break;
                case 1:
                  label = TranslationService.translate(
                    'nav_chat',
                    widget.language,
                  );
                  icon = Icons.chat_bubble_outline;
                  break;
                case 2:
                  label = TranslationService.translate(
                    'nav_scan',
                    widget.language,
                  );
                  icon = Icons.camera_alt_outlined;
                  break;
                case 3:
                  label = TranslationService.translate(
                    'nav_marketplace',
                    widget.language,
                  );
                  icon = Icons.storefront;
                  break;
                case 4:
                  label = TranslationService.translate(
                    'community',
                    widget.language,
                  );
                  icon = Icons.forum_outlined;
                  break;
                case 5:
                  label = TranslationService.translate(
                    'nav_jobs',
                    widget.language,
                  );
                  icon = Icons.work_outline;
                  break;
                case 6:
                  label = TranslationService.translate(
                    'nav_sensors',
                    widget.language,
                  );
                  icon = Icons.sensors;
                  break;
                case 7:
                  label = TranslationService.translate(
                    'market',
                    widget.language,
                  );
                  icon = Icons.show_chart;
                  break;
                default:
                  label = '';
                  icon = Icons.help_outline;
              }

              return InkWell(
                onTap: () => _jumpToTab(index),
                child: Container(
                  width: 90,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, color: color),
                      const SizedBox(height: 4),
                      Text(
                        label,
                        style: TextStyle(
                          color: color,
                          fontSize: 10,
                          fontWeight: isSelected
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
