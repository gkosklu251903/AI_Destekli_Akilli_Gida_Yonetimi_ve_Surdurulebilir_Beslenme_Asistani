import 'package:flutter/material.dart';
import '../models/food.dart';
import '../database/db_helper.dart';
import '../services/notification_service.dart';

class SpoilageAlertsScreen extends StatefulWidget {
  final String userId;
  const SpoilageAlertsScreen({super.key, required this.userId});

  @override
  State<SpoilageAlertsScreen> createState() => _SpoilageAlertsScreenState();
}

class _SpoilageAlertsScreenState extends State<SpoilageAlertsScreen> {
  List<Food> expiredFoods = [];
  List<Food> expiringFoods = [];
  final DatabaseHelper _dbHelper = DatabaseHelper();

  @override
  void initState() {
    super.initState();
    _loadAlerts();
  }

  Future<void> _loadAlerts() async {
    List<Food> foods = await _dbHelper.getFoodsForUser(widget.userId);
    setState(() {
      expiredFoods = foods.where((f) => f.isExpired).toList();
      expiringFoods = foods
          .where((f) => f.isExpiringSoon && !f.isExpired)
          .toList();
    });
  }

  Future<void> _deleteFood(int foodId) async {
    await _dbHelper.deleteFood(foodId);
    await NotificationService().cancelNotification(foodId);
    _loadAlerts();
  }

  @override
  Widget build(BuildContext context) {
    final totalAlerts = expiredFoods.length + expiringFoods.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Bozulma Uyarıları'),
        elevation: 0,
        backgroundColor: const Color(0xFF1F5D26),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFE8F5E8), Color(0xFFF5F7F3)],
          ),
        ),
        child: totalAlerts == 0
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      size: 64,
                      color: Color(0xFF1F5D26),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Harika!',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1F5D26),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Tüm ürünleriniz güvende',
                      style: TextStyle(fontSize: 16, color: Color(0xFF6B756B)),
                    ),
                  ],
                ),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (expiredFoods.isNotEmpty) ...[
                      _buildAlertSection(
                        title: '⚠️ Süresi Dolmuş Ürünler',
                        subtitle: 'Bu ürünleri kullanmayın!',
                        foods: expiredFoods,
                        color: Colors.red,
                        backgroundColor: Colors.red.withValues(alpha: 0.1),
                      ),
                      const SizedBox(height: 24),
                    ],
                    if (expiringFoods.isNotEmpty) ...[
                      _buildAlertSection(
                        title: '🔔 Yakında Bozulan Ürünler',
                        subtitle: 'Bu ürünleri yakında tüketin',
                        foods: expiringFoods,
                        color: Colors.orange,
                        backgroundColor: Colors.orange.withValues(alpha: 0.1),
                      ),
                    ],
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildAlertSection({
    required String title,
    required String subtitle,
    required List<Food> foods,
    required Color color,
    required Color backgroundColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: const TextStyle(fontSize: 14, color: Color(0xFF6B756B)),
        ),
        const SizedBox(height: 16),
        ...foods.map((food) => _buildAlertCard(food, backgroundColor, color)),
      ],
    );
  }

  Widget _buildAlertCard(Food food, Color backgroundColor, Color statusColor) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: statusColor.withValues(alpha: 0.3), width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: backgroundColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(
                    child: Text(
                      _getCategoryEmoji(food.category),
                      style: const TextStyle(fontSize: 24),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        food.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1F5D26),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${food.quantity} adet • ${food.category}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF6B756B),
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      food.expiryDate.toLocal().toString().split(' ')[0],
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF4F5D52),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        food.isExpired
                            ? 'Süresi Dolmuş'
                            : '${food.daysUntilExpiry} gün kaldı',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    food.isExpired
                        ? 'Bu ürünün son kullanma tarihi geçmiş. Kullanmayın!'
                        : 'Bu ürün ${food.daysUntilExpiry} gün içinde bozulabilir.',
                    style: TextStyle(
                      fontSize: 12,
                      color: statusColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _showDeleteDialog(food),
                  icon: const Icon(Icons.delete, size: 16),
                  label: const Text('Sil'),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.red,
                    textStyle: const TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showDeleteDialog(Food food) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ürünü Sil'),
        content: Text(
          '${food.name} ürününü silmek istediğinizden emin misiniz?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('İptal'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _deleteFood(food.id!);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('${food.name} silindi'),
                  backgroundColor: Colors.red,
                ),
              );
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
  }

  String _getCategoryEmoji(String category) {
    switch (category) {
      case 'Meyveler':
        return '🍎';
      case 'Sebzeler':
        return '🥬';
      case 'Süt Ürünleri':
        return '🥛';
      case 'Et':
        return '🍖';
      case 'Tahıllar':
        return '🌾';
      default:
        return '📦';
    }
  }
}
