import '../models/meal_plan.dart';
import '../models/food.dart';
import '../models/user.dart';
import 'ai_service.dart';
import '../database/db_helper.dart';

class MealPlanService {
  static Future<List<MealPlan>> generateWeeklyPlan(
    List<Food> availableFoods,
    User user,
  ) async {
    try {
      // Generate meal plan using AI
      List<MealPlan> mealPlans = await AIService.generateWeeklyMealPlan(
        availableFoods,
        user,
      );

      // Clear existing plan for the user before generating new one
      await clearWeeklyPlan(user.uid);

      // Save to database
      DatabaseHelper dbHelper = DatabaseHelper();
      for (MealPlan plan in mealPlans) {
        await dbHelper.insertMealPlan(plan);
      }

      return mealPlans;
    } catch (e) {
      // Return empty list on error
      return [];
    }
  }

  static Future<MealPlan?> regenerateMealPlan(
    MealPlan oldMeal,
    List<Food> availableFoods,
    User user,
  ) async {
    try {
      // Generate new meal using AI
      MealPlan newMeal = await AIService.generateAlternativeMeal(
        availableFoods,
        user,
        oldMeal,
      );

      // Update in database
      await DatabaseHelper().updateMealPlan(newMeal);

      return newMeal;
    } catch (e) {
      return null;
    }
  }

  static Future<List<MealPlan>> getWeeklyPlan(String userId) async {
    try {
      return await DatabaseHelper().getMealPlansForUser(userId);
    } catch (e) {
      return [];
    }
  }

  static Future<List<MealPlan>> getPlanForDay(
    String userId,
    String dayOfWeek,
  ) async {
    try {
      List<MealPlan> allPlans = await getWeeklyPlan(userId);
      return allPlans.where((plan) => plan.dayOfWeek == dayOfWeek).toList();
    } catch (e) {
      return [];
    }
  }

  static Future<void> markMealCompleted(int mealPlanId, bool completed) async {
    try {
      await DatabaseHelper().updateMealPlanCompletion(mealPlanId, completed);
    } catch (e) {
      // Handle error silently
    }
  }

  static Future<void> updateMealPlan(MealPlan mealPlan) async {
    try {
      await DatabaseHelper().updateMealPlan(mealPlan);
    } catch (e) {
      // Handle error silently
    }
  }

  static Future<String?> generateAndSaveRecipe(MealPlan meal, User? user) async {
    try {
      final recipe = await AIService.generateRecipe(
        mealName: meal.mealName,
        ingredients: meal.ingredients,
        user: user,
      );

      if (meal.id != null) {
        await DatabaseHelper().updateMealPlanRecipe(meal.id!, recipe);
        meal.recipe = recipe;
      }
      return recipe;
    } catch (e) {
      return null;
    }
  }

  static Future<void> clearDayPlan(String userId, String day) async {
    try {
      await DatabaseHelper().deleteMealPlansForDay(userId, day);
    } catch (e) {
      // Handle error silently
    }
  }

  static Future<void> deleteMealPlan(int mealPlanId) async {
    try {
      await DatabaseHelper().deleteMealPlan(mealPlanId);
    } catch (e) {
      // Handle error silently
    }
  }

  static Future<void> clearWeeklyPlan(String userId) async {
    try {
      await DatabaseHelper().deleteMealPlansForUser(userId);
    } catch (e) {
      // Handle error silently
    }
  }

  // Get nutrition summary for the week
  static Future<Map<String, double>> getWeeklyNutritionSummary(
    String userId,
  ) async {
    try {
      List<MealPlan> plans = await getWeeklyPlan(userId);

      double totalCalories = 0;
      double totalProtein = 0;

      for (MealPlan plan in plans) {
        if (plan.estimatedCalories != null) {
          totalCalories += plan.estimatedCalories!;
        }
        if (plan.estimatedProtein != null) {
          totalProtein += plan.estimatedProtein!;
        }
      }

      return {
        'totalCalories': totalCalories,
        'averageDailyCalories': totalCalories / 7,
        'totalProtein': totalProtein,
        'averageDailyProtein': totalProtein / 7,
      };
    } catch (e) {
      return {
        'totalCalories': 0,
        'averageDailyCalories': 0,
        'totalProtein': 0,
        'averageDailyProtein': 0,
      };
    }
  }
}
