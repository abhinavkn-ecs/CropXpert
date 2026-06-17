import 'dart:io';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_tts/flutter_tts.dart';
import '../services/translation_service.dart';
import '../services/ai_service.dart';
import '../services/firebase_service.dart';
import '../theme/app_theme.dart';
import '../config/app_config.dart';

class ChatScreen extends StatefulWidget {
  final AIService aiService;
  final String language;
  final ValueChanged<String>? onNavigate;
  final String? initialQuery;

  const ChatScreen({
    super.key,
    required this.aiService,
    required this.language,
    this.onNavigate,
    this.initialQuery,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<Message> _messages = [];
  bool _isLoading = false;
  FirebaseService? _firebaseService;

  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _flutterTts = FlutterTts();
  bool _isListening = false;
  File? _image;
  final ImagePicker _picker = ImagePicker();
  bool _isTtsEnabled = false;

  @override
  void initState() {
    super.initState();
    if (AppConfig.enableAiJobContext) {
      _firebaseService = FirebaseService();
    }
    _initTts();
    
    _checkVoicePreference();

    _loadChatHistory();

    // Auto-send initial query from scan results or other sources
    if (widget.initialQuery != null && widget.initialQuery!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _controller.text = widget.initialQuery!;
        _sendMessage();
      });
    }
  }

