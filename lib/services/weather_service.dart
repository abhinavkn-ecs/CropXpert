import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class WeatherData {
  final double temp;
  final String condition;
  final String tip;
  final String locationName;
  final List<DailyForecast> weekly;

  WeatherData({
    required this.temp,
    required this.condition,
    required this.tip,
    required this.locationName,
    required this.weekly,
  });
}

class DailyForecast {
  final String label; // "Mon", "Tue"
  final int iconCode;
  final double maxTemp;

  DailyForecast({
    required this.label,
    required this.iconCode,
    required this.maxTemp,
  });
}

class WeatherService {
  final List<String> _dailyFarmingTips = [
    "Test your soil health every 2-3 years to optimize fertilizer use.",
    "Practice crop rotation to maintain soil fertility and break pest cycles.",
    "Early morning is the best time for irrigation to reduce water loss from evaporation.",
    "Integrated Pest Management (IPM) can reduce chemical costs and protect beneficial insects.",
    "Mulching helps retain soil moisture and suppresses weed growth.",
    "Ensure your seeds are certified and treated for better germination rates.",
    "Keep a farm journal to track weather patterns, planting dates, and yields.",
    "Use organic matter like compost to improve soil structure and water retention.",
    "Prune your fruit trees regularly to improve air circulation and fruit quality.",
    "Monitor your crops daily for early signs of pests or disease.",
  ];

