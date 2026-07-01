class Nutrition {
  int? id;
  String foodName;
  double calories; // kcal per 100g
  double protein; // g per 100g
  double carbs; // g per 100g
  double fat; // g per 100g
  double fiber; // g per 100g (optional)
  double sugar; // g per 100g (optional)

  Nutrition({
    this.id,
    required this.foodName,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.fiber = 0.0,
    this.sugar = 0.0,
  });

  // Calculate nutrition for given amount (in grams)
  NutritionInfo calculateForAmount(double grams) {
    return NutritionInfo(
      calories: (calories * grams) / 100,
      protein: (protein * grams) / 100,
      carbs: (carbs * grams) / 100,
      fat: (fat * grams) / 100,
      fiber: (fiber * grams) / 100,
      sugar: (sugar * grams) / 100,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'foodName': foodName,
      'calories': calories,
      'protein': protein,
      'carbs': carbs,
      'fat': fat,
      'fiber': fiber,
      'sugar': sugar,
    };
  }

  factory Nutrition.fromMap(Map<String, dynamic> map) {
    return Nutrition(
      id: map['id'],
      foodName: map['foodName'],
      calories: map['calories'],
      protein: map['protein'],
      carbs: map['carbs'],
      fat: map['fat'],
      fiber: map['fiber'] ?? 0.0,
      sugar: map['sugar'] ?? 0.0,
    );
  }
}

class NutritionInfo {
  final double calories;
  final double protein;
  final double carbs;
  final double fat;
  final double fiber;
  final double sugar;

  NutritionInfo({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.fiber,
    required this.sugar,
  });

  double get totalMacros => protein + carbs + fat;

  @override
  String toString() {
    return 'Kalori: ${calories.round()} kcal\n'
        'Protein: ${protein.round()} g\n'
        'Karbonhidrat: ${carbs.round()} g\n'
        'Yağ: ${fat.round()} g';
  }
}
