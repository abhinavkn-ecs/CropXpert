import 'package:flutter/material.dart';
import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/firebase_service.dart';
import '../services/translation_service.dart';
import '../theme/app_theme.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/user_profile.dart';
import 'post_marketplace_item_screen.dart';

class MarketplaceScreen extends StatefulWidget {
  final String language;

  const MarketplaceScreen({super.key, required this.language});

  @override
  State<MarketplaceScreen> createState() => _MarketplaceScreenState();
}

class _MarketplaceScreenState extends State<MarketplaceScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final FirebaseService _firebaseService = FirebaseService();
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  UserRole _userRole = UserRole.farmer; // Default to farmer

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text.toLowerCase();
      });
    });
    _loadUserRole();
  }

  Future<void> _loadUserRole() async {
    final role = await FirebaseService.getCurrentUserRole();
    if (mounted) {
      setState(() {
        _userRole = role;
      });
    }
  }

  Future<void> _refreshItems() async {
    setState(() {});
    // Add a small delay for better UX
    await Future.delayed(const Duration(milliseconds: 500));
  }

  @override
  void dispose() {
    _searchController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isCloud = Firebase.apps.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          TranslationService.translate('nav_marketplace', widget.language),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: [
            Tab(
              text: TranslationService.translate(
                'crops_for_sale',
                widget.language,
              ),
            ),
            Tab(
              text: TranslationService.translate(
                'tools_for_sale',
                widget.language,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search items, locations...',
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
          ),
          if (!isCloud)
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
                      'Local Only — items stay on this phone. Tap to learn how to enable Cloud Sync.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.orange.shade800,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right, size: 16, color: Colors.orange.shade300),
                ]),
              ),
            ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                RefreshIndicator(
                  onRefresh: _refreshItems,
                  child: _buildItemList('crop'),
                ),
                RefreshIndicator(
                  onRefresh: _refreshItems,
                  child: _buildItemList('equipment'),
                ),
              ],
            ),
          ),
        ],
      ),

      floatingActionButton: (_userRole == UserRole.farmer || _userRole == UserRole.seller)
          ? FloatingActionButton.extended(
              onPressed: () async {
                final currentType = _tabController.index == 1 ? 'equipment' : 'crop';
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        PostMarketplaceItemScreen(
                          language: widget.language,
                          initialType: currentType,
                        ),
                  ),
                );
                if (result == true) {
                  setState(() {}); // Refresh local items
                }
              },
              backgroundColor: AppTheme.natureGreen,
              icon: const Icon(Icons.add, color: Colors.white),
              label: Text(
                TranslationService.translate('post_item', widget.language),
                style: const TextStyle(color: Colors.white),
              ),
            )
          : null,
    );
  }

  Widget _buildItemList(String type) {
    return StreamBuilder<List<MarketplaceItem>>(
      stream: _firebaseService.getMarketplaceStream(type: type),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: AppTheme.natureGreen),
          );
        }

        final items = snapshot.data ?? [];

        final filteredItems = items.where((item) {
          if (_searchQuery.isEmpty) return true;
          return item.name.toLowerCase().contains(_searchQuery) ||
                 item.location.toLowerCase().contains(_searchQuery) ||
                 item.description.toLowerCase().contains(_searchQuery);
        }).toList();

        return _buildItemListView(filteredItems);
      },
    );
  }

  Widget _buildItemListView(List<MarketplaceItem> items) {
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.shopping_basket_outlined,
              size: 64,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              TranslationService.translate(
                'marketplace_empty',
                widget.language,
              ),
              style: TextStyle(color: Colors.grey[600], fontSize: 16),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return _buildItemCard(item);
      },
    );
  }

  Widget _buildImagePlaceholder() {
    return Container(
      height: 180,
      width: double.infinity,
      color: Colors.grey[200],
      child: const Icon(
        Icons.image_outlined,
        size: 48,
        color: Colors.grey,
      ),
    );
  }

  Widget _buildItemCard(MarketplaceItem item) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (item.imageUrl != null && item.imageUrl!.isNotEmpty)
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
              child: item.imageUrl!.startsWith('http')
                  ? Image.network(
                      item.imageUrl!,
                      height: 180,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => _buildImagePlaceholder(),
                    )
                  : Image.file(
                      File(item.imageUrl!),
                      height: 180,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => _buildImagePlaceholder(),
                    ),
            )
          else
            _buildImagePlaceholder(),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        item.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (item.uploaderId == FirebaseService.currentUserId)
                      IconButton(
                        icon: const Icon(
                          Icons.edit_outlined,
                          color: Colors.blue,
                        ),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => PostMarketplaceItemScreen(
                              language: widget.language,
                              editingItem: item,
                            ),
                          ),
                        ),
                      ),
                    if (item.uploaderId == FirebaseService.currentUserId)
                      IconButton(
                        icon: const Icon(
                          Icons.delete_outline,
                          color: Colors.redAccent,
                        ),
                        onPressed: () =>
                            _firebaseService.deleteMarketplaceItem(item.id),
                      ),
                    const Spacer(),
                    Text(
                      '₹${item.price.toStringAsFixed(0)} / ${item.unit}',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.natureGreen,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 16,
                      color: Colors.grey,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      item.location,
                      style: const TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  item.description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.grey[700]),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _launchCaller(item.phoneNumber),
                    icon: const Icon(Icons.call, color: Colors.white),
                    label: Text(
                      TranslationService.translate(
                        'seller_contact',
                        widget.language,
                      ),
                      style: const TextStyle(color: Colors.white),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.natureGreen,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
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

  Future<void> _launchCaller(String phone) async {
    final Uri url = Uri.parse('tel:$phone');
    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    }
  }
}
