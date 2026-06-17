import 'dart:io';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import '../models/user_profile.dart';

class JobModel {
  final String id;
  final String position;
  final String location;
  final double dailyWage;
  final String phoneNumber;
  final String description;
  final String? imageUrl;
  final String uploaderId;
  final DateTime? createdAt;
  final List<String> applicants;

  JobModel({
    required this.id,
    required this.position,
    required this.location,
    required this.dailyWage,
    required this.phoneNumber,
    this.description = '',
    this.imageUrl,
    required this.uploaderId,
    this.createdAt,
    this.applicants = const [],
  });

  factory JobModel.fromDocument(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return JobModel(
      id: doc.id,
      position: data['position'] ?? '',
      location: data['location'] ?? '',
      dailyWage: (data['dailyWage'] ?? 0).toDouble(),
      phoneNumber: data['phoneNumber'] ?? '',
      description: data['description'] ?? '',
      imageUrl: data['imageUrl'],
      uploaderId: data['uploaderId'] ?? '',
      createdAt: FirebaseService._parseDate(data['createdAt']),
      applicants: List<String>.from(data['applicants'] ?? []),
    );
  }

  factory JobModel.fromMap(Map<String, dynamic> map) {
    return JobModel(
      id: map['id'] ?? '',
      position: map['position'] ?? '',
      location: map['location'] ?? '',
      dailyWage: (map['dailyWage'] ?? 0).toDouble(),
      phoneNumber: map['phoneNumber'] ?? '',
      description: map['description'] ?? '',
      imageUrl: map['imageUrl'],
      uploaderId: map['uploaderId'] ?? '',
      createdAt: FirebaseService._parseDate(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'position': position,
      'location': location,
      'dailyWage': dailyWage,
      'phoneNumber': phoneNumber,
      'description': description,
      'imageUrl': imageUrl,
      'uploaderId': uploaderId,
      'createdAt': createdAt?.toIso8601String() ?? DateTime.now().toIso8601String(),
    };
  }
}

class MarketplaceItem {
  final String id;
  final String name;
  final String type; // 'crop' or 'equipment'
  final double price;
  final String unit;
  final String phoneNumber;
  final String location;
  final String description;
  final String? imageUrl;
  final String uploaderId;
  final DateTime? createdAt;

  MarketplaceItem({
    required this.id,
    required this.name,
    required this.type,
    required this.price,
    required this.unit,
    required this.phoneNumber,
    required this.location,
    required this.description,
    this.imageUrl,
    required this.uploaderId,
    this.createdAt,
  });

  factory MarketplaceItem.fromDocument(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return MarketplaceItem(
      id: doc.id,
      name: data['name'] ?? '',
      type: data['type'] ?? 'crop',
      price: (data['price'] ?? 0).toDouble(),
      unit: data['unit'] ?? '',
      phoneNumber: data['phoneNumber'] ?? '',
      location: data['location'] ?? '',
      description: data['description'] ?? '',
      imageUrl: data['imageUrl'],
      uploaderId: data['uploaderId'] ?? '',
      createdAt: FirebaseService._parseDate(data['createdAt']),
    );
  }

  factory MarketplaceItem.fromMap(Map<String, dynamic> map) {
    return MarketplaceItem(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      type: map['type'] ?? 'crop',
      price: (map['price'] ?? 0).toDouble(),
      unit: map['unit'] ?? '',
      phoneNumber: map['phoneNumber'] ?? '',
      location: map['location'] ?? '',
      description: map['description'] ?? '',
      imageUrl: map['imageUrl'],
      uploaderId: map['uploaderId'] ?? '',
      createdAt: FirebaseService._parseDate(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'price': price,
      'unit': unit,
      'phoneNumber': phoneNumber,
      'location': location,
      'description': description,
      'imageUrl': imageUrl,
      'uploaderId': uploaderId,
      'createdAt': createdAt?.toIso8601String() ?? DateTime.now().toIso8601String(),
    };
  }
}

class CommunityPost {
  final String id;
  final String authorId;
  final String authorName;
  final String title;
  final String content;
  final List<String> upvotes;
  final int commentCount;
  final DateTime? createdAt;

