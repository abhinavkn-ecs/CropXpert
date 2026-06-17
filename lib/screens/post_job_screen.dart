import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import '../services/firebase_service.dart';
import '../theme/app_theme.dart';
import '../config/app_config.dart';
import '../services/translation_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class PostJobScreen extends StatefulWidget {
  final String language;
  final JobModel? editingJob;

  const PostJobScreen({super.key, required this.language, this.editingJob});

  @override
  State<PostJobScreen> createState() => _PostJobScreenState();
}

class _PostJobScreenState extends State<PostJobScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _positionController;
  late final TextEditingController _locationController;
  late final TextEditingController _wageController;
  late final TextEditingController _phoneController;
  late final TextEditingController _descController;

  final FirebaseService _firebaseService = FirebaseService();
  bool _isSubmitting = false;

  File? _image;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _positionController = TextEditingController(
      text: widget.editingJob?.position ?? '',
    );
    _locationController = TextEditingController(
      text: widget.editingJob?.location ?? '',
    );
    _wageController = TextEditingController(
      text: widget.editingJob?.dailyWage.toStringAsFixed(0) ?? '',
    );
    _phoneController = TextEditingController(
      text: widget.editingJob?.phoneNumber ?? '',
    );
    _descController = TextEditingController(
      text: widget.editingJob?.description ?? '',
    );
  }

  @override
  void dispose() {
    _positionController.dispose();
    _locationController.dispose();
    _wageController.dispose();
    _phoneController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final XFile? pickedFile = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      imageQuality: 75,
    );
    if (pickedFile != null) {
      setState(() {
        _image = File(pickedFile.path);
      });
    }
  }

  Future<void> _getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location services are disabled.')),
        );
      }
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Location permissions are denied')),
          );
        }
        return;
      }
    }
    
    if (permission == LocationPermission.deniedForever) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location permissions are permanently denied, we cannot request permissions.')),
        );
      }
      return;
    } 

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fetching location...')),
      );
    }

    try {
      Position position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium));
      List<Placemark> placemarks = await placemarkFromCoordinates(
          position.latitude, position.longitude);
          
      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        setState(() {
          _locationController.text = '${place.locality}, ${place.administrativeArea}';
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error getting location: $e')),
        );
      }
    }
  }

  Future<void> _submitJob() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
    });

    // Check if Firebase is actually initialized
    bool isFirebaseReady =
        AppConfig.enableFirebaseJobs && Firebase.apps.isNotEmpty;

    String? imageUrl = widget.editingJob?.imageUrl;
    if (_image != null) {
      imageUrl = await _firebaseService.uploadImage(_image!, 'jobs');
    }

    String uploaderId = widget.editingJob?.uploaderId ?? 'local';
    try {
      if (Firebase.apps.isNotEmpty && widget.editingJob == null) {
        uploaderId = FirebaseService.currentUserId ?? 'local';
      }
    } catch (_) {}

    final job = JobModel(
      id:
          widget.editingJob?.id ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      position: _positionController.text.trim(),
      location: _locationController.text.trim(),
      dailyWage: double.tryParse(_wageController.text) ?? 0,
      phoneNumber: _phoneController.text.trim(),
      description: _descController.text.trim(),
      imageUrl: imageUrl,
      uploaderId: uploaderId,
      createdAt: widget.editingJob?.createdAt ?? DateTime.now(),
    );

    try {
      // FirebaseService.postJob handles both local cache + Firestore sync
      if (widget.editingJob != null) {
        await _firebaseService.updateJob(job);
      } else {
        await _firebaseService.postJob(job);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              TranslationService.translate(
                widget.editingJob != null ? 'update_success' : 'post_success',
                widget.language,
              ),
            ),
          ),
        );
        Navigator.pop(context, job);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error posting job: $e")),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          TranslationService.translate(
            widget.editingJob != null ? 'edit_job' : 'post_job',
            widget.language,
          ),
        ),
        backgroundColor: AppTheme.skyBlue,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                TranslationService.translate('hiring_title', widget.language),
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.natureGreen,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _positionController,
                decoration: InputDecoration(
                  labelText: TranslationService.translate(
                    'position',
                    widget.language,
                  ),
                ),
                validator: (value) =>
                    value!.isEmpty ? 'Please enter a position' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _locationController,
                decoration: InputDecoration(
                  labelText: TranslationService.translate(
                    'location',
                    widget.language,
                  ),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.my_location),
                    onPressed: _getCurrentLocation,
                    tooltip: 'Use current location',
                  ),
                ),
                validator: (value) =>
                    value!.isEmpty ? 'Please enter a location' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _wageController,
                decoration: InputDecoration(
                  labelText: TranslationService.translate(
                    'wage',
                    widget.language,
                  ),
                  prefixText: '₹ ',
                ),
                keyboardType: TextInputType.number,
                validator: (value) =>
                    value!.isEmpty ? 'Please enter a wage' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _phoneController,
                decoration: InputDecoration(
                  labelText: TranslationService.translate(
                    'phone',
                    widget.language,
                  ),
                ),
                keyboardType: TextInputType.phone,
                validator: (value) =>
                    value!.isEmpty ? 'Please enter a phone number' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _descController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: TranslationService.translate(
                    'description',
                    widget.language,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickImage,
                      icon: const Icon(Icons.image),
                      label: Text(
                        TranslationService.translate(
                          'add_image',
                          widget.language,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (_image != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16.0),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(_image!, height: 150, fit: BoxFit.cover),
                  ),
                ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: _isSubmitting ? null : _submitJob,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.natureGreen,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : Text(
                        TranslationService.translate(
                          widget.editingJob != null
                              ? 'update_job'
                              : 'submit_job',
                          widget.language,
                        ),
                        style: const TextStyle(fontSize: 18),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
