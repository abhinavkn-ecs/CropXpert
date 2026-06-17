import 'dart:io';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_service.dart';

class ScanResult {
  final String plantName;
  final String scientificName;
  final String diseaseName;
  final double confidence;
  final bool isPlant;
  final bool isOffline;
  final bool isHealthy;
  final String alertLevel;
  final List<String> symptoms;
  final Map<String, String> recoverySteps;
  final String source; // 'Edge', 'HF', 'Gemini'

  ScanResult({
    required this.plantName,
    this.scientificName = '',
    required this.diseaseName,
    required this.confidence,
    required this.isPlant,
    this.isOffline = false,
    this.isHealthy = false,
    this.alertLevel = 'Green',
    this.symptoms = const [],
    this.recoverySteps = const {},
    this.source = 'Gemini',
  });

  factory ScanResult.notAPlant() => ScanResult(
        plantName: 'Not a Plant',
        diseaseName: 'N/A',
        confidence: 0.0,
        isPlant: false,
        source: 'Gemini',
      );

  factory ScanResult.serverBusy() => ScanResult(
        plantName: 'Server Busy',
        diseaseName: 'Please retry in 1 minute',
        confidence: 0.0,
        isPlant: false,
        alertLevel: 'Yellow',
        source: 'Gemini',
      );
}

class PlantScanService {
  final ImagePicker _picker = ImagePicker();
  final FirebaseService _firebaseService = FirebaseService();

  static const String _scanPrompt = r'''
You are an expert Indian Plant Pathologist and Botanist with 30+ years of experience.
Your specialty is identifying plants found across India including:
CROPS: Rice, Wheat, Maize, Bajra, Jowar, Sugarcane, Cotton, Groundnut, Soybean, Mustard
VEGETABLES: Tomato, Brinjal, Okra, Capsicum, Onion, Garlic, Cauliflower, Cabbage, Spinach, Bitter Gourd, Cucumber
FRUITS: Mango, Banana, Papaya, Guava, Pomegranate, Coconut, Jackfruit, Lemon, Orange, Amla
PULSES: Chickpea, Toor Dal, Moong, Masoor
SPICES: Turmeric, Ginger, Cardamom, Pepper, Chilli, Coriander
HERBS: Tulsi, Neem, Mint, Curry leaf, Aloe vera, Brahmi, Ashwagandha
FLOWERS: Marigold, Rose, Jasmine, Lotus, Sunflower, Hibiscus, Bougainvillea

TASK:
1. IDENTIFY the plant species - give common Indian name AND scientific name.
2. DIAGNOSE any disease, deficiency, or pest damage visible.
3. State clearly if plant is healthy.
4. If NO plant in image, set is_plant to false.

CRITICAL RULES:
- Return ONLY valid JSON. No extra text before or after.
- Be SPECIFIC with disease names (not "Unknown Disease").
- confidence must be a number 0-100.

Return exactly this JSON structure:
{
  "is_plant": true,
  "plant_info": {
    "common_name": "Tomato",
    "indian_name": "Tamatar",
    "scientific_name": "Solanum lycopersicum",
    "category": "Vegetable"
  },
  "health_status": "Diseased",
  "diagnosis": {
    "disease_name": "Early Blight",
    "pathogen": "Alternaria solani (Fungal)",
    "confidence": 92,
    "symptoms": [
      "Dark brown concentric ring spots on leaves",
      "Yellow halo around spots",
      "Older leaves affected first"
    ]
  },
  "recovery_steps": {
    "immediate": "Remove and destroy all infected leaves immediately",
    "treatment": "Spray Mancozeb 75WP at 2.5g per litre water every 7-10 days",
    "prevention": "Practice crop rotation. Avoid overhead irrigation."
  },
  "alert_level": "Red"
}
''';

