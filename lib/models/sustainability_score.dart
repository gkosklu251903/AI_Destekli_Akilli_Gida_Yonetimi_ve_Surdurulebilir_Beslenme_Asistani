class SustainabilityScore {
  int? id;
  String userId;
  DateTime month; // First day of the month
  double score; // 0-100
  double foodWasteReduced; // in kg
  double waterSaved; // in liters
  double carbonEmissionsSaved; // in kg CO2
  List<String> achievedBadges; // List of earned badges
  
  // Sub-scores
  double wasteScore;
  double nutritionScore;
  double shoppingScore;
  double pantryEfficiency;
  double totalXP; // Cumulative lifetime points

  SustainabilityScore({
    this.id,
    required this.userId,
    required this.month,
    required this.score,
    required this.foodWasteReduced,
    required this.waterSaved,
    required this.carbonEmissionsSaved,
    this.achievedBadges = const [],
    this.wasteScore = 0.0,
    this.nutritionScore = 0.0,
    this.shoppingScore = 0.0,
    this.pantryEfficiency = 0.0,
    this.totalXP = 0.0,
  });

  // Get badges that were calculated and stored
  List<String> get availableBadges => achievedBadges;

  String get monthName {
    final months = [
      'Ocak',
      'Şubat',
      'Mart',
      'Nisan',
      'Mayıs',
      'Haziran',
      'Temmuz',
      'Ağustos',
      'Eylül',
      'Ekim',
      'Kasım',
      'Aralık',
    ];
    return '${months[month.month - 1]} ${month.year}';
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'month': month.toIso8601String(),
      'score': score,
      'foodWasteReduced': foodWasteReduced,
      'waterSaved': waterSaved,
      'carbonEmissionsSaved': carbonEmissionsSaved,
      'achievedBadges': achievedBadges.join('|'),
      'wasteScore': wasteScore,
      'nutritionScore': nutritionScore,
      'shoppingScore': shoppingScore,
      'pantryEfficiency': pantryEfficiency,
      'totalXP': totalXP,
    };
  }

  factory SustainabilityScore.fromMap(Map<String, dynamic> map) {
    return SustainabilityScore(
      id: map['id'],
      userId: map['userId']?.toString() ?? '',
      month: DateTime.parse(map['month']),
      score: (map['score'] ?? 0.0).toDouble(),
      foodWasteReduced: (map['foodWasteReduced'] ?? 0.0).toDouble(),
      waterSaved: (map['waterSaved'] ?? 0.0).toDouble(),
      carbonEmissionsSaved: (map['carbonEmissionsSaved'] ?? 0.0).toDouble(),
      achievedBadges: map['achievedBadges'] != null && (map['achievedBadges'] as String).isNotEmpty
          ? (map['achievedBadges'] as String).split('|')
          : [],
      wasteScore: (map['wasteScore'] ?? 0.0).toDouble(),
      nutritionScore: (map['nutritionScore'] ?? 0.0).toDouble(),
      shoppingScore: (map['shoppingScore'] ?? 0.0).toDouble(),
      pantryEfficiency: (map['pantryEfficiency'] ?? 0.0).toDouble(),
      totalXP: (map['totalXP'] ?? 0.0).toDouble(),
    );
  }
}
