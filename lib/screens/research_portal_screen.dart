import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../theme/app_theme.dart';
import '../config/app_config.dart';

class ResearchArticle {
  final String id;
  final String title;
  final String summary;
  final String content;
  final String author;
  final String? imageUrl;
  final List<String> tags;
  final DateTime? publishedAt;

  ResearchArticle({
    required this.id,
    required this.title,
    required this.summary,
    required this.content,
    required this.author,
    this.imageUrl,
    this.tags = const [],
    this.publishedAt,
  });

  factory ResearchArticle.fromDocument(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return ResearchArticle(
      id: doc.id,
      title: data['title'] ?? 'Untitled Article',
      summary: data['summary'] ?? '',
      content: data['content'] ?? '',
      author: data['author'] ?? 'CropXpert Team',
      imageUrl: data['imageUrl'],
      tags: List<String>.from(data['tags'] ?? []),
      publishedAt: data['publishedAt'] != null ? (data['publishedAt'] as Timestamp).toDate() : null,
    );
  }
}

class ResearchPortalScreen extends StatefulWidget {
  final String language;
  
  const ResearchPortalScreen({super.key, required this.language});

  @override
  State<ResearchPortalScreen> createState() => _ResearchPortalScreenState();
}

class _ResearchPortalScreenState extends State<ResearchPortalScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedTag = 'All';

  final List<String> _availableTags = ['All', 'Farming Techniques', 'Pest Control', 'Government Schemes', 'Technology', 'Market Trends'];

  // Mock data for local testing when Firebase is not available
  final List<ResearchArticle> _mockArticles = [
    ResearchArticle(
      id: '1',
      title: 'Modern Drip Irrigation Techniques',
      summary: 'Learn how drip irrigation can save up to 40% of water usage.',
      content: 'Drip irrigation is a type of micro-irrigation system that has the potential to save water and nutrients by allowing water to drip slowly to the roots of plants, either from above the soil surface or buried below the surface...',
      author: 'Dr. Ramesh Kumar',
      tags: ['Farming Techniques', 'Technology'],
      publishedAt: DateTime.now().subtract(const Duration(days: 5)),
    ),
    ResearchArticle(
      id: '2',
      title: 'PM-Kisan Scheme Updates 2026',
      summary: 'Everything you need to know about the latest PM-Kisan installments and eligibility.',
      content: 'The Pradhan Mantri Kisan Samman Nidhi (PM-KISAN) scheme has introduced new eligibility criteria for marginal farmers...',
      author: 'Ministry of Agriculture',
      tags: ['Government Schemes'],
      publishedAt: DateTime.now().subtract(const Duration(days: 12)),
    ),
    ResearchArticle(
      id: '3',
      title: 'Controlling Fall Armyworm in Maize',
      summary: 'Effective strategies to detect and control Fall Armyworm infestations early.',
      content: 'Fall Armyworm (Spodoptera frugiperda) is an invasive pest that can cause significant damage to maize crops. Early detection is crucial...',
      author: 'Crop Protection Institute',
      tags: ['Pest Control'],
      publishedAt: DateTime.now().subtract(const Duration(days: 20)),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text.toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Research & Best Practices'),
        backgroundColor: AppTheme.natureGreen,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          _buildSearchBar(),
          _buildTagFilter(),
          Expanded(child: _buildArticleList()),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: 'Search articles, topics...',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _searchController.clear();
                  },
                )
              : null,
          filled: true,
          fillColor: Colors.grey.shade200,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 0),
        ),
      ),
    );
  }

  Widget _buildTagFilter() {
    return SizedBox(
      height: 40,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: _availableTags.length,
        itemBuilder: (context, index) {
          final tag = _availableTags[index];
          final isSelected = tag == _selectedTag;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: ChoiceChip(
              label: Text(tag),
              selected: isSelected,
              selectedColor: AppTheme.natureGreen.withValues(alpha: 0.2),
              labelStyle: TextStyle(
                color: isSelected ? AppTheme.natureGreen : Colors.black87,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
              onSelected: (selected) {
                if (selected) {
                  setState(() => _selectedTag = tag);
                }
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildArticleList() {
    if (Firebase.apps.isNotEmpty) {
      return StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('research_articles')
            .orderBy('publishedAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator(color: AppTheme.natureGreen));
          }

          if (snapshot.hasError) {
             // Fallback to mock data if Firestore fails
             return _buildListView(_mockArticles);
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            // Fallback to mock data if Firestore is empty
            return _buildListView(_mockArticles);
          }

          final articles = snapshot.data!.docs
              .map((doc) => ResearchArticle.fromDocument(doc))
              .toList();

          return _buildListView(articles);
        },
      );
    } else {
      return _buildListView(_mockArticles);
    }
  }

  Widget _buildListView(List<ResearchArticle> articles) {
    final filteredArticles = articles.where((article) {
      final matchesSearch = _searchQuery.isEmpty ||
          article.title.toLowerCase().contains(_searchQuery) ||
          article.summary.toLowerCase().contains(_searchQuery);
          
      final matchesTag = _selectedTag == 'All' || article.tags.contains(_selectedTag);
      
      return matchesSearch && matchesTag;
    }).toList();

    if (filteredArticles.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24.0),
          child: Text(
            'No articles found matching your criteria.',
            style: TextStyle(color: Colors.grey),
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: filteredArticles.length,
      itemBuilder: (context, index) {
        final article = filteredArticles[index];
        return Card(
          elevation: 2,
          margin: const EdgeInsets.only(bottom: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => _ArticleDetailScreen(article: article),
                ),
              );
            },
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (article.imageUrl != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        article.imageUrl!,
                        height: 140,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppTheme.skyBlue.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          article.tags.isNotEmpty ? article.tags.first : 'General',
                          style: const TextStyle(
                            color: AppTheme.skyBlue,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (article.publishedAt != null)
                        Text(
                          '${article.publishedAt!.day}/${article.publishedAt!.month}/${article.publishedAt!.year}',
                          style: const TextStyle(color: Colors.grey, fontSize: 12),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    article.title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.natureGreen,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    article.summary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.black87),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ArticleDetailScreen extends StatelessWidget {
  final ResearchArticle article;

  const _ArticleDetailScreen({required this.article});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Article'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (article.imageUrl != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.network(
                  article.imageUrl!,
                  width: double.infinity,
                  height: 200,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
              const SizedBox(height: 24),
            ],
            Text(
              article.title,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppTheme.natureGreen,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.person, size: 16, color: Colors.grey),
                const SizedBox(width: 4),
                Text(
                  article.author,
                  style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                if (article.publishedAt != null)
                  Text(
                    '${article.publishedAt!.day}/${article.publishedAt!.month}/${article.publishedAt!.year}',
                    style: const TextStyle(color: Colors.grey),
                  ),
              ],
            ),
            const Divider(height: 32),
            Text(
              article.content,
              style: const TextStyle(
                fontSize: 16,
                height: 1.6,
                color: Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
