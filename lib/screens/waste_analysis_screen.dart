import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../models/food.dart';
import '../services/waste_analysis_service.dart';

class WasteAnalysisScreen extends StatefulWidget {
  final String userId;

  const WasteAnalysisScreen({super.key, required this.userId});

  @override
  State<WasteAnalysisScreen> createState() => _WasteAnalysisScreenState();
}

class _WasteAnalysisScreenState extends State<WasteAnalysisScreen> {
  Map<String, dynamic>? _monthlyAnalysis;
  List<Map<String, dynamic>>? _wasteTrends;
  Map<String, int>? _mostWastedCategories;
  List<Food>? _recentWasted;
  List<Food>? _mostExpensiveWasted;
  List<Food>? _expiringSoonItems;
  List<String>? _recipeSuggestions;
  Map<String, double>? _reasonDistribution;
  bool _isLoading = true;
  bool _showCostTrend = false; // Toggle between % and ₺

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final results = await Future.wait([
        WasteAnalysisService.getMonthlyWasteAnalysis(widget.userId),
        WasteAnalysisService.getWasteTrends(widget.userId),
        WasteAnalysisService.getMostWastedCategories(widget.userId),
        WasteAnalysisService.getExpiringProductsAdvice(widget.userId),
        WasteAnalysisService.getWasteReasonDistribution(widget.userId),
      ]);

