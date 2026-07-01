import 'package:flutter/material.dart';
import 'package:collection/collection.dart';
import '../models/meal_plan.dart';
import '../models/food.dart';
import '../models/user.dart';
import '../models/shopping_list.dart';
import '../models/nutrition.dart';
import '../services/meal_plan_service.dart';
import '../services/nutrition_api_service.dart';
import '../database/db_helper.dart';
import 'shopping_list_screen.dart';

class MealPlannerScreen extends StatefulWidget {
  final String userId;
  final User? user;

  const MealPlannerScreen({super.key, required this.userId, this.user});

  @override
  State<MealPlannerScreen> createState() => _MealPlannerScreenState();
}

class _MealPlannerScreenState extends State<MealPlannerScreen> {
  List<MealPlan> _mealPlans = [];
  List<Food> _availableFoods = [];
  bool _isLoading = false;
  String _selectedDay = 'monday';
  bool _isWeeklyView = false; // Haftalık görünüm modu
  final Set<int> _loadingMeals = {}; // Lokal yüklenme durumu takibi için

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    await Future.wait([_loadMealPlans(), _loadAvailableFoods()]);
  }

  Future<void> _loadMealPlans() async {
    final plans = await MealPlanService.getWeeklyPlan(widget.userId);
    if (!mounted) return;
    setState(() {
      _mealPlans = plans;
    });
  }

  Future<void> _loadAvailableFoods() async {
    final foods = await DatabaseHelper().getFoodsForUser(widget.userId);
    if (!mounted) return;
    setState(() {
      _availableFoods = foods.where((food) => !food.isExpired).toList();
    });
  }

  Future<void> _generateWeeklyPlan() async {
    if (widget.user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Beslenme profili bulunamadı')),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      await MealPlanService.clearWeeklyPlan(widget.userId);
      final plans = await MealPlanService.generateWeeklyPlan(
        _availableFoods,
        widget.user!,
      );

      if (!mounted) return;
      setState(() {
        _mealPlans = plans;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Haftalık yemek planı oluşturuldu!')),
      );
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Plan oluşturulamadı: $e')));
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _showMealFormDialog({MealPlan? meal}) async {
    String selectedDay = meal?.dayOfWeek ?? 'monday';
    String selectedMealType = meal?.mealType ?? 'breakfast';
    final mealNameController = TextEditingController(
      text: meal?.mealName ?? '',
    );
    final recipeController = TextEditingController(text: meal?.recipe ?? '');
    final ingredientsController = TextEditingController(
      text: meal?.ingredients.join(', ') ?? '',
    );
    final caloriesController = TextEditingController(
      text: meal?.estimatedCalories?.round().toString() ?? '',
    );
    final proteinController = TextEditingController(
      text: meal?.estimatedProtein?.round().toString() ?? '',
    );
    final gramajController = TextEditingController(text: '100');
    Nutrition? _selectedNutrition;

    void updateMacros() {
      if (_selectedNutrition == null) return;
      double grams = double.tryParse(gramajController.text) ?? 100;
      NutritionInfo info = _selectedNutrition!.calculateForAmount(grams);
      caloriesController.text = info.calories.round().toString();
      proteinController.text = info.protein.round().toString();
    }

    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (innerContext, setState) => AlertDialog(
          title: Text(meal != null ? 'Planı Düzenle' : 'Manuel Yemek Ekle'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedDay,
                  decoration: const InputDecoration(labelText: 'Gün'),
                  items: MealPlan.getDaysOfWeek().map((day) {
                    return DropdownMenuItem(
                      value: day,
                      child: Text(MealPlan.getDayName(day)),
                    );
                  }).toList(),
                  onChanged: (value) => setState(() => selectedDay = value!),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: selectedMealType,
                  decoration: const InputDecoration(labelText: 'Öğün'),
                  items: MealPlan.getMealTypes().map((type) {
                    return DropdownMenuItem(
                      value: type,
                      child: Text(MealPlan.getMealTypeName(type)),
                    );
                  }).toList(),
                  onChanged: (value) =>
                      setState(() => selectedMealType = value!),
                ),
                const SizedBox(height: 16),
                Autocomplete<Nutrition>(
                  optionsBuilder: (TextEditingValue textEditingValue) async {
                    if (textEditingValue.text == '') {
                      return const Iterable<Nutrition>.empty();
                    }
                    return await NutritionApiService.searchFood(textEditingValue.text);
                  },
                  displayStringForOption: (Nutrition option) => option.foodName,
                  onSelected: (Nutrition selection) {
                    setState(() {
                      _selectedNutrition = selection;
                      mealNameController.text = selection.foodName;
                    });
                    updateMacros();
                  },
                  fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                    // Sync our local controller with autocomplete controller
                    if (controller.text.isEmpty && mealNameController.text.isNotEmpty) {
                      // Initial setup
                      controller.text = mealNameController.text;
                    }
                    // We also need to listen to user manual typings to clear macros
                    controller.addListener(() {
                      mealNameController.text = controller.text;
                    });
                    
                    return TextField(
                      controller: controller,
                      focusNode: focusNode,
                      decoration: const InputDecoration(
                        labelText: 'Yemek Adı (Canlı Arama)',
                        hintText: 'Örn: Tavuk Sote (Otomatik doldurur)',
                        prefixIcon: Icon(Icons.search, size: 20),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: gramajController,
                  decoration: const InputDecoration(
                    labelText: 'Porsiyon/Gramaj (g)',
                    hintText: 'Örn: 100',
                  ),
                  keyboardType: TextInputType.number,
                  onChanged: (val) {
                    updateMacros();
                  },
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: recipeController,
                  decoration: const InputDecoration(
                    labelText: 'Tarif (isteğe bağlı)',
                    hintText: 'Örn: Fırında nefis tavuk...',
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: ingredientsController,
                  decoration: const InputDecoration(
                    labelText: 'Malzemeler (virgülle ayırın)',
                    hintText: 'Örn: tavuk, soğan, patates',
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: caloriesController,
                        decoration: const InputDecoration(
                          labelText: 'Kalori (kcal)',
                          hintText: 'Örn: 350',
                        ),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: TextField(
                        controller: proteinController,
                        decoration: const InputDecoration(
                          labelText: 'Protein (g)',
                          hintText: 'Örn: 25',
                        ),
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('İptal'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (mealNameController.text.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Yemek adı gerekli')),
                  );
                  return;
                }

                final mealPlan = MealPlan(
                  id: meal?.id,
                  userId: widget.userId,
                  dayOfWeek: selectedDay,
                  mealType: selectedMealType,
                  mealName: mealNameController.text.trim(),
                  recipe: recipeController.text.trim().isEmpty
                      ? null
                      : recipeController.text.trim(),
                  ingredients: ingredientsController.text.isEmpty
                      ? []
                      : ingredientsController.text
                            .split(',')
                            .map((e) => e.trim())
                            .toList(),
                  estimatedCalories: caloriesController.text.isEmpty
                      ? null
                      : double.tryParse(caloriesController.text),
                  estimatedProtein: proteinController.text.isEmpty
                      ? null
                      : double.tryParse(proteinController.text),
                  createdAt: meal?.createdAt,
                  isCompleted: meal?.isCompleted ?? false,
                );

                try {
                  if (meal == null) {
                    await DatabaseHelper().insertMealPlan(mealPlan);
                  } else {
                    await MealPlanService.updateMealPlan(mealPlan);
                  }
                  await _loadMealPlans();
                  if (!mounted) return;
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        meal == null ? 'Yemek eklendi!' : 'Yemek güncellendi!',
                      ),
                    ),
                  );
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text('Hata: $e')));
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1F5D26),
                foregroundColor: Colors.white,
              ),
              child: Text(meal == null ? 'Ekle' : 'Güncelle'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteMealPlan(MealPlan meal) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Menüyü Sil'),
        content: const Text('Bu yemeği silmek istediğinizden emin misiniz?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('İptal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1F5D26),
              foregroundColor: Colors.white,
            ),
            child: const Text('Sil'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await MealPlanService.deleteMealPlan(meal.id!);
      await _loadMealPlans();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Yemek silindi!')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Silme başarısız: $e')));
    }
  }

  Future<void> _markMealCompleted(MealPlan meal) async {
    await MealPlanService.markMealCompleted(meal.id!, !meal.isCompleted);
    await _loadMealPlans();
  }

  List<MealPlan> _getMealsForDay(String day) {
    return _mealPlans.where((plan) => plan.dayOfWeek == day).toList()..sort(
      (a, b) => _getMealTypeOrder(
        a.mealType,
      ).compareTo(_getMealTypeOrder(b.mealType)),
    );
  }

  Future<void> _addMissingIngredientsToList(MealPlan meal) async {
    if (meal.missingIngredients == null || meal.missingIngredients!.isEmpty) return;

    final result = await _processAddingIngredients(meal.missingIngredients!);
    
    if (!mounted) return;
    
    // Malzemeler eklendikten sonra doğrudan Alışveriş Listesi sayfasına yönlendir
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ShoppingListScreen(userId: widget.userId),
      ),
    );
  }

  Future<Map<String, dynamic>> _processAddingIngredients(List<String> ingredients) async {
    int addedCount = 0;
    List<String> addedItems = [];
    
    try {
      // Önce gelen listedeki malzemelerin adetlerini sayalım
      Map<String, int> counts = {};
      for (var ing in ingredients) {
        final clean = ing.trim();
        counts[clean] = (counts[clean] ?? 0) + 1;
      }

      DateTime now = DateTime.now();
      int currentWeekday = now.weekday;
      DateTime weekStarting = DateTime(now.year, now.month, now.day).subtract(Duration(days: currentWeekday - 1));

      ShoppingList? currentList = await DatabaseHelper().getShoppingListForWeek(widget.userId, weekStarting);
      
      if (currentList == null) {
        currentList = ShoppingList(
          userId: widget.userId,
          forWeekStarting: weekStarting,
          items: [],
        );
        int listId = await DatabaseHelper().insertShoppingList(currentList);
        currentList.id = listId;
      }

      for (var entry in counts.entries) {
        String itemName = entry.key;
        int quantityToAdd = entry.value;

        // Mevcut listede bu ürün var mı? (Case-insensitive check)
        ShoppingListItem? existingItem = currentList.items.firstWhereOrNull(
          (existing) => existing.itemName.toLowerCase().trim() == itemName.toLowerCase().trim()
        );
        
        if (existingItem != null) {
          // Varsa miktarını artır
          existingItem.quantity += quantityToAdd;
          await DatabaseHelper().updateShoppingListItem(existingItem);
          addedItems.add(itemName);
        } else {
          // Yoksa yeni ekle
          ShoppingListItem newItem = ShoppingListItem(
            shoppingListId: currentList.id,
            itemName: itemName,
            quantity: quantityToAdd.toDouble(),
            unit: 'adet/paket',
            reason: 'meal_plan',
            category: _guessCategory(itemName),
          );
          await DatabaseHelper().insertShoppingListItem(newItem);
          currentList.items.add(newItem);
          addedCount++;
          addedItems.add(itemName);
        }
      }
      return {'added': addedCount, 'items': addedItems};
    } catch (e) {
      return {'added': 0, 'items': [], 'error': e.toString()};
    }
  }

  String _guessCategory(String itemName) {
    itemName = itemName.toLowerCase();
    if (itemName.contains('süt') || itemName.contains('peynir') || itemName.contains('yoğurt')) return 'Süt Ürünleri';
    if (itemName.contains('elma') || itemName.contains('muz') || itemName.contains('meyve')) return 'Meyveler';
    if (itemName.contains('domates') || itemName.contains('biber') || itemName.contains('soğan')) return 'Sebzeler';
    if (itemName.contains('tavuk') || itemName.contains('et') || itemName.contains('balık')) return 'Et/Tavuk';
    if (itemName.contains('ekmek') || itemName.contains('un') || itemName.contains('makarna')) return 'Tahıllar';
    return 'Eksik Malzeme';
  }

  Future<void> _addAllWeeklyMissingToShoppingList() async {
    List<String> allMissing = [];
    for (var meal in _mealPlans) {
      if (meal.missingIngredients != null) {
        allMissing.addAll(meal.missingIngredients!);
      }
    }

    if (allMissing.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Haftalık planda eksik malzeme bulunamadı.')),
      );
      return;
    }

    // Confirmation dialog
    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Toplu Market Listesi', style: TextStyle(fontWeight: FontWeight.bold)),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Aşağıdaki eksik malzemeler alışveriş listesine eklenecek:'),
              const SizedBox(height: 12),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: (() {
                    Map<String, int> counts = {};
                    for (var x in allMissing) {
                      counts[x] = (counts[x] ?? 0) + 1;
                    }
                    return counts.entries.map((entry) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2.0),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_outline, size: 16, color: Colors.green),
                          const SizedBox(width: 8),
                          Text('${entry.key} (${entry.value} adet)'),
                        ],
                      ),
                    )).toList();
                  })(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('İptal')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1F5D26), foregroundColor: Colors.white),
            child: const Text('Ekle'),
          ),
        ],
      ),
    ) ?? false;

    if (!confirm) return;

    final result = await _processAddingIngredients(allMissing.toList());

    if (!mounted) return;
    
    // Toplu ekleme sonrası yönlendir
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ShoppingListScreen(userId: widget.userId),
      ),
    );
  }

  Future<void> _regenerateMeal(MealPlan meal) async {
    if (widget.user == null) return;
    if (meal.id == null) return;

    setState(() {
      _loadingMeals.add(meal.id!);
    });

    try {
      MealPlan? newMeal = await MealPlanService.regenerateMealPlan(
        meal,
        _availableFoods,
        widget.user!,
      );

      if (newMeal != null) {
        await _loadMealPlans();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Öğün başarıyla yenilendi!')),
          );
        }
      } else {
        throw Exception("Yenileme tamamlanamadı");
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Hata: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _loadingMeals.remove(meal.id);
        });
      }
    }
  }

  Future<void> _clearDay() async {
    if (widget.user == null) return;
    
    bool confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Günü Sil', style: TextStyle(color: Colors.red)),
        content: Text('${MealPlan.getDayName(_selectedDay)} günkü tüm yemek planları silinmek üzere. Emin misin?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('İptal')),
          TextButton(
            onPressed: () => Navigator.pop(context, true), 
            child: const Text('Sil', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    ) ?? false;

    if (!confirm) return;

    setState(() => _isLoading = true);
    try {
      await MealPlanService.clearDayPlan(widget.userId, _selectedDay);
      await _loadMealPlans();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Planlar temizlendi!')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Silme işlemi başarısız: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showMealInfoDialog(MealPlan meal) {
    bool isGenerating = false;
    String? currentRecipe = meal.recipe;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Icon(_getMealTypeIcon(meal.mealType), color: const Color(0xFF1F5D26)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  meal.mealName,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (meal.estimatedCalories != null || meal.estimatedProtein != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        if (meal.estimatedCalories != null)
                          Text(
                            '🔥 ${meal.estimatedCalories!.round()} kcal',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1F5D26),
                            ),
                          ),
                        if (meal.estimatedProtein != null)
                          Text(
                            '💪 ${meal.estimatedProtein!.round()}g Protein',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1F5D26),
                            ),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                const Text(
                  'İçindekiler:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  meal.ingredients.isEmpty
                      ? 'Belirtilmedi'
                      : meal.ingredients.join(', '),
                ),
                if (meal.missingIngredients != null &&
                    meal.missingIngredients!.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Eksik Malzemeler:',
                    style: TextStyle(fontWeight: FontWeight.bold, color: Colors.orange),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    meal.missingIngredients!.join(', '),
                    style: const TextStyle(color: Colors.orange),
                  ),
                ],
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 10),
                const Text(
                  'Yemek Tarifi:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 8),
                if (isGenerating)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(20.0),
                      child: Column(
                        children: [
                          CircularProgressIndicator(color: Color(0xFF1F5D26)),
                          SizedBox(height: 12),
                          Text(
                            'AI Tarifi Hazırlıyor...',
                            style: TextStyle(
                              fontStyle: FontStyle.italic,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (currentRecipe != null && currentRecipe!.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Text(
                      currentRecipe!,
                      style: const TextStyle(height: 1.5),
                    ),
                  )
                else
                  Center(
                    child: Column(
                      children: [
                        const Text(
                          'Bu yemeğin henüz bir tarifi yok.',
                          style: TextStyle(color: Colors.grey),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: () async {
                            setDialogState(() => isGenerating = true);
                            final recipe = await MealPlanService.generateAndSaveRecipe(
                              meal,
                              widget.user,
                            );
                            if (mounted) {
                              setDialogState(() {
                                isGenerating = false;
                                currentRecipe = recipe;
                              });
                              // Ana listeyi de güncellemek için sayfanın durumunu yeniliyoruz
                              setState(() {});
                            }
                          },
                          icon: const Icon(Icons.auto_awesome, size: 18),
                          label: const Text('AI ile Tarif Oluştur'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1F5D26),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            if (meal.missingIngredients != null &&
                meal.missingIngredients!.isNotEmpty)
              TextButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _addMissingIngredientsToList(meal);
                },
                icon: const Icon(Icons.add_shopping_cart, size: 18),
                label: const Text('Eksikleri Listeye Ekle'),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.orange.shade800,
                ),
              ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Kapat', style: TextStyle(color: Color(0xFF4F5D52))),
            ),
          ],
        ),
      ),
    );
  }

  int _getMealTypeOrder(String mealType) {
    switch (mealType) {
      case 'breakfast':
        return 1;
      case 'lunch':
        return 2;
      case 'dinner':
        return 3;
      case 'snack':
        return 4;
      default:
        return 5;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Akıllı Menü Planlayıcı'),
        elevation: 0,
        backgroundColor: const Color(0xFF1F5D26),
        actions: [
          IconButton(
            icon: Icon(
              _isWeeklyView ? Icons.view_day : Icons.calendar_view_week,
            ),
            onPressed: () => setState(() => _isWeeklyView = !_isWeeklyView),
            tooltip: _isWeeklyView ? 'Günlük Görünüm' : 'Haftalık Görünüm',
          ),
          IconButton(
            icon: const Icon(Icons.auto_awesome),
            onPressed: _generateWeeklyPlan,
            tooltip: 'AI ile Plan Oluştur',
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFE8F5E8), Color(0xFFF5F7F3)],
          ),
        ),
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  if (!_isWeeklyView) _buildDaySelector(),
                  _buildNutritionSummary(),
                  Expanded(
                    child: _mealPlans.isEmpty
                        ? _buildEmptyState()
                        : _isWeeklyView
                        ? _buildWeeklyView()
                        : _buildMealPlanList(),
                  ),
                ],
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showMealFormDialog(),
        backgroundColor: const Color(0xFF1F5D26),
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          'Manuel Plan Oluştur',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
        tooltip: 'Manuel plan ekle',
      ),
    );
  }

  Widget _buildDaySelector() {
    return Container(
      height: 60,
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: MealPlan.getDaysOfWeek().map((day) {
                final isSelected = day == _selectedDay;
                return Container(
                  width: 80,
                  margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                  child: ElevatedButton(
                    onPressed: () => setState(() => _selectedDay = day),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isSelected
                          ? const Color(0xFF1F5D26)
                          : Colors.white,
                      foregroundColor: isSelected
                          ? Colors.white
                          : const Color(0xFF4F5D52),
                      elevation: isSelected ? 2 : 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      _getDayShortName(day),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: Colors.red),
            tooltip: 'Bu günkü tüm planları sil',
            onPressed: () => _clearDay(),
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }

  Widget _buildNutritionSummary() {
    if (!_isWeeklyView) {
      return _buildDailyProgressSummary();
    }

    return FutureBuilder<Map<String, double>>(
      future: MealPlanService.getWeeklyNutritionSummary(widget.userId),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox.shrink();

        final summary = snapshot.data!;
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNutritionItem(
                'Haftalık\nKalori',
                '${summary['totalCalories']!.round()}',
                'kcal',
              ),
              _buildNutritionItem(
                'Günlük\nOrtalama',
                '${summary['averageDailyCalories']!.round()}',
                'kcal',
              ),
              _buildNutritionItem(
                'Toplam\nProtein',
                '${summary['totalProtein']!.round()}',
                'g',
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDailyProgressSummary() {
    List<MealPlan> dailyMeals = _mealPlans.where((m) => m.dayOfWeek == _selectedDay).toList();
    
    double consumedCalories = 0.0;
    double consumedProtein = 0.0;

    for (var meal in dailyMeals) {
      if (meal.isCompleted) {
        consumedCalories += meal.estimatedCalories ?? 0;
        consumedProtein += meal.estimatedProtein ?? 0;
      }
    }

    double goalCalories = widget.user?.dailyCalorieGoal ?? 2000;
    double goalProtein = widget.user?.dailyProteinGoal ?? 100;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildDailyProgressBar(
            label: 'Kalori',
            consumed: consumedCalories,
            goal: goalCalories,
            unit: 'kcal',
          ),
          const SizedBox(height: 16),
          _buildDailyProgressBar(
            label: 'Protein',
            consumed: consumedProtein,
            goal: goalProtein,
            unit: 'g',
          ),
        ],
      ),
    );
  }

  Widget _buildDailyProgressBar({required String label, required double consumed, required double goal, required String unit}) {
    double progress = goal > 0 ? (consumed / goal) : 0;
    
    Color progressColor;
    if (progress <= 0.3) {
      progressColor = Colors.orangeAccent;
    } else if (progress <= 0.7) {
      progressColor = Colors.lightGreen;
    } else if (progress <= 1.0) {
      progressColor = const Color(0xFF1F5D26);
    } else {
      progressColor = Colors.red.shade700; // Limit aşıldı
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            Text('${consumed.round()} / ${goal.round()} $unit', style: const TextStyle(fontSize: 12, color: Colors.black54)),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: progress > 1.0 ? 1.0 : progress,
            minHeight: 12,
            backgroundColor: Colors.grey.shade200,
            valueColor: AlwaysStoppedAnimation<Color>(progressColor),
          ),
        ),
      ],
    );
  }

  Widget _buildNutritionItem(String label, String value, String unit) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF1F5D26),
          ),
        ),
        Text(
          unit,
          style: const TextStyle(fontSize: 12, color: Color(0xFF6B756B)),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: Color(0xFF4F5D52)),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.restaurant_menu,
                size: 64,
                color: Color(0xFF1F5D26),
              ),
              const SizedBox(height: 16),
              const Text(
                'Henüz yemek planı yok',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1F5D26),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                margin: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '🤖 Yapay Zeka Analizi',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1F5D26),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildAnalysisItem(
                      Icons.kitchen,
                      'Dolaptaki Ürünler',
                      '${_availableFoods.length} ürün analiz edildi',
                    ),
                    _buildAnalysisItem(
                      Icons.calendar_today,
                      'Son Kullanma Tarihleri',
                      '${_availableFoods.where((f) => f.isExpired).length} ürün süresi geçmiş',
                    ),
                    if (widget.user != null) ...[
                      _buildAnalysisItem(
                        Icons.fitness_center,
                        'Kalori İhtiyacı',
                        '${widget.user!.dailyCalorieGoal?.round() ?? 0} kcal/gün',
                      ),
                      _buildAnalysisItem(
                        Icons.restaurant,
                        'Beslenme Tercihleri',
                        widget.user!.goal ?? 'Genel sağlıklı beslenme',
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'AI ile kişiselleştirilmiş haftalık yemek planı oluşturun.\n'
                'Dolabınızdaki malzemeler ve beslenme hedefleriniz dikkate alınacak.',
                style: TextStyle(
                  fontSize: 16,
                  color: Color(0xFF4F5D52),
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _generateWeeklyPlan,
                icon: const Icon(Icons.auto_awesome),
                label: const Text(
                  'AI ile Plan Oluştur',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1F5D26),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAnalysisItem(IconData icon, String title, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: const Color(0xFF1F5D26)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF1F5D26),
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF4F5D52),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeeklyView() {
    return Column(
      children: [
        _buildWeeklySummary(),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: MealPlan.getDaysOfWeek().length,
            itemBuilder: (context, index) {
              final day = MealPlan.getDaysOfWeek()[index];
              final dayMeals = _getMealsForDay(day);
              return _buildDayCard(day, dayMeals);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildMealPlanList() {
    final dayMeals = _getMealsForDay(_selectedDay);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (dayMeals.isEmpty)
          _buildEmptyState()
        else
          ...dayMeals.map((meal) => _buildWeeklyMealItem(meal)),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: OutlinedButton.icon(
            onPressed: () => _showMealFormDialog(
              meal: MealPlan(
                userId: widget.userId,
                dayOfWeek: _selectedDay,
                mealType: 'breakfast',
                mealName: '',
                ingredients: [],
              ),
            ),
            icon: const Icon(Icons.add, color: Color(0xFF1F5D26)),
            label: const Text(
              'Öğün Ekle',
              style: TextStyle(color: Color(0xFF1F5D26)),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFF1F5D26)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWeeklySummary() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.calendar_view_week, color: Color(0xFF1F5D26)),
              const SizedBox(width: 8),
              const Text(
                'Haftalık Menü Özeti',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1F5D26),
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _addAllWeeklyMissingToShoppingList,
                icon: const Icon(Icons.playlist_add, size: 20),
                label: const Text('Eksikleri Ekle', style: TextStyle(fontSize: 12)),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF1F5D26),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...MealPlan.getDaysOfWeek().map((day) {
            final dayMeals = _getMealsForDay(day);
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 60,
                    child: Text(
                      _getDayShortName(day),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1F5D26),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      dayMeals.isEmpty
                          ? 'Plan yok'
                          : dayMeals.map((m) => m.mealName).join(', '),
                      style: TextStyle(
                        color: dayMeals.isEmpty
                            ? const Color(0xFF9E9E9E)
                            : const Color(0xFF4F5D52),
                        fontSize: 14,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildDayCard(String day, List<MealPlan> meals) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ExpansionTile(
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFF1F5D26),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Text(
                  _getDayShortName(day),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              MealPlan.getDayName(day),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1F5D26),
              ),
            ),
            const Spacer(),
            Text(
              '${meals.length} öğün',
              style: const TextStyle(fontSize: 14, color: Color(0xFF6B756B)),
            ),
          ],
        ),
        children: [
          if (meals.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Bu gün için plan bulunmuyor',
                style: TextStyle(
                  color: Color(0xFF6B756B),
                  fontStyle: FontStyle.italic,
                ),
              ),
            )
          else
            ...meals.map((meal) => _buildWeeklyMealItem(meal)),
          Padding(
            padding: const EdgeInsets.all(16),
            child: OutlinedButton.icon(
              onPressed: () => _showMealFormDialog(
                meal: MealPlan(
                  userId: widget.userId,
                  dayOfWeek: day,
                  mealType: 'breakfast',
                  mealName: '',
                  ingredients: [],
                ),
              ),
              icon: const Icon(Icons.add, color: Color(0xFF1F5D26)),
              label: const Text(
                'Öğün Ekle',
                style: TextStyle(color: Color(0xFF1F5D26)),
              ),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFF1F5D26)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeeklyMealItem(MealPlan meal) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9F8),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE0E0E0)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _showMealInfoDialog(meal),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: _getMealTypeColor(meal.mealType),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Icon(
                    _getMealTypeIcon(meal.mealType),
                    color: Colors.white,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        MealPlan.getMealTypeName(meal.mealType),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF6B756B),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        meal.mealName,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1F5D26),
                        ),
                      ),
                      if (meal.estimatedCalories != null)
                        Text(
                          '~${meal.estimatedCalories!.round()} kcal',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF4F5D52),
                          ),
                        ),
                      if (meal.missingIngredients != null && meal.missingIngredients!.isNotEmpty)
                        Container(
                          margin: const EdgeInsets.only(top: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Eksik Malzemeler:',
                                style: TextStyle(fontSize: 10, color: Colors.orange, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 4,
                                runSpacing: 4,
                                children: meal.missingIngredients!.map((item) => Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.orange.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: Colors.orange.withOpacity(0.3)),
                                  ),
                                  child: Text(
                                    item,
                                    style: const TextStyle(fontSize: 9, color: Colors.orange, fontWeight: FontWeight.bold),
                                  ),
                                )).toList(),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                Column(
                  children: [
                    Checkbox(
                      value: meal.isCompleted,
                      onChanged: (value) => _markMealCompleted(meal),
                      activeColor: const Color(0xFF1F5D26),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    if (_loadingMeals.contains(meal.id))
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8.0, horizontal: 12.0),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF1F5D26),
                          ),
                        ),
                      )
                    else
                      IconButton(
                        icon: const Icon(Icons.autorenew, color: Color(0xFF1F5D26), size: 18),
                        padding: const EdgeInsets.symmetric(vertical: 4.0),
                        constraints: const BoxConstraints(),
                        tooltip: 'Bu yemeği AI ile değiştir',
                        onPressed: () => _regenerateMeal(meal),
                      ),
                    if (meal.missingIngredients != null && meal.missingIngredients!.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.add_shopping_cart, size: 20, color: Color(0xFF1F5D26)),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        tooltip: 'Eksikleri alışveriş listesine ekle',
                        onPressed: () => _addMissingIngredientsToList(meal),
                      ),
                    PopupMenuButton<String>(
                      icon: const Icon(
                        Icons.more_vert,
                        color: Color(0xFF4F5D52),
                        size: 20,
                      ),
                      onSelected: (value) {
                        if (value == 'edit') {
                          _showMealFormDialog(meal: meal);
                        } else if (value == 'delete') {
                          _deleteMealPlan(meal);
                        }
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(value: 'edit', child: Text('Düzenle')),
                        const PopupMenuItem(value: 'delete', child: Text('Sil')),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  IconData _getMealTypeIcon(String mealType) {
    switch (mealType) {
      case 'breakfast':
        return Icons.free_breakfast;
      case 'lunch':
        return Icons.restaurant;
      case 'dinner':
        return Icons.dinner_dining;
      case 'snack':
        return Icons.cookie;
      default:
        return Icons.restaurant_menu;
    }
  }

  String _getDayShortName(String day) {
    switch (day) {
      case 'monday':
        return 'Pzt';
      case 'tuesday':
        return 'Sal';
      case 'wednesday':
        return 'Çar';
      case 'thursday':
        return 'Per';
      case 'friday':
        return 'Cum';
      case 'saturday':
        return 'Cmt';
      case 'sunday':
        return 'Paz';
      default:
        return day;
    }
  }

  Color _getMealTypeColor(String mealType) {
    switch (mealType) {
      case 'breakfast':
        return const Color(0xFFFFC107); // Sarı
      case 'lunch':
        return const Color(0xFF2196F3); // Mavi
      case 'dinner':
        return const Color(0xFF9C27B0); // Mor
      case 'snack':
        return const Color(0xFF4CAF50); // Yeşil
      default:
        return const Color(0xFF9E9E9E); // Gri
    }
  }
}
