import 'package:flutter/material.dart';
import '../models/health_risk_analysis.dart';
import '../services/health_risk_service.dart';

class HealthRiskAnalysisScreen extends StatefulWidget {
  final String userId;

  const HealthRiskAnalysisScreen({super.key, required this.userId});

  @override
  State<HealthRiskAnalysisScreen> createState() =>
      _HealthRiskAnalysisScreenState();
}

class _HealthRiskAnalysisScreenState extends State<HealthRiskAnalysisScreen> {
  final HealthRiskAnalysisService _service = HealthRiskAnalysisService();
  late Future<HealthRiskAnalysis> _analysisFuture;

  @override
  void initState() {
    super.initState();
    _analysisFuture = _service.analyzeHealthRisk(widget.userId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AI Sağlık Risk Analizi'), elevation: 0),
      body: FutureBuilder<HealthRiskAnalysis>(
        future: _analysisFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('Hata: ${snapshot.error}'));
          }

          final analysis = snapshot.data!;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Risk Level Card
                Card(
                  elevation: 4,
                  color: _getRiskLevelColor(analysis.riskLevel),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Sağlık Risk Seviyesi',
                          style: TextStyle(fontSize: 14, color: Colors.white70),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          analysis.riskLevel.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          analysis.riskDescription,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Analiz edilen gün sayısı: ${analysis.daysAnalyzed}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Nutrition Metrics
                const Text(
                  'Beslenme Metrikleri',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),

                _buildMetricCard(
                  'Günlük Kalori',
                  '${analysis.averageDailyCalories.toStringAsFixed(0)} kcal',
                  'Önerilen: 2000 kcal',
                  Icons.local_fire_department,
                  Colors.orange,
                ),
                const SizedBox(height: 12),

                _buildMetricCard(
                  'Yağ Tüketimi',
                  '${analysis.averageDailyFat.toStringAsFixed(1)} g',
                  'Önerilen: 65-78 g',
                  Icons.opacity,
                  Colors.red,
                ),
                const SizedBox(height: 12),

                _buildMetricCard(
                  'Protein Alımı',
                  '${analysis.averageDailyProtein.toStringAsFixed(1)} g',
                  'Minimum: 50 g',
                  Icons.fitness_center,
                  Colors.purple,
                ),
                const SizedBox(height: 12),

                _buildMetricCard(
                  'Karbonhidrat',
                  '${analysis.averageDailyCarbs.toStringAsFixed(1)} g',
                  'Hedef: 225-325 g',
                  Icons.grain,
                  Colors.blue,
                ),
                const SizedBox(height: 12),

                _buildMetricCard(
                  'Lif',
                  '${analysis.averageDailyFiber.toStringAsFixed(1)} g',
                  'Minimum: 25 g',
                  Icons.eco,
                  Colors.teal,
                ),
                const SizedBox(height: 12),

                _buildMetricCard(
                  'Sebze Tüketimi',
                  '${analysis.averageDailyVegetables.toStringAsFixed(0)} g',
                  'Hedef: 400 g (5 porsiyon)',
                  Icons.spa,
                  Colors.green,
                ),
                const SizedBox(height: 24),

                const Text(
                  'Tüketilen Besinler',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                if (analysis.consumedFoods.isEmpty)
                  const Text(
                    'Henüz yeterli tüketim verisi yok. Lütfen öğünlerinizi tamamlayın.',
                    style: TextStyle(fontSize: 14, color: Colors.grey),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: analysis.consumedFoods.map((food) {
                      return Chip(
                        label: Text(food),
                        backgroundColor: Colors.green.shade50,
                      );
                    }).toList(),
                  ),
                const SizedBox(height: 24),

                // Recommendations
                const Text(
                  'Öneriler',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),

                ...analysis.recommendations.map((rec) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.blue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border(
                          left: BorderSide(color: Colors.blue, width: 4),
                        ),
                      ),
                      child: Text(
                        '💡 $rec',
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                  );
                }),

                const SizedBox(height: 24),

                // Action Button
                ElevatedButton.icon(
                  onPressed: () {
                    setState(() {
                      _analysisFuture = _service.analyzeHealthRisk(
                        widget.userId,
                      );
                    });
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Analizi Yenile'),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildMetricCard(
    String title,
    String value,
    String subtitle,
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
                color: color.withValues(alpha: 0.1),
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
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getRiskLevelColor(String riskLevel) {
    switch (riskLevel) {
      case 'low':
        return Colors.green;
      case 'moderate':
        return Colors.orange;
      case 'high':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}
