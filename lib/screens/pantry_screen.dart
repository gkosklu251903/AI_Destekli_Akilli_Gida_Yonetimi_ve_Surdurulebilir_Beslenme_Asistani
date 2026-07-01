import 'package:flutter/material.dart';
import '../models/food.dart';
import '../database/db_helper.dart';
import '../services/notification_service.dart';
import 'add_food_screen.dart';
import '../services/food_waste_impact_service.dart';

class PantryScreen extends StatefulWidget {
  final String userId;
  const PantryScreen({super.key, required this.userId});

  @override
  State<PantryScreen> createState() => _PantryScreenState();
}

class _PantryScreenState extends State<PantryScreen> {
  List<Food> pantry = [];
  final DatabaseHelper _dbHelper = DatabaseHelper();

  @override
  void initState() {
    super.initState();
    _loadFoods();
    // Check for expiring foods
    _checkExpiringFoods();
  }

  Future<void> _loadFoods() async {
    List<Food> foods = await _dbHelper.getFoodsForUser(
      widget.userId,
      status: 'pantry',
    );
    setState(() {
      pantry = foods.toList();
    });
    // After loading, check if any of these are now expired and should be marked as wasted
    _processAutoWaste(foods);
  }

  Future<void> _processAutoWaste(List<Food> foods) async {
    bool changed = false;
    for (var food in foods) {
      if (food.isExpired) {
        food.status = 'wasted';
        food.wasteReason = 'Bozuldu (Otomatik)'; // Default for auto-waste
        await _dbHelper.updateFood(food);
        changed = true;
      }
    }
    if (changed) {
      _loadFoods();
    }
  }

  Future<void> _updateFoodStatus(Food food, String newStatus, {String? reason}) async {
    food.status = newStatus;
    if (reason != null) {
      food.wasteReason = reason;
    }
    await _dbHelper.updateFood(food);
    _loadFoods();
  }

