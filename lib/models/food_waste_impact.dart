class FoodWasteImpact {
  int? id;
  String userId;
  DateTime recordDate;
  double foodWasteKg;
  double estimatedCO2Savings; // in kg CO2
  double estimatedWaterSavings; // in liters
  double estimatedMoneySavings; // in TL
  String foodCategory; // 'vegetables', 'meat', 'dairy', 'grains', etc.
  String? notes;

  FoodWasteImpact({
    this.id,
    required this.userId,
    DateTime? recordDate,
    required this.foodWasteKg,
    required this.estimatedCO2Savings,
    required this.estimatedWaterSavings,
    required this.estimatedMoneySavings,
    required this.foodCategory,
    this.notes,
  }) : recordDate = recordDate ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'recordDate': recordDate.toIso8601String(),
      'foodWasteKg': foodWasteKg,
      'estimatedCO2Savings': estimatedCO2Savings,
      'estimatedWaterSavings': estimatedWaterSavings,
      'estimatedMoneySavings': estimatedMoneySavings,
      'foodCategory': foodCategory,
      'notes': notes,
    };
  }

  factory FoodWasteImpact.fromMap(Map<String, dynamic> map) {
    return FoodWasteImpact(
      id: map['id'],
      userId: map['userId']?.toString() ?? '',
      recordDate: DateTime.parse(map['recordDate']),
      foodWasteKg: map['foodWasteKg'],
      estimatedCO2Savings: map['estimatedCO2Savings'],
      estimatedWaterSavings: map['estimatedWaterSavings'],
      estimatedMoneySavings: map['estimatedMoneySavings'],
      foodCategory: map['foodCategory'],
      notes: map['notes'],
    );
  }
}

// Global impact summary for a user
class GlobalImpactSummary {
  double totalFoodWastePrevented; // kg
  double totalCO2Saved; // kg
  double totalWaterSaved; // liters
  double totalMoneySaved; // TL
  int totalActionsRecorded;

  GlobalImpactSummary({
    this.totalFoodWastePrevented = 0,
    this.totalCO2Saved = 0,
    this.totalWaterSaved = 0,
    this.totalMoneySaved = 0,
    this.totalActionsRecorded = 0,
  });

  String get co2EquivalentText {
    // 1 tree absorbs about 21 kg of CO2 per year
    if (totalCO2Saved == 0) return '0 ağaç';
    final trees = totalCO2Saved / 21;
    return '${trees.toStringAsFixed(1)} ağaç karşılığı';
  }

  String get waterEquivalentText {
    // 1 bathtub is about 300 liters
    if (totalWaterSaved == 0) return '0 banyo';
    final bathtubs = totalWaterSaved / 300;
    return '${bathtubs.toStringAsFixed(1)} banyo dolu su';
  }
}
