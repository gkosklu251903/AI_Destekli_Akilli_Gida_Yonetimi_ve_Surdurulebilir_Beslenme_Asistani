import 'package:flutter/foundation.dart';
import '../models/shopping_list.dart';
import '../models/meal_plan.dart';
import '../models/food.dart';
import '../database/db_helper.dart';

class ShoppingListService {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  /// Belirli bir hafta için yemek planları ve mevcut kiler verilerine göre 
  /// akıllı bir alışveriş listesi oluşturur veya mevcut olanı döner.
  Future<ShoppingList> generateWeeklyShoppingList(
    String userId,
    DateTime weekStarting,
  ) async {
    // 1. Önce bu hafta için zaten bir liste var mı veritabanına bak
    final existingList = await _getExistingActiveList(userId, weekStarting);
    if (existingList != null) {
      final items = await _getListItemsFromDb(existingList.id!);
      existingList.items = items;
      return existingList;
    }

    // 2. Eğer liste yoksa, yeni bir liste NESNESİ oluştur (henüz db'de değil)
    final allMealPlans = await _getMealPlansFromDb(userId);
    final pantryItems = await _dbHelper.getFoodsForUser(userId, status: 'pantry');
    final Set<String> pantryNames = pantryItems.map((e) => e.name.toLowerCase().trim()).toSet();

    List<ShoppingListItem> items = [];
    Set<String> processedIngredients = {};

    // Yemek planlarındaki eksik malzemeleri topla
    for (var meal in allMealPlans) {
      if (meal.missingIngredients != null && meal.missingIngredients!.isNotEmpty) {
        for (var ingredient in meal.missingIngredients!) {
          final cleanName = ingredient.toLowerCase().trim();
          if (!pantryNames.contains(cleanName) && !processedIngredients.contains(cleanName)) {
            items.add(ShoppingListItem(
              itemName: ingredient,
              quantity: 1.0,
              unit: 'adet',
              category: categorizeIngredient(ingredient),
              reason: 'meal_plan',
            ));
            processedIngredients.add(cleanName);
          }
        }
      }
    }

    // Kilerde bitmek üzere olanları ekle
    for (var food in pantryItems) {
      if (food.isExpiringSoon) {
        final cleanName = food.name.toLowerCase().trim();
        if (!processedIngredients.contains(cleanName)) {
           items.add(ShoppingListItem(
            itemName: food.name,
            quantity: 1.0,
            unit: 'adet',
            category: food.category,
            reason: 'expiring_soon',
          ));
          processedIngredients.add(cleanName);
        }
      }
    }

    items = consolidateItems(items);

    final newList = ShoppingList(
      userId: userId,
      forWeekStarting: weekStarting,
      items: items,
      estimatedBudget: calculateEstimatedBudget(items),
    );

    // 3. Yeni listeyi veritabanına KAYDET ve ID'sini al
    try {
      final db = await _dbHelper.database;
      final listId = await db.insert('shopping_lists', newList.toMap());
      newList.id = listId;

      // 4. Öğeleri de veritabanına kaydet
      for (var item in items) {
        item.shoppingListId = listId;
        await db.insert('shopping_list_items', item.toMap());
      }
    } catch (e) {
      debugPrint('Liste kaydetme hatası: $e');
    }

    return newList;
  }

  // --- Veritabanı Yardımcı Metotları ---

  Future<ShoppingList?> _getExistingActiveList(String userId, DateTime week) async {
    try {
      final db = await _dbHelper.database;
      final weekStr = week.toIso8601String().split('T')[0];
      final List<Map<String, dynamic>> maps = await db.query(
        'shopping_lists',
        where: 'userId = ? AND forWeekStarting LIKE ? AND isActive = 1',
        whereArgs: [userId, '$weekStr%'],
        limit: 1,
      );
      if (maps.isNotEmpty) {
        return ShoppingList.fromMap(maps.first);
      }
    } catch (e) {
      debugPrint('Liste sorgulama hatası: $e');
    }
    return null;
  }

  Future<List<ShoppingListItem>> _getListItemsFromDb(int listId) async {
    try {
      final db = await _dbHelper.database;
      final List<Map<String, dynamic>> maps = await db.query(
        'shopping_list_items',
        where: 'shoppingListId = ?',
        whereArgs: [listId],
      );
      return List.generate(maps.length, (i) => ShoppingListItem.fromMap(maps[i]));
    } catch (e) {
      return [];
    }
  }

  Future<List<MealPlan>> _getMealPlansFromDb(String userId) async {
    try {
      final db = await _dbHelper.database;
      final List<Map<String, dynamic>> maps = await db.query(
        'meal_plans',
        where: 'userId = ?',
        whereArgs: [userId],
      );
      return List.generate(maps.length, (i) => MealPlan.fromMap(maps[i]));
    } catch (e) {
      return [];
    }
  }

  List<ShoppingListItem> consolidateItems(List<ShoppingListItem> items) {
    Map<String, ShoppingListItem> consolidated = {};
    for (var item in items) {
      final key = item.itemName.toLowerCase().trim();
      if (consolidated.containsKey(key)) {
        consolidated[key]!.quantity += item.quantity;
      } else {
        consolidated[key] = item;
      }
    }
    return consolidated.values.toList();
  }

  String categorizeIngredient(String ingredient) {
    final lower = ingredient.toLowerCase();
    if (['domates', 'biber', 'soğan', 'patates', 'havuç', 'marul', 'salatalık'].any((e) => lower.contains(e))) return 'Manav';
    if (['tavuk', 'et', 'kıyma', 'balık', 'hindi', 'sucuk', 'salam'].any((e) => lower.contains(e))) return 'Kasap';
    if (['süt', 'peynir', 'yoğurt', 'yumurta', 'tereyağı', 'kaymak'].any((e) => lower.contains(e))) return 'Şarküteri';
    if (['ekmek', 'simit', 'poğaça', 'yufka'].any((e) => lower.contains(e))) return 'Fırın';
    if (['makarna', 'pirinç', 'mercimek', 'bulgur', 'un', 'şeker', 'yağ'].any((e) => lower.contains(e))) return 'Kuru Gıda';
    return 'Diğer';
  }

  double? calculateEstimatedBudget(List<ShoppingListItem> items) {
    double budget = 0;
    for (var item in items) {
      double price = 25.0;
      final cat = item.category?.toLowerCase() ?? '';
      if (cat.contains('kasap')) price = 150.0;
      else if (cat.contains('şarküteri')) price = 60.0;
      else if (cat.contains('manav')) price = 30.0;
      budget += price * item.quantity;
    }
    return budget;
  }
}
