import '../models/sustainability_score.dart';
import '../database/db_helper.dart';
import 'food_waste_impact_service.dart';

class SustainabilityService {
  // Calculate monthly sustainability score using the new formula
  Future<SustainabilityScore> calculateMonthlySustainabilityScore(
    String userId,
    DateTime month,
  ) async {
    final startOfMonth = DateTime(month.year, month.month, 1);
    final endOfMonth = DateTime(month.year, month.month + 1, 0, 23, 59, 59);

    // 1. Waste Score (40%)
    double wasteScore = await _calculateWasteScore(userId, startOfMonth, endOfMonth);

    // 2. Nutrition Score (20%)
    double nutritionScore = await _calculateNutritionScore(userId, startOfMonth, endOfMonth);

    // 3. Shopping Score (20%)
    double shoppingScore = await _calculateShoppingScore(userId, startOfMonth, endOfMonth);

    // 4. Pantry Efficiency (20%)
    double pantryEfficiency = await _calculatePantryEfficiency(userId, startOfMonth, endOfMonth);

    // Final Sustainability Score = (Waste * 0.4) + (Nutrition * 0.2) + (Shopping * 0.2) + (Pantry * 0.2)
    double scoreValue = (wasteScore * 0.4) + 
                        (nutritionScore * 0.2) + 
                        (shoppingScore * 0.2) + 
                        (pantryEfficiency * 0.2);

    if (scoreValue > 100) scoreValue = 100;

    // Calculate this month's XP change based on performance (HARDER WEIGHTS)
    // If scores are below 50, it results in negative XP
    double wasteXP = (wasteScore - 50) * 5;      // Max +250, Min -250
    double nutritionXP = (nutritionScore - 50) * 2; // Max +100, Min -100
    double pantryXP = (pantryEfficiency - 50) * 1;  // Max +50, Min -50
    
    // Fetch real impact summary for this month for metrics and XP
    final impactSummary = await FoodWasteImpactService().getMonthlyImpactSummary(
      userId,
      month.month,
      month.year,
    );
    
    // Bonus for food saved
    double savingsBonus = impactSummary.totalFoodWastePrevented * 50; // Reduced from 500
    
    double thisMonthXPChange = wasteXP + nutritionXP + pantryXP + savingsBonus;

    // Get lifetime points
    final history = await DatabaseHelper().getSustainabilityHistory(userId, 24);
    double previousTotalXP = 0;
    if (history.isNotEmpty) {
      final previous = history.where((s) => s.month.isBefore(startOfMonth)).toList();
      if (previous.isNotEmpty) {
        previousTotalXP = previous.first.totalXP;
      }
    }
    
    // Calculate new total and clamp to 0
    double totalXPValue = (previousTotalXP + thisMonthXPChange).clamp(0.0, 10000000.0);

    // Badge Logic based on Total XP
    double wasteRatio = 1.0 - (wasteScore / 100);
    bool noWasteLast7Days = await _checkNoWasteForLastDays(userId, 7);
    
    List<String> badges = _determineDynamicBadges(
      totalXP: totalXPValue,
      wasteRatio: wasteRatio,
      noWasteLast7Days: noWasteLast7Days,
    );

    final sustainabilityScore = SustainabilityScore(
      userId: userId,
      month: startOfMonth,
      score: scoreValue,
      foodWasteReduced: impactSummary.totalFoodWastePrevented,
      waterSaved: impactSummary.totalWaterSaved,
      carbonEmissionsSaved: impactSummary.totalCO2Saved,
      achievedBadges: badges,
      wasteScore: wasteScore,
      nutritionScore: nutritionScore,
      shoppingScore: shoppingScore,
      pantryEfficiency: pantryEfficiency,
      totalXP: totalXPValue,
    );

    await DatabaseHelper().insertSustainabilityScore(sustainabilityScore);

    return sustainabilityScore;
  }

