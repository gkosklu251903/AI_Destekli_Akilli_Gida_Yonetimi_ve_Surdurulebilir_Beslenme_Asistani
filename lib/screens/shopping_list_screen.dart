import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:collection/collection.dart';
import '../models/shopping_list.dart';
import '../models/food.dart';
import '../services/shopping_list_service.dart';
import '../services/waste_analysis_service.dart';
import '../services/ai_service.dart';
import '../database/db_helper.dart';
import '../models/meal_plan.dart';
import 'add_food_screen.dart';

class ShoppingListScreen extends StatefulWidget {
  final String userId;

  const ShoppingListScreen({super.key, required this.userId});

  @override
  State<ShoppingListScreen> createState() => _ShoppingListScreenState();
}

class _ShoppingListScreenState extends State<ShoppingListScreen> with TickerProviderStateMixin {
  final ShoppingListService _service = ShoppingListService();
  ShoppingList? _currentList;
  Map<String, double> _wastePercentages = {};
  bool _isLoading = true;
  bool _isCategorizing = false;
  Map<String, dynamic>? _impactData;
  late AnimationController _fadeController;
  final TextEditingController _addItemController = TextEditingController();
  List<Food> _pantrySuggestions = [];
  List<MealPlan> _allMealPlans = [];

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _loadAllData();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _addItemController.dispose();
    super.dispose();
  }

  Future<void> _loadAllData() async {
    setState(() => _isLoading = true);
    try {
      final wasteData = await WasteAnalysisService.getProductWastePercentages(widget.userId);
      
      final weekStarting = DateTime.now();
      final monday = weekStarting.subtract(Duration(days: weekStarting.weekday - 1));
      final list = await _service.generateWeeklyShoppingList(widget.userId, monday);
      final mealPlans = await DatabaseHelper().getMealPlansForUser(widget.userId);
      
      if (mounted) {
        setState(() {
          _wastePercentages = wasteData;
          _currentList = list;
          _allMealPlans = mealPlans;
          _isLoading = false;
        });
        _fadeController.forward();
        _loadSuggestions();
        
        // Liste doluysa otomatik analiz et
        if (_currentList!.items.isNotEmpty && _impactData == null) {
          _smartCategorizeList();
        }
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _smartCategorizeList() async {
    if (_currentList == null || _currentList!.items.isEmpty) return;

    setState(() => _isCategorizing = true);

    try {
      final items = _currentList!.items.map((e) => e.itemName).toList();
      
      // AI Kategorizasyon ve Etki Analizini paralel yapmaya çalışalım
      final results = await Future.wait([
        AIService.categorizeShoppingItems(items),
        AIService.analyzeShoppingImpact(items),
      ]);

      final categorization = results[0] as Map<String, String>;
      _impactData = results[1] as Map<String, dynamic>;

      if (categorization.isNotEmpty) {
        for (var item in _currentList!.items) {
          final match = categorization.entries.firstWhere(
            (e) => item.itemName.toLowerCase().contains(e.key.toLowerCase()) || 
                   e.key.toLowerCase().contains(item.itemName.toLowerCase()),
            orElse: () => const MapEntry('', ''),
          );
          if (match.value.isNotEmpty) {
            item.category = match.value;
          }
        }
      }
      
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('Akıllı süreç hatası: $e');
    } finally {
      if (mounted) setState(() => _isCategorizing = false);
    }
  }

  Future<void> _loadSuggestions() async {
    if (widget.userId.isEmpty) return;
    try {
      final pantryItems = await DatabaseHelper().getFoodsForUser(widget.userId, status: 'pantry');
      
      // Mevcut listedeki ürünlerin isimlerini al
      final currentItemNames = _currentList?.items.map((i) => i.itemName.toLowerCase().trim()).toSet() ?? {};
      
      final suggestions = pantryItems.where((food) {
        final cleanName = food.name.toLowerCase().trim();
        // Zaten listede değilse VE (az kalmışsa VEYA bitmek üzereyse)
        return !currentItemNames.contains(cleanName) && (food.quantity <= 1 || food.isExpiringSoon);
      }).toList();
      
      if (mounted) {
        setState(() {
          _pantrySuggestions = suggestions;
        });
      }
    } catch (e) {
      debugPrint('Öneri yükleme hatası: $e');
    }
  }

  Future<void> _addSuggestionToList(Food food) async {
    if (_currentList == null) return;

    final newItem = ShoppingListItem(
      shoppingListId: _currentList!.id,
      itemName: food.name,
      quantity: 1,
      unit: 'adet',
      reason: food.isExpiringSoon ? 'expiring_soon' : 'pantry_missing',
      category: food.category,
    );

    try {
      await DatabaseHelper().insertShoppingListItem(newItem);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${food.name} listeye eklendi'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFF1F5D26),
          ),
        );
        setState(() {
          _pantrySuggestions.removeWhere((f) => f.id == food.id);
        });
        await _loadAllData();
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Hata: $e')));
    }
  }

  Future<void> _showItemUsage(ShoppingListItem item) async {
    final cleanItemName = item.itemName.toLowerCase().trim();
    final relatedMeals = _allMealPlans.where((meal) {
      final ingredients = meal.ingredients.map((i) => i.toLowerCase().trim()).toList();
      final missing = meal.missingIngredients?.map((i) => i.toLowerCase().trim()).toList() ?? [];
      return ingredients.any((i) => i.contains(cleanItemName)) || 
             missing.any((i) => i.contains(cleanItemName));
    }).toList();

    if (relatedMeals.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bu ürün için kayıtlı bir yemek planı bulunamadı.'))
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${item.itemName} Şunun İçin Lazım:',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF1F5D26)),
            ),
            const SizedBox(height: 16),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: relatedMeals.length,
                itemBuilder: (context, index) {
                  final meal = relatedMeals[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(color: const Color(0xFF1F5D26).withOpacity(0.1), shape: BoxShape.circle),
                          child: const Icon(Icons.restaurant, size: 16, color: Color(0xFF1F5D26)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(meal.mealName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                              Text('${MealPlan.getDayName(meal.dayOfWeek)} • ${MealPlan.getMealTypeName(meal.mealType)}', 
                                   style: const TextStyle(fontSize: 12, color: Colors.black54)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _editItemPrice(ShoppingListItem item) async {
    final controller = TextEditingController(text: item.price > 0 ? item.price.toString() : '');
    final result = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${item.itemName} Fiyatı'),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(suffixText: '₺', labelText: 'Birim Fiyat'),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('İptal')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, double.tryParse(controller.text)),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1F5D26)),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );

    if (result != null) {
      try {
        final db = await DatabaseHelper().database;
        await db.update(
          'shopping_list_items',
          {'price': result},
          where: 'id = ?',
          whereArgs: [item.id],
        );
        await _loadAllData();
      } catch (e) {
        debugPrint('Fiyat güncelleme hatası: $e');
      }
    }
  }

  Future<void> _editBudgetGoal() async {
    if (_currentList == null) return;
    final controller = TextEditingController(text: _currentList!.budgetGoal.toString());
    final result = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Haftalık Bütçe Hedefi'),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(suffixText: '₺', labelText: 'Hedef Tutar'),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('İptal')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, double.tryParse(controller.text)),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1F5D26)),
            child: const Text('Güncelle'),
          ),
        ],
      ),
    );

    if (result != null) {
      try {
        final db = await DatabaseHelper().database;
        await db.update(
          'shopping_lists',
          {'budgetGoal': result},
          where: 'id = ?',
          whereArgs: [_currentList!.id],
        );
        await _loadAllData();
      } catch (e) {
        debugPrint('Bütçe güncelleme hatası: $e');
      }
    }
  }

  Future<void> _addNewItem(String name) async {
    if (name.trim().isEmpty || _currentList == null) return;

    final newItem = ShoppingListItem(
      shoppingListId: _currentList!.id,
      itemName: name.trim(),
      quantity: 1,
      unit: 'adet',
      reason: 'manuel',
      category: 'Diğer',
    );

    try {
      await DatabaseHelper().insertShoppingListItem(newItem);
      _addItemController.clear();
      await _loadAllData();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Hata: $e')));
    }
  }

  Future<void> _transferToPantry() async {
    if (_currentList == null) return;
    final checkedItems = _currentList!.items.where((item) => item.isChecked == true).toList();
    
    if (checkedItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen önce satın aldığınız ürünleri işaretleyin.')),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Dolaba Aktar'),
        content: Text('${checkedItems.length} ürün kilerinize eklenecek. Emin misiniz?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('İptal')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1F5D26)),
            child: const Text('Aktar'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    // Seçilen ürünlerden İLKİNİ al ve Gıda Ekle sayfasına yönlendir
    final firstItem = checkedItems.first;
    
    Navigator.push<Food>(
      context,
      MaterialPageRoute(
        builder: (context) => AddFoodScreen(
          userId: widget.userId,
          initialName: firstItem.itemName,
          initialQuantity: firstItem.quantity,
          initialCategory: firstItem.category,
        ),
      ),
    ).then((result) async {
      // Eğer kullanıcı ürünü gerçekten kaydettiyse (result null değilse)
      if (result != null) {
        try {
          final db = await DatabaseHelper().database;
          // Ürünü alışveriş listesinden sil
          await db.delete(
            'shopping_list_items',
            where: 'id = ?',
            whereArgs: [firstItem.id],
          );
          
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('${result.name} dolaba eklendi ve listeden silindi.')),
            );
            _loadAllData(); // Listeyi tazele
          }
        } catch (e) {
          debugPrint('Ürün silme hatası: $e');
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7F3),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator(color: Color(0xFF1F5D26)))
        : CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              _buildAppBar(),
              SliverToBoxAdapter(
                child: FadeTransition(
                  opacity: _fadeController,
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildImpactPanel(),
                        const SizedBox(height: 20),
                        _buildAISuggestions(),
                        const SizedBox(height: 24),
                        _buildCategoryLists(),
                        const SizedBox(height: 100), // Bottom space for FAB
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
      floatingActionButton: _buildMainActionButtons(),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  Widget _buildAppBar() {
    final progress = _currentList != null && _currentList!.items.isNotEmpty
        ? (_currentList!.checkedItemsCount / _currentList!.items.length)
        : 0.0;

    return SliverAppBar(
      expandedHeight: 180,
      pinned: true,
      stretch: true,
      backgroundColor: const Color(0xFF1F5D26),
      flexibleSpace: FlexibleSpaceBar(
        titlePadding: const EdgeInsets.only(left: 16, bottom: 16),
        title: Text(
          'Akıllı Alışveriş Listesi',
          style: const TextStyle(
            fontWeight: FontWeight.w900, 
            fontSize: 22,
            letterSpacing: 0.5,
            color: Colors.white,
            shadows: [
              Shadow(color: Colors.black26, offset: Offset(0, 2), blurRadius: 4),
            ],
          ),
        ),
        background: Stack(
          fit: StackFit.expand,
          children: [
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF1F5D26), Color(0xFF388E3C)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
            Positioned(
              right: -20,
              top: 40,
              child: Icon(Icons.shopping_basket, size: 150, color: Colors.white.withOpacity(0.1)),
            ),
          ],
        ),
      ),
      actions: [],
    );
  }

  Widget _buildImpactPanel() {
    if (_impactData == null && !_isCategorizing) return const SizedBox.shrink();

    if (_isCategorizing) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: Row(
          children: [
            const CircularProgressIndicator(strokeWidth: 2),
            const SizedBox(width: 16),
            const Text('AI Alışverişinizi Analiz Ediyor...', style: TextStyle(fontStyle: FontStyle.italic)),
          ],
        ),
      );
    }

    double actualTotal = 0;
    if (_currentList != null) {
      for (var item in _currentList!.items) {
        if (item.price > 0) {
          actualTotal += (item.price * item.quantity);
        }
      }
    }

    final budgetGoal = _currentList?.budgetGoal ?? 1000.0;
    final isExceeded = actualTotal > budgetGoal;
    final exceedPercentage = isExceeded ? ((actualTotal - budgetGoal) / budgetGoal * 100).round() : 0;

    final score = _impactData!['healthScore'] ?? 'B';
    final feedback = _impactData!['feedback'] ?? '';
    final colorStr = _impactData!['healthColor'] ?? 'green';
    Color scoreColor = colorStr == 'red' ? Colors.red : (colorStr == 'orange' ? Colors.orange : const Color(0xFF1F5D26));

    final reasons = List<String>.from(_impactData!['reasons'] ?? []);
    final suggestions = List<String>.from(_impactData!['suggestions'] ?? []);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            isExceeded ? Colors.red.withOpacity(0.1) : scoreColor.withOpacity(0.1), 
            Colors.white
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isExceeded ? Colors.red.withOpacity(0.3) : scoreColor.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Girilen Fiyatlar Toplamı', style: TextStyle(fontSize: 12, color: Colors.black54)),
                  Text('₺${actualTotal.toStringAsFixed(0)}', 
                       style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: isExceeded ? Colors.red : scoreColor)),
                ],
              ),
              InkWell(
                onTap: _editBudgetGoal,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: isExceeded ? Colors.red.withOpacity(0.1) : Colors.grey.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      const Text('BÜTÇE HEDEFİ', style: TextStyle(color: Colors.black54, fontSize: 8, fontWeight: FontWeight.bold)),
                      Text('₺${budgetGoal.toStringAsFixed(0)}', 
                           style: TextStyle(color: isExceeded ? Colors.red : Colors.black87, fontWeight: FontWeight.bold, fontSize: 16)),
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(color: scoreColor, borderRadius: BorderRadius.circular(12)),
                child: Column(
                  children: [
                    const Text('SAĞLIK SKORU', style: TextStyle(color: Colors.white70, fontSize: 8, fontWeight: FontWeight.bold)),
                    Text(score, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 20)),
                  ],
                ),
              ),
            ],
          ),
          if (reasons.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: reasons.map((reason) => Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: scoreColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: scoreColor.withOpacity(0.2)),
                  ),
                  child: Text(
                    reason,
                    style: TextStyle(color: scoreColor, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                )).toList(),
              ),
            ),
          if (isExceeded)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(color: Colors.red.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 16),
                    const SizedBox(width: 8),
                    Text('Bütçeni %$exceedPercentage aştın!', 
                         style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 12)),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.white.withOpacity(0.6), borderRadius: BorderRadius.circular(12)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.tips_and_updates, color: Colors.amber.shade700, size: 20),
                    const SizedBox(width: 8),
                    Expanded(child: Text(feedback, style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic))),
                  ],
                ),
                if (suggestions.isNotEmpty) ...[
                  const Divider(height: 16),
                  const Text('Geliştirme Önerileri:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black54)),
                  const SizedBox(height: 4),
                  ...suggestions.map((s) => Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Row(
                      children: [
                        const Icon(Icons.add_circle_outline, size: 12, color: Colors.blue),
                        const SizedBox(width: 6),
                        Expanded(child: Text(s, style: const TextStyle(fontSize: 11, color: Colors.black87))),
                      ],
                    ),
                  )),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAISuggestions() {
    if (_pantrySuggestions.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.auto_awesome, color: Colors.amber.shade700, size: 18),
            const SizedBox(width: 8),
            const Text(
              'BUNU DA ALMALISIN',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.black54,
                letterSpacing: 1.1,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 100,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: _pantrySuggestions.length,
            itemBuilder: (context, index) {
              final food = _pantrySuggestions[index];
              final isExpiring = food.isExpiringSoon;
              final isLow = food.quantity <= 1;
              
              String aiMessage = isExpiring 
                ? '${food.name} süresi dolmak üzere, tazesini ekleyelim mi?'
                : '${food.name} bitmek üzere, listeye ekleyeyim mi?';

              return Container(
                width: 260,
                margin: const EdgeInsets.only(right: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.white,
                      isExpiring ? Colors.orange.shade50.withOpacity(0.5) : Colors.blue.shade50.withOpacity(0.5)
                    ],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: isExpiring ? Colors.orange.withOpacity(0.2) : Colors.blue.withOpacity(0.1)),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 4, offset: const Offset(0, 2)),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: (isExpiring ? Colors.orange : Colors.blue).withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isExpiring ? Icons.timer_outlined : Icons.shopping_cart_outlined,
                        size: 20,
                        color: isExpiring ? Colors.orange : Colors.blue,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            aiMessage,
                            style: const TextStyle(
                              fontSize: 12, 
                              fontWeight: FontWeight.w500,
                              color: Colors.black87,
                              height: 1.3
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          InkWell(
                            onTap: () => _addSuggestionToList(food),
                            child: Text(
                              'Evet, Listeye Ekle',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF1F5D26),
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryLists() {
    if (_currentList == null || _currentList!.items.isEmpty) {
      return Center(
        child: Column(
          children: [
            const SizedBox(height: 40),
            Icon(Icons.shopping_bag_outlined, size: 80, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            const Text('Listeniz şu an bomboş.', style: TextStyle(color: Colors.grey, fontSize: 16)),
          ],
        ),
      );
    }

    final categories = _currentList!.itemsByCategory;
    
    return Column(
      children: categories.entries.map((entry) {
        return _buildCategoryGroup(entry.key, entry.value);
      }).toList(),
    );
  }

  Widget _buildCategoryGroup(String category, List<ShoppingListItem> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 4),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 16,
                decoration: BoxDecoration(color: const Color(0xFF1F5D26), borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(width: 8),
              Text(
                category.toUpperCase(),
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black54, letterSpacing: 1.2),
              ),
              const SizedBox(width: 8),
              Expanded(child: Divider(color: Colors.grey.shade300)),
              Text('${items.length}', style: TextStyle(color: Colors.grey.shade400, fontSize: 12)),
            ],
          ),
        ),
        ...items.map((item) => _buildItemTile(item)).toList(),
      ],
    );
  }

  Widget _buildItemTile(ShoppingListItem item) {
    bool hasWarning = false;
    double? wasteP;
    _wastePercentages.forEach((name, p) {
      if (item.itemName.toLowerCase().contains(name.toLowerCase()) && p >= 0.20) {
        hasWarning = true;
        wasteP = p;
      }
    });

    // En pahalı ürün vurgusu için mantık
    final sortedItems = _currentList?.items.where((i) => i.price > 0).toList() ?? [];
    sortedItems.sort((a, b) => b.price.compareTo(a.price));
    final expensiveThreshold = sortedItems.isNotEmpty ? sortedItems[(sortedItems.length * 0.2).floor()].price : 999999.0;
    bool isExpensive = item.price >= expensiveThreshold && item.price > 0;

    final relatedMealName = _getRelatedMealName(item);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: isExpensive ? Border.all(color: Colors.amber.withOpacity(0.5), width: 1.5) : null,
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 5, offset: const Offset(0, 2)),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: Checkbox(
          value: item.isChecked ?? false,
          activeColor: const Color(0xFF1F5D26),
          onChanged: (val) async {
            setState(() => item.isChecked = val ?? false);
            try {
              final db = await DatabaseHelper().database;
              await db.update(
                'shopping_list_items',
                {'isChecked': (item.isChecked ?? false) ? 1 : 0},
                where: 'id = ?',
                whereArgs: [item.id],
              );
            } catch (e) {
              debugPrint('Checkbox update error: $e');
            }
          },
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                item.itemName,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  decoration: (item.isChecked ?? false) ? TextDecoration.lineThrough : null,
                  color: (item.isChecked ?? false) ? Colors.grey : Colors.black87,
                ),
              ),
            ),
            if (isExpensive)
              const Padding(
                padding: EdgeInsets.only(right: 8.0),
                child: Icon(Icons.money_off_csred_outlined, color: Colors.amber, size: 16),
              ),
            InkWell(
              onTap: () => _editItemPrice(item),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: item.price > 0 ? const Color(0xFF1F5D26).withOpacity(0.1) : Colors.grey.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  item.price > 0 ? '₺${item.price.toStringAsFixed(0)}' : 'Fiyat Gir',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: item.price > 0 ? const Color(0xFF1F5D26) : Colors.grey,
                  ),
                ),
              ),
            ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            GestureDetector(
              onTap: item.reason == 'meal_plan' ? () => _showItemUsage(item) : null,
              child: Text(
                relatedMealName != null 
                    ? '${item.quantity.toStringAsFixed(0)} ${item.unit} • $relatedMealName için'
                    : '${item.quantity.toStringAsFixed(0)} ${item.unit} • ${_getReasonText(item.reason)}', 
                style: TextStyle(
                  fontSize: 11,
                  decoration: item.reason == 'meal_plan' ? TextDecoration.underline : null,
                  color: item.reason == 'meal_plan' ? const Color(0xFF1F5D26) : Colors.black54,
                  fontWeight: item.reason == 'meal_plan' ? FontWeight.bold : FontWeight.normal,
                )
              ),
            ),
            if (hasWarning)
