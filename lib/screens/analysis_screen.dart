import 'package:flutter/material.dart';
import '../database/db_helper.dart';
import '../models/food.dart';

class AnalysisScreen extends StatefulWidget {
  final String userId;
  const AnalysisScreen({super.key, required this.userId});

  @override
  State<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends State<AnalysisScreen> {
  final DatabaseHelper _dbHelper = DatabaseHelper();
  Map<String, double> categories = {};
  int totalFoods = 0;

  @override
  void initState() {
    super.initState();
    _loadAnalysis();
  }

  Future<void> _loadAnalysis() async {
    List<Food> foods = await _dbHelper.getFoodsForUser(widget.userId);
    Map<String, double> counts = {};

    for (var food in foods) {
      counts[food.category] = (counts[food.category] ?? 0) + food.quantity;
    }

    setState(() {
      categories = counts;
      totalFoods = foods.length;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Beslenme Alışkanlıkları Analizi')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            const Text(
              'Dolaptaki Gıda Kategorileri',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Text('Toplam Gıda: $totalFoods'),
            const SizedBox(height: 20),
            Expanded(
              child: categories.isEmpty
                  ? const Center(child: Text('Henüz gıda eklenmemiş'))
                  : ListView(
                      children: categories.entries.map((entry) {
                        return ListTile(
                          title: Text(entry.key),
                          trailing: Text('${entry.value} ürün'),
                        );
                      }).toList(),
                    ),
            ),
            const SizedBox(height: 20),
            const Text(
              'İpuçları: Sağlıklı beslenme için kategorilerinizi dengeleyin!',
            ),
          ],
        ),
      ),
    );
  }
}
