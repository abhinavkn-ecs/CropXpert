import 'package:flutter/material.dart';
import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/app_theme.dart';
import '../services/translation_service.dart';
import '../services/weather_service.dart';
import '../services/bluetooth_service.dart';
import '../widgets/sensor_history_chart.dart';
import 'settings_screen.dart';
import 'research_portal_screen.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback onNavigateToChat;
  final VoidCallback onNavigateToCamera;
  final VoidCallback onNavigateToSensors;
  final VoidCallback onNavigateToJobs;
  final VoidCallback onNavigateToMarketplace;
  final VoidCallback onNavigateToCommunity;
  final VoidCallback onNavigateToMarket;
  final bool isDarkTheme;
  final Function(bool) onThemeChanged;
  final String language;
  final Function(String) onLanguageChanged;

  const HomeScreen({
    super.key,
    required this.onNavigateToChat,
    required this.onNavigateToCamera,
    required this.onNavigateToSensors,
    required this.onNavigateToJobs,
    required this.onNavigateToMarketplace,
    required this.onNavigateToCommunity,
    required this.onNavigateToMarket,
    required this.isDarkTheme,
    required this.onThemeChanged,
    required this.language,
    required this.onLanguageChanged,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final WeatherService _weatherService = WeatherService();
  WeatherData? _weatherData;
  bool _isLoadingWeather = true;
  String? _weatherError;
  
  final CropXpertBleService _bleService = CropXpertBleService();
  double? _currentMoisture;
  double? _currentPh;
  double? _currentBattery;
  StreamSubscription? _sensorSub;

  String _selectedCity = "Kottayam";
  final TextEditingController _citySearchController = TextEditingController();

  // Popular Kerala / Indian farming cities for quick selection
  final List<String> _presetCities = [
    "Kottayam", "Kasaragod", "Kochi", "Thrissur", "Kozhikode",
    "Thiruvananthapuram", "Palakkad", "Wayanad", "Idukki", "Alappuzha",
    "Kannur", "Malappuram", "Kollam", "Pathanamthitta",
    "Bangalore", "Chennai", "Mumbai", "Delhi", "Hyderabad",
  ];

  @override
  void initState() {
    super.initState();
    _loadSavedCity();
  }

  Future<void> _loadSavedCity() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('weather_city');
    if (saved != null && saved.isNotEmpty) {
      _selectedCity = saved;
    }
    _fetchWeather();
  }

  Future<void> _saveCity(String city) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('weather_city', city);
  }

  Future<void> _fetchWeather() async {
    setState(() {
      _isLoadingWeather = true;
      _weatherError = null;
    });
    try {
      final data = _selectedCity == "📍 Current Location"
          ? await _weatherService.getLocalWeather()
          : await _weatherService.getWeatherForCity(_selectedCity);
      if (mounted) {
        setState(() {
          _weatherData = data;
          _isLoadingWeather = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _weatherError = e.toString();
          _isLoadingWeather = false;
        });
      }
    }

    _sensorSub = _bleService.soilDataStream.listen((data) {
      if (mounted) {
        setState(() {
          _currentMoisture = data.moisture;
          _currentPh = data.ph;
          _currentBattery = data.battery;
        });
      }
    });
  }

  void _showLocationPicker() {
    _citySearchController.clear();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final query = _citySearchController.text.toLowerCase();
            final filtered = _presetCities.where(
              (c) => c.toLowerCase().contains(query),
            ).toList();

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.6,
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 40, height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Select Location',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _citySearchController,
                      decoration: InputDecoration(
                        hintText: 'Search any city...',
                        prefixIcon: const Icon(Icons.search),
                        filled: true,
                        fillColor: Colors.grey.shade100,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onChanged: (_) => setModalState(() {}),
                      onSubmitted: (value) {
                        if (value.trim().isNotEmpty) {
                          _selectCity(value.trim());
                          Navigator.pop(ctx);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    // Current Location button
                    ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: Colors.blue,
                        child: Icon(Icons.my_location, color: Colors.white, size: 20),
                      ),
                      title: const Text('Current Location', style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: const Text('Use GPS to detect your area'),
                      onTap: () {
                        _selectCity("📍 Current Location");
                        Navigator.pop(ctx);
                      },
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    const Divider(),
                    // Preset cities list
                    Flexible(
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: filtered.length,
                        itemBuilder: (ctx, i) {
                          final city = filtered[i];
                          final isSelected = city == _selectedCity;
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: isSelected
                                  ? AppTheme.natureGreen
                                  : Colors.grey.shade200,
                              child: Icon(
                                Icons.location_city,
                                color: isSelected ? Colors.white : Colors.grey,
                                size: 20,
                              ),
                            ),
                            title: Text(
                              city,
                              style: TextStyle(
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                color: isSelected ? AppTheme.natureGreen : null,
                              ),
                            ),
                            trailing: isSelected
                                ? const Icon(Icons.check_circle, color: AppTheme.natureGreen)
                                : null,
                            onTap: () {
                              _selectCity(city);
                              Navigator.pop(ctx);
                            },
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _selectCity(String city) {
    setState(() {
      _selectedCity = city;
    });
    _saveCity(city);
    _fetchWeather();
  }

  @override
  void dispose() {
    _sensorSub?.cancel();
    _citySearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          TranslationService.translate('dashboard_title', widget.language),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => SettingsScreen(
                    isDarkTheme: widget.isDarkTheme,
                    onThemeChanged: widget.onThemeChanged,
                    language: widget.language,
                    onLanguageChanged: widget.onLanguageChanged,
                  ),
                ),
              );
            },
          ),
        ],
        centerTitle: false,
      ),
      body: RefreshIndicator(
        onRefresh: _fetchWeather,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ..._buildSoilAlerts(),
              const SizedBox(height: 16),
              _buildWeatherHeader(),
              const SizedBox(height: 16),
              _buildWeeklyWeatherStrip(),
              const SizedBox(height: 16),
              if (_bleService.recentHistory.isNotEmpty || _currentMoisture != null) ...[
                SensorHistoryChart(history: _bleService.recentHistory),
                const SizedBox(height: 24),
              ],
              Text(
                TranslationService.translate('explore_tools', widget.language),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.natureGreen,
                ),
              ),
              const SizedBox(height: 12),
              _buildFeatureGrid(context),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildSoilAlerts() {
    final alerts = <Widget>[];

    // Moisture alert
    if (_currentMoisture != null && _currentMoisture! < 35.0) {
      alerts.add(_buildAlertBanner(
        icon: Icons.water_drop_outlined,
        title: 'IRRIGATION RECOMMENDED',
        message: 'Soil moisture is ${_currentMoisture! < 20 ? "critical" : "low"} '
            '(${_currentMoisture!.toStringAsFixed(1)}%). '
            '${_currentMoisture! < 20 ? "Your crops need water now." : "Consider irrigating soon."}',
        colors: _currentMoisture! < 20
            ? [Colors.redAccent, Colors.red.shade700]
            : [Colors.orange, Colors.deepOrange],
        onTap: widget.onNavigateToSensors,
      ));
    }

    // pH alerts
    if (_currentPh != null) {
      if (_currentPh! < 5.5) {
        alerts.add(_buildAlertBanner(
          icon: Icons.science_outlined,
          title: 'pH TOO ACIDIC',
          message: 'Soil pH is ${_currentPh!.toStringAsFixed(1)} (below 5.5). '
              'Consider applying agricultural lime to raise pH.',
          colors: [Colors.orange.shade600, Colors.amber.shade800],
          onTap: widget.onNavigateToSensors,
        ));
      } else if (_currentPh! > 7.5) {
        alerts.add(_buildAlertBanner(
          icon: Icons.science_outlined,
          title: 'pH TOO ALKALINE',
          message: 'Soil pH is ${_currentPh!.toStringAsFixed(1)} (above 7.5). '
              'Consider applying sulfur or organic matter to lower pH.',
          colors: [Colors.purple.shade400, Colors.deepPurple.shade600],
          onTap: widget.onNavigateToSensors,
        ));
      }
    }

    // Battery alert
    if (_currentBattery != null && _currentBattery! < 20.0) {
      alerts.add(_buildAlertBanner(
        icon: Icons.battery_alert_rounded,
        title: 'SENSOR BATTERY LOW',
        message: 'Sensor battery is at ${_currentBattery!.toStringAsFixed(0)}%. '
            'Please charge or replace the battery soon.',
        colors: [Colors.grey.shade600, Colors.grey.shade800],
        onTap: widget.onNavigateToSensors,
      ));
    }

    return alerts;
  }

  Widget _buildAlertBanner({
    required IconData icon,
    required String title,
    required String message,
    required List<Color> colors,
    VoidCallback? onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: colors.first.withValues(alpha: 0.3),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: Colors.white24,
                  child: Icon(icon, color: Colors.white),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        message,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onTap != null)
                  const Icon(Icons.chevron_right, color: Colors.white70),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWeatherHeader() {
    if (_isLoadingWeather) {
      return Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: const Padding(
          padding: EdgeInsets.all(24.0),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (_weatherError != null) {
      return Card(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const Icon(Icons.cloud_off, color: Colors.orange, size: 40),
              const SizedBox(height: 8),
              Text(
                TranslationService.translate('weather_unavailable', widget.language),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: _showLocationPicker,
                    icon: const Icon(Icons.location_on, size: 16),
                    label: const Text('Change Location'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _fetchWeather,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final data = _weatherData!;
    final displayCity = _selectedCity == "📍 Current Location"
        ? data.locationName
        : _selectedCity;

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      elevation: 3,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            colors: [
              AppTheme.natureGreen.withValues(alpha: 0.85),
              AppTheme.skyBlue.withValues(alpha: 0.75),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Location row - tappable
            GestureDetector(
              onTap: _showLocationPicker,
              child: Row(
                children: [
                  const Icon(Icons.location_on, color: Colors.white, size: 18),
                  const SizedBox(width: 6),
                  Text(
                    displayCity,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.keyboard_arrow_down, color: Colors.white70, size: 20),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Change',
                      style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Temperature & condition
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _getWeatherIcon(
                  data.weekly.isNotEmpty ? data.weekly.first.iconCode : 0,
                  size: 48,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${data.temp.round()}°C',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 36,
                          fontWeight: FontWeight.bold,
                          height: 1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        data.condition,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            // Farming tip
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.lightbulb_outline, color: Colors.yellowAccent, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      data.tip,
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeeklyWeatherStrip() {
    if (_isLoadingWeather || _weatherData == null) {
      return const SizedBox(height: 80);
    }

    final weekly = _weatherData!.weekly;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4.0, bottom: 8.0),
          child: Text(
            TranslationService.translate('days_7', widget.language),
            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey),
          ),
        ),
        SizedBox(
          height: 100,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: weekly.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final day = weekly[index];
              return Container(
                width: 75,
                decoration: BoxDecoration(
                  color: widget.isDarkTheme ? Colors.grey[850] : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black12,
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      day.label,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _getWeatherIcon(day.iconCode, size: 24),
                    const SizedBox(height: 6),
                    Text(
                      '${day.maxTemp.round()}°',
                      style: const TextStyle(fontSize: 13, color: Colors.grey),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _getWeatherIcon(int code, {double size = 24}) {
    IconData icon;
    Color color;

    if (code == 0) {
      icon = Icons.wb_sunny;
      color = Colors.orangeAccent;
    } else if (code <= 3) {
      icon = Icons.wb_cloudy;
      color = Colors.blueGrey;
    } else if (code <= 48) {
      icon = Icons.blur_on;
      color = Colors.grey;
    } else if (code <= 67) {
      icon = Icons.umbrella;
      color = Colors.blue;
    } else if (code <= 82) {
      icon = Icons.beach_access;
      color = Colors.blueAccent;
    } else if (code <= 99) {
      icon = Icons.flash_on;
      color = Colors.amber;
    } else {
      icon = Icons.help_outline;
      color = Colors.grey;
    }

    return Icon(icon, size: size, color: color);
  }

  Widget _buildFeatureGrid(BuildContext context) {
    final tiles = [
      _DashboardTileData(
        label: TranslationService.translate('ai_chat', widget.language),
        icon: Icons.chat_bubble_rounded,
        color: AppTheme.natureGreen,
        onTap: widget.onNavigateToChat,
      ),
      _DashboardTileData(
        label: TranslationService.translate('nav_scan', widget.language),
        icon: Icons.camera_alt_rounded,
        color: AppTheme.skyBlue,
        onTap: widget.onNavigateToCamera,
      ),
      _DashboardTileData(
        label: TranslationService.translate('nav_marketplace', widget.language),
        icon: Icons.storefront,
        color: Colors.teal,
        onTap: widget.onNavigateToMarketplace,
      ),
      _DashboardTileData(
        label: TranslationService.translate('community', widget.language),
        icon: Icons.forum_rounded,
        color: Colors.amber,
        onTap: widget.onNavigateToCommunity,
      ),
      _DashboardTileData(
        label: TranslationService.translate('nav_jobs', widget.language),
        icon: Icons.work_rounded,
        color: Colors.purple,
        onTap: widget.onNavigateToJobs,
      ),
      _DashboardTileData(
        label: TranslationService.translate('nav_sensors', widget.language),
        icon: Icons.sensors,
        color: Colors.orange,
        onTap: widget.onNavigateToSensors,
      ),
      _DashboardTileData(
        label: TranslationService.translate('market', widget.language),
        icon: Icons.show_chart,
        color: Colors.redAccent,
        onTap: widget.onNavigateToMarket,
      ),
      _DashboardTileData(
        label: 'Research',
        icon: Icons.menu_book_rounded,
        color: Colors.indigo,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ResearchPortalScreen(language: widget.language),
            ),
          );
        },
      ),
    ];

    return GridView.builder(
      itemCount: tiles.length,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.2,
      ),
      itemBuilder: (context, index) {
        final tile = tiles[index];
        return _DashboardTile(data: tile, isDark: widget.isDarkTheme);
      },
    );
  }
}

class _DashboardTileData {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  _DashboardTileData({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}

class _DashboardTile extends StatelessWidget {
  final _DashboardTileData data;
  final bool isDark;

  const _DashboardTile({required this.data, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: data.onTap,
      borderRadius: BorderRadius.circular(20),
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
          boxShadow: isDark 
            ? null 
            : const [
                BoxShadow(
                  color: Colors.black12,
                  blurRadius: 6,
                  offset: Offset(0, 3),
                ),
              ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                backgroundColor: data.color.withValues(alpha: 0.12),
                child: Icon(data.icon, color: data.color),
              ),
              Text(
                data.label,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


