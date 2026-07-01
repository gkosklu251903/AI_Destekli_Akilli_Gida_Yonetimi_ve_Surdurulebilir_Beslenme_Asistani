import '../database/db_helper.dart';
import 'user_profile_service.dart';
import '../models/health_risk_analysis.dart';
import '../models/meal_plan.dart';
import '../models/nutrition.dart';
import 'nutrition_service.dart';
import 'ai_service.dart';

class HealthRiskAnalysisService {
  // Analyze health risks based on nutrition data from last 7 days
  Future<HealthRiskAnalysis> analyzeHealthRisk(String userId) async {
    final dbHelper = DatabaseHelper();
    final consumedPantryFoods = await dbHelper.getFoodsForUser(userId, status: 'consumed');
    bool hasConsumedData = consumedPantryFoods.isNotEmpty;

    double totalCalories = 0;
    double totalFat = 0;
    double totalProtein = 0;
    double totalCarbs = 0;
    double totalFiber = 0;
    double totalVegetables = 0;
    Set<String> uniqueDays = {};
    List<String> consumedFoodsList = [];

    if (hasConsumedData) {
      for (final food in consumedPantryFoods) {
        String dayKey = food.dateAdded.toIso8601String().split('T').first;
        uniqueDays.add(dayKey);
        
        double amount = food.quantity > 0 ? food.quantity : NutritionService.getStandardServingSize(food.name);
        
        if (food.calories > 0) {
           totalCalories += food.calories;
           totalFat += food.fat;
           totalProtein += food.protein;
           totalCarbs += food.carbs;
           totalFiber += food.fiber;
           if (_isVegetable(food.name)) {
             totalVegetables += amount;
           }
        } else {
           final nutrition = await NutritionService.getNutritionInfo(food.name);
           final info = nutrition?.calculateForAmount(amount) ??
                NutritionInfo(calories: 0, protein: 0, carbs: 0, fat: 0, fiber: 0, sugar: 0);
           totalCalories += info.calories;
           totalFat += info.fat;
           totalProtein += info.protein;
           totalCarbs += info.carbs;
           totalFiber += info.fiber;
           if (_isVegetable(food.name)) {
             totalVegetables += amount;
           }
        }
        consumedFoodsList.add(food.name.trim());
      }
    }

    final int daysAnalyzed = hasConsumedData
        ? uniqueDays.length.clamp(1, 30)
        : 0;

    final double divisor = daysAnalyzed > 0 ? daysAnalyzed.toDouble() : 1.0;
    final avgCalories = totalCalories / divisor;
    final avgFat = totalFat / divisor;
    final avgProtein = totalProtein / divisor;
    final avgCarbs = totalCarbs / divisor;
    final avgFiber = totalFiber / divisor;
    final avgVegetables = totalVegetables / divisor;

    final user = await UserProfileService.instance.getProfile(userId);

    String riskLevel = 'low';
    List<String> recommendations = [];
    final topFoods = _getTopConsumedFoods(consumedFoodsList);

    if (daysAnalyzed == 0) {
      riskLevel = 'moderate';
      recommendations.add(
        'Yeterli beslenme verisi yok. Lütfen öğünlerinizi tamamlayın veya tükettiğiniz besinleri kaydedin.',
      );
    } else if (user != null) {
      try {
        final aiResult = await AIService.getDynamicHealthRiskAnalysis(
          calories: avgCalories,
          protein: avgProtein,
          carbs: avgCarbs,
          fat: avgFat,
          fiber: avgFiber,
          vegetables: avgVegetables,
          user: user,
          topFoods: topFoods,
        );
        riskLevel = aiResult['riskLevel'] ?? 'low';
        if (aiResult['recommendations'] != null && aiResult['recommendations'] is List) {
          recommendations = List<String>.from(aiResult['recommendations']);
        }
      } catch (e) {
        riskLevel = 'moderate';
        recommendations = ['AI analizi sırasında bir hata oluştu.', 'Dengeli beslenmeye devam edin.'];
      }
    } else {
      riskLevel = 'moderate';
      recommendations = ['Kullanıcı profili bulunamadı. Lütfen profilinizi güncelleyin.'];
    }

    // topFoods is already calculated above

    return HealthRiskAnalysis(
      userId: userId,
      averageDailyCalories: avgCalories,
      averageDailyFat: avgFat,
      averageDailyProtein: avgProtein,
      averageDailyCarbs: avgCarbs,
      averageDailyFiber: avgFiber,
      averageDailyVegetables: avgVegetables,
      consumedFoods: topFoods,
      riskLevel: riskLevel,
      recommendations: recommendations,
      daysAnalyzed: daysAnalyzed,
    );
  }



  bool _isVegetable(String foodName) {
    final normalized = foodName.toLowerCase();
    return normalized.contains('domates') ||
        normalized.contains('salatalık') ||
        normalized.contains('marul') ||
        normalized.contains('lahana') ||
        normalized.contains('havuç') ||
        normalized.contains('biber') ||
        normalized.contains('ıspanak') ||
        normalized.contains('brokoli') ||
        normalized.contains('kabak') ||
        normalized.contains('bezelye');
  }

  List<String> _getTopConsumedFoods(List<String> consumedFoods) {
    final freq = <String, int>{};
    for (final food in consumedFoods) {
      final key = food.toLowerCase();
      freq[key] = (freq[key] ?? 0) + 1;
    }
    final sorted = freq.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return sorted.take(5).map((entry) => entry.key).toList();
  }

  // Get health recommendations based on current diet
  List<String> getDetailedRecommendations(HealthRiskAnalysis analysis) {
    List<String> detailed = [];

    // Calorie recommendations
    if (analysis.averageDailyCalories > 2400) {
      detailed.add(
        '💡 Kalori: Günde 500 kalori az almayı hedefleyin (haftada 0.5 kg kilo kaybı)',
      );
    }

    // Fat recommendations
    if (analysis.averageDailyFat > 78) {
      detailed.add(
        '💡 Yağ: Doymuş yağları sınırlandırın. Zeytin yağı ve balık yağı tercih edin.',
      );
    }

    // Protein recommendations
    if (analysis.averageDailyProtein < 50) {
      detailed.add(
        '💡 Protein: Günde 50-70 g protein alması hedeflenir. Tavuk, balık, yumurta, böcek ve süt ürünleri öneriyoruz.',
      );
    }

    // Vegetable recommendations
    if (analysis.averageDailyVegetables < 400) {
      detailed.add(
        '💡 Sebzeler: Günde en az 5 porsiyon sebze (yaklaşık 400g) tüketin.',
      );
    }

    return detailed.isEmpty ? ['Mevcut durumda ek tavsiye yok.'] : detailed;
  }

  // Save health risk analysis to database
  Future<HealthRiskAnalysis> saveAnalysis(HealthRiskAnalysis analysis) async {
    // This will be implemented when database helper is updated
    return analysis;
  }

  // Get previous analyses for comparison
  Future<List<HealthRiskAnalysis>> getAnalysisHistory(String userId) async {
    return DatabaseHelper().getHealthAnalysisHistory(userId);
  }
}