  Future<double> _calculateWasteScore(String userId, DateTime start, DateTime end) async {
    final db = await DatabaseHelper().database;
    
    // Check for both disposed and existing expired items
    final List<Map<String, dynamic>> results = await db.query(
      'foods',
      where: 'userId = ? AND status IN ("consumed", "wasted") AND dateAdded BETWEEN ? AND ?',
      whereArgs: [userId, start.toIso8601String(), end.toIso8601String()],
    );

    // Also check current pantry for expired items (penalty)
    final List<Map<String, dynamic>> pantryExpired = await db.query(
      'foods',
      where: 'userId = ? AND status = "pantry" AND expiryDate < ?',
      whereArgs: [userId, DateTime.now().toIso8601String()],
    );

    if (results.isEmpty && pantryExpired.isEmpty) return 40.0; // Harder baseline (was 100)

    int wasted = results.where((item) => item['status'] == 'wasted').length;
    int expiredInPantry = pantryExpired.length;
    
    double totalConsidered = results.length.toDouble() + (expiredInPantry * 0.5); 
    double totalWaste = wasted.toDouble() + expiredInPantry;
    
    if (totalConsidered == 0) return 40.0;
    
    double wasteRatio = totalWaste / totalConsidered;
    double score = (1.0 - wasteRatio) * 100;
    
    return score.clamp(0.0, 100.0);
  }

  Future<double> _calculateNutritionScore(String userId, DateTime start, DateTime end) async {
    final db = await DatabaseHelper().database;
    final List<Map<String, dynamic>> results = await db.query(
      'daily_intake',
      where: 'userId = ? AND date BETWEEN ? AND ?',
      whereArgs: [userId, start.toIso8601String(), end.toIso8601String()],
    );

    if (results.isEmpty) return 30.0; // Harder baseline (was 50)

    int total = results.length;
    int vegCount = 0;
    int processedCount = 0;
    bool hasProtein = false;
    bool hasCarbs = false;

    for (var item in results) {
      String name = (item['foodName'] ?? '').toString().toLowerCase();
      if (['salata', 'sebze', 'meyve', 'elma', 'domates', 'marul', 'ispanak', 'brokoli'].any((s) => name.contains(s))) {
        vegCount++;
      }
      if (['cips', 'kola', 'hazır', 'hamburger', 'pizza', 'sosis', 'salam', 'şeker', 'tatlı'].any((s) => name.contains(s))) {
        processedCount++;
      }
      if (['et', 'tavuk', 'yumurta', 'peynir', 'balık', 'mercimek', 'baklagil'].any((s) => name.contains(s))) {
        hasProtein = true;
      }
      if (['ekmek', 'makarna', 'pilav', 'patates', 'yulaf'].any((s) => name.contains(s))) {
        hasCarbs = true;
      }
    }

    // Vegetable points (Max 30) - Needs at least 50% veg for full points
    double vegRatio = (vegCount / total);
    double vegPoints = (vegRatio / 0.5) * 30;
    if (vegPoints > 30) vegPoints = 30;

    // Processed points (Max 30) - Penalize more
    double processedRatio = (processedCount / total);
    double processedPoints = (1.0 - (processedRatio / 0.2)) * 30; // 20% processed = 0 points
    if (processedPoints < 0) processedPoints = 0;

    // Balance points (Max 40)
    double balancePoints = (hasProtein && hasCarbs) ? 40 : 15;

    return (vegPoints + processedPoints + balancePoints).clamp(0.0, 100.0);
  }

  Future<double> _calculateShoppingScore(String userId, DateTime start, DateTime end) async {
    final db = await DatabaseHelper().database;
    final List<Map<String, dynamic>> lists = await db.query(
      'shopping_lists',
      where: 'userId = ? AND generatedDate BETWEEN ? AND ?',
      whereArgs: [userId, start.toIso8601String(), end.toIso8601String()],
    );

    if (lists.isEmpty) return 40.0; // Harder baseline (was 80)

    int plannedCount = 0;
    int totalCount = 0;

    for (var list in lists) {
      final List<Map<String, dynamic>> items = await db.query(
        'shopping_list_items',
        where: 'shoppingListId = ?',
        whereArgs: [list['id']],
      );
      totalCount += items.length;
      plannedCount += items.where((i) => i['reason'] != 'manuel' && i['reason'] != null).length;
    }

    if (totalCount == 0) return 40.0;
    // Ratio of planned vs total. Higher is better.
    double score = (plannedCount / totalCount) * 100;
    return score.clamp(0.0, 100.0);
  }

  Future<double> _calculatePantryEfficiency(String userId, DateTime start, DateTime end) async {
    final db = await DatabaseHelper().database;
    final List<Map<String, dynamic>> results = await db.query(
      'foods',
      where: 'userId = ? AND dateAdded BETWEEN ? AND ?',
      whereArgs: [userId, start.toIso8601String(), end.toIso8601String()],
    );

    if (results.isEmpty) return 30.0; // Harder baseline (was 100)

    int consumed = results.where((item) => item['status'] == 'consumed').length;
    int total = results.length;
    
    if (total == 0) return 30.0;
    
    // Efficiency is consumed / total added.
    double efficiency = (consumed / total) * 100;
    return efficiency.clamp(0.0, 100.0);
  }