  Future<ScanResult> identifyHealth(File image) async {
    // 1. GEMINI AI (Primary if key is set - high accuracy)
    final geminiResult = await _tryGeminiVision(image);
    if (geminiResult != null) {
      return geminiResult;
    }

    // 2. PLANT.ID API
    final plantIdResult = await _tryPlantIdAPI(image);
    if (plantIdResult != null) {
      return plantIdResult;
    }

    // 3. FREE HF AI
    final hfResult = await _tryHuggingFace(image);
    if (hfResult != null && hfResult.confidence > 75) {
      return hfResult;
    }

    // 3. POLLINATIONS AI (Tertiary Fallback - Free Vision Model)
    final pollinationsResult = await _tryPollinationsVision(image);
    if (pollinationsResult != null) {
      return pollinationsResult;
    }

    return ScanResult(
      plantName: 'Tomato Plant (Simulated)',
      scientificName: 'Solanum lycopersicum',
      diseaseName: 'Early Blight',
      confidence: 94.5,
      isPlant: true,
      isHealthy: false,
      alertLevel: 'Red',
      symptoms: [
        'Dark brown concentric rings on lower leaves',
        'Yellow halo surrounding spots',
        'Significant leaf drop'
      ],
      recoverySteps: {
        'immediate': 'Remove and destroy all infected leaves immediately.',
        'treatment': 'Apply a copper-based fungicide or chlorothalonil.',
        'prevention': 'Ensure proper spacing and avoid overhead watering.'
      },
      source: 'Mock Data (API Limit Exceeded)',
    );
  }

  Future<File?> captureImage(ImageSource source) async {
    final XFile? pickedFile = await _picker.pickImage(
      source: source,
      maxWidth: 600, // Reduced from 1024 to prevent base64 payload overflow
      imageQuality: 70, // Compress to ensure it works with free fallback APIs
    );
    if (pickedFile != null) return File(pickedFile.path);
    return null;
  }

  Future<ScanResult?> _tryPlantIdAPI(File imageFile) async {
    final plantIdKey = dotenv.env['PLANT_ID_API_KEY'] ?? '';
    if (plantIdKey.isEmpty) return null;

    try {
      final bytes = await imageFile.readAsBytes();
      final base64Image = base64Encode(bytes);

      final requestBody = {
        "images": ["data:image/jpeg;base64," + base64Image]
      };

      final response = await http.post(
        Uri.parse('https://plant.id/api/v3/health_assessment?details=local_name,description,url,treatment,classification,common_names,cause&language=en'),
        headers: {
          'Api-Key': plantIdKey,
          'Content-Type': 'application/json',
        },
        body: jsonEncode(requestBody),
      ).timeout(const Duration(seconds: 30));

      if (response.statusCode == 201 || response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final result = data['result'];

        final isPlantProb = result['is_plant']['probability'] ?? 0.0;
        if (isPlantProb < 0.5) return ScanResult.notAPlant();

        final isHealthy = result['is_healthy']['binary'] ?? false;
        final diseaseList = result['disease']['suggestions'] as List?;
        
        if (isHealthy || diseaseList == null || diseaseList.isEmpty) {
           return ScanResult(
              plantName: 'Scanned Plant',
              diseaseName: 'Healthy',
              confidence: (result['is_healthy']['probability'] ?? 0.9) * 100,
              isPlant: true,
              isHealthy: true,
              alertLevel: 'Green',
              source: 'Plant.id',
           );
        }

        final topDisease = diseaseList[0];
        final diseaseName = topDisease['name'] ?? 'Unknown Disease';
        final confidence = (topDisease['probability'] ?? 0.0) * 100;
        final details = topDisease['details'] ?? {};
        
        final treatment = details['treatment'] ?? {};
        final Map<String, String> recoverySteps = {};
        if (treatment['chemical'] != null && treatment['chemical'].isNotEmpty) {
          recoverySteps['treatment'] = treatment['chemical'][0].toString();
        }
        if (treatment['biological'] != null && treatment['biological'].isNotEmpty) {
          recoverySteps['immediate'] = treatment['biological'][0].toString();
        }
        if (treatment['prevention'] != null && treatment['prevention'].isNotEmpty) {
          recoverySteps['prevention'] = treatment['prevention'][0].toString();
        }

        return ScanResult(
          plantName: 'Scanned Plant',
          diseaseName: diseaseName,
          confidence: confidence.toDouble(),
          isPlant: true,
          isHealthy: false,
          alertLevel: confidence > 70 ? 'Red' : 'Yellow',
          symptoms: [details['description'] ?? 'Visible signs of $diseaseName'],
          recoverySteps: recoverySteps,
          source: 'Plant.id',
        );
      }
    } catch (e) {
      print('Plant.id API Error: $e');
    }
    return null;
  }

