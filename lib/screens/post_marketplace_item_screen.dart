import 'package:flutter/material.dart';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import '../services/firebase_service.dart';
import '../services/translation_service.dart';
import '../theme/app_theme.dart';

class PostMarketplaceItemScreen extends StatefulWidget {
  final String language;
  final MarketplaceItem? editingItem;
  final String? initialType;

  const PostMarketplaceItemScreen({
    super.key,
    required this.language,
    this.editingItem,
    this.initialType,
  });

  @override
  State<PostMarketplaceItemScreen> createState() =>
      _PostMarketplaceItemScreenState();
}

class _PostMarketplaceItemScreenState extends State<PostMarketplaceItemScreen> {
  final _formKey = GlobalKey<FormState>();
  final FirebaseService _firebaseService = FirebaseService();
  final ImagePicker _picker = ImagePicker();

  late String _title;
  late String _description;
  late double _price;
  late String _unit;
  late String _location;
  late String _contactPhone;
  late String _type;
  File? _image;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    _title = widget.editingItem?.name ?? '';
    _description = widget.editingItem?.description ?? '';
    _price = widget.editingItem?.price ?? 0;
    _unit = widget.editingItem?.unit ?? '';
    _location = widget.editingItem?.location ?? '';
    _contactPhone = widget.editingItem?.phoneNumber ?? '';
    _type = widget.editingItem?.type ?? widget.initialType ?? 'crop';
  }

  Future<void> _pickImage() async {
    final XFile? selected = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      imageQuality: 80, // High quality, low file size
    );
    if (selected != null) {
      setState(() {
        _image = File(selected.path);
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
          _location = '${place.locality}, ${place.administrativeArea}';
          // Find the form field to update, doing a setState will rebuild the current form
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

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _isUploading) return;

    _formKey.currentState!.save();
    setState(() => _isUploading = true);

    try {
      String? imageUrl = widget.editingItem?.imageUrl;
      if (_image != null) {
        imageUrl = await _firebaseService.uploadImage(_image!, 'marketplace');
      }

      String uploaderId = widget.editingItem?.uploaderId ?? FirebaseService.currentUserId ?? 'local';
      try {
        if (Firebase.apps.isNotEmpty && widget.editingItem == null) {
          uploaderId = FirebaseAuth.instance.currentUser?.uid ?? FirebaseService.currentUserId ?? 'local';
        }
      } catch (_) {}

      final item = MarketplaceItem(
        id:
            widget.editingItem?.id ??
            DateTime.now().millisecondsSinceEpoch.toString(),
        name: _title,
        description: _description,
        price: _price,
        unit: _unit,
        location: _location,
        phoneNumber: _contactPhone,
        type: _type,
        imageUrl: imageUrl,
        uploaderId: uploaderId,
        createdAt: widget.editingItem?.createdAt ?? DateTime.now(),
      );

      // FirebaseService.postMarketplaceItem handles both local cache + Firestore sync
      if (widget.editingItem != null) {
        await _firebaseService.updateMarketplaceItem(item);
      } else {
        await _firebaseService.postMarketplaceItem(item);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              TranslationService.translate(
                widget.editingItem != null ? 'update_success' : 'post_success',
                widget.language,
              ),
            ),
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error posting item: $e")),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(TranslationService.translate('post_item', widget.language)),
      ),
      body: _isUploading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedButton<String>(
                      segments: [
                        ButtonSegment(
                          value: 'crop',
                          label: Text(
                            TranslationService.translate(
                              'crops_for_sale',
                              widget.language,
                            ),
                          ),
                          icon: const Icon(Icons.eco),
                        ),
                        ButtonSegment(
                          value: 'equipment',
                          label: Text(
                            TranslationService.translate(
                              'tools_for_sale',
                              widget.language,
                            ),
                          ),
                          icon: const Icon(Icons.handyman),
                        ),
                      ],
                      selected: {_type},
                      onSelectionChanged: (Set<String> newSelection) {
                        setState(() {
                          _type = newSelection.first;
                        });
                      },
                      style: ButtonStyle(
                        backgroundColor:
                            WidgetStateProperty.resolveWith<Color?>(
                              (states) => states.contains(WidgetState.selected)
                                  ? AppTheme.natureGreen.withValues(alpha: 0.2)
                                  : null,
                            ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    GestureDetector(
                      onTap: _pickImage,
                      child: Container(
                        height: 200,
                        decoration: BoxDecoration(
                          color: Colors.grey[200],
                          borderRadius: BorderRadius.circular(12),
                          image: _image != null
                              ? DecorationImage(
                                  image: FileImage(_image!),
                                  fit: BoxFit.cover,
                                )
                              : null,
                        ),
                        child: _image == null
                            ? Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.add_a_photo,
                                    size: 48,
                                    color: Colors.grey,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    TranslationService.translate(
                                      'add_image',
                                      widget.language,
                                    ),
                                  ),
                                ],
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      initialValue: _title,
                      decoration: InputDecoration(
                        labelText: TranslationService.translate(
                          'item_name',
                          widget.language,
                        ),
                        border: const OutlineInputBorder(),
                      ),
                      validator: (v) =>
                          v == null || v.isEmpty ? 'Required' : null,
                      onSaved: (v) => _title = v!,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: TextFormField(
                            initialValue: _price > 0 ? _price.toString() : '',
                            decoration: InputDecoration(
                              labelText: TranslationService.translate(
                                'price',
                                widget.language,
                              ),
                              border: const OutlineInputBorder(),
                              prefixText: '₹ ',
                            ),
                            keyboardType: TextInputType.number,
                            validator: (v) =>
                                v == null || v.isEmpty ? 'Required' : null,
                            onSaved: (v) => _price = double.tryParse(v!) ?? 0,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            initialValue: _unit,
                            decoration: InputDecoration(
                              labelText: TranslationService.translate(
                                'unit',
                                widget.language,
                              ),
                              border: const OutlineInputBorder(),
                              hintText: 'kg, box...',
                            ),
                            validator: (v) =>
                                v == null || v.isEmpty ? 'Required' : null,
                            onSaved: (v) => _unit = v!,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      // Use key to rebuild specific location form field when state updates
                      key: ValueKey<String>('location_$_location'),
                      initialValue: _location,
                      decoration: InputDecoration(
                        labelText: TranslationService.translate(
                          'location',
                          widget.language,
                        ),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.my_location),
                          onPressed: _getCurrentLocation,
                          tooltip: 'Use current location',
                        ),
                      ),
                      validator: (v) =>
                          v == null || v.isEmpty ? 'Required' : null,
                      onSaved: (v) => _location = v!,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      initialValue: _contactPhone,
                      decoration: InputDecoration(
                        labelText: TranslationService.translate(
                          'phone',
                          widget.language,
                        ),
                        border: const OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.phone,
                      validator: (v) =>
                          v == null || v.isEmpty ? 'Required' : null,
                      onSaved: (v) => _contactPhone = v!,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      initialValue: _description,
                      decoration: InputDecoration(
                        labelText: TranslationService.translate(
                          'description',
                          widget.language,
                        ),
                        border: const OutlineInputBorder(),
                      ),
                      maxLines: 3,
                      validator: (v) =>
                          v == null || v.isEmpty ? 'Required' : null,
                      onSaved: (v) => _description = v!,
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.natureGreen,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        TranslationService.translate(
                          widget.editingItem != null
                              ? 'update_item'
                              : 'post_item',
                          widget.language,
                        ),
                        style: const TextStyle(
                          fontSize: 18,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
