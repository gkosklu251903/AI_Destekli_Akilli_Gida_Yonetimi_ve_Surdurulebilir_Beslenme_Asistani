class MealPlan {
  int? id;
  String userId;
  String dayOfWeek; // 'monday', 'tuesday', etc.
  String mealType; // 'breakfast', 'lunch', 'dinner', 'snack'
  String mealName;
  String? recipe;
  List<String> ingredients;
  List<String>? missingIngredients;
  double? estimatedCalories;
  double? estimatedProtein;
  DateTime createdAt;
  bool isCompleted;

  MealPlan({
    this.id,
    required this.userId,
    required this.dayOfWeek,
    required this.mealType,
    required this.mealName,
    this.recipe,
    required this.ingredients,
    this.missingIngredients,
    this.estimatedCalories,
    this.estimatedProtein,
    DateTime? createdAt,
    this.isCompleted = false,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'dayOfWeek': dayOfWeek,
      'mealType': mealType,
      'mealName': mealName,
      'recipe': recipe,
      'ingredients': ingredients.join(','), // Store as comma-separated string
      'missingIngredients': missingIngredients?.join(','),
      'estimatedCalories': estimatedCalories,
      'estimatedProtein': estimatedProtein,
      'createdAt': createdAt.toIso8601String(),
      'isCompleted': isCompleted ? 1 : 0,
    };
  }

  factory MealPlan.fromMap(Map<String, dynamic> map) {
    return MealPlan(
      id: map['id'],
      userId: map['userId']?.toString() ?? '',
      dayOfWeek: map['dayOfWeek'],
      mealType: map['mealType'],
      mealName: map['mealName'],
      recipe: map['recipe'],
      ingredients: (map['ingredients'] as String?)?.split(',') ?? [],
      missingIngredients: (map['missingIngredients'] as String?)?.split(',') ?? [],
      estimatedCalories: map['estimatedCalories'],
      estimatedProtein: map['estimatedProtein'],
      createdAt: DateTime.parse(map['createdAt']),
      isCompleted: map['isCompleted'] == 1,
    );
  }

  static List<String> getDaysOfWeek() {
    return [
      'monday',
      'tuesday',
      'wednesday',
      'thursday',
      'friday',
      'saturday',
      'sunday',
    ];
  }

  static List<String> getMealTypes() {
    return ['breakfast', 'lunch', 'dinner', 'snack'];
  }

  static String getDayName(String dayOfWeek) {
    switch (dayOfWeek) {
      case 'monday':
        return 'Pazartesi';
      case 'tuesday':
        return 'Salı';
      case 'wednesday':
        return 'Çarşamba';
      case 'thursday':
        return 'Perşembe';
      case 'friday':
        return 'Cuma';
      case 'saturday':
        return 'Cumartesi';
      case 'sunday':
        return 'Pazar';
      default:
        return dayOfWeek;
    }
  }

  static String getMealTypeName(String mealType) {
    switch (mealType) {
      case 'breakfast':
        return 'Kahvaltı';
      case 'lunch':
        return 'Öğle Yemeği';
      case 'dinner':
        return 'Akşam Yemeği';
      case 'snack':
        return 'Ara Öğün';
      default:
        return mealType;
    }
  }
}
