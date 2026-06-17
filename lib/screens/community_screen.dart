import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/firebase_service.dart';
import '../services/translation_service.dart';
import '../theme/app_theme.dart';
import 'package:intl/intl.dart';


class CommunityScreen extends StatefulWidget {
  final String language;
  final bool isDarkTheme;

  const CommunityScreen({
    super.key,
    required this.language,
    required this.isDarkTheme,
  });

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  final FirebaseService _firebaseService = FirebaseService();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();

  void _showPostDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 20,
          right: 20,
          top: 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              TranslationService.translate(
                'post_to_community',
                widget.language,
              ),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _titleController,
              decoration: InputDecoration(
                hintText: "Title / Question",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _contentController,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: "Description",
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _submitPost,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.natureGreen,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  "Post Now",
                  style: TextStyle(color: Colors.white, fontSize: 16),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  void _submitPost() async {
    String authorId = FirebaseService.currentUserId ?? 'local';
    String authorName = 'Guest Farmer';

    try {
      if (Firebase.apps.isNotEmpty) {
        final user = FirebaseAuth.instance.currentUser;
        if (user != null) {
          authorId = user.uid;
          authorName = user.displayName ?? "Farmer ${user.uid.substring(0, 4)}";
        }
      }
    } catch (_) {}

    if (_titleController.text.isNotEmpty &&
        _contentController.text.isNotEmpty) {
      final post = CommunityPost(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        authorId: authorId,
        authorName: authorName,
        title: _titleController.text.trim(),
        content: _contentController.text.trim(),
        upvotes: [],
        createdAt: DateTime.now(),
      );
      await _firebaseService.postToCommunity(post);

      _titleController.clear();
      _contentController.clear();
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          TranslationService.translate('community_forum', widget.language),
        ),
      ),
      body: Column(
        children: [
          if (Firebase.apps.isEmpty)
            Container(
              width: double.infinity,
              color: Colors.orange.shade50,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: InkWell(
                onTap: () => _showSyncHelp(context),
                child: Row(children: [
                  const Icon(Icons.phone_android, size: 16, color: Colors.orange),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Local Only — posts are saved on this phone only. Tap to learn how to enable Cloud Sync.',
                      style: TextStyle(fontSize: 12, color: Colors.orange.shade800, fontWeight: FontWeight.w600),
                    ),
                  ),
                  Icon(Icons.chevron_right, size: 16, color: Colors.orange.shade300),
                ]),
              ),
            ),
          Expanded(

            child: RefreshIndicator(
              onRefresh: () async {
                setState(() {});
                await Future.delayed(const Duration(milliseconds: 500));
              },
              child: StreamBuilder<List<CommunityPost>>(
                stream: _firebaseService.getCommunityStream(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData) {
                    return const Center(
                      child: CircularProgressIndicator(color: AppTheme.natureGreen),
                    );
                  }

                  final posts = snapshot.data ?? [];
                  return _buildPostList(posts);
                },
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showPostDialog,
        backgroundColor: AppTheme.natureGreen,
        child: const Icon(Icons.add_comment_rounded, color: Colors.white),
      ),
    );
  }

  Widget _buildPostList(List<CommunityPost> posts) {
    if (posts.isEmpty) {
      return ListView(
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.7,
            child: Center(
              child: Text(
                TranslationService.translate(
                  'forum_empty',
                  widget.language,
                ),
              ),
            ),
          ),
        ],
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: posts.length,
      itemBuilder: (context, index) {
        final post = posts[index];
        return _CommunityPostCard(
          post: post,
          language: widget.language,
          isDark: widget.isDarkTheme,
          onUpvote: () => _firebaseService.upvotePost(
            post.id,
            FirebaseService.currentUserId ?? 'local',
          ),
        );
      },
    );
  }

  void _showSyncHelp(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.cloud_off, color: Colors.orange),
            SizedBox(width: 10),
            Text('Cloud Sync Disabled'),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This app is currently in "Local Only" mode because Firebase is not configured.',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 12),
            Text('To enable sync between phones:'),
            SizedBox(height: 8),
            Text('1. Go to Firebase Console'),
            Text('2. Download "google-services.json"'),
            Text('3. Place it in the "android/app/" folder'),
            Text('4. Hot restart the app'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }
}


class _CommunityPostCard extends StatelessWidget {
  final CommunityPost post;
  final String language;
  final bool isDark;
  final VoidCallback onUpvote;

  const _CommunityPostCard({
    required this.post,
    required this.language,
    required this.isDark,
    required this.onUpvote,
  });

  @override
  Widget build(BuildContext context) {
    final userId = FirebaseService.currentUserId;
    final hasUpvoted = userId != null && post.upvotes.contains(userId);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: Colors.grey[200],
                  child: const Icon(Icons.person, color: Colors.grey),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      post.authorName,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    if (post.createdAt != null)
                      Text(
                        DateFormat('MMM dd, hh:mm a').format(post.createdAt!),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                  ],
                ),
                const Spacer(),
                if (userId == post.authorId)
                  IconButton(
                    icon: const Icon(
                      Icons.delete_outline,
                      color: Colors.redAccent,
                      size: 20,
                    ),
                    onPressed: () =>
                        FirebaseService().deleteCommunityPost(post.id),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              post.title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              post.content,
              style: TextStyle(
                color: isDark ? Colors.grey[300] : Colors.grey[800],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _ActionButton(
                  icon: hasUpvoted ? Icons.thumb_up : Icons.thumb_up_outlined,
                  label: post.upvotes.length.toString(),
                  color: hasUpvoted ? AppTheme.natureGreen : Colors.grey,
                  onTap: onUpvote,
                ),
                const SizedBox(width: 16),
                _ActionButton(
                  icon: Icons.comment_outlined,
                  label: post.commentCount.toString(),
                  color: Colors.grey,
                  onTap: () {
                    // Navigate to details screen or expand comments
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
