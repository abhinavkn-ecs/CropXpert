import 'package:flutter/material.dart';
import '../services/market_service.dart';
import '../services/translation_service.dart';
import '../theme/app_theme.dart';

class MarketScreen extends StatefulWidget {
  final String language;

  const MarketScreen({super.key, required this.language});

  @override
  State<MarketScreen> createState() => _MarketScreenState();
}

class _MarketScreenState extends State<MarketScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final MarketService _marketService = MarketService();
  late Future<List<MarketPrice>> _marketDataFuture;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _marketDataFuture = _marketService.fetchLiveMarketData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _refreshData() {
    setState(() {
      _marketDataFuture = _marketService.fetchLiveMarketData();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          TranslationService.translate('market_title', widget.language),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _refreshData),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          tabs: [
            Tab(
              text: TranslationService.translate(
                'category_all',
                widget.language,
              ),
            ),
            Tab(
              text: TranslationService.translate(
                'category_grains',
                widget.language,
              ),
            ),
            Tab(
              text: TranslationService.translate(
                'category_vegetables',
                widget.language,
              ),
            ),
            Tab(
              text: TranslationService.translate(
                'category_seeds',
                widget.language,
              ),
            ),
            Tab(
              text: TranslationService.translate(
                'tab_trends',
                widget.language,
              ),
            ),
          ],
        ),
      ),
      body: FutureBuilder<List<MarketPrice>>(
        future: _marketDataFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(color: AppTheme.natureGreen),
                  const SizedBox(height: 16),
                  Text(
                    TranslationService.translate(
                      'market_news_analyzing',
                      widget.language,
                    ),
                  ),
                ],
              ),
            );
          }

          if (snapshot.hasError) {
            final errorString = snapshot.error.toString();
            final isMissingKey = errorString.contains('AGMARKNET_API_KEY');

            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      isMissingKey ? Icons.vpn_key_outlined : Icons.error_outline,
                      color: isMissingKey ? Colors.orange : Colors.red,
                      size: 64,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      isMissingKey
                          ? TranslationService.translate('api_key_missing', widget.language)
                          : errorString,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: isMissingKey ? Colors.orange : Colors.red,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (isMissingKey)
                      Text(
                        TranslationService.translate('market_key_help', widget.language),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.grey),
                      ),
                    const SizedBox(height: 32),
                    ElevatedButton.icon(
                      onPressed: _refreshData,
                      icon: const Icon(Icons.refresh),
                      label: Text(TranslationService.translate('refresh', widget.language)),
                    ),
                  ],
                ),
              ),
            );
          }

          final allItems = snapshot.data ?? [];

          return Column(
            children: [
              Container(
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: AppTheme.natureGreen.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.natureGreen.withValues(alpha: 0.2),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.scale_rounded,
                      color: AppTheme.natureGreen,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        TranslationService.translate('market_unit_info', widget.language),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.natureGreen,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildPriceList(allItems),
                    _buildPriceList(allItems.where((e) => e.category == 'grains').toList()),
                    _buildPriceList(allItems.where((e) => e.category == 'vegetables').toList()),
                    _buildPriceList(allItems.where((e) => e.category == 'seeds').toList()),
                    _buildTrendsView(allItems),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTrendsView(List<MarketPrice> items) {
    if (items.isEmpty) {
      return Center(
        child: Text(
          TranslationService.translate('jobs_no_data', widget.language),
        ),
      );
    }

    // Sort items by absolute change percentage to show most volatile ones first
    final sortedItems = List<MarketPrice>.from(items)
      ..sort((a, b) {
        final changeA = (a.changePercent ?? 0).abs();
        final changeB = (b.changePercent ?? 0).abs();
        return changeB.compareTo(changeA);
      });

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: sortedItems.length,
      itemBuilder: (context, index) {
        final item = sortedItems[index];
        final change = item.changePercent;
        final isPositive = change != null && change >= 0;

        return Card(
          margin: const EdgeInsets.only(bottom: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: AppTheme.natureGreen.withValues(alpha: 0.1),
                      child: Icon(
                        _getCategoryIcon(item.category),
                        color: AppTheme.natureGreen,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.cropName,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            "${item.mandi}, ${item.district}",
                            style: TextStyle(color: Colors.grey[600], fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '₹${item.price.toStringAsFixed(0)} ${TranslationService.translate('per_quintal', widget.language)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        if (change != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: (isPositive ? Colors.green : Colors.red)
                                  .withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              '${isPositive ? '↑' : '↓'} ${change.abs().toStringAsFixed(1)}%',
                              style: TextStyle(
                                color: isPositive ? Colors.green : Colors.red,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                const Divider(height: 24),
                Text(
                  TranslationService.translate('price_movement', widget.language),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 12),
                _buildWeeklyReport(item),
              ],
            ),
          ),
        );
      },
    );
  }


  Widget _buildPriceList(List<MarketPrice> items) {
    if (items.isEmpty) {
      return Center(
        child: Text(
          TranslationService.translate('jobs_no_data', widget.language),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final change = item.changePercent;
        final isPositive = change != null && change >= 0;

        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 2,
          child: ExpansionTile(
            leading: CircleAvatar(
              backgroundColor: AppTheme.natureGreen.withValues(alpha: 0.1),
              child: Icon(
                _getCategoryIcon(item.category),
                color: AppTheme.natureGreen,
                size: 20,
              ),
            ),
            title: Text(
              item.cropName,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text("${item.mandi}, ${item.district}"),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '₹${item.price.toStringAsFixed(0)} ${TranslationService.translate('per_quintal', widget.language)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                if (change != null)
                  Text(
                    '${isPositive ? '↑' : '↓'} ${change.abs().toStringAsFixed(1)}%',
                    style: TextStyle(
                      color: isPositive ? Colors.green : Colors.red,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
            ),
            children: [_buildWeeklyReport(item)],
          ),
        );
      },
    );
  }

  Widget _buildWeeklyReport(MarketPrice item) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Premium Mandi & Unit Details Section
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey[200]!),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(Icons.storefront_rounded, size: 16, color: AppTheme.natureGreen),
                    const SizedBox(width: 8),
                    Text(
                      "${TranslationService.translate('detail_mandi', widget.language)}: ",
                      style: TextStyle(fontSize: 12, color: Colors.grey[600], fontWeight: FontWeight.bold),
                    ),
                    Expanded(
                      child: Text(
                        item.mandi,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
                if (item.district.isNotEmpty || item.state.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined, size: 16, color: AppTheme.natureGreen),
                      const SizedBox(width: 8),
                      Text(
                        "${TranslationService.translate('location', widget.language)}: ",
                        style: TextStyle(fontSize: 12, color: Colors.grey[600], fontWeight: FontWeight.bold),
                      ),
                      Expanded(
                        child: Text(
                          "${item.district}${item.district.isNotEmpty && item.state.isNotEmpty ? ', ' : ''}${item.state}",
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.scale_rounded, size: 16, color: AppTheme.natureGreen),
                    const SizedBox(width: 8),
                    Text(
                      "${TranslationService.translate('detail_unit', widget.language)}: ",
                      style: TextStyle(fontSize: 12, color: Colors.grey[600], fontWeight: FontWeight.bold),
                    ),
                    Expanded(
                      child: Text(
                        "1 ${TranslationService.translate('quintal_unit', widget.language)} (100 kg)",
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.natureGreen),
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Row(
            children: [
              const Icon(Icons.auto_graph, size: 18, color: Colors.blueGrey),
              const SizedBox(width: 8),
              Text(
                TranslationService.translate('report_weekly', widget.language),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.blueGrey,
                ),
              ),
              const Spacer(),
              Text(
                item.date,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              height: 150, // Increased slightly for data text
              child: Row(
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(item.historicalPrices.length, (index) {
                  final price = item.historicalPrices[index];
                  final dateStr = item.historicalDates[index];
                  final maxPrice = item.historicalPrices.reduce(
                    (a, b) => a > b ? a : b,
                  );
                  final height = maxPrice == 0 ? 0.0 : (price / maxPrice) * 70;
                  final isToday = index == item.historicalPrices.length - 1;

                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          '₹${price.toStringAsFixed(0)}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                            color: isToday ? AppTheme.natureGreen : Colors.blueGrey,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          width: 32, // Slightly wider
                          height: height,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: isToday
                                  ? [
                                      AppTheme.natureGreen,
                                      AppTheme.natureGreen.withValues(alpha: 0.7),
                                    ]
                                  : [Colors.grey[400]!, Colors.grey[300]!],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          dateStr,
                          style: const TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                      ],
                    ),
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _getCategoryIcon(String category) {
    switch (category) {
      case 'grains':
        return Icons.grass;
      case 'vegetables':
        return Icons.restaurant;
      case 'seeds':
        return Icons.grain;
      default:
        return Icons.shopping_basket;
    }
  }
}
