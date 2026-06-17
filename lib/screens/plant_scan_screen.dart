import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/plant_scan_service.dart';
import '../theme/app_theme.dart';
import 'scan_history_screen.dart';

class PlantScanScreen extends StatefulWidget {
  final ValueChanged<String>? onAskAI;
  const PlantScanScreen({Key? key, this.onAskAI}) : super(key: key);

  @override
  State<PlantScanScreen> createState() => _PlantScanScreenState();
}

class _PlantScanScreenState extends State<PlantScanScreen>
    with SingleTickerProviderStateMixin {
  final PlantScanService _scanService = PlantScanService();
  File? _selectedImage;
  Future<ScanResult>? _scanFuture;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..repeat(reverse: true);
    _pulseAnimation = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  void _showPermissionDeniedDialog(String feature) {
    showDialog(
      context: this.context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.security_rounded, color: Colors.orange, size: 28),
            const SizedBox(width: 10),
            Text('$feature Permission'),
          ],
        ),
        content: Text(
          'CropXpert needs $feature access to scan crops. '
          'Please enable it in your system settings to use this feature.',
          style: const TextStyle(fontSize: 15),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              openAppSettings();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.natureGreen,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );
  }

  void _startScan(ImageSource source) async {
    if (source == ImageSource.camera) {
      PermissionStatus status = await Permission.camera.status;

      if (status.isPermanentlyDenied) {
        _showPermissionDeniedDialog('Camera');
        return;
      }

      if (status.isDenied) {
        status = await Permission.camera.request();
        if (status.isDenied || status.isPermanentlyDenied) {
          if (status.isPermanentlyDenied) {
            _showPermissionDeniedDialog('Camera');
          } else {
            ScaffoldMessenger.of(this.context).showSnackBar(
              const SnackBar(
                content: Text('Permission to access camera was denied.'),
                backgroundColor: Colors.red,
              ),
            );
          }
          return;
        }
      }
    }

    try {
      final image = await _scanService.captureImage(source);
      if (image != null && mounted) {
        setState(() {
          _selectedImage = image;
          _scanFuture = _processScan(image);
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _selectedImage = null;
          _scanFuture = Future.error('Failed to capture or parse image: $e');
        });
      }
    }
  }

  Future<ScanResult> _processScan(File image) async {
    final result = await _scanService.identifyHealth(image);
    if (result.isPlant) {
      _scanService.saveScanHistory(image, result);
    }
    return result;
  }

  Color _alertColor(String level) {
    switch (level.toLowerCase()) {
      case 'red':
        return const Color(0xFFE53935);
      case 'yellow':
        return const Color(0xFFF9A825);
      default:
        return const Color(0xFF2E7D32);
    }
  }

  IconData _alertIcon(String level) {
    switch (level.toLowerCase()) {
      case 'red':
        return Icons.dangerous_rounded;
      case 'yellow':
        return Icons.warning_amber_rounded;
      default:
        return Icons.check_circle_rounded;
    }
  }

  Color _sourceColor(String source) {
    if (source.startsWith('Mock')) return Colors.grey;
    if (source == 'Plant.id') return AppTheme.natureGreen;
    switch (source) {
      case 'Edge':
        return Colors.purple;
      case 'HF':
        return Colors.orange;
      default:
        return AppTheme.skyBlue;
    }
  }

  IconData _sourceIcon(String source) {
    if (source.startsWith('Mock')) return Icons.developer_board_rounded;
    if (source == 'Plant.id') return Icons.spa_rounded;
    switch (source) {
      case 'Edge':
        return Icons.bolt;
      case 'HF':
        return Icons.smart_toy_outlined;
      default:
        return Icons.cloud_queue;
    }
  }

  String _sourceLabel(String source) {
    if (source.startsWith('Mock')) return 'Fallback (Simulated)';
    if (source == 'Plant.id') return 'Premium AI (Plant.id)';
    switch (source) {
      case 'Edge':
        return 'Edge AI (Offline)';
      case 'HF':
        return 'Free AI (Hugging Face)';
      default:
        return 'Expert AI (Gemini)';
    }
  }

  Widget _buildResultCard(ScanResult result) {
    if (!result.isPlant) {
      return _buildErrorCard(
        result.plantName == 'Server Busy'
            ? Icons.cloud_off_rounded
            : Icons.nature_people_rounded,
        result.plantName,
        result.diseaseName,
        result.alertLevel == 'Yellow'
            ? const Color(0xFFF9A825)
            : Colors.red.shade700,
      );
    }

    final alertColor = _alertColor(result.alertLevel);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Plant Identity Card ──────────────────────────────────────────
        _buildCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.natureGreen.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.local_florist_rounded,
                        color: AppTheme.natureGreen, size: 28),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          result.plantName,
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.bold),
                        ),
                        if (result.scientificName.isNotEmpty)
                          Text(
                            result.scientificName,
                            style: TextStyle(
                              fontSize: 14,
                              fontStyle: FontStyle.italic,
                              color: Colors.grey.shade600,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // ── Health Status Card ───────────────────────────────────────────
        _buildCard(
          color: alertColor.withValues(alpha: 0.06),
          border: alertColor.withValues(alpha: 0.4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(_alertIcon(result.alertLevel),
                      color: alertColor, size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      result.isHealthy ? 'Healthy Plant' : result.diseaseName,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: alertColor,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: alertColor,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${result.confidence.toStringAsFixed(0)}%',
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // AI Source Badge
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _sourceColor(result.source).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                          color: _sourceColor(result.source).withValues(alpha: 0.5)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(_sourceIcon(result.source),
                            size: 14, color: _sourceColor(result.source)),
                        const SizedBox(width: 6),
                        Text(
                          _sourceLabel(result.source),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: _sourceColor(result.source),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // ── Symptoms list (only when diseased) ──────────────────────────
        if (!result.isHealthy && result.symptoms.isNotEmpty) ...[
          const SizedBox(height: 14),
          _buildCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionTitle(Icons.search_rounded, 'Symptoms Detected'),
                const SizedBox(height: 10),
                ...result.symptoms.map((s) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('• ',
                              style: TextStyle(
                                  color: Colors.orange, fontSize: 16)),
                          Expanded(
                              child:
                                  Text(s, style: const TextStyle(fontSize: 15))),
                        ],
                      ),
                    )),
              ],
            ),
          ),
        ],

        // ── Recovery Steps ───────────────────────────────────────────────
        if (result.recoverySteps.isNotEmpty) ...[
          const SizedBox(height: 14),
          _buildCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionTitle(Icons.healing_rounded, 'Recovery Plan'),
                const SizedBox(height: 10),
                ...result.recoverySteps.entries.toList().asMap().entries.map(
                      (e) => _recoveryStep(e.key + 1, e.value.key, e.value.value),
                    ),
              ],
            ),
          ),
        ],

        // ── Ask AI about this diagnosis ─────────────────────────────────
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: () {
              final query = 'My ${result.plantName} has been diagnosed with '
                  '${result.diseaseName}. '
                  '${result.symptoms.isNotEmpty ? "Symptoms: ${result.symptoms.join(", ")}. " : ""}'
                  'Alert level: ${result.alertLevel}. '
                  'What should I do?';
              if (widget.onAskAI != null) {
                widget.onAskAI!(query);
              } else {
                Navigator.pop(this.context, query);
              }
            },
            icon: const Icon(Icons.psychology_rounded),
            label: const Text('Ask AI Chatbot About This'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.skyBlue,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () {
              setState(() {
                _selectedImage = null;
                _scanFuture = null;
              });
            },
            icon: const Icon(Icons.qr_code_scanner_rounded),
            label: const Text('Scan Another Plant'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.natureGreen,
              side: const BorderSide(color: AppTheme.natureGreen),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _recoveryStep(int num, String key, String value) {
    const labels = {
      'immediate': 'Immediate Action',
      'treatment': 'Treatment',
      'prevention': 'Prevention',
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: AppTheme.natureGreen,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: Text(
                '$num',
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  labels[key] ?? key,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 14),
                ),
                const SizedBox(height: 3),
                Text(value,
                    style: TextStyle(
                        fontSize: 14, color: Colors.grey.shade700)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(IconData icon, String label) => Row(
        children: [
          Icon(icon, size: 20, color: AppTheme.natureGreen),
          const SizedBox(width: 8),
          Text(label,
              style: const TextStyle(
                  fontWeight: FontWeight.bold, fontSize: 16)),
        ],
      );

  Widget _buildCard({
    required Widget child,
    Color? color,
    Color? border,
  }) =>
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color ?? Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: border ?? Colors.grey.shade200, width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 12,
              offset: const Offset(0, 4),
            )
          ],
        ),
        child: child,
      );

  Widget _buildErrorCard(
      IconData icon, String title, String subtitle, Color color) {
    return _buildCard(
      color: color.withValues(alpha: 0.06),
      border: color.withValues(alpha: 0.3),
      child: Column(
        children: [
          Icon(icon, color: color, size: 52),
          const SizedBox(height: 12),
          Text(title,
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: color)),
          const SizedBox(height: 6),
          Text(subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7F5),
      appBar: AppBar(
        backgroundColor: AppTheme.natureGreen,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Plant Scanner',
            style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.history_rounded),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ScanHistoryScreen(language: 'en'), // Ideally pass actual language
                ),
              );
            },
            tooltip: 'Scan History',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Image Preview ──────────────────────────────────────────
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: _selectedImage != null
                  ? Image.file(
                      _selectedImage!,
                      height: 280,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    )
                  : Container(
                      height: 240,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: AppTheme.natureGreen.withValues(alpha: 0.3),
                            width: 2),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ScaleTransition(
                            scale: _pulseAnimation,
                            child: Icon(Icons.energy_savings_leaf_rounded,
                                size: 80,
                                color: AppTheme.natureGreen.withValues(alpha: 0.5)),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Take a photo of any plant leaf',
                            style: TextStyle(
                                fontSize: 16,
                                color: Colors.grey.shade600),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Supports 100+ Indian crops, herbs & flowers',
                            style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade400),
                          ),
                        ],
                      ),
                    ),
            ),

            const SizedBox(height: 16),

            // ── Action Buttons ─────────────────────────────────────────
            Row(
              children: [
                Expanded(
                  child: _actionButton(
                    icon: Icons.camera_alt_rounded,
                    label: 'Camera',
                    color: AppTheme.natureGreen,
                    onTap: () => _startScan(ImageSource.camera),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _actionButton(
                    icon: Icons.photo_library_rounded,
                    label: 'Gallery',
                    color: AppTheme.skyBlue,
                    onTap: () => _startScan(ImageSource.gallery),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),

            // ── FutureBuilder Result ────────────────────────────────────
            if (_scanFuture != null)
              FutureBuilder<ScanResult>(
                future: _scanFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState ==
                      ConnectionState.waiting) {
                    return Column(
                      children: [
                        const SizedBox(height: 20),
                        const CircularProgressIndicator(
                            color: AppTheme.natureGreen),
                        const SizedBox(height: 16),
                        Text(
                          'Analyzing plant...',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: AppTheme.natureGreen,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Checking 100+ Indian plants & diseases',
                          style: TextStyle(
                              fontSize: 13, color: Colors.grey.shade500),
                        ),
                      ],
                    );
                  }

                  if (snapshot.hasError) {
                    return _buildErrorCard(
                      Icons.error_outline_rounded,
                      'Scan Failed',
                      snapshot.error
                          .toString()
                          .replaceAll('Exception: ', ''),
                      Colors.red.shade700,
                    );
                  }

                  if (snapshot.hasData) {
                    return _buildResultCard(snapshot.data!);
                  }

                  return const SizedBox.shrink();
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _actionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.35),
              blurRadius: 12,
              offset: const Offset(0, 5),
            )
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: 22),
            const SizedBox(width: 8),
            Text(label,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