// ... (rest of the warning code)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 12),
                    const SizedBox(width: 4),
                    Text('Yüksek İsraf Riski (%${(wasteP! * 100).round()})', style: const TextStyle(color: Colors.orange, fontSize: 10, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMainActionButtons() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Row(
        children: [
          Expanded(
            child: FloatingActionButton.extended(
              heroTag: 'categorize',
              onPressed: _isCategorizing ? null : _smartCategorizeList,
              backgroundColor: Colors.white,
              elevation: 2,
              icon: const Icon(Icons.auto_awesome, color: Color(0xFF1F5D26)),
              label: const Text('AI Düzenle', style: TextStyle(color: Color(0xFF1F5D26), fontWeight: FontWeight.bold)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: FloatingActionButton.extended(
              heroTag: 'transfer',
              onPressed: _transferToPantry,
              backgroundColor: const Color(0xFF1F5D26),
              elevation: 4,
              icon: const Icon(Icons.kitchen, color: Colors.white),
              label: const Text('Satın Alınanları Dolaba Ekle', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  String _getReasonText(String reason) {
    switch (reason) {
      case 'meal_plan': return 'Menü Planı';
      case 'pantry_missing': return 'Eksik';
      case 'expiring_soon': return 'Bitmek Üzere';
      default: return 'Manuel';
    }
  }

  String? _getRelatedMealName(ShoppingListItem item) {
    if (item.reason != 'meal_plan') return null;
    final cleanItemName = item.itemName.toLowerCase().trim();
    final match = _allMealPlans.firstWhereOrNull((meal) {
      final ingredients = meal.ingredients.map((i) => i.toLowerCase().trim()).toList();
      final missing = meal.missingIngredients?.map((i) => i.toLowerCase().trim()).toList() ?? [];
      return ingredients.any((i) => i.contains(cleanItemName)) || 
             missing.any((i) => i.contains(cleanItemName));
    });
    return match?.mealName;
  }
}