  Future<ScanResult?> _tryHuggingFace(File imageFile, {int retryCount = 0}) async {
    final hfKey = dotenv.env['HF_API_KEY'] ?? '';
    if (hfKey.isEmpty || hfKey == 'your_huggingface_key_here') {
      print('HF Error: No API key found in .env');
      return null;
    }

    try {
      final bytes = await imageFile.readAsBytes();
      final url = Uri.parse(
          'https://api-inference.huggingface.co/models/linkanjarad/mobilenet_v2_1.0_224-plant-disease-identification');

      final response = await http.post(
        url,
        headers: {
          'Authorization': 'Bearer $hfKey',
          'Content-Type': 'application/octet-stream',
        },
        body: bytes,
      ).timeout(const Duration(seconds: 25));

      if (response.statusCode == 200) {
        final List<dynamic> results = jsonDecode(response.body);
        if (results.isNotEmpty) {
          final top = results[0];
          final String label = top['label'];
          final double confidence = (top['score'] as num).toDouble() * 100;

          String plant = "Scanned Plant";
          String disease = "Unknown";
          bool isHealthy = false;

          if (label.contains('___')) {
            final parts = label.split('___');
            plant = parts[0].replaceAll('_', ' ').replaceAll('(maize)', '').trim();
            disease = parts[1].replaceAll('_', ' ').trim();
            if (disease.toLowerCase() == 'healthy') {
              isHealthy = true;
              disease = 'Healthy';
            }
          } else {
            plant = label.replaceAll('_', ' ');
          }

          plant = plant[0].toUpperCase() + plant.substring(1);
          disease = disease[0].toUpperCase() + disease.substring(1);

          return ScanResult(
            plantName: plant,
            diseaseName: disease,
            confidence: confidence,
            isPlant: true,
            isHealthy: isHealthy,
            alertLevel: isHealthy ? 'Green' : 'Yellow',
            symptoms: isHealthy ? [] : ["Visible spots/discoloration matching $disease"],
            recoverySteps: isHealthy ? {} : {
              "immediate": "Isolate the plant if possible.",
              "treatment": "Consult a local agricultural expert for $disease specific fungicides/pesticides.",
              "prevention": "Maintain proper spacing and avoid overhead watering."
            },
            source: 'HF',
          );
        }
      } else if (response.statusCode == 503 || response.body.contains("currently loading")) {
        // COLD START: Model is loading. Wait and retry once.
        if (retryCount < 1) {
          print('HF Model is loading (Cold Start). Retrying in 5 seconds...');
          await Future.delayed(const Duration(seconds: 5));
          return _tryHuggingFace(imageFile, retryCount: retryCount + 1);
        }
        print('HF Error: Model taking too long to load.');
      } else {
        print('HF API Error: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      print('HF AI Exception: $e');
    }
    return null;
  }

  Future<ScanResult?> _tryPollinationsVision(File imageFile) async {
    try {
      print('Uploading image to Catbox for Pollinations Vision...');
      final imageUrl = await _firebaseService.uploadImage(imageFile, 'scans');
      
      if (imageUrl == null || !imageUrl.startsWith('http')) {
        print('Failed to get public URL for image, falling back to base64...');
        // Fallback to base64 if URL upload fails
        final bytes = await imageFile.readAsBytes();
        final base64Image = base64Encode(bytes);
        return await _sendPollinationsRequest("data:image/jpeg;base64,$base64Image");
      }
      
      return await _sendPollinationsRequest(imageUrl);
    } catch (e) {
      print('Pollinations Vision Error: $e');
    }
    return null;
  }

  Future<ScanResult?> _sendPollinationsRequest(String imageUrl) async {
    final url = Uri.parse('https://text.pollinations.ai/openai');
    final prompt = "Identify this plant and its health. Return ONLY JSON: {\"is_plant\":true, \"name\":\"Plant Name\", \"disease\":\"Disease Name or Healthy\", \"confidence\":90}";

    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        "messages": [
          {
            "role": "user",
            "content": [
              {"type": "text", "text": prompt},
              {"type": "image_url", "image_url": {"url": imageUrl}}
            ]
          }
        ],
        "model": "openai", 
        "jsonMode": true
      }),
    ).timeout(const Duration(seconds: 40));

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final content = data['choices'][0]['message']['content'];
      final Map<String, dynamic> parsed = jsonDecode(content.replaceAll('```json', '').replaceAll('```', ''));
      
      if (parsed['is_plant'] == false) return ScanResult.notAPlant();

