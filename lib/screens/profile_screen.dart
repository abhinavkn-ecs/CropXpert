import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_profile.dart';
import '../services/firebase_service.dart';
import '../theme/app_theme.dart';

class ProfileScreen extends StatefulWidget {
  final String language;

  const ProfileScreen({super.key, required this.language});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final String? _userId = FirebaseService.currentUserId;
  
  bool _isLoading = true;
  bool _isSaving = false;
  
  String _name = '';
  UserRole _role = UserRole.farmer;
  String _phoneNumber = '';
  String _location = '';

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    if (_userId == null || _userId!.startsWith('guest') || _userId == 'local') {
      setState(() => _isLoading = false);
      return;
    }

    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(_userId).get();
      if (doc.exists) {
        final profile = UserProfile.fromDocument(doc);
        setState(() {
          _name = profile.name;
          _role = profile.role;
          _phoneNumber = profile.phoneNumber;
          _location = profile.location;
        });
      }
    } catch (e) {
      print('Error loading profile: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    if (_userId == null || _userId!.startsWith('guest') || _userId == 'local') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cannot save profile in local/guest mode')),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final profile = UserProfile(
        uid: _userId!,
        name: _name,
        role: _role,
        phoneNumber: _phoneNumber,
        location: _location,
        createdAt: DateTime.now(), // Will be ignored if doc exists due to merge logic, or we can use set with merge
      );

      await FirebaseFirestore.instance.collection('users').doc(_userId).set(
        profile.toJson(),
        SetOptions(merge: true),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile saved successfully!')),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving profile: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: AppTheme.natureGreen)),
      );
    }

    final isLocal = _userId == null || _userId!.startsWith('guest') || _userId == 'local';

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: AppTheme.natureGreen,
        foregroundColor: Colors.white,
      ),
      body: isLocal
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.person_off_rounded, size: 64, color: Colors.grey.shade400),
                    const SizedBox(height: 16),
                    Text(
                      'You are using the app in Local Mode.\nSign in to manage your profile and roles.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
                    ),
                  ],
                ),
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Personal Information',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.natureGreen),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      initialValue: _name,
                      decoration: InputDecoration(
                        labelText: 'Full Name',
                        prefixIcon: const Icon(Icons.person),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (value) => value == null || value.trim().isEmpty ? 'Please enter your name' : null,
                      onSaved: (value) => _name = value?.trim() ?? '',
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      initialValue: _phoneNumber,
                      decoration: InputDecoration(
                        labelText: 'Phone Number',
                        prefixIcon: const Icon(Icons.phone),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      keyboardType: TextInputType.phone,
                      onSaved: (value) => _phoneNumber = value?.trim() ?? '',
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      initialValue: _location,
                      decoration: InputDecoration(
                        labelText: 'Location (City/District)',
                        prefixIcon: const Icon(Icons.location_on),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onSaved: (value) => _location = value?.trim() ?? '',
                    ),
                    const SizedBox(height: 32),
                    const Text(
                      'Your Role',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.natureGreen),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Your role determines what you can post in the Marketplace and Job Board.',
                      style: TextStyle(fontSize: 14, color: Colors.grey),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<UserRole>(
                      value: _role,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.work),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      items: UserRole.values.map((role) {
                        return DropdownMenuItem(
                          value: role,
                          child: Text(_getRoleDisplayName(role)),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _role = value);
                        }
                      },
                    ),
                    const SizedBox(height: 48),
                    ElevatedButton(
                      onPressed: _isSaving ? null : _saveProfile,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.natureGreen,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: _isSaving
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            )
                          : const Text('Save Profile', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  String _getRoleDisplayName(UserRole role) {
    switch (role) {
      case UserRole.expert: return 'Agricultural Expert';
      case UserRole.buyer: return 'Produce Buyer';
      case UserRole.seller: return 'Equipment/Seed Seller';
      case UserRole.farmer: return 'Farmer';
    }
  }
}
