class DailyIntake {
  final int? id;
  final String userId;
  final String foodName;
  final double calories;
  final double protein;
  final double carbs;
  final double fat;
  final double amount; // in grams
  final DateTime date;

  DailyIntake({
    this.id,
    required this.userId,
    required this.foodName,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.amount,
    required this.date,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'foodName': foodName,
      'calories': calories,
      'protein': protein,
      'carbs': carbs,
      'fat': fat,
      'amount': amount,
      'date': date.toIso8601String(),
    };
  }

  factory DailyIntake.fromMap(Map<String, dynamic> map) {
    return DailyIntake(
      id: map['id'],
      userId: map['userId']?.toString() ?? '',
      foodName: map['foodName'],
      calories: map['calories'],
      protein: map['protein'],
      carbs: map['carbs'],
      fat: map['fat'],
      amount: map['amount'],
      date: DateTime.parse(map['date']),
    );
  }
}