  CommunityPost({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.title,
    required this.content,
    required this.upvotes,
    this.commentCount = 0,
    this.createdAt,
  });

  factory CommunityPost.fromDocument(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return CommunityPost(
      id: doc.id,
      authorId: data['authorId'] ?? '',
      authorName: data['authorName'] ?? 'Anonymous',
      title: data['title'] ?? '',
      content: data['content'] ?? '',
      upvotes: List<String>.from(data['upvotes'] ?? []),
      commentCount: data['commentCount'] ?? 0,
      createdAt: FirebaseService._parseDate(data['createdAt']),
    );
  }

  factory CommunityPost.fromMap(Map<String, dynamic> map) {
    return CommunityPost(
      id: map['id'] ?? '',
      authorId: map['authorId'] ?? '',
      authorName: map['authorName'] ?? 'Anonymous',
      title: map['title'] ?? '',
      content: map['content'] ?? '',
      upvotes: List<String>.from(map['upvotes'] ?? []),
      commentCount: map['commentCount'] ?? 0,
      createdAt: FirebaseService._parseDate(map['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'authorId': authorId,
      'authorName': authorName,
      'title': title,
      'content': content,
      'upvotes': upvotes,
      'commentCount': commentCount,
      'createdAt': createdAt?.toIso8601String() ?? DateTime.now().toIso8601String(),
    };
  }
}

class CommunityComment {
  final String id;
  final String authorId;
  final String authorName;
  final String content;
  final DateTime? createdAt;

  CommunityComment({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.content,
    this.createdAt,
  });

  factory CommunityComment.fromDocument(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return CommunityComment(
      id: doc.id,
      authorId: data['authorId'] ?? '',
      authorName: data['authorName'] ?? 'Anonymous',
      content: data['content'] ?? '',
      createdAt: FirebaseService._parseDate(data['createdAt']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'authorId': authorId,
      'authorName': authorName,
      'content': content,
      'createdAt': createdAt?.toIso8601String() ?? DateTime.now().toIso8601String(),
    };
  }
}

class FirebaseService {
  static DateTime? _parseDate(dynamic val) {
    if (val == null) return null;
    if (val is Timestamp) return val.toDate();
    if (val is String) return DateTime.tryParse(val);
    return null;
  }

  static Future<UserRole> getCurrentUserRole() async {
    final userId = currentUserId;
    if (userId == null || userId.startsWith('guest') || userId == 'local') {
      return UserRole.farmer; // default for local
    }
    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(userId).get();
      if (doc.exists) {
        return UserProfile.fromDocument(doc).role;
      }
    } catch (_) {}
    return UserRole.farmer;
  }

  static final List<JobModel> _localJobs = [];
  static final List<MarketplaceItem> _localMarketItems = [];
  static final List<CommunityPost> _localCommunityPosts = [];

  static String? _deviceId;

  static final StreamController<List<JobModel>> _jobsController =
      StreamController<List<JobModel>>.broadcast();
  static final StreamController<List<MarketplaceItem>> _marketController =
      StreamController<List<MarketplaceItem>>.broadcast();
  static final StreamController<List<CommunityPost>> _communityController =
      StreamController<List<CommunityPost>>.broadcast();

  static Future<void> initDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    _deviceId = prefs.getString('guestDeviceId');
    if (_deviceId == null) {
      _deviceId = 'guest_${DateTime.now().millisecondsSinceEpoch}';
      await prefs.setString('guestDeviceId', _deviceId!);
    }
    await _loadLocalCache();
  }

  static Future<void> _loadLocalCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      final jobsJson = prefs.getString('cache_jobs');
      if (jobsJson != null) {
        final List decode = jsonDecode(jobsJson);
        _localJobs.clear();
        _localJobs.addAll(decode.map((item) => JobModel.fromMap(item)).toList());
      }

      final marketJson = prefs.getString('cache_market');
      if (marketJson != null) {
        final List decode = jsonDecode(marketJson);
        _localMarketItems.clear();
        _localMarketItems.addAll(decode.map((item) => MarketplaceItem.fromMap(item)).toList());
      }
      
      final communityJson = prefs.getString('cache_community');
      if (communityJson != null) {
        final List decode = jsonDecode(communityJson);
        _localCommunityPosts.clear();
        _localCommunityPosts.addAll(decode.map((item) => CommunityPost.fromMap(item)).toList());
      }
      
      _notifyJobsStatic();
      _notifyMarketStatic();
      _notifyCommunityStatic();
    } catch (e) {
      print('Error loading local cache: $e');
    }
  }

