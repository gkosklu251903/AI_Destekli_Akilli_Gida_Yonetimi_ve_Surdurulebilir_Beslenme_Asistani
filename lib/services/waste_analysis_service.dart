import '../models/food.dart';
import '../database/db_helper.dart';
import 'user_profile_service.dart';
import '../models/user.dart';
import 'package:intl/intl.dart';
import 'ai_service.dart';

class WasteAnalysisService {
  // Environmental impact factors per product (approximate per item/unit)
  static const Map<String, Map<String, double>> impactFactors = {
    'Meyveler': {'co2': 0.4, 'water': 150.0},
    'Sebzeler': {'co2': 0.3, 'water': 100.0},
    'Süt Ürünleri': {'co2': 1.5, 'water': 600.0},
    'Et': {'co2': 15.0, 'water': 4500.0},
    'Tahıllar': {'co2': 0.5, 'water': 300.0},
    'Diğer': {'co2': 1.0, 'water': 250.0},
  };

  // Get waste analysis for current month
  static Future<Map<String, dynamic>> getMonthlyWasteAnalysis(String userId) async {
    try {
      DatabaseHelper dbHelper = DatabaseHelper();
      List<Food> allFoods = await dbHelper.getFoodsForUser(userId);

      DateTime now = DateTime.now();
      
      List<Food> wastedItems = allFoods.where((food) => 
        food.status == 'wasted' && 
        food.dateAdded.month == now.month && 
        food.dateAdded.year == now.year
      ).toList();

      List<Food> consumedItems = allFoods.where((food) => 
        food.status == 'consumed' && 
        food.dateAdded.month == now.month && 
        food.dateAdded.year == now.year
      ).toList();

      int totalItems = wastedItems.length + consumedItems.length;
      
      double estimatedWasteCost = wastedItems.fold(0, (sum, item) => sum + (item.price > 0 ? item.price : _getEstimatedPrice(item)));
      double estimatedSavedCost = consumedItems.fold(0, (sum, item) => sum + (item.price > 0 ? item.price : _getEstimatedPrice(item)));

      double totalCO2Waste = wastedItems.fold(0, (sum, item) => sum + (impactFactors[item.category]?['co2'] ?? 1.0) * item.quantity);
      double totalWaterWaste = wastedItems.fold(0, (sum, item) => sum + (impactFactors[item.category]?['water'] ?? 250.0) * item.quantity);

      double wastePercentage = totalItems > 0 ? (wastedItems.length / totalItems) * 100 : 0;

      // Identify most wasted category
      Map<String, int> categoryWaste = {};
      for (var item in wastedItems) {
        categoryWaste[item.category] = (categoryWaste[item.category] ?? 0) + 1;
      }
      String mostWastedCategory = 'Yok';
      if (categoryWaste.isNotEmpty) {
        mostWastedCategory = categoryWaste.entries.reduce((a, b) => a.value > b.value ? a : b).key;
      }

      // Most expensive wasted items (this month)
      List<Food> mostExpensiveWasted = List.from(wastedItems)
        ..sort((a, b) => (b.price > 0 ? b.price : _getEstimatedPrice(b))
            .compareTo(a.price > 0 ? a.price : _getEstimatedPrice(a)));

      return {
        'totalItems': totalItems,
        'wastedItems': wastedItems.length,
        'consumedItems': consumedItems.length,
        'wastePercentage': wastePercentage,
        'estimatedWasteCost': estimatedWasteCost,
        'estimatedSavedCost': estimatedSavedCost,
        'totalCO2Waste': totalCO2Waste,
        'totalWaterWaste': totalWaterWaste,
        'month': DateFormat('MMMM yyyy', 'tr_TR').format(now),
        'recentWasted': wastedItems.take(5).toList(),
        'mostExpensiveWasted': mostExpensiveWasted.take(5).toList(),
        'mostWastedCategory': mostWastedCategory,
      };
    } catch (e) {
      return {
        'totalItems': 0,
        'wastedItems': 0,
        'consumedItems': 0,
        'wastePercentage': 0.0,
        'estimatedWasteCost': 0.0,
        'estimatedSavedCost': 0.0,
        'totalCO2Waste': 0.0,
        'totalWaterWaste': 0.0,
        'month': DateFormat('MMMM yyyy', 'tr_TR').format(DateTime.now()),
        'recentWasted': [],
        'mostExpensiveWasted': [],
        'mostWastedCategory': 'Yok',
      };
    }
  }

  static double _getEstimatedPrice(Food food) {
    Map<String, double> priceEstimates = {
      'Meyveler': 25.0,
      'Sebzeler': 20.0,
      'Süt Ürünleri': 45.0,
      'Et': 150.0,
      'Tahıllar': 30.0,
      'Diğer': 40.0,
    };
    return (priceEstimates[food.category] ?? 40.0);
  }

