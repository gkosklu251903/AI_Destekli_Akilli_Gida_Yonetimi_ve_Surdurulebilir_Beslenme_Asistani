import 'package:flutter/material.dart';
import '../models/food_waste_impact.dart';
import '../services/food_waste_impact_service.dart';

class FoodWasteImpactScreen extends StatefulWidget {
  final String userId;

  const FoodWasteImpactScreen({super.key, required this.userId});

  @override
  State<FoodWasteImpactScreen> createState() => _FoodWasteImpactScreenState();
}

class _FoodWasteImpactScreenState extends State<FoodWasteImpactScreen> {
  final FoodWasteImpactService _service = FoodWasteImpactService();
  late Future<GlobalImpactSummary> _impactFuture;
  late Future<List<FoodWasteImpact>> _historyFuture;

  double _foodWasteKg = 0.5;
  String _selectedCategory = 'vegetables';

  @override
  void initState() {
    super.initState();
    _impactFuture = _service.calculateGlobalImpact(widget.userId);
    _historyFuture = _service.getImpactHistory(widget.userId);
  }

  void _recordNewImpact() async {
    final impact = await _service.recordWastePrevention(
      userId: widget.userId,
      foodWasteKg: _foodWasteKg,
      foodCategory: _selectedCategory,
    );

    // In a real app, save to database
    await _service.saveImpactRecord(impact);

    if (mounted) {
      setState(() {
        _impactFuture = _service.calculateGlobalImpact(widget.userId);
        _historyFuture = _service.getImpactHistory(widget.userId);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gıda israfı kaydı başarıyla oluşturuldu!'),
          backgroundColor: Colors.green,
        ),
      );

      _foodWasteKg = 0.5;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gıda İsrafı Küresel Etkisi'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Global Impact Summary
            FutureBuilder<GlobalImpactSummary>(
              future: _impactFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(child: Text('Hata: ${snapshot.error}'));
                }

                final summary = snapshot.data!;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Impact Summary Card
                    Card(
                      color: const Color(0x1A4CAF50),
                      elevation: 4,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Toplam Etkisi',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _service.getImpactInsight(summary),
                              style: const TextStyle(fontSize: 14),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Impact Metrics
                    const Text(
                      'Çevre Etkisi',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),

                    _buildImpactMetricCard(
                      'Tasarruf Edilen Gıda',
                      '${summary.totalFoodWastePrevented.toStringAsFixed(1)} kg',
                      Icons.restaurant,
                      Colors.orange,
                    ),
                    const SizedBox(height: 12),

                    _buildImpactMetricCard(
                      'CO₂ Tasarrufu',
                      '${summary.totalCO2Saved.toStringAsFixed(1)} kg',
                      Icons.cloud,
                      Colors.blue,
                    ),
                    const SizedBox(height: 12),

                    _buildImpactMetricCard(
                      'Su Tasarrufu',
                      '${summary.totalWaterSaved.toStringAsFixed(0)} litre',
                      Icons.water_drop,
                      Colors.cyan,
                    ),
                    const SizedBox(height: 12),

                    _buildImpactMetricCard(
                      'Para Tasarrufu',
                      '${summary.totalMoneySaved.toStringAsFixed(2)} TL',
                      Icons.savings,
                      Colors.green,
                    ),
                    const SizedBox(height: 24),

                    // Real-world equivalents
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0x1AFFC107),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.amber),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Gerçek Hayat İmpakı',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Icon(Icons.eco, color: Colors.green),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  summary.co2EquivalentText,
                                  style: const TextStyle(fontSize: 14),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(Icons.water, color: Colors.blue),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  summary.waterEquivalentText,
                                  style: const TextStyle(fontSize: 14),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),

            const SizedBox(height: 32),

            // Record New Impact
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Yeni Kayıt Ekle',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Category Selection
                    const Text(
                      'Gıda Kategorisi',
                      style: TextStyle(fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedCategory,
                      items:
                          [
                                'vegetables',
                                'meat',
                                'dairy',
                                'grains',
                                'fruits',
                                'fish',
                                'processed',
                              ]
                              .map(
                                (category) => DropdownMenuItem(
                                  value: category,
                                  child: Text(_getCategoryLabel(category)),
                                ),
                              )
                              .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            _selectedCategory = value;
                          });
                        }
                      },
                      decoration: InputDecoration(
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Amount Input
                    const Text(
                      'Gıda Miktarı (kg)',
                      style: TextStyle(fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    Slider(
                      value: _foodWasteKg,
                      min: 0.1,
                      max: 10,
                      divisions: 99,
                      label: _foodWasteKg.toStringAsFixed(2),
                      onChanged: (value) {
                        setState(() {
                          _foodWasteKg = value;
                        });
                      },
                    ),
                    Center(
                      child: Text(
                        '${_foodWasteKg.toStringAsFixed(2)} kg',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Submit Button
                    ElevatedButton.icon(
                      onPressed: _recordNewImpact,
                      icon: const Icon(Icons.check),
                      label: const Text('Kaydı Ekle'),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 48),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 32),

            // Recent Records
            const Text(
              'Son Kayıtlar',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),

            FutureBuilder<List<FoodWasteImpact>>(
              future: _historyFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError || snapshot.data == null) {
                  return const Text('Kayıtlar yüklenemedi');
                }

                final history = snapshot.data!;

                if (history.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        children: [
                          Icon(
                            Icons.history,
                            size: 48,
                            color: const Color(0x809E9E9E),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Henüz kayıt yok',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: history.length,
                  itemBuilder: (context, index) {
                    final impact = history[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0x0D9E9E9E),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0x339E9E9E)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _getCategoryLabel(impact.foodCategory),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  '${impact.foodWasteKg.toStringAsFixed(1)} kg',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'CO₂: ${impact.estimatedCO2Savings.toStringAsFixed(1)} kg',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey,
                                  ),
                                ),
                                Text(
                                  'Su: ${impact.estimatedWaterSavings.toStringAsFixed(0)} L',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImpactMetricCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withAlpha((0.1 * 255).round()),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontSize: 14, color: Colors.grey),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getCategoryLabel(String category) {
    switch (category) {
      case 'vegetables':
        return '🥒 Sebzeler';
      case 'meat':
        return '🥩 Et';
      case 'dairy':
        return '🧈 Süt Ürünleri';
      case 'grains':
        return '🌾 Tahıller';
      case 'fruits':
        return '🍎 Meyveler';
      case 'fish':
        return '🐟 Balık';
      case 'processed':
        return '📦 İşlenmiş Gıda';
      default:
        return category;
    }
  }
}