      if (!mounted) return;
      setState(() {
        _monthlyAnalysis = results[0] as Map<String, dynamic>;
        _wasteTrends = results[1] as List<Map<String, dynamic>>;
        _mostWastedCategories = results[2] as Map<String, int>;
        
        final advice = results[3] as Map<String, dynamic>;
        _expiringSoonItems = advice['expiringSoon'] as List<Food>;
        _recipeSuggestions = advice['recipes'] as List<String>;

        _reasonDistribution = results[4] as Map<String, double>;

        _recentWasted = _monthlyAnalysis!['recentWasted'] as List<Food>;
        _mostExpensiveWasted = _monthlyAnalysis!['mostExpensiveWasted'] as List<Food>;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Veri yüklenirken hata: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FBF9),
      appBar: AppBar(
        title: const Text(
          'İsraf Analizi',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        backgroundColor: const Color(0xFF1F5D26),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF1F5D26)))
          : RefreshIndicator(
              onRefresh: _loadData,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSummaryCard(),
                    if (_expiringSoonItems != null && _expiringSoonItems!.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      _buildActionableSuggestions(),
                    ],
                    const SizedBox(height: 20),
                    _buildEnvironmentalImpact(),
                    const SizedBox(height: 20),
                    _buildTrendChart(),
                    const SizedBox(height: 20),
                    _buildTopWastedSection(),
                    const SizedBox(height: 20),
                    _buildReasonAnalysisSection(),
                    const SizedBox(height: 20),
                    _buildCategoriesAndHistory(),
                    const SizedBox(height: 20),
                    _buildTipsSection(),
                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildSummaryCard() {
    final wasteCost = _monthlyAnalysis!['estimatedWasteCost'] as double;
    final savedCost = _monthlyAnalysis!['estimatedSavedCost'] as double;
    final wastePercentage = _monthlyAnalysis!['wastePercentage'] as double;
    final mostWastedCategory = _monthlyAnalysis!['mostWastedCategory'] as String;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _monthlyAnalysis!['month'],
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.grey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const Text(
                    'Genel Özet',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1F5D26),
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: _getWasteColor(wastePercentage).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '%${wastePercentage.toStringAsFixed(1)} İsraf',
                      style: TextStyle(
                        color: _getWasteColor(wastePercentage),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (mostWastedCategory != 'Yok') ...[
                    const SizedBox(height: 4),
                    Text(
                      'En Çok: $mostWastedCategory',
                      style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.bold),
                    ),
                  ],
                ],
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              _buildStatBox(
                'İsraf Maliyeti',
                '₺${wasteCost.toStringAsFixed(0)}',
                Icons.delete_sweep,
                Colors.redAccent,
              ),
              const SizedBox(width: 12),
              _buildStatBox(
                'Tasarruf',
                '₺${savedCost.toStringAsFixed(0)}',
                Icons.savings,
                Colors.green,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatBox(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.1)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEnvironmentalImpact() {
    final co2 = _monthlyAnalysis!['totalCO2Waste'] as double;
    final water = _monthlyAnalysis!['totalWaterWaste'] as double;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '🌍 Çevresel Etki (İsraf Kaynaklı)',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1F5D26)),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _buildImpactItem('CO₂ Salınımı', '${co2.toStringAsFixed(1)} kg', Icons.cloud_queue, Colors.blueGrey),
            const SizedBox(width: 12),
            _buildImpactItem('Su Tüketimi', '${water.toStringAsFixed(0)} L', Icons.water_drop_outlined, Colors.blue),
          ],
        ),
      ],
    );
  }

  Widget _buildImpactItem(String label, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10)],
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),
                Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
              ],
            )
          ],
        ),
      ),
    );
  }

  Widget _buildTrendChart() {
    if (_wasteTrends == null || _wasteTrends!.isEmpty) return const SizedBox.shrink();

    return Container(
      height: 320,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 20)],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _showCostTrend ? 'Maliyet Trendi (₺)' : 'İsraf Trendi (%)',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              Container(
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    _buildToggleBtn('%', !_showCostTrend),
                    _buildToggleBtn('₺', _showCostTrend),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Expanded(
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: _showCostTrend ? _getMaxYCost() : 100,
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => const Color(0xFF1F5D26).withOpacity(0.9),
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      String val = _showCostTrend ? '₺${rod.toY.toStringAsFixed(0)}' : '%${rod.toY.toStringAsFixed(1)}';
                      String type = rod.color == Colors.green ? 'Tasarruf' : 'İsraf';
                      return BarTooltipItem(
                        '$type: $val',
                        const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  show: true,
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        int index = value.toInt();
                        if (index >= 0 && index < _wasteTrends!.length) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 8.0),
                            child: Text(_wasteTrends![index]['month'], style: const TextStyle(fontSize: 10, color: Colors.grey)),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
                  leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                barGroups: _wasteTrends!.asMap().entries.map((entry) {
                  return BarChartGroupData(
                    x: entry.key,
                    barRods: _showCostTrend
                        ? [
                            BarChartRodData(
                              toY: entry.value['wasteCost'].toDouble(),
                              color: Colors.redAccent.withOpacity(0.8),
                              width: 10,
                              borderRadius: BorderRadius.circular(2),
                            ),
                            BarChartRodData(
                              toY: entry.value['savedCost'].toDouble(),
                              color: Colors.green.withOpacity(0.8),
                              width: 10,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ]
                        : [
                            BarChartRodData(
                              toY: entry.value['wastePercentage'],
                              color: _getWasteColor(entry.value['wastePercentage']),
                              width: 16,
                              borderRadius: BorderRadius.circular(4),
                              backDrawRodData: BackgroundBarChartRodData(
                                show: true,
                                toY: 100,
                                color: Colors.grey[100],
                              ),
                            ),
                          ],
                  );
                }).toList(),
              ),
            ),
          ),
          if (_showCostTrend) ...[
            const SizedBox(height: 12),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _LegendItem(color: Colors.redAccent, label: 'İsraf'),
                SizedBox(width: 16),
                _LegendItem(color: Colors.green, label: 'Tasarruf'),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildToggleBtn(String label, bool active) {
    return GestureDetector(
      onTap: () => setState(() => _showCostTrend = label == '₺'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF1F5D26) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : Colors.grey,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  double _getMaxYCost() {
    double max = 0;
    for (var trend in _wasteTrends!) {
      if (trend['wasteCost'] > max) max = trend['wasteCost'].toDouble();
      if (trend['savedCost'] > max) max = trend['savedCost'].toDouble();
    }
    return max == 0 ? 100 : max * 1.2;
  }

  Widget _buildTopWastedSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '💎 Bu Ayın En Maliyetli İsrafları',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1F5D26)),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10)],
          ),
          child: _mostExpensiveWasted == null || _mostExpensiveWasted!.isEmpty
              ? const Center(child: Padding(
                  padding: EdgeInsets.all(20.0),
                  child: Text('Bu ay israf kaydı bulunmuyor.', style: TextStyle(color: Colors.grey)),
                ))
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _mostExpensiveWasted!.length,
                  separatorBuilder: (context, index) => const Divider(height: 24),
                  itemBuilder: (context, index) {
                    final item = _mostExpensiveWasted![index];
                    return Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.redAccent.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.money_off, color: Colors.redAccent, size: 24),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                              Text(item.category, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                            ],
                          ),
                        ),
                        Text(
                          '₺${item.price.toStringAsFixed(0)}',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.redAccent),
                        ),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildCategoriesAndHistory() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 2, child: _buildCategoryDistribution()),
        const SizedBox(width: 16),
        Expanded(flex: 3, child: _buildRecentWasteList()),
      ],
    );
  }

  Widget _buildCategoryDistribution() {
    if (_mostWastedCategories == null || _mostWastedCategories!.isEmpty) {
      return Container(
        height: 200,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
        child: const Center(child: Text('Veri yok')),
      );
    }

    return Container(
      height: 240,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Kategoriler', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          const SizedBox(height: 12),
          ..._mostWastedCategories!.entries.take(4).map((e) => Padding(
            padding: const EdgeInsets.only(bottom: 12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(e.key, style: const TextStyle(fontSize: 11)),
                    Text('${e.value} ürün', style: const TextStyle(fontSize: 10, color: Colors.grey)),
                  ],
                ),
                const SizedBox(height: 4),
                LinearProgressIndicator(
                  value: e.value / 10,
                  backgroundColor: Colors.grey[100],
                  valueColor: AlwaysStoppedAnimation<Color>(_getWasteColor(25)),
                  minHeight: 4,
                  borderRadius: BorderRadius.circular(2),
                ),
              ],
            ),
          )),
        ],
      ),
    );
  }

  Widget _buildRecentWasteList() {
    return Container(
      height: 240,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Son İşraflar', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          const SizedBox(height: 12),
          Expanded(
            child: _recentWasted == null || _recentWasted!.isEmpty
                ? const Center(child: Text('Yeni israf yok', style: TextStyle(fontSize: 11, color: Colors.grey)))
                : ListView.builder(
                    itemCount: _recentWasted!.length,
                    itemBuilder: (context, i) {
                      final item = _recentWasted![i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12.0),
                        child: Row(
                          children: [
                            const Icon(Icons.circle, size: 6, color: Colors.redAccent),
                            const SizedBox(width: 8),
                            Expanded(child: Text(item.name, style: const TextStyle(fontSize: 11), overflow: TextOverflow.ellipsis)),
                            Text('₺${item.price.toStringAsFixed(0)}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionableSuggestions() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4E5), // Soft orange/peach alert
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.orange.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: Colors.orange,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.timer_outlined, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'İsrafı Önle, Hemen Değerlendir!',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF855D10),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Dolabınızda 1-2 gün içinde bozulacak ürünler var:',
            style: TextStyle(fontSize: 13, color: Color(0xFF855D10)),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _expiringSoonItems!.map((food) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.7),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.orange.withOpacity(0.2)),
              ),
              child: Text(
                '${food.name} (${food.daysUntilExpiry} gün)',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.orange),
              ),
            )).toList(),
          ),
          const Divider(height: 32, color: Colors.orange),
          const Row(
            children: [
              Icon(Icons.auto_awesome, color: Colors.orange, size: 18),
              SizedBox(width: 8),
              Text(
                'Yapay Zeka Önerileri:',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF855D10)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...(_recipeSuggestions ?? []).map((recipe) => Padding(
            padding: const EdgeInsets.only(bottom: 10.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.restaurant_menu, size: 16, color: Colors.orange),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    recipe.replaceAll('• ', ''),
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF855D10),
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          )),
        ],
      ),
    );
  }

  Widget _buildTipsSection() {
    final mostWasted = _mostWastedCategories?.keys.firstOrNull;
    final tips = WasteAnalysisService.getWasteReductionTips(mostWastedCategory: mostWasted);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1F5D26), Color(0xFF2E7D32)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.lightbulb_outline, color: Colors.amber, size: 24),
              SizedBox(width: 8),
              Text(
                'Akıllı Tavsiyeler',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...tips.map((tip) => Padding(
            padding: const EdgeInsets.only(bottom: 8.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('• ', style: TextStyle(color: Colors.white, fontSize: 16)),
                Expanded(
                  child: Text(
                    tip.replaceAll('• ', ''),
                    style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.4),
                  ),
                ),
              ],
            ),
          )),
        ],
      ),
    );
  }

  Widget _buildReasonAnalysisSection() {
    if (_reasonDistribution == null || _reasonDistribution!.isEmpty) {
      return const SizedBox.shrink();
    }

    // Find top reason
    final topReason = _reasonDistribution!.entries.reduce((a, b) => a.value > b.value ? a : b);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '🔍 İsraf Nedenleri Analizi',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF1F5D26)),
          ),
          const SizedBox(height: 16),
          // Highlighting banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF1F5D26).withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF1F5D26).withOpacity(0.1)),
            ),
            child: Text(
              'En büyük israf sebebi: ${topReason.key} (%${topReason.value.toStringAsFixed(0)})',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Color(0xFF1F5D26),
                fontSize: 14,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              // Pie Chart
              SizedBox(
                height: 140,
                width: 140,
                child: PieChart(
                  PieChartData(
                    sectionsSpace: 2,
                    centerSpaceRadius: 30,
                    sections: _reasonDistribution!.entries.map((e) {
                      return PieChartSectionData(
                        color: _getReasonColor(e.key),
                        value: e.value,
                        title: '%${e.value.toStringAsFixed(0)}',
                        radius: 40,
                        titleStyle: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(width: 20),
              // Legend
              Expanded(
                child: Column(
                  children: _reasonDistribution!.entries.map((e) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8.0),
                      child: Row(
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: _getReasonColor(e.key),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              e.key,
                              style: const TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _getReasonColor(String reason) {
    switch (reason) {
      case 'Unutuldu':
        return Colors.orange;
      case 'Fazla alındı':
        return Colors.redAccent;
      case 'Beğenilmedi':
        return Colors.purple;
      case 'Bozuldu':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  Color _getWasteColor(double percentage) {
    if (percentage < 15) return Colors.green;
    if (percentage < 35) return Colors.orange;
    return Colors.redAccent;
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
      ],
    );
  }
}
