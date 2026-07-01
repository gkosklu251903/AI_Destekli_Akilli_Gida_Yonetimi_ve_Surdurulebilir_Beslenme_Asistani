class HealthRiskAnalysis {
  int? id;
  String userId;
  DateTime analysisDate;
  double averageDailyCalories;
  double averageDailyFat; // in grams
  double averageDailyProtein; // in grams
  double averageDailyCarbs; // in grams
  double averageDailyFiber; // in grams
  double averageDailyVegetables; // in grams
  String riskLevel; // 'low', 'moderate', 'high'
  List<String> recommendations; // List of health recommendations
  List<String> consumedFoods;
  int daysAnalyzed;

  HealthRiskAnalysis({
    this.id,
    required this.userId,
    DateTime? analysisDate,
    required this.averageDailyCalories,
    required this.averageDailyFat,
    required this.averageDailyProtein,
    this.averageDailyCarbs = 0,
    this.averageDailyFiber = 0,
    required this.averageDailyVegetables,
    this.consumedFoods = const [],
    required this.riskLevel,
    required this.recommendations,
    required this.daysAnalyzed,
  }) : analysisDate = analysisDate ?? DateTime.now();

  // Get health risk status details
  String get riskDescription {
    switch (riskLevel) {
      case 'low':
        return 'Sağlık riskiniz düşük. Sağlıklı beslenme alışkanlıklarınızı sürdürün.';
      case 'moderate':
        return 'Sağlık riskiniz orta düzeyde. Beslenme alışkanlıklarınızı iyileştirmek önerilir.';
      case 'high':
        return 'Sağlık riskiniz yüksek. Acil olarak beslenme alışkanlıklarınızı düzeltmeniz önerilir.';
      default:
        return '';
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'analysisDate': analysisDate.toIso8601String(),
      'averageDailyCalories': averageDailyCalories,
      'averageDailyFat': averageDailyFat,
      'averageDailyProtein': averageDailyProtein,
      'averageDailyVegetables': averageDailyVegetables,
      'riskLevel': riskLevel,
      'recommendations': recommendations.join('|'),
      'daysAnalyzed': daysAnalyzed,
    };
  }

  factory HealthRiskAnalysis.fromMap(Map<String, dynamic> map) {
    return HealthRiskAnalysis(
      id: map['id'],
      userId: map['userId']?.toString() ?? '',
      analysisDate: DateTime.parse(map['analysisDate']),
      averageDailyCalories: map['averageDailyCalories'],
      averageDailyFat: map['averageDailyFat'],
      averageDailyProtein: map['averageDailyProtein'],
      averageDailyCarbs: map['averageDailyCarbs'] ?? 0,
      averageDailyFiber: map['averageDailyFiber'] ?? 0,
      averageDailyVegetables: map['averageDailyVegetables'],
      consumedFoods: const [],
      riskLevel: map['riskLevel'],
      recommendations: (map['recommendations'] as String).split('|'),
      daysAnalyzed: map['daysAnalyzed'],
    );
  }
}