  // Get waste trends over time
  static Future<List<Map<String, dynamic>>> getWasteTrends(String userId, {int months = 6}) async {
    List<Map<String, dynamic>> trends = [];
    DatabaseHelper dbHelper = DatabaseHelper();
    List<Food> allFoods = await dbHelper.getFoodsForUser(userId);

    for (int i = months - 1; i >= 0; i--) {
      DateTime date = DateTime.now().subtract(Duration(days: i * 30));
      
      var wastedItemsInMonth = allFoods.where((f) => 
        f.status == 'wasted' && f.dateAdded.month == date.month && f.dateAdded.year == date.year
      ).toList();
      
      var consumedItemsInMonth = allFoods.where((f) => 
        f.status == 'consumed' && f.dateAdded.month == date.month && f.dateAdded.year == date.year
      ).toList();

      double wasteCost = wastedItemsInMonth.fold(0.0, (sum, item) => sum + (item.price > 0 ? item.price : _getEstimatedPrice(item)));
      double savedCost = consumedItemsInMonth.fold(0.0, (sum, item) => sum + (item.price > 0 ? item.price : _getEstimatedPrice(item)));

      int totalCount = wastedItemsInMonth.length + consumedItemsInMonth.length;
      double percentage = totalCount > 0 ? (wastedItemsInMonth.length / totalCount) * 100 : 0;

      trends.add({
        'month': DateFormat('MMM', 'tr_TR').format(date),
        'wastePercentage': percentage,
        'wasteCost': wasteCost,
        'savedCost': savedCost,
        'wastedCount': wastedItemsInMonth.length,
      });
    }
    return trends;
  }

  // Get most wasted food categories
  // Get waste percentages for each product name
  static Future<Map<String, double>> getProductWastePercentages(String userId) async {
    DatabaseHelper dbHelper = DatabaseHelper();
    // Fetch all items (pantry, consumed, wasted) to calculate percentages correctly
    List<Food> allItems = await dbHelper.getFoodsForUser(userId);
    
    if (allItems.isEmpty) return {};

    Map<String, int> totalCounts = {};
    Map<String, int> wastedCounts = {};

    for (var item in allItems) {
      String name = item.name.trim().toLowerCase();
      totalCounts[name] = (totalCounts[name] ?? 0) + 1;
      if (item.status == 'wasted') {
        wastedCounts[name] = (wastedCounts[name] ?? 0) + 1;
      }
    }

    Map<String, double> percentages = {};
    totalCounts.forEach((name, total) {
      if (wastedCounts.containsKey(name)) {
        percentages[name] = (wastedCounts[name]! / total);
      }
    });

    return percentages;
  }

  // Get distribution of waste reasons
  static Future<Map<String, double>> getWasteReasonDistribution(String userId) async {
    DatabaseHelper dbHelper = DatabaseHelper();
    List<Food> wastedItems = await dbHelper.getFoodsForUser(userId, status: 'wasted');

    if (wastedItems.isEmpty) return {};

    Map<String, int> reasonCounts = {};
    for (var item in wastedItems) {
      String reason = item.wasteReason ?? 'Diğer';
      // Clean up "Bozuldu (Otomatik)" to just "Bozuldu" for better reporting
      if (reason.contains('Bozuldu')) reason = 'Bozuldu';
      
      reasonCounts[reason] = (reasonCounts[reason] ?? 0) + 1;
    }

    Map<String, double> distribution = {};
    int total = wastedItems.length;
    
    reasonCounts.forEach((key, value) {
      distribution[key] = (value / total) * 100;
    });

    return distribution;
  }

  static Future<Map<String, int>> getMostWastedCategories(String userId) async {
    DatabaseHelper dbHelper = DatabaseHelper();
    List<Food> allFoods = await dbHelper.getFoodsForUser(userId, status: 'wasted');

    Map<String, int> categoryCount = {};
    for (Food food in allFoods) {
      categoryCount[food.category] = (categoryCount[food.category] ?? 0) + 1;
    }

    var sortedEntries = categoryCount.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Map.fromEntries(sortedEntries);
  }

  static Future<Map<String, dynamic>> getExpiringProductsAdvice(String userId) async {
    DatabaseHelper dbHelper = DatabaseHelper();
    List<Food> pantryItems = await dbHelper.getFoodsForUser(userId, status: 'pantry');
    
    // Filter items expiring in 0-2 days (today and tomorrow)
    List<Food> expiringSoon = pantryItems.where((f) {
      int days = f.daysUntilExpiry;
      return days >= 0 && days <= 2;
    }).toList();

    if (expiringSoon.isEmpty) {
      return {
        'expiringSoon': <Food>[],
        'recipes': <String>[],
      };
    }

    User? user = await UserProfileService.instance.getProfile(userId);
    List<String> recipes = await AIService.getMealSuggestions(expiringSoon, user);

    return {
      'expiringSoon': expiringSoon,
      'recipes': recipes,
    };
  }

  static Future<List<Food>> getExpiredItems(String userId) async {
    DatabaseHelper dbHelper = DatabaseHelper();
    // Return items that are in pantry but actually expired (should be auto-processed but just in case)
    List<Food> pantryItems = await dbHelper.getFoodsForUser(userId, status: 'pantry');
    return pantryItems.where((f) => f.isExpired).toList();
  }

  static List<String> getWasteReductionTips({String? mostWastedCategory}) {
    List<String> generalTips = [
      '• Gıdaları buzdolabının doğru bölmelerinde saklayın',
      '• "Önce üretilen önce tüketilen" kuralını uygulayın',
      '• Küçük porsiyonlar hazırlayın',
      '• Artan gıdaları dondurun',
      '• Alışveriş listesi yapın ve ona sadık kalın',
    ];

    if (mostWastedCategory == 'Meyveler' || mostWastedCategory == 'Sebzeler') {
      generalTips.insert(0, '• Sebze ve meyveleri hava alabilen torbalarda saklayın');
    } else if (mostWastedCategory == 'Süt Ürünleri') {
      generalTips.insert(0, '• Süt ürünlerini buzdolabının daha soğuk olan arka kısımlarında tutun');
    } else if (mostWastedCategory == 'Et') {
      generalTips.insert(0, '• Et ürünlerini kullanmayacaksanız hemen dondurucuya atın');
    }

    return generalTips;
  }
}