  Future<bool> _checkNoWasteForLastDays(String userId, int days) async {
    final db = await DatabaseHelper().database;
    final now = DateTime.now();
    final startDate = now.subtract(Duration(days: days));

    final List<Map<String, dynamic>> results = await db.query(
      'foods',
      where: 'userId = ? AND status = "wasted" AND dateAdded >= ?',
      whereArgs: [userId, startDate.toIso8601String()],
    );

    return results.isEmpty;
  }

  // Calculate sustainability score (LEGACY - kept for internal consistency if needed)
  double calculateScore({
    required double foodWasteReduced,
    required double waterSaved,
    required double carbonSaved,
  }) {
    double wasteScore = (foodWasteReduced / 20) * 25;
    if (wasteScore > 25) wasteScore = 25;

    double waterScore = (waterSaved / 5000) * 25;
    if (waterScore > 25) waterScore = 25;

    double carbonScore = (carbonSaved / 50) * 25;
    if (carbonScore > 25) carbonScore = 25;
    
    double baseScore = 20.0; 

    double totalScore = wasteScore + waterScore + carbonScore + baseScore;
    if (totalScore > 100) totalScore = 100;

    return totalScore;
  }

  // Define 10 badge levels with rewards
  static final List<Map<String, dynamic>> badgeLevels = [
    {
      'id': 'badge_1',
      'score': 1000,
      'name': 'Yeni Başlayan',
      'icon': '🌱',
      'reward': {
        'id': 'reward_dietitian_3',
        'title': 'Diyetisyen Danışmanlığı (3 seans)',
        'description': 'Uzman diyetisyenimizle ilk 3 seansınız bizden!',
        'icon': '🩺',
        'color': 'teal',
        'redemptionMessage': 'Size en yakın HealthyLife Diyet Merkezine başvurunuz.',
      }
    },
    {
      'id': 'badge_2',
      'score': 3000,
      'name': 'Gözlemci',
      'icon': '🔎',
      'reward': {
        'id': 'reward_meal_package_3',
        'title': 'Hazır Sağlıklı Yemek Paketi (3 günlük fit menü)',
        'description': 'Kapınıza gelen 3 günlük sağlıklı fit menü paketi.',
        'icon': '🥗',
        'color': 'green',
        'redemptionMessage': 'FitEat mutfakları veya mobil uygulama üzerinden talep edebilirsiniz.',
      }
    },
    {
      'id': 'badge_3',
      'score': 10000,
      'name': 'Katılımcı',
      'icon': '🤝',
      'reward': {
        'id': 'reward_market_500',
        'title': 'Market Hediye Çeki (500 TL)',
        'description': 'Anlaşmalı marketlerde geçerli 500 TL alışveriş çeki.',
        'icon': '🛒',
        'color': 'orange',
        'redemptionMessage': 'Migros, CarrefourSA veya BIM şubelerinde kasada kullanabilirsiniz.',
      }
    },
    {
      'id': 'badge_4',
      'score': 20000,
      'name': 'Farkında',
      'icon': '💡',
      'reward': {
        'id': 'reward_gym_1_month',
        'title': 'Spor Salonu / Fitness Günü (1 aylık)',
        'description': 'Seçeceğiniz spor salonunda 1 aylık sınırsız üyelik.',
        'icon': '🏋️',
        'color': 'blue',
        'redemptionMessage': 'MACFit veya Mars Athletic şubelerinde resepsiyona başvurunuz.',
      }
    },
    {
      'id': 'badge_5',
      'score': 50000,
      'name': 'Bilinçli',
      'icon': '🧘',
      'reward': {
        'id': 'reward_health_package',
        'title': 'Sağlıklı Yaşam Paketi',
        'description': 'Vitaminler, protein barlar ve doğal ürünlerden oluşan dev paket!',
        'icon': '📦',
        'color': 'purple',
        'redemptionMessage': 'Watsons veya Gratis mağazalarından teslim alabilirsiniz.',
      }
    },
    {
      'id': 'badge_6',
      'score': 100000,
      'name': 'Çevre Dostu',
      'icon': '🌿',
      'reward': {
        'id': 'reward_scooter_2_months',
        'title': 'Elektrikli Scooter / Bisiklet Kullanımı (2 aylık)',
        'description': '2 ay boyunca ücretsiz scooter veya bisiklet aboneliği.',
        'icon': '🚲',
        'color': 'indigo',
        'redemptionMessage': 'BinBin veya Martı uygulaması üzerinden kodu aktive edebilirsiniz.',
      }
    },
    {
      'id': 'badge_7',
      'score': 200000,
      'name': 'Doğa Koruyucu',
      'icon': '🛡️',
      'reward': {
        'id': 'reward_clothing_5000',
        'title': 'Giyim Alışveriş Çeki (5000 TL)',
        'description': 'Sürdürülebilir moda markalarında geçerli 5000 TL hediye çeki.',
        'icon': '👕',
        'color': 'red',
        'redemptionMessage': 'H&M Conscious veya Zara Join Life koleksiyonlarında geçerlidir.',
      }
    },
    {
      'id': 'badge_8',
      'score': 450000,
      'name': 'Sürdürülebilirlik Uzmanı',
      'icon': '🎓',
      'reward': {
        'id': 'reward_dietitian_2_months',
        'title': 'Diyetisyen Danışmanlığı (2 aylık)',
        'description': '2 ay boyunca haftalık görüşmeli tam diyetisyen desteği.',
        'icon': '👩‍⚕️',
        'color': 'teal',
        'redemptionMessage': 'Online diyetisyen portalı üzerinden randevu alabilirsiniz.',
      }
    },
    {
      'id': 'badge_9',
      'score': 700000,
      'name': 'Yeşil Kahraman',
      'icon': '🦸',
      'reward': {
        'id': 'reward_gym_set',
        'title': 'Direnç bandı ve Dumbbell seti',
        'description': 'Evde spor yapmanız için gereken profesyonel ekipman seti.',
        'icon': '💪',
        'color': 'grey',
        'redemptionMessage': 'Decathlon mağazalarından veya web sitesinden temin edebilirsiniz.',
      }
    },
    {
      'id': 'badge_10',
      'score': 1000000,
      'name': 'Doğa Elçisi',
      'icon': '🌍',
      'reward': {
        'id': 'reward_treadmill',
        'title': 'Koşu Bandı',
        'description': 'En büyük ödül! Evinize profesyonel bir koşu bandı.',
        'icon': '🏃',
        'color': 'green',
        'redemptionMessage': 'Kurulum ve teslimat için müşteri temsilcimiz size ulaşacaktır.',
      }
    },
  ];