  Future<void> _loadChatHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final historyList = prefs.getStringList('chat_history');
    if (historyList != null) {
      setState(() {
        _messages.clear();
        for (var msgStr in historyList) {
          try {
            _messages.add(Message.fromJson(jsonDecode(msgStr)));
          } catch (e) {
            print('Error decoding message: $e');
          }
        }
      });
      // Scroll to bottom after loading
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToBottom();
      });
    }
  }

  Future<void> _saveChatHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final historyList = _messages.map((m) => jsonEncode(m.toJson())).toList();
    // Keep last 100 messages to prevent infinite growth
    if (historyList.length > 100) {
      historyList.removeRange(0, historyList.length - 100);
    }
    await prefs.setStringList('chat_history', historyList);
  }

  Future<void> _checkVoicePreference() async {
    final prefs = await SharedPreferences.getInstance();
    final isVoiceEnabled = prefs.getBool('aiVoiceEnabled');
    
    if (isVoiceEnabled == null) {
      // Not asked yet, show dialog
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _askForVoicePreference();
      });
    } else {
      // Already set, apply without asking
      _setVoicePreference(isVoiceEnabled, savePref: false);
    }
  }

  void _askForVoicePreference() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          backgroundColor: isDark ? const Color(0xFF2C2C2C) : Colors.white,
          title: Row(
            children: [
              CircleAvatar(
                backgroundColor: AppTheme.natureGreen.withValues(alpha: 0.1),
                child: const Icon(Icons.record_voice_over, color: AppTheme.natureGreen),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  TranslationService.translate('voice_assistant', widget.language),
                  style: TextStyle(
                    fontSize: 18, 
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            TranslationService.translate('ask_voice', widget.language),
            style: TextStyle(fontSize: 16, color: isDark ? Colors.white70 : Colors.black87),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _setVoicePreference(false);
              },
              child: Text(
                TranslationService.translate('no', widget.language),
                style: const TextStyle(color: Colors.grey, fontSize: 16),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.natureGreen,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              ),
              onPressed: () {
                Navigator.of(context).pop();
                _setVoicePreference(true);
              },
              child: Text(
                TranslationService.translate('yes', widget.language),
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
            ),
          ],
        );
      },
    );
  }

  void _setVoicePreference(bool enable, {bool savePref = true}) async {
    if (savePref) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('aiVoiceEnabled', enable);
    }

    if (mounted) {
      setState(() {
        _isTtsEnabled = enable;
        
        if (_messages.isEmpty) {
          _messages.add(
            Message(
              text: TranslationService.translate('ai_welcome', widget.language),
              isUser: false,
            ),
          );
        }
      });
      _scrollToBottom();
      
      if (enable && _messages.isNotEmpty) {
        String cleanMsg = _cleanTextForTts(_messages.last.text);
        if (cleanMsg.isNotEmpty) {
          _flutterTts.speak(cleanMsg);
        }
      }
    }
  }

  @override
  void didUpdateWidget(ChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.language != widget.language) {
      _initTts();
    }
  }

  void _initTts() async {
    final lang = widget.language == 'hi' ? 'hi-IN' : (widget.language == 'ml' ? 'ml-IN' : 'en-US');
    await _flutterTts.setLanguage(lang);
    
    // Set slightly slower rate for Indian languages to sound more natural
    double speechRate = (widget.language == 'hi' || widget.language == 'ml') ? 0.4 : 0.5;
    await _flutterTts.setSpeechRate(speechRate);
    
    // Set pitch for a slightly warmer, natural AI voice
    await _flutterTts.setPitch(1.0);
  }

  String _cleanTextForTts(String text) {
    String cleaned = text;
    // Remove markdown symbols
    cleaned = cleaned.replaceAll(RegExp(r'[*_#]'), '');
    // Remove URLs
    cleaned = cleaned.replaceAll(RegExp(r'https?://[^\s]+'), '');
    // Remove markdown links but keep the text
    cleaned = cleaned.replaceAllMapped(RegExp(r'\[([^\]]+)\]\([^\)]+\)'), (match) {
      return match.group(1) ?? '';
    });
    // Remove any remaining bracketed tags
    cleaned = cleaned.replaceAll(RegExp(r'\[.*?\]'), '');
    // Replace multiple newlines or spaces with a single space to prevent awkward pauses
    cleaned = cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();
    return cleaned;
  }

  @override
  void dispose() {
    _flutterTts.stop();
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final XFile? pickedFile = await _picker.pickImage(source: source);
    if (pickedFile != null) {
      if (mounted) {
        setState(() {
          _image = File(pickedFile.path);
        });
      }
    }
  }

  void _listen() async {
    if (!_isListening) {
      bool available = await _speech.initialize(
        onStatus: (val) {
          if (val == 'done' || val == 'notListening') {
            if (mounted) setState(() => _isListening = false);
          }
        },
        onError: (val) {
          if (mounted) setState(() => _isListening = false);
        },
      );
      if (available) {
        setState(() => _isListening = true);
        final locale = widget.language == 'hi' ? 'hi_IN' : (widget.language == 'ml' ? 'ml_IN' : 'en_US');
        _speech.listen(
          onResult: (val) {
            if (mounted) {
              setState(() {
                _controller.text = val.recognizedWords;
              });
            }
          },
          localeId: locale,
        );
      }
    } else {
      if (mounted) setState(() => _isListening = false);
      _speech.stop();
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty && _image == null) return;

    _flutterTts.stop();

    setState(() {
      _messages.add(Message(text: text, isUser: true, image: _image));
      _isLoading = true;
    });
    _saveChatHistory();

    final sentImage = _image;
    _image = null;
    _controller.clear();
    _scrollToBottom();

    String? jobContext;
    try {
      // Add a timeout because Firestore can hang indefinitely when offline/misconfigured
      jobContext = await _buildJobContext(text).timeout(const Duration(seconds: 2));
    } catch (_) {
      jobContext = null;
    }

    String response;
    if (sentImage != null) {
      response = await widget.aiService.sendMessageWithImage(
        text,
        sentImage,
        context: jobContext,
        language: widget.language,
      );
    } else {
      response = await widget.aiService.sendMessage(
        text,
        context: jobContext,
        language: widget.language,
      );
    }

    if (response.contains('[NAVIGATE:')) {
      final regExp = RegExp(r'\[NAVIGATE:(\w+)\]');
      final match = regExp.firstMatch(response);
      if (match != null) {
        final target = match.group(1);
        if (target != null && widget.onNavigate != null) {
          Future.delayed(const Duration(milliseconds: 1500), () {
            widget.onNavigate!(target);
          });
        }
        response = response.replaceAll(regExp, '').trim();
      }
    }

    if (mounted) {
      setState(() {
        _messages.add(Message(text: response, isUser: false));
        _isLoading = false;
      });
      _saveChatHistory();
      _scrollToBottom();
      if (_isTtsEnabled) {
        String cleanResponse = _cleanTextForTts(response);
        if (cleanResponse.isNotEmpty) {
          _flutterTts.speak(cleanResponse);
        }
      }
    }
  }

  Future<String?> _buildJobContext(String userMessage) async {
    final lower = userMessage.toLowerCase();
    final isJobQuery =
        lower.contains('job') ||
        lower.contains('work') ||
        lower.contains('hiring') ||
        lower.contains('wage') ||
        lower.contains('labour');

    if (!isJobQuery ||
        !AppConfig.enableAiJobContext ||
        _firebaseService == null) {
      return null;
    }

    final jobs = await _firebaseService!.searchJobsByText(userMessage);
    if (jobs.isEmpty) return null;

    final buffer = StringBuffer();
    buffer.writeln('Context (Mandi/Jobs):');
    for (var i = 0; i < jobs.length; i++) {
      final job = jobs[i];
      buffer.writeln(
        '${i + 1}. ${job.position} in ${job.location}, ₹${job.dailyWage.toStringAsFixed(0)}/day',
      );
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark
          ? const Color(0xFF121212)
          : const Color(0xFFF7F7F8),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        title: Row(
          children: [
            CircleAvatar(
              backgroundColor: AppTheme.natureGreen.withValues(alpha: 0.1),
              child: const Icon(
                Icons.psychology,
                color: AppTheme.natureGreen,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  TranslationService.translate('ai_chat', widget.language),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
                const Row(
                  children: [
                    CircleAvatar(radius: 4, backgroundColor: Colors.green),
                    SizedBox(width: 4),
                    Text(
                      "AI Online",
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: _isTtsEnabled ? 'Disable Voice' : 'Enable Voice',
            icon: Icon(
              _isTtsEnabled ? Icons.volume_up : Icons.volume_off,
              color: isDark ? Colors.white : Colors.black87,
            ),
            onPressed: () async {
              final newStatus = !_isTtsEnabled;
              setState(() {
                _isTtsEnabled = newStatus;
                if (!newStatus) _flutterTts.stop();
              });
              
              final prefs = await SharedPreferences.getInstance();
              await prefs.setBool('aiVoiceEnabled', newStatus);
              
              if (mounted) {
                ScaffoldMessenger.of(context).clearSnackBars();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      _isTtsEnabled ? 'Voice output enabled' : 'Voice output disabled',
                    ),
                    duration: const Duration(seconds: 1),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                return _MessageBubble(
                  message: _messages[index],
                  isDark: isDark,
                );
              },
            ),
          ),
          if (_isListening)
            _buildListeningIndicator(isDark),
          if (_isLoading)
            Padding(
              padding: const EdgeInsets.symmetric(
                vertical: 8.0,
                horizontal: 20,
              ),
              child: Row(
                children: [
                  const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppTheme.natureGreen,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    "AI is thinking...",
                    style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
          _buildInputArea(isDark),
        ],
      ),
    );
  }

  Widget _buildListeningIndicator(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.natureGreen.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppTheme.natureGreen.withValues(alpha: 0.3)),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.mic, color: AppTheme.natureGreen, size: 20),
          SizedBox(width: 12),
          Text(
            "Listening...",
            style: TextStyle(
              color: AppTheme.natureGreen,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
          SizedBox(width: 8),
          _PulseCircle(),
        ],
      ),
    );
  }

  Widget _buildInputArea(bool isDark) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            offset: const Offset(0, -2),
            blurRadius: 10,
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_image != null)
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          margin: const EdgeInsets.only(bottom: 8, left: 16),
                          height: 60,
                          width: 60,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            image: DecorationImage(
                              image: FileImage(_image!),
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                        Positioned(
                          right: -8,
                          top: -8,
                          child: GestureDetector(
                            onTap: () => setState(() => _image = null),
                            child: const CircleAvatar(
                              radius: 12,
                              backgroundColor: Colors.red,
                              child: Icon(Icons.close, size: 14, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    ),
                  Container(
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF2C2C2C) : Colors.grey[100],
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: isDark ? Colors.grey[800]! : Colors.grey[300]!,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        IconButton(
                          icon: Icon(Icons.photo_camera, color: Colors.grey[500], size: 20),
                          onPressed: () => _pickImage(ImageSource.camera),
                          constraints: const BoxConstraints(minWidth: 36),
                          padding: const EdgeInsets.all(8),
                        ),
                        IconButton(
                          icon: Icon(Icons.photo_library, color: Colors.grey[500], size: 20),
                          onPressed: () => _pickImage(ImageSource.gallery),
                          constraints: const BoxConstraints(minWidth: 36),
                          padding: const EdgeInsets.all(8),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _controller,
                            maxLines: 4,
                            minLines: 1,
                            style: TextStyle(
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                            decoration: InputDecoration(
                              hintText: TranslationService.translate(
                                'chat_hint',
                                widget.language,
                              ),
                              hintStyle: TextStyle(color: Colors.grey[500]),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 0,
                                vertical: 10,
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          icon: Icon(
                            _isListening ? Icons.mic : Icons.mic_none, 
                            color: _isListening ? Colors.red : Colors.grey[500],
                            size: 20,
                          ),
                          onPressed: _listen,
                          constraints: const BoxConstraints(minWidth: 36),
                          padding: const EdgeInsets.all(8),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            GestureDetector(
              onTap: _sendMessage,
              child: CircleAvatar(
                radius: 22,
                backgroundColor: AppTheme.natureGreen,
                child: const Icon(
                  Icons.arrow_upward_rounded,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final Message message;
  final bool isDark;

  const _MessageBubble({required this.message, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment: isUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[
            CircleAvatar(
              radius: 16,
              backgroundColor: AppTheme.natureGreen.withValues(alpha: 0.1),
              child: const Icon(
                Icons.psychology,
                color: AppTheme.natureGreen,
                size: 20,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isUser
                    ? AppTheme.natureGreen
                    : (isDark ? const Color(0xFF2C2C2C) : Colors.white),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(20),
                  topRight: const Radius.circular(20),
                  bottomLeft: Radius.circular(isUser ? 20 : 4),
                  bottomRight: Radius.circular(isUser ? 4 : 20),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    offset: const Offset(0, 1),
                    blurRadius: 4,
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (message.image != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8.0),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.file(
                          message.image!,
                          height: 150,
                          width: 200,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Container(
                            height: 150,
                            width: 200,
                            color: Colors.grey[200],
                            child: const Icon(Icons.broken_image, color: Colors.grey),
                          ),
                        ),
                      ),
                    ),
                  if (message.text.isNotEmpty)
                    Text(
                      message.text,
                      style: TextStyle(
                        color: isUser
                            ? Colors.white
                            : (isDark ? Colors.white : Colors.black87),
                        fontSize: 15,
                        height: 1.4,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (isUser) ...[
            const SizedBox(width: 8),
            const CircleAvatar(
              radius: 16,
              backgroundColor: AppTheme.skyBlue,
              child: Icon(Icons.person, color: Colors.white, size: 20),
            ),
          ],
        ],
      ),
    );
  }
}

class Message {
  final String text;
  final bool isUser;
  final File? image;

  Message({required this.text, required this.isUser, this.image});

  Map<String, dynamic> toJson() {
    return {
      'text': text,
      'isUser': isUser,
      // Images are omitted from local history JSON as they use temporary file paths
    };
  }

  factory Message.fromJson(Map<String, dynamic> json) {
    return Message(
      text: json['text'] ?? '',
      isUser: json['isUser'] ?? false,
      image: null,
    );
  }
}

class _PulseCircle extends StatefulWidget {
  const _PulseCircle();
  @override
  State<_PulseCircle> createState() => _PulseCircleState();
}

class _PulseCircleState extends State<_PulseCircle> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat(reverse: true);
  }
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _controller,
      child: const CircleAvatar(radius: 4, backgroundColor: AppTheme.natureGreen),
    );
  }
}