  Future<void> _showWasteReasonDialog(Food food) async {
    final reasons = ['Unutuldu', 'Fazla alındı', 'Beğenilmedi', 'Bozuldu'];
    String? selectedReason = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('İsraf Sebebi Nedir?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: reasons.map((r) => ListTile(
            title: Text(r),
            onTap: () => Navigator.pop(context, r),
          )).toList(),
        ),
      ),
    );

    if (selectedReason != null) {
      final wasteAmount = await _showQuantityDialog(food, 'israf ettin');
      if (wasteAmount != null && wasteAmount > 0) {
        await _processReduction(food, wasteAmount, 'wasted', reason: selectedReason);
      }
    }
  }

  Future<double?> _showQuantityDialog(Food food, String actionType) async {
    final controller = TextEditingController(text: food.quantity.toString());
    return showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Ne kadarını $actionType?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Mevcut: ${food.quantity % 1 == 0 ? food.quantity.toInt() : food.quantity} ${food.unit}'),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Miktar (${food.unit})',
                border: const OutlineInputBorder(),
              ),
              autofocus: true,
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('İptal')),
          ElevatedButton(
            onPressed: () {
              final val = double.tryParse(controller.text);
              if (val != null && val > 0 && val <= food.quantity) {
                Navigator.pop(context, val);
              } else if (val != null && val > food.quantity) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Mevcut miktardan fazla giremezsiniz!'))
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1F5D26), foregroundColor: Colors.white),
            child: const Text('Onayla'),
          ),
        ],
      ),
    );
  }

  Future<void> _processReduction(Food food, double amount, String status, {String? reason}) async {
    if (amount >= food.quantity) {
      // Tamamı bitti veya israf oldu
      food.status = status;
      if (status == 'wasted') {
        food.wasteReason = reason;
      }
      food.quantity = amount;
      await _dbHelper.updateFood(food);
      await NotificationService().cancelNotification(food.id!);
    } else {
      // Kısmi azaltma
      final remaining = food.quantity - amount;
      
      // Create a record for the reduced part
      final reducedPart = Food(
        userId: food.userId,
        name: food.name,
        category: food.category,
        expiryDate: food.expiryDate,
        quantity: amount,
        unit: food.unit,
        status: status,
        wasteReason: status == 'wasted' ? reason : null,
        source: food.source,
        barcode: food.barcode,
        dateAdded: DateTime.now(),
        calories: food.calories,
        protein: food.protein,
        carbs: food.carbs,
        fat: food.fat,
        fiber: food.fiber,
      );
      await _dbHelper.insertFood(reducedPart);
      
      // Update the remaining amount in the pantry
      food.quantity = remaining;
      await _dbHelper.updateFood(food);
    }

    // Record sustainability impact if consumed
    if (status == 'consumed') {
      try {
        final double weightKg = (food.unit.toLowerCase() == 'kg' || food.unit.toLowerCase() == 'kilo')
            ? amount
            : amount * 0.2; // 200g per unit as estimate
            
        await FoodWasteImpactService().recordWastePrevention(
          userId: widget.userId,
          foodWasteKg: weightKg,
          foodCategory: food.category,
          notes: 'Dolaptan tüketildi: ${food.name}',
        );
      } catch (e) {
        debugPrint('Impact recording failed: $e');
      }
    }

    _loadFoods();
  }

  Future<void> _checkExpiringFoods() async {
    await NotificationService().checkAndNotifyExpiringFoods(pantry);
  }

  Future<void> _addFood(Food food) async {
    try {
      await _dbHelper.insertFood(food);
      await _loadFoods();
      try {
        await _checkExpiringFoods();
      } catch (e) {
        // Ignore exact alarm permission errors silently
        debugPrint('Notification scheduling failed: $e');
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${food.name} başarıyla eklendi'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ekleme hatası: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _deleteFood(int foodId) async {
    await _dbHelper.deleteFood(foodId);
    await NotificationService().cancelNotification(foodId);
    _loadFoods();
  }

  void _showFoodDetails(Food food) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  food.name,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1F5D26),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const Divider(),
            const SizedBox(height: 12),
            _buildDetailRow('Kategori', food.category),
            _buildDetailRow('Miktar', '${food.quantity % 1 == 0 ? food.quantity.toInt() : food.quantity} ${food.unit}'),
            _buildDetailRow(
              'Son Kullanma',
              food.expiryDate.toLocal().toString().split(' ')[0],
            ),
            _buildDetailRow(
              'Durum',
              food.expirationStatus,
              food.isExpired
                  ? Colors.red
                  : food.isExpiringSoon
                  ? Colors.orange
                  : Colors.green,
            ),
            _buildDetailRow('Kaynak', _getSourceLabel(food.source)),
            if (food.barcode != null) _buildDetailRow('Barkod', food.barcode!),
            const SizedBox(height: 20),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      Navigator.pop(context);
                      final amount = await _showQuantityDialog(food, 'tükettin');
                      if (amount != null && amount > 0) {
                        await _processReduction(food, amount, 'consumed');
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('${food.name} ($amount adet) tüketildi'),
                              backgroundColor: Colors.green,
                            ),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.restaurant, color: Colors.white),
                    label: const Text('Tükettim', style: TextStyle(color: Colors.white)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _showWasteReasonDialog(food);
                    },
                    icon: const Icon(Icons.delete_outline, color: Colors.white),
                    label: const Text('İsraf Ettim', style: TextStyle(color: Colors.white)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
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
                icon: const Icon(Icons.delete, color: Colors.red),
                label: const Text('Tamamen Sil', style: TextStyle(color: Colors.red)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, [Color? color]) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              color: Color(0xFF6B756B),
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: color ?? const Color(0xFF4F5D52),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final expiredFoods = pantry.where((f) => f.isExpired).toList();
    final expiringFoods = pantry
        .where((f) => f.isExpiringSoon && !f.isExpired)
        .toList();
    final goodFoods = pantry
        .where((f) => !f.isExpiringSoon && !f.isExpired)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dolap'),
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
        child: pantry.isEmpty
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.shopping_cart_outlined,
                      size: 64,
                      color: Color(0xFF1F5D26),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Dolapta gıda yok',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF4F5D52),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Başlamak için birkaç ürün ekleyin!',
                      style: TextStyle(fontSize: 14, color: Color(0xFF6B756B)),
                    ),
                  ],
                ),
              )
            : SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      // Alerts section
                      if (expiredFoods.isNotEmpty)
                        _buildAlertSection(
                          title: '⚠️ Süresi Dolmuş Ürünler',
                          foods: expiredFoods,
                          color: Colors.red,
                          backgroundColor: Colors.red.withValues(alpha: 0.1),
                        ),
                      if (expiringFoods.isNotEmpty)
                        _buildAlertSection(
                          title: '🔔 Sona Eriyor (Yakında)',
                          foods: expiringFoods,
                          color: Colors.orange,
                          backgroundColor: Colors.orange.withValues(alpha: 0.1),
                        ),
                      if (goodFoods.isNotEmpty)
                        _buildFoodsSection(
                          title: '✅ Güvende',
                          foods: goodFoods,
                        ),
                    ],
                  ),
                ),
              ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final newFood = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => AddFoodScreen(userId: widget.userId),
            ),
          );
          if (newFood != null) {
            _addFood(newFood);
          }
        },
        backgroundColor: const Color(0xFF1F5D26),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  Widget _buildAlertSection({
    required String title,
    required List<Food> foods,
    required Color color,
    required Color backgroundColor,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
          ...foods.map((food) => _buildFoodCard(food, backgroundColor, color)),
        ],
      ),
    );
  }

  Widget _buildFoodsSection({
    required String title,
    required List<Food> foods,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1F5D26),
              ),
            ),
          ),
          ...foods.map(
            (food) => _buildFoodCard(food, Colors.transparent, Colors.green),
          ),
        ],
      ),
    );
  }

  Widget _buildFoodCard(Food food, Color backgroundColor, Color statusColor) {
    return GestureDetector(
      onTap: () => _showFoodDetails(food),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: statusColor.withValues(alpha: 0.3),
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: backgroundColor == Colors.transparent
                      ? Colors.white
                      : backgroundColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Text(
                    _getCategoryEmoji(food.category),
                    style: const TextStyle(fontSize: 32),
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
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1F5D26),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          '${food.quantity % 1 == 0 ? food.quantity.toInt() : food.quantity} ${food.unit}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900, // Daha belirgin (Extra Bold)
                            color: Color(0xFF1F5D26),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '• ${food.category}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF6B756B),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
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
                      color: food.isExpired
                          ? Colors.red.withValues(alpha: 0.2)
                          : food.isExpiringSoon
                          ? Colors.orange.withValues(alpha: 0.2)
                          : Colors.green.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      food.isExpired
                          ? 'Süresi Dolmuş'
                          : food.isExpiringSoon
                          ? '${food.daysUntilExpiry}g kaldı'
                          : 'Güvende',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: statusColor,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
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

  String _getSourceLabel(String source) {
    switch (source) {
      case 'barkod':
        return 'Barkod Taraması';
      case 'resim':
        return 'Resim Tanıması';
      default:
        return 'Manuel Girdi';
    }
  }
}