  // Determine badges based on dynamic rules and new levels
  List<String> _determineDynamicBadges({
    required double totalXP,
    required double wasteRatio,
    required bool noWasteLast7Days,
  }) {
    List<String> badges = [];
    
    // Add all unlocked level badges based on totalXP
    for (var level in badgeLevels) {
      if (totalXP >= level['score']) {
        badges.add('${level['icon']} ${level['name']}');
      }
    }
    
    // Additional behavior-based achievements
    if (wasteRatio < 0.05 && !badges.any((b) => b.contains('Atıksız Yaşam'))) {
      badges.add('🍃 Atıksız Yaşam Eliti');
    }
    
    if (noWasteLast7Days && !badges.any((b) => b.contains('İsraf Önleyici'))) {
      badges.add('♻️ İsraf Savaşçısı');
    }
    
    return badges;
  }


  // Get sustainability history for trend analysis
  Future<List<SustainabilityScore>> getMonthlyHistory(
    String userId,
    int monthsBack,
  ) async {
    final history = await DatabaseHelper().getSustainabilityHistory(userId, monthsBack);
    
    if (history.isEmpty) {
      // If no history found, maybe user just started.
      // We return empty or could potentially backfill based on food_waste_impacts.
      return [];
    }
    
    return history.reversed.toList();
  }

  // Get current month sustainability score
  Future<SustainabilityScore> getCurrentMonthScore(String userId) async {
    final now = DateTime.now();
    return calculateMonthlySustainabilityScore(userId, now);
  }

  // Get progress toward next badge based on XP
  String getProgressToNextBadge(SustainabilityScore currentScore) {
    Map<String, dynamic>? nextLevel;
    
    for (var level in badgeLevels) {
      if (currentScore.totalXP < level['score']) {
        nextLevel = level;
        break;
      }
    }
    
    if (nextLevel == null) {
      return 'Tebrikler! Milyonluk barajı aşarak Doğa Elçisi ünvanına ulaştınız! 🌍';
    }
    
    double needed = nextLevel['score'] - currentScore.totalXP;
    String formattedNeeded = needed.toInt().toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]}.');
    
    return 'Bir sonraki ünvan olan "${nextLevel['name']}" için $formattedNeeded XP puanı daha toplamanız gerekiyor! 🚀';
  }
}