  static Future<void> _saveLocalCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('cache_jobs', jsonEncode(_localJobs.map((j) => j.toMap()).toList()));
      await prefs.setString('cache_market', jsonEncode(_localMarketItems.map((m) => m.toMap()).toList()));
      await prefs.setString('cache_community', jsonEncode(_localCommunityPosts.map((p) => p.toMap()).toList()));
    } catch (e) {
      print('Error saving local cache: $e');
    }
  }

  static String? get currentUserId {
    try {
      if (Firebase.apps.isNotEmpty) {
        final uid = FirebaseAuth.instance.currentUser?.uid;
        if (uid != null) return uid;
      }
    } catch (_) {}
    return _deviceId ?? 'local';
  }

  FirebaseFirestore get _db {
    if (Firebase.apps.isEmpty) {
      throw Exception('Firebase is not configured.');
    }
    return FirebaseFirestore.instance;
  }

  final String jobsPath = 'jobs';
  final String marketplacePath = 'marketplace';
  final String communityPath = 'community';

  FirebaseService() {
    _notifyJobsStatic();
    _notifyMarketStatic();
    _notifyCommunityStatic();
  }

  static void _notifyJobsStatic() => _jobsController.add(List.from(_localJobs));
  static void _notifyMarketStatic() => _marketController.add(List.from(_localMarketItems));
  static void _notifyCommunityStatic() => _communityController.add(List.from(_localCommunityPosts));

  Future<String?> uploadImage(File image, String folder) async {
    final fileName = '${folder}_${DateTime.now().millisecondsSinceEpoch}${path.extension(image.path)}';

    // Catbox.moe Anonymous API Fallback
    // Ensures images are globally visible across devices for jobs and marketplace, 
    // without requiring Firebase Storage upgrades or hitting Imgur rate limits.
    Future<String?> uploadToCatbox() async {
      try {
        final request = http.MultipartRequest('POST', Uri.parse('https://catbox.moe/user/api.php'));
        request.fields['reqtype'] = 'fileupload';
        request.files.add(await http.MultipartFile.fromPath('fileToUpload', image.path));
        
        final res = await request.send().timeout(const Duration(seconds: 30));
        if (res.statusCode == 200) {
          final url = await res.stream.bytesToString();
          return url.trim(); // Catbox returns the raw URL as plain text
        }
      } catch (e) {
        print('Catbox upload failed: $e');
      }
      return null;
    }
    
    if (Firebase.apps.isEmpty) {
      final catboxUrl = await uploadToCatbox();
      if (catboxUrl != null) return catboxUrl;
      return await saveLocalImage(image, folder, fileName);
    }
    
    try {
      // Firebase Storage: Used for uploading crop images for AI analysis or community posts.
      // This is a direct Cloud API call via the Firebase SDK.
      final ref = FirebaseStorage.instance.ref().child(folder).child(fileName);
      // Increased 60s timeout for better cloud sync reliability
      final uploadTask = await ref.putFile(image).timeout(const Duration(seconds: 60));
      final url = await uploadTask.ref.getDownloadURL();
      return url;
    } catch (e) {
      print('Firebase Storage upload failed: $e. Falling back to public Catbox upload.');
      final catboxUrl = await uploadToCatbox();
      if (catboxUrl != null) return catboxUrl;

      // DO NOT return local path here! Other devices cannot see it.
      // Instead, we THROW the original Firebase exception so the UI knows it failed.
      throw Exception('Firebase Storage Error: $e');
    }
  }

  Future<String> saveLocalImage(File image, String folder, [String? preferredName]) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final fileName = preferredName ?? '${folder}_${DateTime.now().millisecondsSinceEpoch}${path.extension(image.path)}';
      
      // Ensure the directory exists
      final folderPath = '${directory.path}/$folder';
      final dir = Directory(folderPath);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      
      final savedImage = await image.copy('$folderPath/$fileName');
      return savedImage.path;
    } catch (e) {
      print('Error saving local image: $e');
      return image.path;
    }
  }

  // --- Jobs ---
  Stream<List<JobModel>> getJobsStream() {
    return Stream.multi((controller) {
      controller.add(List.from(_localJobs));
      StreamSubscription? localSub;
      StreamSubscription? cloudSub;

      localSub = _jobsController.stream.listen((localItems) {
        if (!controller.isClosed) controller.add(List.from(localItems));
      });

      if (Firebase.apps.isNotEmpty) {
        try {
          // Cloud Firestore: Live stream of job listings.
          // This creates a persistent WebSocket connection for real-time updates.
          cloudSub = _db
              .collection(jobsPath)
              .orderBy('createdAt', descending: true)
              .snapshots()
              .listen(
                (snapshot) {
                  final cloudJobs = snapshot.docs
                      .map((doc) => JobModel.fromDocument(doc))
                      .toList();

                  final Map<String, JobModel> combined = {};
                  for (var j in cloudJobs) combined[j.id] = j;
                  for (var j in _localJobs) {
                    if (!combined.containsKey(j.id)) combined[j.id] = j;
                  }

                  final result = combined.values.toList()
                    ..sort((a, b) => (b.createdAt ?? DateTime.now()).compareTo(a.createdAt ?? DateTime.now()));

                  if (!controller.isClosed) controller.add(result);
                },
                onError: (e) { print('Firestore Jobs Error: $e'); },
              );
        } catch (e) { print('Error attaching Firestore Jobs Sub: $e'); }
      }

      controller.onCancel = () {
        localSub?.cancel();
        cloudSub?.cancel();
      };
    });
  }

  Future<void> postJob(JobModel job) async {
    _localJobs.removeWhere((j) => j.id == job.id);
    _localJobs.insert(0, job);
    _notifyJobsStatic();
    _saveLocalCache();

    if (Firebase.apps.isEmpty) return;
    await _db.collection(jobsPath).doc(job.id).set(job.toMap());
  }

  Future<void> updateJob(JobModel job) async {
    final index = _localJobs.indexWhere((j) => j.id == job.id);
    if (index != -1) {
      _localJobs[index] = job;
      _notifyJobsStatic();
      _saveLocalCache();
    }
    if (Firebase.apps.isEmpty) return;
    
    // Cloud update
    final doc = _db.collection(jobsPath).doc(job.id);
    final snapshot = await doc.get();
    if (snapshot.exists) {
      await doc.update(job.toMap());
    } else {
      await doc.set(job.toMap());
    }
  }

  Future<void> deleteJob(String id) async {
    _localJobs.removeWhere((j) => j.id == id);
    _notifyJobsStatic();
    _saveLocalCache();
    if (Firebase.apps.isEmpty) return;
    await _db.collection(jobsPath).doc(id).delete();
  }

  Future<void> applyForJob(String jobId) async {
    final userId = currentUserId;
    if (userId == null || userId.startsWith('guest') || userId == 'local') {
      throw Exception('Must be signed in to apply for a job.');
    }
    
    // Local Update
    final index = _localJobs.indexWhere((j) => j.id == jobId);
    if (index != -1) {
      final job = _localJobs[index];
      if (!job.applicants.contains(userId)) {
        final newApplicants = List<String>.from(job.applicants)..add(userId);
        _localJobs[index] = JobModel(
          id: job.id,
          position: job.position,
          location: job.location,
          dailyWage: job.dailyWage,
          phoneNumber: job.phoneNumber,
          description: job.description,
          imageUrl: job.imageUrl,
          uploaderId: job.uploaderId,
          createdAt: job.createdAt,
          applicants: newApplicants,
        );
        _notifyJobsStatic();
        _saveLocalCache();
      }
    }
    
    if (Firebase.apps.isEmpty) return;
    
    // Cloud Update
    await _db.collection(jobsPath).doc(jobId).update({
      'applicants': FieldValue.arrayUnion([userId]),
    });
  }

  // --- Marketplace ---
  Stream<List<MarketplaceItem>> getMarketplaceStream({String? type}) {
    return Stream.multi((controller) {
      final initialItems = type == null
          ? List<MarketplaceItem>.from(_localMarketItems)
          : _localMarketItems.where((i) => i.type == type).toList();
      controller.add(initialItems);

      StreamSubscription? localSub;
      StreamSubscription? cloudSub;

      localSub = _marketController.stream.listen((items) {
        final filtered = type == null ? items : items.where((i) => i.type == type).toList();
        if (!controller.isClosed) controller.add(List.from(filtered));
      });

      if (Firebase.apps.isNotEmpty) {
        try {
          Query query = _db.collection(marketplacePath);
          if (type != null) query = query.where('type', isEqualTo: type);

          cloudSub = query.snapshots().listen(
            (snapshot) {
              final cloudItems = snapshot.docs.map((doc) => MarketplaceItem.fromDocument(doc)).toList();
              final Map<String, MarketplaceItem> combined = {};
              for (var i in cloudItems) combined[i.id] = i;
              for (var i in _localMarketItems) {
                if (type == null || i.type == type) {
                  if (!combined.containsKey(i.id)) combined[i.id] = i;
                }
              }
              final result = combined.values.toList()
                ..sort((a, b) => (b.createdAt ?? DateTime.now()).compareTo(a.createdAt ?? DateTime.now()));
              if (!controller.isClosed) controller.add(result);
            },
            onError: (e) { print('Firestore Market Error: $e'); },
          );
        } catch (e) { print('Error attaching Firestore Market Sub: $e'); }
      }
      controller.onCancel = () {
        localSub?.cancel();
        cloudSub?.cancel();
      };
    });
  }

  Future<void> postMarketplaceItem(MarketplaceItem item) async {
    _localMarketItems.removeWhere((i) => i.id == item.id);
    _localMarketItems.insert(0, item);
    _notifyMarketStatic();
    _saveLocalCache();
    if (Firebase.apps.isEmpty) return;
    
    try {
      await _db.collection(marketplacePath).doc(item.id).set(item.toMap());
    } catch (e) {
      throw Exception('Firestore Database Error: $e');
    }
  }

  Future<void> updateMarketplaceItem(MarketplaceItem item) async {
    final index = _localMarketItems.indexWhere((i) => i.id == item.id);
    if (index != -1) {
      _localMarketItems[index] = item;
      _notifyMarketStatic();
      _saveLocalCache();
    }
    if (Firebase.apps.isEmpty) return;
    
    final doc = _db.collection(marketplacePath).doc(item.id);
    final snapshot = await doc.get();
    if (snapshot.exists) {
      await doc.update(item.toMap());
    } else {
      await doc.set(item.toMap());
    }
  }

  Future<void> deleteMarketplaceItem(String id) async {
    _localMarketItems.removeWhere((i) => i.id == id);
    _notifyMarketStatic();
    _saveLocalCache();
    if (Firebase.apps.isEmpty) return;
    await _db.collection(marketplacePath).doc(id).delete();
  }

  // --- Community ---
  Stream<List<CommunityPost>> getCommunityStream() {
    return Stream.multi((controller) {
      controller.add(List.from(_localCommunityPosts));
      StreamSubscription? localSub;
      StreamSubscription? cloudSub;

      localSub = _communityController.stream.listen((items) {
        if (!controller.isClosed) controller.add(List.from(items));
      });

      if (Firebase.apps.isNotEmpty) {
        try {
          cloudSub = _db
              .collection(communityPath)
              .orderBy('createdAt', descending: true)
              .snapshots()
              .listen(
                (snapshot) {
                  final cloudPosts = snapshot.docs.map((doc) => CommunityPost.fromDocument(doc)).toList();
                  final Map<String, CommunityPost> combined = {};
                  for (var p in cloudPosts) combined[p.id] = p;
                  for (var p in _localCommunityPosts) {
                    if (!combined.containsKey(p.id)) combined[p.id] = p;
                  }
                  final result = combined.values.toList()
                    ..sort((a, b) => (b.createdAt ?? DateTime.now()).compareTo(a.createdAt ?? DateTime.now()));
                  if (!controller.isClosed) controller.add(result);
                },
                onError: (e) { print('Firestore Community Error: $e'); },
              );
        } catch (e) { print('Error attaching Firestore Community Sub: $e'); }
      }
      controller.onCancel = () {
        localSub?.cancel();
        cloudSub?.cancel();
      };
    });
  }

  Future<void> postToCommunity(CommunityPost post) async {
    final finalPost = post.id.isEmpty
        ? CommunityPost(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            authorId: post.authorId,
            authorName: post.authorName,
            title: post.title,
            content: post.content,
            upvotes: post.upvotes,
            commentCount: post.commentCount,
            createdAt: post.createdAt ?? DateTime.now(),
          )
        : post;

    _localCommunityPosts.removeWhere((p) => p.id == finalPost.id);
    _localCommunityPosts.insert(0, finalPost);
    _notifyCommunityStatic();
    _saveLocalCache();

    if (Firebase.apps.isEmpty) return;
    // Cloud Firestore: Persist community post
    await _db.collection(communityPath).doc(finalPost.id).set(finalPost.toMap());
  }

  Future<void> upvotePost(String postId, String userId) async {
    final localIdx = _localCommunityPosts.indexWhere((p) => p.id == postId);
    if (localIdx != -1) {
      final post = _localCommunityPosts[localIdx];
      final newUpvotes = List<String>.from(post.upvotes);
      if (newUpvotes.contains(userId)) newUpvotes.remove(userId); else newUpvotes.add(userId);
      _localCommunityPosts[localIdx] = CommunityPost(
        id: post.id,
        authorId: post.authorId,
        authorName: post.authorName,
        title: post.title,
        content: post.content,
        upvotes: newUpvotes,
        commentCount: post.commentCount,
        createdAt: post.createdAt,
      );
      _notifyCommunityStatic();
      _saveLocalCache();
    }

    if (Firebase.apps.isEmpty) return;
    final docRef = _db.collection(communityPath).doc(postId);
    final doc = await docRef.get();
    if (doc.exists) {
      final List<String> upvotes = List<String>.from(doc.data()?['upvotes'] ?? []);
      if (upvotes.contains(userId)) upvotes.remove(userId); else upvotes.add(userId);
      await docRef.update({'upvotes': upvotes});
    }
  }

  Future<void> addComment(String postId, CommunityComment comment) async {
    if (Firebase.apps.isEmpty) return;
    final batch = _db.batch();
    final postRef = _db.collection(communityPath).doc(postId);
    final commentRef = postRef.collection('comments').doc();
    batch.set(commentRef, comment.toMap());
    batch.update(postRef, {'commentCount': FieldValue.increment(1)});
    await batch.commit();
  }

  Stream<List<CommunityComment>> getCommentsStream(String postId) {
    if (Firebase.apps.isEmpty) return Stream.value([]);
    return _db.collection(communityPath).doc(postId).collection('comments').orderBy('createdAt', descending: false).snapshots().map((snapshot) => snapshot.docs.map((doc) => CommunityComment.fromDocument(doc)).toList());
  }

  Future<void> deleteCommunityPost(String id) async {
    _localCommunityPosts.removeWhere((p) => p.id == id);
    _notifyCommunityStatic();
    if (Firebase.apps.isEmpty) return;
    await _db.collection(communityPath).doc(id).delete();
  }

  Future<List<JobModel>> fetchRecentJobs({int limit = 25}) async {
    if (Firebase.apps.isEmpty) return List.from(_localJobs);
    final snapshot = await _db.collection(jobsPath).orderBy('createdAt', descending: true).limit(limit).get();
    return snapshot.docs.map((doc) => JobModel.fromDocument(doc)).toList();
  }

  Future<List<JobModel>> searchJobsByText(String query, {int limit = 25}) async {
    final lowerQuery = query.toLowerCase();
    final source = await fetchRecentJobs(limit: limit);
    return source.where((job) {
      final pos = job.position.toLowerCase();
      final loc = job.location.toLowerCase();
      return pos.contains(lowerQuery) || loc.contains(lowerQuery);
    }).toList();
  }
}