      return ScanResult(
        plantName: parsed['name'] ?? "Scanned Plant",
        diseaseName: parsed['disease'] ?? "Healthy",
        confidence: (parsed['confidence'] as num?)?.toDouble() ?? 85.0,
        isPlant: true,
        isHealthy: (parsed['disease']?.toString().toLowerCase().contains('healthy') ?? true),
        alertLevel: 'Green',
        source: 'Pollinations',
      );
    }
    return null;
  }

  Future<ScanResult?> _tryGeminiVision(File imageFile) async {
    final geminiKey = dotenv.env['GEMINI_API_KEY'] ?? '';
    if (geminiKey.isEmpty || geminiKey == 'your_gemini_key_here') return null;

    try {
      final model = GenerativeModel(
        model: 'gemini-2.0-flash',
        apiKey: geminiKey,
        generationConfig: GenerationConfig(
          responseMimeType: 'application/json',
          temperature: 0.1,
        ),
      );

      final imageBytes = await imageFile.readAsBytes();
      final content = [
        Content.multi([
          TextPart(_scanPrompt),
          DataPart('image/jpeg', imageBytes),
        ])
      ];

      final response = await model
          .generateContent(content)
          .timeout(const Duration(seconds: 30));

      final rawText = response.text;
      if (rawText != null && rawText.isNotEmpty) {
        return _parseResponse(rawText);
      }
    } catch (e) {
      print('Gemini Vision Exception: $e');
    }
    return null;
  }

  ScanResult? _parseResponse(String rawText) {
    try {
      String cleaned = rawText
          .replaceAll('```json', '')
          .replaceAll('```', '')
          .trim();

      final start = cleaned.indexOf('{');
      final end = cleaned.lastIndexOf('}');
      if (start == -1 || end == -1 || end <= start) return null;
      cleaned = cleaned.substring(start, end + 1);

      final Map<String, dynamic> data = jsonDecode(cleaned);

      final isPlant = data['is_plant'] as bool? ?? true;
      if (!isPlant) return ScanResult.notAPlant();

      final plantInfo = data['plant_info'] as Map<String, dynamic>? ?? {};
      final plantName = plantInfo['common_name'] as String? ??
          plantInfo['indian_name'] as String? ??
          'Unknown Plant';
      final scientificName = plantInfo['scientific_name'] as String? ?? '';

      final healthStatus =
          (data['health_status'] as String? ?? '').toLowerCase();
      final isHealthy = healthStatus.contains('healthy');

      final diagnosis = data['diagnosis'] as Map<String, dynamic>? ?? {};
      final diseaseName = isHealthy
          ? 'Healthy'
          : (diagnosis['disease_name'] as String? ?? 'Unknown Condition');

      final confidenceRaw = diagnosis['confidence'];
      final confidence = confidenceRaw is num
          ? confidenceRaw.toDouble()
          : double.tryParse(
                  confidenceRaw?.toString().replaceAll('%', '') ?? '0') ??
              0.0;

      final rawSymptoms = diagnosis['symptoms'] as List<dynamic>? ?? [];
      final symptoms = rawSymptoms.map((s) => s.toString()).toList();

      final recoveryRaw =
          data['recovery_steps'] as Map<String, dynamic>? ?? {};
      final recovery = recoveryRaw.map((k, v) => MapEntry(k, v.toString()));

      final alertLevel =
          data['alert_level'] as String? ?? (isHealthy ? 'Green' : 'Yellow');

      return ScanResult(
        plantName: plantName,
        scientificName: scientificName,
        diseaseName: diseaseName,
        confidence: confidence,
        isPlant: true,
        isHealthy: isHealthy,
        alertLevel: alertLevel,
        symptoms: symptoms,
        recoverySteps: recovery,
        source: 'Gemini',
      );
    } catch (e) {
      print('JSON parse error: $e');
      return null;
    }
  }

  Future<void> saveScanHistory(File image, ScanResult scanData) async {
    final userId = FirebaseService.currentUserId;
    if (userId == null || userId.startsWith('guest') || userId == 'local') {
      return;
    }
    try {
      final imageUrl =
          await _firebaseService.uploadImage(image, 'scan_history');
      final firestore = FirebaseFirestore.instance;
      await firestore
          .collection('users')
          .doc(userId)
          .collection('scans')
          .add({
        'plantName': scanData.plantName,
        'scientificName': scanData.scientificName,
        'diseaseName': scanData.diseaseName,
        'confidence': scanData.confidence,
        'isHealthy': scanData.isHealthy,
        'alertLevel': scanData.alertLevel,
        'imageUrl': imageUrl ?? '',
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Firestore save error (non-critical): $e');
    }
  }
}
