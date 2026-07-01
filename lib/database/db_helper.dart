import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/food.dart';
import '../models/chat_message.dart';
import '../models/meal_plan.dart';
import '../models/nutrition.dart';
import '../models/health_risk_analysis.dart';
import '../models/sustainability_score.dart';
import '../models/shopping_list.dart';
import '../models/food_waste_impact.dart';
import '../models/daily_intake.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  static Database? _database;
  static final List<Food> _memoryFoods = [];
  static final List<ChatMessage> _memoryChatMessages = [];
  static final List<MealPlan> _memoryMealPlans = [];
  static final List<Nutrition> _memoryNutrition = [];
  static final List<HealthRiskAnalysis> _memoryHealthAnalysis = [];
  static final List<SustainabilityScore> _memorySustainabilityScores = [];
  static final List<ShoppingList> _memoryShoppingLists = [];
  static final List<ShoppingListItem> _memoryShoppingListItems = [];
  static final List<FoodWasteImpact> _memoryFoodWasteImpacts = [];
  static final List<DailyIntake> _memoryDailyIntake = [];
  static const int _dbVersion = 14;

  factory DatabaseHelper() => _instance;

  DatabaseHelper._internal();

  Future<Database> get database async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      if (_database != null) return _database!;
      _database = await _initDatabase();
      return _database!;
    } else {
      throw UnsupportedError('Database is only available on Android/iOS.');
    }
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'food_tracker.db');
    return await openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onOpen: _onOpen,
    );
  }

  Future<void> _onOpen(Database db) async {
    await _ensureMealPlansTableSchema(db);
    await _ensureUsersTableSchema(db);
    await _ensureShoppingTableSchema(db);
    await _ensureFoodsTableSchema(db);
    await _ensureSustainabilityTableSchema(db);
    await _ensureUserRewardsTableSchema(db);
    
    // Reset Sustainability Data as requested by user
    await db.execute('DELETE FROM sustainability_scores');
    _memorySustainabilityScores.clear();
  }

  Future<void> _ensureUsersTableSchema(Database db) async {
    final tableInfo = await db.rawQuery('PRAGMA table_info(users)');
    if (tableInfo.isEmpty) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS users(
          uid TEXT PRIMARY KEY,
          email TEXT,
          height REAL,
          weight REAL,
          birthDate TEXT,
          gender TEXT,
          activityLevel TEXT,
          goal TEXT,
          dietaryType TEXT,
          allergies TEXT,
          dailyCalorieGoal REAL,
          dailyProteinGoal REAL,
          dailyWaterGoal REAL,
          aiBmiStatus TEXT,
          healthAnalysis TEXT
        )
      ''');
    } else {
      final existingColumns = tableInfo
          .map((row) => row['name']?.toString().toLowerCase())
          .whereType<String>()
          .toSet();

      if (!existingColumns.contains('dailycaloriegoal')) {
        await db.execute('ALTER TABLE users ADD COLUMN dailyCalorieGoal REAL');
      }
      if (!existingColumns.contains('dailyproteingoal')) {
        await db.execute('ALTER TABLE users ADD COLUMN dailyProteinGoal REAL');
      }
      if (!existingColumns.contains('dailywatergoal')) {
        await db.execute('ALTER TABLE users ADD COLUMN dailyWaterGoal REAL');
      }
      if (!existingColumns.contains('aibmistatus')) {
        await db.execute('ALTER TABLE users ADD COLUMN aiBmiStatus TEXT');
      }
      if (!existingColumns.contains('healthanalysis')) {
        await db.execute('ALTER TABLE users ADD COLUMN healthAnalysis TEXT');
      }
    }
  }

  Future<void> _ensureMealPlansTableSchema(Database db) async {
    final tableInfo = await db.rawQuery('PRAGMA table_info(meal_plans)');
    if (tableInfo.isEmpty) {
      await db.execute('''CREATE TABLE IF NOT EXISTS meal_plans(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          userId TEXT,
          dayOfWeek TEXT,
          mealType TEXT,
          mealName TEXT,
          recipe TEXT,
          ingredients TEXT,
          missingIngredients TEXT,
          estimatedCalories REAL,
          estimatedProtein REAL,
          createdAt TEXT,
          isCompleted INTEGER DEFAULT 0
        )''');
    } else {
      final existingColumnNames = tableInfo
          .map((row) => row['name']?.toString().toLowerCase())
          .whereType<String>()
          .toSet();

      if (!existingColumnNames.contains('missingingredients')) {
        await db.execute(
        'ALTER TABLE meal_plans ADD COLUMN missingIngredients TEXT',
        );
      }
    }
  }

  Future<void> _ensureShoppingTableSchema(Database db) async {
    // shopping_lists check
    final listInfo = await db.rawQuery('PRAGMA table_info(shopping_lists)');
    if (listInfo.isNotEmpty) {
      final columns = listInfo.map((row) => row['name']?.toString().toLowerCase()).toSet();
      if (!columns.contains('budgetgoal')) {
        await db.execute('ALTER TABLE shopping_lists ADD COLUMN budgetGoal REAL DEFAULT 1000.0');
      }
    }

    // shopping_list_items check
    final itemInfo = await db.rawQuery('PRAGMA table_info(shopping_list_items)');
    if (itemInfo.isNotEmpty) {
      final columns = itemInfo.map((row) => row['name']?.toString().toLowerCase()).toSet();
      if (!columns.contains('price')) {
        await db.execute('ALTER TABLE shopping_list_items ADD COLUMN price REAL DEFAULT 0.0');
      }
    }
  }

  Future<void> _ensureFoodsTableSchema(Database db) async {
    final tableInfo = await db.rawQuery('PRAGMA table_info(foods)');
    if (tableInfo.isNotEmpty) {
      final existingColumns = tableInfo
          .map((row) => row['name']?.toString().toLowerCase())
          .whereType<String>()
          .toSet();

      final missingColumns = {
        'unit': 'TEXT DEFAULT "adet"',
        'price': 'REAL DEFAULT 0.0',
        'waste_reason': 'TEXT',
        'calories': 'REAL DEFAULT 0.0',
        'protein': 'REAL DEFAULT 0.0',
        'carbs': 'REAL DEFAULT 0.0',
        'fat': 'REAL DEFAULT 0.0',
        'fiber': 'REAL DEFAULT 0.0',
      };

      for (var entry in missingColumns.entries) {
        if (!existingColumns.contains(entry.key.toLowerCase())) {
          try {
            await db.execute('ALTER TABLE foods ADD COLUMN ${entry.key} ${entry.value}');
          } catch (e) {
            debugPrint('Error adding column ${entry.key}: $e');
          }
        }
      }
    }
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 11) {
      // Sürüm 11'den küçükse tabloları sıfırla veya kullanıcı tablosunu garantile
      await _ensureUsersTableSchema(db);
      if (oldVersion < 12) {
        await db.execute('ALTER TABLE foods ADD COLUMN calories REAL DEFAULT 0.0');
        await db.execute('ALTER TABLE foods ADD COLUMN protein REAL DEFAULT 0.0');
        await db.execute('ALTER TABLE foods ADD COLUMN carbs REAL DEFAULT 0.0');
        await db.execute('ALTER TABLE foods ADD COLUMN fat REAL DEFAULT 0.0');
        await db.execute('ALTER TABLE foods ADD COLUMN fiber REAL DEFAULT 0.0');
      }
      if (oldVersion < 14) {
        await _ensureUsersTableSchema(db);
      }
    }
  }

  Future<void> _ensureSustainabilityTableSchema(Database db) async {
    final info = await db.rawQuery('PRAGMA table_info(sustainability_scores)');
    if (info.isEmpty) {
      await db.execute('''CREATE TABLE sustainability_scores(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          userId TEXT,
          month TEXT,
          score REAL,
          foodWasteReduced REAL,
          waterSaved REAL,
          carbonEmissionsSaved REAL,
          achievedBadges TEXT,
          wasteScore REAL DEFAULT 0,
          nutritionScore REAL DEFAULT 0,
          shoppingScore REAL DEFAULT 0,
          pantryEfficiency REAL DEFAULT 0,
          totalXP REAL DEFAULT 0
        )''');
    } else {
      final columns = info.map((row) => row['name']?.toString().toLowerCase()).toSet();
      if (!columns.contains('wastescore')) {
        await db.execute('ALTER TABLE sustainability_scores ADD COLUMN wasteScore REAL DEFAULT 0');
      }
      if (!columns.contains('nutritionscore')) {
        await db.execute('ALTER TABLE sustainability_scores ADD COLUMN nutritionScore REAL DEFAULT 0');
      }
      if (!columns.contains('shoppingscore')) {
        await db.execute('ALTER TABLE sustainability_scores ADD COLUMN shoppingScore REAL DEFAULT 0');
      }
      if (!columns.contains('pantryefficiency')) {
        await db.execute('ALTER TABLE sustainability_scores ADD COLUMN pantryEfficiency REAL DEFAULT 0');
      }
      if (!columns.contains('totalxp')) {
        await db.execute('ALTER TABLE sustainability_scores ADD COLUMN totalXP REAL DEFAULT 0');
      }
    }
  }

  Future<void> _ensureUserRewardsTableSchema(Database db) async {
    final info = await db.rawQuery('PRAGMA table_info(user_rewards)');
    if (info.isEmpty) {
      await db.execute('''CREATE TABLE user_rewards(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          userId TEXT,
          rewardId TEXT,
          claimDate TEXT,
          pinCode TEXT,
          UNIQUE(userId, rewardId)
        )''');
    } else {
      final columns = info.map((row) => row['name']?.toString().toLowerCase()).toSet();
      if (!columns.contains('pincode')) {
        await db.execute('ALTER TABLE user_rewards ADD COLUMN pinCode TEXT');
      }
    }
  }

  // Reward claim methods
  Future<int> claimReward(String userId, String rewardId, {String? pinCode}) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      return await db.insert('user_rewards', {
        'userId': userId,
        'rewardId': rewardId,
        'claimDate': DateTime.now().toIso8601String(),
        'pinCode': pinCode,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    return 0;
  }

  Future<String?> getRewardPin(String userId, String rewardId) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      final List<Map<String, dynamic>> maps = await db.query(
        'user_rewards',
        where: 'userId = ? AND rewardId = ?',
        whereArgs: [userId, rewardId],
      );
      if (maps.isNotEmpty) {
        return maps.first['pinCode'] as String?;
      }
    }
    return null;
  }

  Future<List<String>> getClaimedRewards(String userId) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      final List<Map<String, dynamic>> maps = await db.query(
        'user_rewards',
        where: 'userId = ?',
        whereArgs: [userId],
      );
      return maps.map((row) => row['rewardId'] as String).toList();
    }
    return [];
  }

  Future<int> deleteClaimedReward(String userId, String rewardId) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      return await db.delete(
        'user_rewards',
        where: 'userId = ? AND rewardId = ?',
        whereArgs: [userId, rewardId],
      );
    }
    return 0;
  }

  Future<void> _dropAllTables(Database db) async {
    await db.execute('DROP TABLE IF EXISTS shopping_list_items');
    await db.execute('DROP TABLE IF EXISTS shopping_lists');
    await db.execute('DROP TABLE IF EXISTS daily_intake');
    await db.execute('DROP TABLE IF EXISTS food_waste_impacts');
    await db.execute('DROP TABLE IF EXISTS sustainability_scores');
    await db.execute('DROP TABLE IF EXISTS health_risk_analysis');
    await db.execute('DROP TABLE IF EXISTS meal_plans');
    await db.execute('DROP TABLE IF EXISTS chat_messages');
    await db.execute('DROP TABLE IF EXISTS foods');
    await db.execute('DROP TABLE IF EXISTS nutrition_data');
    await db.execute('DROP TABLE IF EXISTS users');
  }

  Future<void> _onCreate(Database db, int version) async {
    await _createAllTables(db);
  }

  Future<void> _createAllTables(Database db) async {
    await db.execute('''
      CREATE TABLE foods(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        userId TEXT NOT NULL,
        name TEXT,
        quantity INTEGER,
        expiryDate TEXT,
        category TEXT,
        barcode TEXT,
        imagePath TEXT,
        source TEXT DEFAULT 'manuel',
        dateAdded TEXT,
        notificationSent INTEGER DEFAULT 0,
        status TEXT DEFAULT 'pantry',
        price REAL DEFAULT 0.0,
        waste_reason TEXT,
        calories REAL DEFAULT 0.0,
        protein REAL DEFAULT 0.0,
        carbs REAL DEFAULT 0.0,
        fat REAL DEFAULT 0.0,
        fiber REAL DEFAULT 0.0
      )
    ''');

    await db.execute('''
      CREATE TABLE chat_messages(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        userId TEXT,
        message TEXT,
        response TEXT,
        isFromUser INTEGER DEFAULT 1,
        timestamp TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE meal_plans(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        userId TEXT,
        dayOfWeek TEXT,
        mealType TEXT,
        mealName TEXT,
        recipe TEXT,
        ingredients TEXT,
        missingIngredients TEXT,
        estimatedCalories REAL,
        estimatedProtein REAL,
        createdAt TEXT,
        isCompleted INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE nutrition_data(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        foodName TEXT UNIQUE,
        calories REAL,
        protein REAL,
        carbs REAL,
        fat REAL,
        fiber REAL,
        sugar REAL
      )
    ''');

    await db.execute('''
      CREATE TABLE health_risk_analysis(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        userId TEXT,
        analysisDate TEXT,
        averageDailyCalories REAL,
        averageDailyFat REAL,
        averageDailyProtein REAL,
        averageDailyVegetables REAL,
        riskLevel TEXT,
        recommendations TEXT,
        daysAnalyzed INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE sustainability_scores(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        userId TEXT,
        month TEXT,
        score REAL,
        foodWasteReduced REAL,
        waterSaved REAL,
        carbonEmissionsSaved REAL,
        achievedBadges TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE shopping_lists(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        userId TEXT,
        generatedDate TEXT,
        forWeekStarting TEXT,
        estimatedBudget REAL,
        isActive INTEGER DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE shopping_list_items(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shoppingListId INTEGER,
        itemName TEXT,
        quantity REAL,
        unit TEXT,
        category TEXT,
        isChecked INTEGER DEFAULT 0,
        reason TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE food_waste_impacts(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        userId TEXT,
        recordDate TEXT,
        foodWasteKg REAL,
        estimatedCO2Savings REAL,
        estimatedWaterSavings REAL,
        estimatedMoneySavings REAL,
        foodCategory TEXT,
        notes TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE daily_intake(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        userId TEXT,
        foodName TEXT,
        calories REAL,
        protein REAL,
        carbs REAL,
        fat REAL,
        amount REAL,
        date TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE users(
        uid TEXT PRIMARY KEY,
        email TEXT,
        height REAL,
        weight REAL,
        birthDate TEXT,
        gender TEXT,
        activityLevel TEXT,
        goal TEXT,
        dietaryType TEXT,
        allergies TEXT,
        dailyCalorieGoal REAL,
        dailyProteinGoal REAL,
        dailyWaterGoal REAL,
        aiBmiStatus TEXT,
        healthAnalysis TEXT
      )
    ''');
  }

  Future<int> insertFood(Food food) async {
    if (food.userId.isEmpty) {
      throw ArgumentError('Food must be associated with a valid Firebase user id.');
    }

    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      return await db.insert('foods', food.toMap());
    } else {
      food.id = _memoryFoods.length + 1;
      _memoryFoods.add(food);
      return 1;
    }
  }

  Future<List<Food>> getFoodsForUser(String userId, {String? status}) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      String whereClause = 'userId = ?';
      List<dynamic> whereArgs = [userId];

      if (status != null) {
        whereClause += ' AND status = ?';
        whereArgs.add(status);
      }

      List<Map<String, dynamic>> maps = await db.query(
        'foods',
        where: whereClause,
        whereArgs: whereArgs,
      );
      return List.generate(maps.length, (i) {
        return Food.fromMap(maps[i]);
      });
    } else {
      return _memoryFoods.where((food) => food.userId == userId).toList();
    }
  }

  Future<int> updateFood(Food food) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      return await db.update(
        'foods',
        food.toMap(),
        where: 'id = ?',
        whereArgs: [food.id],
      );
    } else {
      int index = _memoryFoods.indexWhere((f) => f.id == food.id);
      if (index != -1) {
        _memoryFoods[index] = food;
        return 1;
      }
      return 0;
    }
  }

  Future<int> deleteFood(int foodId) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      return await db.delete('foods', where: 'id = ?', whereArgs: [foodId]);
    } else {
      _memoryFoods.removeWhere((food) => food.id == foodId);
      return 1;
    }
  }

  Future<int> insertChatMessage(ChatMessage message) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      return await db.insert('chat_messages', message.toMap());
    } else {
      message.id = _memoryChatMessages.length + 1;
      _memoryChatMessages.add(message);
      return 1;
    }
  }

  Future<List<ChatMessage>> getChatMessagesForUser(
    String userId, {
    int limit = 50,
  }) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      List<Map<String, dynamic>> maps = await db.query(
        'chat_messages',
        where: 'userId = ?',
        whereArgs: [userId],
        orderBy: 'timestamp DESC',
        limit: limit,
      );
      return List.generate(maps.length, (i) => ChatMessage.fromMap(maps[i]));
    } else {
      return _memoryChatMessages.where((msg) => msg.userId == userId).toList()
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    }
  }

  Future<int> deleteChatMessagesForUser(String userId) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      return await db.delete(
        'chat_messages',
        where: 'userId = ?',
        whereArgs: [userId],
      );
    } else {
      _memoryChatMessages.removeWhere((msg) => msg.userId == userId);
      return 1;
    }
  }

  Future<int> insertMealPlan(MealPlan plan) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      return await db.insert('meal_plans', plan.toMap());
    } else {
      plan.id = _memoryMealPlans.length + 1;
      _memoryMealPlans.add(plan);
      return 1;
    }
  }

  Future<List<MealPlan>> getMealPlansForUser(String userId) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      List<Map<String, dynamic>> maps = await db.query(
        'meal_plans',
        where: 'userId = ?',
        whereArgs: [userId],
        orderBy: 'createdAt DESC',
      );
      return List.generate(maps.length, (i) => MealPlan.fromMap(maps[i]));
    } else {
      return _memoryMealPlans.where((plan) => plan.userId == userId).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
  }

  Future<int> updateMealPlanCompletion(int mealPlanId, bool completed) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      return await db.update(
        'meal_plans',
        {'isCompleted': completed ? 1 : 0},
        where: 'id = ?',
        whereArgs: [mealPlanId],
      );
    } else {
      int index = _memoryMealPlans.indexWhere((plan) => plan.id == mealPlanId);
      if (index != -1) {
        _memoryMealPlans[index] = MealPlan(
          id: _memoryMealPlans[index].id,
          userId: _memoryMealPlans[index].userId,
          dayOfWeek: _memoryMealPlans[index].dayOfWeek,
          mealType: _memoryMealPlans[index].mealType,
          mealName: _memoryMealPlans[index].mealName,
          recipe: _memoryMealPlans[index].recipe,
          ingredients: _memoryMealPlans[index].ingredients,
          missingIngredients: _memoryMealPlans[index].missingIngredients,
          estimatedCalories: _memoryMealPlans[index].estimatedCalories,
          estimatedProtein: _memoryMealPlans[index].estimatedProtein,
          createdAt: _memoryMealPlans[index].createdAt,
          isCompleted: completed,
        );
        return 1;
      }
      return 0;
    }
  }

  Future<int> updateMealPlan(MealPlan plan) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      if (plan.id == null) {
        throw ArgumentError('Meal plan must have an id to be updated.');
      }
      Database db = await database;
      return await db.update(
        'meal_plans',
        plan.toMap(),
        where: 'id = ?',
        whereArgs: [plan.id],
      );
    } else {
      int index = _memoryMealPlans.indexWhere((item) => item.id == plan.id);
      if (index == -1) return 0;
      _memoryMealPlans[index] = plan;
      return 1;
    }
  }

  Future<int> updateMealPlanRecipe(int mealPlanId, String recipe) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      return await db.update(
        'meal_plans',
        {'recipe': recipe},
        where: 'id = ?',
        whereArgs: [mealPlanId],
      );
    } else {
      int index = _memoryMealPlans.indexWhere((plan) => plan.id == mealPlanId);
      if (index != -1) {
        _memoryMealPlans[index].recipe = recipe;
        return 1;
      }
      return 0;
    }
  }

  Future<int> deleteMealPlan(int mealPlanId) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      return await db.delete(
        'meal_plans',
        where: 'id = ?',
        whereArgs: [mealPlanId],
      );
    } else {
      _memoryMealPlans.removeWhere((plan) => plan.id == mealPlanId);
      return 1;
    }
  }

  Future<int> deleteMealPlansForDay(String userId, String dayOfWeek) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      return await db.delete(
        'meal_plans',
        where: 'userId = ? AND dayOfWeek = ?',
        whereArgs: [userId, dayOfWeek],
      );
    } else {
      int initialLength = _memoryMealPlans.length;
      _memoryMealPlans.removeWhere(
        (plan) => plan.userId == userId && plan.dayOfWeek == dayOfWeek,
      );
      return initialLength - _memoryMealPlans.length;
    }
  }

  Future<int> deleteMealPlansForUser(String userId) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      return await db.delete(
        'meal_plans',
        where: 'userId = ?',
        whereArgs: [userId],
      );
    } else {
      _memoryMealPlans.removeWhere((plan) => plan.userId == userId);
      return 1;
    }
  }

  Future<int> insertNutrition(Nutrition nutrition) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      return await db.insert(
        'nutrition_data',
        nutrition.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } else {
      int index = _memoryNutrition.indexWhere(
        (n) => n.foodName == nutrition.foodName,
      );
      if (index != -1) {
        _memoryNutrition[index] = nutrition;
      } else {
        nutrition.id = _memoryNutrition.length + 1;
        _memoryNutrition.add(nutrition);
      }
      return 1;
    }
  }

  Future<Nutrition?> getNutrition(String foodName) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      List<Map<String, dynamic>> maps = await db.query(
        'nutrition_data',
        where: 'foodName = ?',
        whereArgs: [foodName.toLowerCase()],
      );
      if (maps.isEmpty) return null;
      return Nutrition.fromMap(maps.first);
    } else {
      try {
        return _memoryNutrition.firstWhere(
          (n) => n.foodName.toLowerCase() == foodName.toLowerCase(),
        );
      } catch (e) {
        return null;
      }
    }
  }

  Future<int> insertHealthRiskAnalysis(HealthRiskAnalysis analysis) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      return await db.insert('health_risk_analysis', analysis.toMap());
    } else {
      analysis.id = _memoryHealthAnalysis.length + 1;
      _memoryHealthAnalysis.add(analysis);
      return 1;
    }
  }

  Future<HealthRiskAnalysis?> getLatestHealthAnalysis(String userId) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      List<Map<String, dynamic>> maps = await db.query(
        'health_risk_analysis',
        where: 'userId = ?',
        whereArgs: [userId],
        orderBy: 'analysisDate DESC',
        limit: 1,
      );
      if (maps.isEmpty) return null;
      return HealthRiskAnalysis.fromMap(maps.first);
    } else {
      try {
        return _memoryHealthAnalysis
            .where((a) => a.userId == userId)
            .reduce((a, b) => a.analysisDate.isAfter(b.analysisDate) ? a : b);
      } catch (_) {
        return null;
      }
    }
  }

  Future<List<HealthRiskAnalysis>> getHealthAnalysisHistory(String userId) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      List<Map<String, dynamic>> maps = await db.query(
        'health_risk_analysis',
        where: 'userId = ?',
        whereArgs: [userId],
        orderBy: 'analysisDate DESC',
      );
      return List.generate(
        maps.length,
        (i) => HealthRiskAnalysis.fromMap(maps[i]),
      );
    } else {
      return _memoryHealthAnalysis.where((a) => a.userId == userId).toList()
        ..sort((a, b) => b.analysisDate.compareTo(a.analysisDate));
    }
  }

  Future<int> insertSustainabilityScore(SustainabilityScore score) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      final monthStr = score.month.toIso8601String();
      
      final Map<String, dynamic> scoreMap = score.toMap();
      scoreMap.remove('id'); // Remove id to avoid updating primary key to NULL
      
      // Check if exists
      List<Map<String, dynamic>> existing = await db.query(
        'sustainability_scores',
        where: 'userId = ? AND month = ?',
        whereArgs: [score.userId, monthStr],
      );

      if (existing.isNotEmpty) {
        // Update
        return await db.update(
          'sustainability_scores',
          scoreMap,
          where: 'userId = ? AND month = ?',
          whereArgs: [score.userId, monthStr],
        );
      } else {
        // Insert
        return await db.insert('sustainability_scores', scoreMap);
      }
    } else {
      int index = _memorySustainabilityScores.indexWhere(
        (s) => s.userId == score.userId && s.month == score.month
      );
      if (index != -1) {
        _memorySustainabilityScores[index] = score;
        return 1;
      }
      score.id = _memorySustainabilityScores.length + 1;
      _memorySustainabilityScores.add(score);
      return 1;
    }
  }

  Future<List<SustainabilityScore>> getSustainabilityHistory(String userId, int monthsBack) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      List<Map<String, dynamic>> maps = await db.query(
        'sustainability_scores',
        where: 'userId = ?',
        whereArgs: [userId],
        orderBy: 'month DESC',
        limit: monthsBack,
      );
      return maps.map((row) => SustainabilityScore.fromMap(row)).toList();
    } else {
      return _memorySustainabilityScores
          .where((s) => s.userId == userId)
          .toList()
        ..sort((a, b) => b.month.compareTo(a.month));
    }
  }

  Future<SustainabilityScore?> getSustainabilityScoreForMonth(
    String userId,
    int month,
    int year,
  ) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      final monthStr = DateTime(year, month, 1).toIso8601String();
      List<Map<String, dynamic>> maps = await db.query(
        'sustainability_scores',
        where: 'userId = ? AND month = ?',
        whereArgs: [userId, monthStr],
        limit: 1,
      );
      if (maps.isEmpty) return null;
      return SustainabilityScore.fromMap(maps.first);
    } else {
      try {
        return _memorySustainabilityScores.firstWhere(
          (s) =>
              s.userId == userId &&
              s.month.month == month &&
              s.month.year == year,
        );
      } catch (_) {
        return null;
      }
    }
  }


  Future<int> insertShoppingList(ShoppingList list) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      return await db.insert('shopping_lists', list.toMap());
    } else {
      list.id = _memoryShoppingLists.length + 1;
      _memoryShoppingLists.add(list);
      return 1;
    }
  }

  Future<int> insertShoppingListItem(ShoppingListItem item) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      return await db.insert('shopping_list_items', item.toMap());
    } else {
      item.id = _memoryShoppingListItems.length + 1;
      _memoryShoppingListItems.add(item);
      return 1;
    }
  }

  Future<ShoppingList?> getShoppingListForWeek(
    String userId,
    DateTime weekStarting,
  ) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      List<Map<String, dynamic>> maps = await db.query(
        'shopping_lists',
        where: 'userId = ? AND forWeekStarting = ?',
        whereArgs: [userId, weekStarting.toIso8601String()],
        limit: 1,
      );
      if (maps.isEmpty) return null;
      var list = ShoppingList.fromMap(maps.first);

      List<Map<String, dynamic>> itemMaps = await db.query(
        'shopping_list_items',
        where: 'shoppingListId = ?',
        whereArgs: [list.id],
      );
      list.items = List.generate(
        itemMaps.length,
        (i) => ShoppingListItem.fromMap(itemMaps[i]),
      );
      return list;
    } else {
      try {
        return _memoryShoppingLists.firstWhere(
          (l) => l.userId == userId && l.forWeekStarting == weekStarting,
        );
      } catch (_) {
        return null;
      }
    }
  }

  Future<int> updateShoppingListItem(ShoppingListItem item) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      return await db.update(
        'shopping_list_items',
        item.toMap(),
        where: 'id = ?',
        whereArgs: [item.id],
      );
    } else {
      int index = _memoryShoppingListItems.indexWhere((i) => i.id == item.id);
      if (index != -1) {
        _memoryShoppingListItems[index] = item;
        return 1;
      }
      return 0;
    }
  }

  Future<List<ShoppingList>> getShoppingListHistory(String userId) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      List<Map<String, dynamic>> maps = await db.query(
        'shopping_lists',
        where: 'userId = ?',
        whereArgs: [userId],
        orderBy: 'generatedDate DESC',
      );
      return List.generate(maps.length, (i) => ShoppingList.fromMap(maps[i]));
    } else {
      return _memoryShoppingLists.where((l) => l.userId == userId).toList()
        ..sort((a, b) => b.generatedDate.compareTo(a.generatedDate));
    }
  }

  Future<int> insertFoodWasteImpact(FoodWasteImpact impact) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      return await db.insert('food_waste_impacts', impact.toMap());
    } else {
      impact.id = _memoryFoodWasteImpacts.length + 1;
      _memoryFoodWasteImpacts.add(impact);
      return 1;
    }
  }

  Future<List<FoodWasteImpact>> getFoodWasteImpactHistory(String userId) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      List<Map<String, dynamic>> maps = await db.query(
        'food_waste_impacts',
        where: 'userId = ?',
        whereArgs: [userId],
        orderBy: 'recordDate DESC',
      );
      return List.generate(
        maps.length,
        (i) => FoodWasteImpact.fromMap(maps[i]),
      );
    } else {
      return _memoryFoodWasteImpacts.where((i) => i.userId == userId).toList()
        ..sort((a, b) => b.recordDate.compareTo(a.recordDate));
    }
  }

  Future<List<FoodWasteImpact>> getFoodWasteImpactForMonth(
    String userId,
    int month,
    int year,
  ) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      List<Map<String, dynamic>> maps = await db.query(
        'food_waste_impacts',
        where: 'userId = ?',
        whereArgs: [userId],
        orderBy: 'recordDate DESC',
      );
      return List.generate(maps.length, (i) => FoodWasteImpact.fromMap(maps[i]))
          .where(
            (impact) =>
                impact.recordDate.month == month &&
                impact.recordDate.year == year,
          )
          .toList();
    } else {
      return _memoryFoodWasteImpacts
          .where(
            (i) =>
                i.userId == userId &&
                i.recordDate.month == month &&
                i.recordDate.year == year,
          )
          .toList()
        ..sort((a, b) => b.recordDate.compareTo(a.recordDate));
    }
  }

  Future<int> insertDailyIntake(DailyIntake intake) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      return await db.insert('daily_intake', intake.toMap());
    } else {
      final copy = DailyIntake(
        id: _memoryDailyIntake.length + 1,
        userId: intake.userId,
        foodName: intake.foodName,
        calories: intake.calories,
        protein: intake.protein,
        carbs: intake.carbs,
        fat: intake.fat,
        amount: intake.amount,
        date: intake.date,
      );
      _memoryDailyIntake.add(copy);
      return 1;
    }
  }

  Future<List<DailyIntake>> getDailyIntakeForUser(
    String userId,
    DateTime date,
  ) async {
    final startOfDay = DateTime(date.year, date.month, date.day).toIso8601String();
    final endOfDay =
        DateTime(date.year, date.month, date.day, 23, 59, 59).toIso8601String();

    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      List<Map<String, dynamic>> maps = await db.query(
        'daily_intake',
        where: 'userId = ? AND date BETWEEN ? AND ?',
        whereArgs: [userId, startOfDay, endOfDay],
        orderBy: 'date DESC',
      );
      return List.generate(maps.length, (i) => DailyIntake.fromMap(maps[i]));
    } else {
      return _memoryDailyIntake
          .where(
            (i) =>
                i.userId == userId &&
                i.date.isAfter(DateTime.parse(startOfDay)) &&
                i.date.isBefore(DateTime.parse(endOfDay)),
          )
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));
    }
  }

  Future<double> getTodayTotalCalories(String userId) async {
    final now = DateTime.now();
    final List<DailyIntake> intakes = await getDailyIntakeForUser(userId, now);
    return intakes.fold<double>(0.0, (double sum, item) => sum + item.calories);
  }

  // User methods
  Future<int> insertUser(Map<String, dynamic> userMap) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      return await db.insert('users', userMap, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    return 0;
  }

  Future<Map<String, dynamic>?> getUser(String uid) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      List<Map<String, dynamic>> maps = await db.query(
        'users',
        where: 'uid = ?',
        whereArgs: [uid],
      );
      if (maps.isEmpty) return null;
      return maps.first;
    }
    return null;
  }

  Future<int> updateUser(Map<String, dynamic> userMap) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      Database db = await database;
      return await db.update(
        'users',
        userMap,
        where: 'uid = ?',
        whereArgs: [userMap['uid']],
      );
    }
    return 0;
  }
}
