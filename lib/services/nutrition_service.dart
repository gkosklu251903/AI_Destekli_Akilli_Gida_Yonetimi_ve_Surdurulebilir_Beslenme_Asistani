import '../models/nutrition.dart';

class NutritionService {
  // Local nutrition database for common foods
  static const Map<String, Map<String, double>> _localNutritionDb = {
    'domates': {
      'calories': 18,
      'protein': 0.9,
      'carbs': 3.9,
      'fat': 0.2,
      'fiber': 1.2,
    },
    'yumurta': {
      'calories': 155,
      'protein': 13,
      'carbs': 1.1,
      'fat': 11,
      'fiber': 0,
    },
    'süt': {
      'calories': 61,
      'protein': 3.2,
      'carbs': 4.8,
      'fat': 3.3,
      'fiber': 0,
    },
    'peynir': {
      'calories': 402,
      'protein': 25,
      'carbs': 3.4,
      'fat': 33,
      'fiber': 0,
    },
    'tavuk': {
      'calories': 165,
      'protein': 31,
      'carbs': 0,
      'fat': 3.6,
      'fiber': 0,
    },
    'makarna': {
      'calories': 157,
      'protein': 5.8,
      'carbs': 31,
      'fat': 0.9,
      'fiber': 1.8,
    },
    'pirinç': {
      'calories': 130,
      'protein': 2.7,
      'carbs': 28,
      'fat': 0.3,
      'fiber': 0.4,
    },
    'elma': {
      'calories': 52,
      'protein': 0.3,
      'carbs': 14,
      'fat': 0.2,
      'fiber': 2.4,
    },
    'muz': {
      'calories': 89,
      'protein': 1.1,
      'carbs': 23,
      'fat': 0.3,
      'fiber': 2.6,
    },
    'ekmek': {
      'calories': 265,
      'protein': 9,
      'carbs': 49,
      'fat': 3.2,
      'fiber': 2.7,
    },
  };

  static Future<Nutrition?> getNutritionInfo(String foodName) async {
    String normalizedName = foodName.toLowerCase().trim();

    if (_localNutritionDb.containsKey(normalizedName)) {
      final data = _localNutritionDb[normalizedName]!;
      return Nutrition(
        foodName: foodName,
        calories: data['calories']!,
        protein: data['protein']!,
        carbs: data['carbs']!,
        fat: data['fat']!,
        fiber: data['fiber']!,
      );
    }

    // Try to find similar food
    for (String key in _localNutritionDb.keys) {
      if (normalizedName.contains(key) || key.contains(normalizedName)) {
        final data = _localNutritionDb[key]!;
        return Nutrition(
          foodName: foodName,
          calories: data['calories']!,
          protein: data['protein']!,
          carbs: data['carbs']!,
          fat: data['fat']!,
          fiber: data['fiber']!,
        );
      }
    }

    return _getGenericNutrition(foodName);
  }

  static Future<NutritionInfo> calculateMealNutrition(
    List<Map<String, dynamic>> ingredients,
  ) async {
    double totalCalories = 0;
    double totalProtein = 0;
    double totalCarbs = 0;
    double totalFat = 0;
    double totalFiber = 0;

    for (var ingredient in ingredients) {
      String name = ingredient['name'];
      double amount = (ingredient['amount'] as num?)?.toDouble() ?? 100;

      Nutrition? nutrition = await getNutritionInfo(name);
      if (nutrition != null) {
        NutritionInfo calculated = nutrition.calculateForAmount(amount);
        totalCalories += calculated.calories;
        totalProtein += calculated.protein;
        totalCarbs += calculated.carbs;
        totalFat += calculated.fat;
        totalFiber += calculated.fiber;
      }
    }

    return NutritionInfo(
      calories: totalCalories,
      protein: totalProtein,
      carbs: totalCarbs,
      fat: totalFat,
      fiber: totalFiber,
      sugar: 0,
    );
  }

  static Nutrition _getGenericNutrition(String foodName) {
    String category = _categorizeFood(foodName);

    switch (category) {
      case 'meat':
        return Nutrition(
          foodName: foodName,
          calories: 200,
          protein: 25,
          carbs: 0,
          fat: 12,
        );
      case 'vegetable':
        return Nutrition(
          foodName: foodName,
          calories: 30,
          protein: 1.5,
          carbs: 6,
          fat: 0.2,
        );
      case 'fruit':
        return Nutrition(
          foodName: foodName,
          calories: 60,
          protein: 0.8,
          carbs: 15,
          fat: 0.3,
        );
      case 'grain':
        return Nutrition(
          foodName: foodName,
          calories: 150,
          protein: 5,
          carbs: 30,
          fat: 1,
        );
      case 'dairy':
        return Nutrition(
          foodName: foodName,
          calories: 100,
          protein: 8,
          carbs: 5,
          fat: 7,
        );
      default:
        return Nutrition(
          foodName: foodName,
          calories: 100,
          protein: 5,
          carbs: 15,
          fat: 3,
        );
    }
  }

  static String _categorizeFood(String foodName) {
    String name = foodName.toLowerCase();

    if (name.contains('tavuk') ||
        name.contains('et') ||
        name.contains('balık') ||
        name.contains('sosis')) {
      return 'meat';
    }

    if (name.contains('domates') ||
        name.contains('salatalık') ||
        name.contains('marul') ||
        name.contains('lahana') ||
        name.contains('havuç')) {
      return 'vegetable';
    }

    if (name.contains('elma') ||
        name.contains('armut') ||
        name.contains('portakal') ||
        name.contains('muz')) {
      return 'fruit';
    }

    if (name.contains('makarna') ||
        name.contains('pirinç') ||
        name.contains('ekmek') ||
        name.contains('un')) {
      return 'grain';
    }

    if (name.contains('süt') ||
        name.contains('peynir') ||
        name.contains('yoğurt')) {
      return 'dairy';
    }

    return 'other';
  }

  static double getStandardServingSize(String foodName) {
    String category = _categorizeFood(foodName);
    switch (category) {
      case 'meat':
        return 150;
      case 'vegetable':
        return 100;
      case 'fruit':
        return 120;
      case 'grain':
        return 50;
      case 'dairy':
        return 200;
      default:
        return 100;
    }
  }
}