  Future<Position> _determinePosition() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      // Return a specific error that the UI can catch to show instructions
      return Future.error('LOCATION_SERVICES_DISABLED');
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return Future.error('LOCATION_PERMISSION_DENIED');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return Future.error('LOCATION_PERMISSION_PERMANENTLY_DENIED');
    }

    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );
  }

  Future<WeatherData> getWeatherBySearch(String query) async {
    try {
      final locations = await locationFromAddress(query);
      if (locations.isEmpty) throw Exception('Location not found');

      final loc = locations.first;
      return _fetchWeatherWithCoords(loc.latitude, loc.longitude, query);
    } catch (e) {
      throw Exception('Search failed: $e');
    }
  }

  Future<WeatherData> getWeatherForCity(String cityName) async {
    final apiKey = dotenv.env['WEATHER_API_KEY'] ?? '';
    if (apiKey.isEmpty) {
      // Fallback to open-meteo if no key
      return getWeatherBySearch(cityName);
    }
    
    final url = Uri.parse('https://api.openweathermap.org/data/2.5/weather?q=$cityName&appid=$apiKey&units=metric');
    final response = await http.get(url);
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final temp = (data['main']['temp'] as num).toDouble();
      final conditionText = data['weather'][0]['main'];
      final iconCode = _mapOpenWeatherIcon(data['weather'][0]['icon']);
      
      final dayOfYear = int.parse(DateFormat('D').format(DateTime.now()));
      final rotateTip = _dailyFarmingTips[dayOfYear % _dailyFarmingTips.length];
      String tip = rotateTip;
      if (temp > 35) tip = "Extreme heat alert! $rotateTip Ensure adequate irrigation tonight.";

      // Fetch 5 day forecast
      final forecastUrl = Uri.parse('https://api.openweathermap.org/data/2.5/forecast?q=$cityName&appid=$apiKey&units=metric');
      final forecastRes = await http.get(forecastUrl);
      List<DailyForecast> weekly = [];
      if (forecastRes.statusCode == 200) {
        final forecastData = jsonDecode(forecastRes.body);
        final list = forecastData['list'] as List;
        Map<String, double> dailyMax = {};
        Map<String, int> dailyIcon = {};
        for (var item in list) {
          final dtTxt = item['dt_txt'] as String;
          final date = dtTxt.split(' ')[0];
          final tMax = (item['main']['temp_max'] as num).toDouble();
          if (!dailyMax.containsKey(date) || tMax > dailyMax[date]!) {
            dailyMax[date] = tMax;
            dailyIcon[date] = _mapOpenWeatherIcon(item['weather'][0]['icon']);
          }
        }
        int count = 0;
        dailyMax.forEach((dateStr, maxT) {
          if (count < 7) {
            final date = DateTime.parse(dateStr);
            weekly.add(DailyForecast(
              label: DateFormat('E').format(date),
              iconCode: dailyIcon[dateStr] ?? 0,
              maxTemp: maxT,
            ));
            count++;
          }
        });
      }

      return WeatherData(
        temp: temp,
        condition: conditionText,
        tip: tip,
        locationName: cityName,
        weekly: weekly,
      );
    }
    throw Exception('OpenWeather API Error');
  }

  int _mapOpenWeatherIcon(String icon) {
    if (icon.startsWith('01')) return 0; // Clear
    if (icon.startsWith('02') || icon.startsWith('03') || icon.startsWith('04')) return 3; // Cloudy
    if (icon.startsWith('09') || icon.startsWith('10')) return 67; // Rain
    if (icon.startsWith('11')) return 99; // Thunderstorm
    if (icon.startsWith('13')) return 77; // Snow
    if (icon.startsWith('50')) return 48; // Mist/Fog
    return 0;
  }

  Future<WeatherData> _fetchWeatherWithCoords(
    double lat,
    double lon,
    String cityName,
  ) async {
    final apiKey = dotenv.env['WEATHER_API_KEY'] ?? '';
    if (apiKey.isNotEmpty) {
      return getWeatherForCity(cityName);
    }
    
    // Fallback to open-meteo
    final url = Uri.parse(
      'https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lon&current_weather=true&daily=weathercode,temperature_2m_max,temperature_2m_min,rain_sum,uv_index_max&timezone=auto',
    );

    final response = await http.get(url);
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final current = data['current_weather'];
      final daily = data['daily'];

      final conditionCode = current['weathercode'];
      final condition = _getConditionText(conditionCode);
      final temp = (current['temperature'] as num).toDouble();

      final dayOfYear = int.parse(DateFormat('D').format(DateTime.now()));
      final rotateTip = _dailyFarmingTips[dayOfYear % _dailyFarmingTips.length];

      String tip = rotateTip;
      if (temp > 35) {
        tip =
            "Extreme heat alert! $rotateTip Ensure adequate irrigation tonight.";
      } else if (conditionCode >= 51 && conditionCode <= 67) {
        tip = "Rain expected. $rotateTip Avoid spraying chemicals today.";
      }

      final times = daily['time'] as List;
      final maxTemps = daily['temperature_2m_max'] as List;
      final codes = daily['weathercode'] as List;

      List<DailyForecast> weekly = [];
      for (int i = 0; i < 7 && i < times.length; i++) {
        final date = DateTime.parse(times[i]);
        final label = DateFormat('E').format(date);
        weekly.add(
          DailyForecast(
            label: label,
            iconCode: codes[i],
            maxTemp: (maxTemps[i] as num).toDouble(),
          ),
        );
      }

      return WeatherData(
        temp: temp,
        condition: condition,
        tip: tip,
        locationName: cityName,
        weekly: weekly,
      );
    }
    throw Exception('API Error');
  }

  Future<WeatherData> getLocalWeather() async {
    try {
      final position = await _determinePosition();

      String cityName = "My Field";
      try {
        final placemarks = await placemarkFromCoordinates(
          position.latitude,
          position.longitude,
        );
        if (placemarks.isNotEmpty) {
          final place = placemarks.first;
          cityName =
              place.locality ?? place.subAdministrativeArea ?? "My Field";
        }
      } catch (e) {
        print('Geocoding error: $e');
      }

      return await _fetchWeatherWithCoords(
        position.latitude,
        position.longitude,
        cityName,
      );
    } catch (e) {
      print('Location error: $e — falling back to Kottayam');
      // Fallback: if GPS fails, show weather for Kottayam
      return await getWeatherForCity('Kottayam');
    }
  }

  String _getConditionText(int code) {
    if (code == 0) return 'Clear Sky';
    if (code <= 3) return 'Partly Cloudy';
    if (code <= 48) return 'Fog';
    if (code <= 57) return 'Drizzle';
    if (code <= 67) return 'Rain';
    if (code <= 77) return 'Snow';
    if (code <= 82) return 'Showers';
    if (code <= 99) return 'Thunderstorm';
    return 'Unknown';
  }
}
