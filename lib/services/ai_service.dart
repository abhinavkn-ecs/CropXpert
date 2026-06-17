import 'dart:io';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

class AIService {
  static const String _systemInstructions =
      "You are CropXpert AI, a globally recognized expert in Agronomy and Plant Pathology. Provide smart, direct, and elite advice.\n"
      "- **Ultra-Concise**: Maximum 2 sentences. Be blunt and efficient. No 'Hope this helps' or 'Please note'.\n"
      "- **No Signatures**: Never end with a signature, link, or generic closing.\n"
      "- **Direct Answers**: Answer the user's query immediately.\n"
      "- **Currency (INR)**: ALWAYS quote prices, costs, and wages in Indian Rupees (₹ / INR). NEVER use Dollars (\$) or USD.\n"
      "- **Clean Formatting**: Use ### Headings and • Bullet Points only if needed. Keep it extremely brief.\n"
      "- **AI Navigation**: Append exactly one command at the END of your message ONLY if relevant: [NAVIGATE:MARKETPLACE] or [NAVIGATE:JOBS] or [NAVIGATE:DASHBOARD] or [NAVIGATE:SCAN] or [NAVIGATE:SENSORS] or [NAVIGATE:MARK_DATA].";

  String _cleanResponse(String text) {
    if (text.isEmpty) return text;
    final patterns = [
      RegExp(r'Need proxies cheaper than.*?https?://\S+', dotAll: true, caseSensitive: false),
      RegExp(r'https?://api\.airforce\S*', caseSensitive: false),
      RegExp(r'https?://discord\.gg/airforce\S*', caseSensitive: false),
      RegExp(r'\n+.*?(Proxies|Cheaper|Market|discord).*?\n*', caseSensitive: false),
      RegExp(r'(Hope this helps|Please note|Feel free to|Let me know).*', caseSensitive: false),
    ];
    
    String clean = text;
    for (var pattern in patterns) {
      clean = clean.replaceAll(pattern, '');
    }

    // Remove ALL http/https links as requested
    clean = clean.replaceAll(RegExp(r'https?://[^\s\]\)]+'), '');
    
    return clean.trim();
  }

  AIService();

  // ─────────────────────────────────────────────────────────────────────────
  // HELPER: Build language-aware prompt
  // ─────────────────────────────────────────────────────────────────────────
  String _languageName(String code) {
    if (code == 'hi') return 'Hindi';
    if (code == 'ml') return 'Malayalam';
    return 'English';
  }

  String _buildPrompt(String text, String? context, String language) {
    final lang = _languageName(language);
    return "System Knowledge: $_systemInstructions\n\n"
        "IMPORTANT: The user has selected $lang as their preferred language. "
        "You MUST respond ONLY in $lang. Keep the tone helpful and professional.\n\n"
        "${(context != null && context.trim().isNotEmpty) ? 'Context (Job listings & app data):\n$context\n\n' : ''}"
        "User Message: $text";
  }

