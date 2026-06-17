import 'package:cloud_firestore/cloud_firestore.dart';

enum UserRole { farmer, expert, buyer, seller }

class UserProfile {
  final String uid;
  final String name;
  final UserRole role;
  final String phoneNumber;
  final String location;
  final DateTime? createdAt;

  UserProfile({
    required this.uid,
    required this.name,
    required this.role,
    this.phoneNumber = '',
    this.location = '',
    this.createdAt,
  });

  factory UserProfile.fromDocument(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return UserProfile(
      uid: doc.id,
      name: data['name'] ?? '',
      role: _parseRole(data['role']),
      phoneNumber: data['phoneNumber'] ?? '',
      location: data['location'] ?? '',
      createdAt: data['createdAt'] != null ? (data['createdAt'] as Timestamp).toDate() : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'role': role.toString().split('.').last,
      'phoneNumber': phoneNumber,
      'location': location,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
    };
  }

  static UserRole _parseRole(String? roleStr) {
    switch (roleStr?.toLowerCase()) {
      case 'expert':
        return UserRole.expert;
      case 'buyer':
        return UserRole.buyer;
      case 'seller':
        return UserRole.seller;
      case 'farmer':
      default:
        return UserRole.farmer;
    }
  }
  
  String get roleDisplayName {
    switch (role) {
      case UserRole.expert: return 'Agricultural Expert';
      case UserRole.buyer: return 'Produce Buyer';
      case UserRole.seller: return 'Equipment/Seed Seller';
      case UserRole.farmer: return 'Farmer';
    }
  }
}
