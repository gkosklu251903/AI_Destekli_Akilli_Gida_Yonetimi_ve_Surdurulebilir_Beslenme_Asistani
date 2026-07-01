import '../models/food_waste_impact.dart';
import '../database/db_helper.dart';

class FoodWasteImpactService {
  // Environmental impact factors per kg of food by category
  static const Map<String, Map<String, double>> impactFactors = {
    'vegetables': {
      'co2': 0.5, // kg CO2 per kg of vegetables
      'water': 200, // liters per kg
      'money': 15, // TL per kg (average price)
    },
    'meat': {
      'co2': 27, // kg CO2 per kg of meat
      'water': 15000,
      'money': 80,
    },
    'dairy': {'co2': 1.23, 'water': 1000, 'money': 25},
    'grains': {'co2': 0.3, 'water': 1500, 'money': 10},
    'fruits': {'co2': 0.4, 'water': 300, 'money': 20},
    'fish': {'co2': 5, 'water': 10000, 'money': 80},
    'processed': {'co2': 2, 'water': 500, 'money': 30},
  };

  // Map Turkish categories to internal keys
  static String mapTurkishCategory(String turkishCategory) {
    switch (turkishCategory) {
      case 'Meyveler':
        return 'fruits';
      case 'Sebzeler':
        return 'vegetables';
      case 'Süt Ürünleri':
        return 'dairy';
      case 'Et':
        return 'meat';
      case 'Tahıllar':
        return 'grains';
      case 'Balık':
        return 'fish';
      default:
        return 'processed';
    }
  }

  // Record food waste prevention
  Future<FoodWasteImpact> recordWastePrevention({
    required String userId,
    required double foodWasteKg,
    required String foodCategory, // Turkish category from UI
    String? notes,
  }) async {
    final internalCategory = mapTurkishCategory(foodCategory);
    final factors = impactFactors[internalCategory] ?? impactFactors['processed']!;

    final impact = FoodWasteImpact(
      userId: userId,
      foodWasteKg: foodWasteKg,
      estimatedCO2Savings: foodWasteKg * factors['co2']!,
      estimatedWaterSavings: foodWasteKg * factors['water']!,
      estimatedMoneySavings: foodWasteKg * factors['money']!,
      foodCategory: internalCategory,
      notes: notes,
    );

    // Save to database
    await DatabaseHelper().insertFoodWasteImpact(impact);

    return impact;
  }

  // Calculate global impact summary
  Future<GlobalImpactSummary> calculateGlobalImpact(String userId) async {
    final impacts =
        await DatabaseHelper().getFoodWasteImpactHistory(userId);

    double totalWaste = 0;
    double totalCO2 = 0;
    double totalWater = 0;
    double totalMoney = 0;

    for (var impact in impacts) {
      totalWaste += impact.foodWasteKg;
      totalCO2 += impact.estimatedCO2Savings;
      totalWater += impact.estimatedWaterSavings;
      totalMoney += impact.estimatedMoneySavings;
    }

    return GlobalImpactSummary(
      totalFoodWastePrevented: totalWaste,
      totalCO2Saved: totalCO2,
      totalWaterSaved: totalWater,
      totalMoneySaved: totalMoney,
      totalActionsRecorded: impacts.length,
    );
  }

  // Get monthly impact summary
  Future<GlobalImpactSummary> getMonthlyImpactSummary(
    String userId,
    int month,
    int year,
  ) async {
    final monthlyImpacts =
        await DatabaseHelper().getFoodWasteImpactForMonth(userId, month, year);

    double totalWaste = 0;
    double totalCO2 = 0;
    double totalWater = 0;
    double totalMoney = 0;

    for (var impact in monthlyImpacts) {
      totalWaste += impact.foodWasteKg;
      totalCO2 += impact.estimatedCO2Savings;
      totalWater += impact.estimatedWaterSavings;
      totalMoney += impact.estimatedMoneySavings;
    }

    return GlobalImpactSummary(
      totalFoodWastePrevented: totalWaste,
      totalCO2Saved: totalCO2,
      totalWaterSaved: totalWater,
      totalMoneySaved: totalMoney,
      totalActionsRecorded: monthlyImpacts.length,
    );
  }

  // Get impact by category
  Future<Map<String, double>> getImpactByCategory(String userId) async {
    final impacts =
        await DatabaseHelper().getFoodWasteImpactHistory(userId);

    Map<String, double> categoryTotals = {};

    for (var impact in impacts) {
      categoryTotals[impact.foodCategory] =
          (categoryTotals[impact.foodCategory] ?? 0) + impact.foodWasteKg;
    }

    return categoryTotals;
  }

  // Get impact insights
  String getImpactInsight(GlobalImpactSummary summary) {
    if (summary.totalFoodWastePrevented == 0) {
      return 'İlk gıda israfı kaydını oluşturarak başlayın!';
    }

    final trees = (summary.totalCO2Saved / 21).toStringAsFixed(1);
    final bathtubs = (summary.totalWaterSaved / 300).toStringAsFixed(1);

    return 'Harika iş! Açaklığınız ${summary.totalFoodWastePrevented.toStringAsFixed(1)} kg gıda israfı azalttı, '
        'bu da $trees ağaç veya $bathtubs banyo dolu suya eşdeğer!';
  }

  // Save impact record to database
  Future<FoodWasteImpact> saveImpactRecord(FoodWasteImpact impact) async {
    await DatabaseHelper().insertFoodWasteImpact(impact);
    return impact;
  }

  Future<List<FoodWasteImpact>> getImpactHistory(String userId) async {
    return DatabaseHelper().getFoodWasteImpactHistory(userId);
  }
}