  // ─────────────────────────────────────────────────────────────────────────
  // LAYER 1: Gemini 2.0-flash (Primary API)
  // ─────────────────────────────────────────────────────────────────────────
  // This is the primary AI engine used for text and vision analysis.
  // Requires GEMINI_API_KEY from Google AI Studio.
  Future<String?> _tryGemini(String prompt) async {
    final geminiKey = dotenv.env['GEMINI_API_KEY'] ?? '';
    if (geminiKey.isEmpty || geminiKey == 'your_gemini_key_here') return null;
    try {
      final model = GenerativeModel(model: 'gemini-2.0-flash', apiKey: geminiKey);
      final response = await model
          .generateContent([Content.text(prompt)])
          .timeout(const Duration(seconds: 15));
      final result = response.text?.trim();
      if (result != null && result.isNotEmpty) return result;
    } catch (_) {}
    return null;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // LAYER 2 & 3: Airforce API (Fallback API Tier 1)
  // ─────────────────────────────────────────────────────────────────────────
  // Used when Gemini is unavailable or rate-limited.
  // Provides access to various models like llama-4-scout and claude-3-7.
  Future<String?> _tryAirforce(String text, String? context, String language, String model) async {
    try {
      final lang = _languageName(language);
      final sysPrompt = "$_systemInstructions\n\nALWAYS respond ONLY in $lang. NEVER include ANY links or URLs.";
      final messages = [
        {"role": "system", "content": sysPrompt},
        if (context != null && context.isNotEmpty)
          {"role": "system", "content": "Context: $context"},
        {"role": "user", "content": text}
      ];

      final response = await http
          .post(
            Uri.parse('https://api.airforce/v1/chat/completions'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({"model": model, "messages": messages}),
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final content = data['choices']?[0]?['message']?['content'];
        if (content != null && content.toString().trim().isNotEmpty) {
          return _cleanResponse(content.toString().trim());
        }
      }
    } catch (_) {}
    return null;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // VISION HELPERS: Airforce & Pollinations
  // ─────────────────────────────────────────────────────────────────────────
  
  Future<String?> _tryAirforceVision(File imageFile, String prompt, String language) async {
    return await _tryAirforceVisionModel(imageFile, prompt, language, "chatgpt-4o-latest");
  }

  Future<String?> _tryAirforceVisionModel(File imageFile, String prompt, String language, String model) async {
    try {
      final imageBytes = await imageFile.readAsBytes();
      final base64Image = base64Encode(imageBytes);
      final dataUrl = "data:image/jpeg;base64,$base64Image";

      final messages = [
        {
          "role": "user",
          "content": [
            {"type": "text", "text": prompt},
            {
              "type": "image_url",
              "image_url": {"url": dataUrl}
            }
          ]
        }
      ];

      final response = await http
          .post(
            Uri.parse('https://api.airforce/v1/chat/completions'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              "model": model,
              "messages": messages,
              "temperature": 0.2,
            }),
          )
          .timeout(const Duration(seconds: 45));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final content = data['choices']?[0]?['message']?['content']?.toString();
        if (content != null && content.trim().isNotEmpty) {
          return content.trim();
        }
      }
    } catch (_) {}
    return null;
  }

  Future<String?> _tryPollinationsVision(File imageFile, String prompt) async {
    try {
      final imageBytes = await imageFile.readAsBytes();
      final base64Image = base64Encode(imageBytes);
      
      final body = jsonEncode({
        "messages": [
          {
            "role": "user",
            "content": [
              {"type": "text", "text": prompt},
              {
                "type": "image_url",
                "image_url": {"url": "data:image/jpeg;base64,$base64Image"}
              }
            ]
          }
        ],
        "model": "openai",
        "jsonMode": true
      });

      final response = await http.post(
        Uri.parse('https://text.pollinations.ai/openai'),
        headers: {'Content-Type': 'application/json'},
        body: body,
      ).timeout(const Duration(seconds: 40));

      if (response.statusCode == 200) {
        return response.body.trim();
      }
    } catch (_) {}
    return null;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // LAYER 4: Pollinations AI (Fallback API Tier 2)
  // ─────────────────────────────────────────────────────────────────────────
  // Final fallback layer for text generation. 
  // Offers free unrestricted access but may vary in quality.
  Future<String?> _tryPollinations(String text, String language) async {
    try {
      final lang = _languageName(language);
      final encoded = Uri.encodeComponent(
        "$_systemInstructions\n\nALWAYS respond ONLY in $lang.\n\nUser: $text",
      );
      final response = await http
          .get(Uri.parse('https://text.pollinations.ai/$encoded'))
          .timeout(const Duration(seconds: 20));
      if (response.statusCode == 200) {
        return _cleanResponse(response.body.trim());
      }
    } catch (_) {}
    return null;
  }

  // ─────────────────────────────────────────────────────────────────────────
  // PUBLIC: sendMessage
  // ─────────────────────────────────────────────────────────────────────────
  Future<String> sendMessage(
    String text, {
    String? context,
    String language = 'en',
  }) async {
    final prompt = _buildPrompt(text, context, language);

    final geminiResult = await _tryGemini(prompt);
    if (geminiResult != null) return geminiResult;

    final airforceResult1 = await _tryAirforce(text, context, language, 'llama-4-scout');
    if (airforceResult1 != null) return airforceResult1;

    final airforceResult2 = await _tryAirforce(text, context, language, 'claude-3-7-ch-exp');
    if (airforceResult2 != null) return airforceResult2;

    final pollinationsResult = await _tryPollinations(text, language);
    if (pollinationsResult != null) return _cleanResponse(pollinationsResult);

    return "The AI server is currently busy due to heavy traffic. Please try again in 1 minute.";
  }

  // ─────────────────────────────────────────────────────────────────────────
  // PUBLIC: sendMessageWithImage
  // ─────────────────────────────────────────────────────────────────────────
  Future<String> sendMessageWithImage(
    String text,
    File? imageFile, {
    String? context,
    String language = 'en',
  }) async {
    if (imageFile == null) {
      return sendMessage(text, context: context, language: language);
    }

    final geminiKey = dotenv.env['GEMINI_API_KEY'] ?? '';
    final lang = _languageName(language);

    final prompt =
        "System Knowledge: $_systemInstructions\n\n"
        "IMPORTANT: Respond ONLY in $lang.\n\n"
        "${(context != null && context.trim().isNotEmpty) ? 'Context:\n$context\n\n' : ''}"
        "User Message: $text\n\nPlease analyze the attached image.";

    if (geminiKey.isNotEmpty && geminiKey != 'your_gemini_key_here') {
      try {
        final model = GenerativeModel(model: 'gemini-2.0-flash', apiKey: geminiKey);
        final imageBytes = await imageFile.readAsBytes();
        final content = [
          Content.multi([TextPart(prompt), DataPart('image/jpeg', imageBytes)]),
        ];
        final response = await model.generateContent(content).timeout(const Duration(seconds: 15));
        final result = response.text?.trim();
        if (result != null && result.isNotEmpty) {
          return _cleanResponse(result);
        }
      } catch (_) {}
    }

    final pollinationsResult = await _tryPollinationsVision(imageFile, prompt);
    if (pollinationsResult != null) return _cleanResponse(pollinationsResult);

    final fallbackText = "The user has shared an image and asks: $text. Provide helpful advice based on this query.";
    return sendMessage(fallbackText, context: context, language: language);
  }

  // ─────────────────────────────────────────────────────────────────────────
  // PUBLIC: analyzeCropImage — Vision scan with triple fallback
  // ─────────────────────────────────────────────────────────────────────────
  Future<String> analyzeCropImage(File imageFile, {String language = 'en'}) async {
    final geminiKey = dotenv.env['GEMINI_API_KEY'] ?? '';

    final analysisPrompt = '''Role: You are the CropXpert Elite Plant Pathologist. 
Data Set: Access your internal database of 10,000+ global plant diseases and pest patterns (Rice, Wheat, Maize, Cotton, Chillies, Tomato, etc.).

Step 1: Identify Plant & Variety.
Step 2: Cross-reference 'Data Set' for leaf spot patterns, discoloration, or infestation.
Step 3: Generate high-precision diagnosis.

CRITICAL: Return ONLY valid JSON in $language.
Format:
{
  "plant_info": {"name": "Common Name", "scientific": "Scientific Name"},
  "health_status": "Healthy / Diseased",
  "diagnosis": {"issue": "Disease Name (from dataset)", "confidence": "98%", "symptoms": ["Specific visual data points"]},
  "recovery_steps": {"step_1": "Quick fix", "step_2": "Treatment", "step_3": "Prevention"},
  "alert_level": "Green/Yellow/Red"
}''';

    // 1. Try Gemini vision (Primary)
    if (geminiKey.isNotEmpty && geminiKey != 'your_gemini_key_here') {
      try {
        final model = GenerativeModel(model: 'gemini-2.0-flash', apiKey: geminiKey);
        final imageBytes = await imageFile.readAsBytes();
        final content = [
          Content.multi([TextPart(analysisPrompt), DataPart('image/jpeg', imageBytes)]),
        ];
        final response = await model.generateContent(content).timeout(const Duration(seconds: 25));
        final result = response.text;
        if (result != null && result.isNotEmpty) {
          return _cleanScanResult(result);
        }
      } catch (_) {}
    }

    // 2. Try Pollinations Vision (Backup Tier 1)
    final pollinationsResult = await _tryPollinationsVision(imageFile, analysisPrompt);
    if (pollinationsResult != null && pollinationsResult.isNotEmpty) {
      return _cleanScanResult(pollinationsResult);
    }

    // 3. Try Airforce Vision (Backup Tier 2)
    final airforceResult = await _tryAirforceVision(imageFile, analysisPrompt, language);
    if (airforceResult != null) {
      return _cleanScanResult(airforceResult);
    }

    // Offline JSON Fallback
    return jsonEncode({
      "plant_info": {"name": "Server Busy", "scientific": "Heavy Traffic"},
      "health_status": "Retry in 1 min",
      "diagnosis": {"issue": "Server capacity exceeded", "confidence": "0%", "symptoms": ["High demand"]},
      "recovery_steps": {"step_1": "Wait 60 seconds", "step_2": "Try a clearer photo", "step_3": "Check connection"},
      "alert_level": "Yellow"
    });
  }

  String _cleanScanResult(String result) {
    String cleaned = result.replaceAll('```json', '').replaceAll('```', '').trim();
    int firstBrace = cleaned.indexOf('{');
    int lastBrace = cleaned.lastIndexOf('}');
    if (firstBrace != -1 && lastBrace != -1 && lastBrace > firstBrace) {
      cleaned = cleaned.substring(firstBrace, lastBrace + 1);
    }
    // FIX: Do NOT use _cleanResponse here. 
    // _cleanResponse strips entire lines matching "Market" or "proxies", 
    // which breaks the JSON output entirely if those words appear in the AI diagnosis.
    return cleaned;
  }

  Future<String?> generateWeatherAdvice(String weatherData, String language) async {
    try {
      final prompt = "You are a farming weather expert. Based on this data, give 2 short farming tips in ${_languageName(language)}:\n$weatherData";
      return await sendMessage(prompt, language: language);
    } catch (_) {
      return null;
    }
  }
}
