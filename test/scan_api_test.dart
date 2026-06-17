import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:cropxpert/services/plant_scan_service.dart';

void main() {
  setUpAll(() async {
    // Load .env keys
    dotenv.testLoad(fileInput: File('.env').readAsStringSync());
    print("Env loaded keys:");
    print("GEMINI_API_KEY: ${dotenv.env['GEMINI_API_KEY']?.substring(0, 5)}...");
    print("HF_API_KEY: ${dotenv.env['HF_API_KEY']?.substring(0, 5)}...");
    print("PLANT_ID_API_KEY: ${dotenv.env['PLANT_ID_API_KEY']?.substring(0, 5)}...");
  });

  test('Test identifyHealth API fallback flow', () async {
    final service = PlantScanService();
    final file = File('assets/icon.png');
    
    expect(file.existsSync(), isTrue, reason: "assets/icon.png should exist");
    
    print("Starting identifyHealth call...");
    try {
      final result = await service.identifyHealth(file);
      print("Scan result retrieved successfully!");
      print("Plant Name: ${result.plantName}");
      print("Disease Name: ${result.diseaseName}");
      print("Confidence: ${result.confidence}");
      print("Healthy: ${result.isHealthy}");
      print("Source: ${result.source}");
    } catch (e, stack) {
      print("CRITICAL: identifyHealth threw an exception: $e");
      print(stack);
      fail("identifyHealth failed with exception: $e");
    }
  });
}
