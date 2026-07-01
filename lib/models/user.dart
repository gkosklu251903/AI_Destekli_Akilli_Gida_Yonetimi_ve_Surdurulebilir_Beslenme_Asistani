class User {
  String uid;
  String email;
  double? height;
  double? weight;
  DateTime? birthDate;
  String? gender;
  String? activityLevel;
  String? goal;
  String? dietaryType;
  List<String>? allergies;
  double? dailyCalorieGoal;
  double? dailyProteinGoal;
  double? dailyWaterGoal;
  String? aiBmiStatus;
  String? healthAnalysis;

  User({
    required this.uid,
    required this.email,
    this.height,
    this.weight,
    this.birthDate,
    this.gender,
    this.activityLevel,
    this.goal,
    this.dietaryType,
    this.allergies,
    this.dailyCalorieGoal,
    this.dailyProteinGoal,
    this.dailyWaterGoal,
    this.aiBmiStatus,
    this.healthAnalysis,
  });

  int? get age {
    if (birthDate == null) return null;
    final now = DateTime.now();
    int age = now.year - birthDate!.year;
    if (now.month < birthDate!.month ||
        (now.month == birthDate!.month && now.day < birthDate!.day)) {
      age--;
    }
    return age;
  }

  double? get bmi {
    if (height == null || weight == null || height! == 0) return null;
    final heightInMeters = height! / 100;
    return weight! / (heightInMeters * heightInMeters);
  }

  String get bmiStatus {
    final value = bmi;
    if (value == null) return 'Bilinmiyor';
    if (value < 18.5) return 'Zayıf';
    if (value < 25) return 'Normal';
    if (value < 30) return 'Fazla Kilolu';
    return 'Obez';
  }

  String get displayBmiStatus => aiBmiStatus ?? bmiStatus;

  double? get waterGoal {
    if (dailyWaterGoal != null) return dailyWaterGoal;
    if (weight == null) return null;
    return weight! * 33;
  }

  double? get bmr {
    final currentAge = age;
    if (height == null || weight == null || currentAge == null || gender == null) {
      return null;
    }

    if (gender == 'male') {
      return (10 * weight!) + (6.25 * height!) - (5 * currentAge) + 5;
    } else {
      return (10 * weight!) + (6.25 * height!) - (5 * currentAge) - 161;
    }
  }

  double? get tdee {
    if (bmr == null || activityLevel == null) return null;

    double activityMultiplier;
    switch (activityLevel) {
      case 'sedentary':
        activityMultiplier = 1.2;
        break;
      case 'light':
        activityMultiplier = 1.375;
        break;
      case 'moderate':
        activityMultiplier = 1.55;
        break;
      case 'active':
        activityMultiplier = 1.725;
        break;
      case 'very_active':
        activityMultiplier = 1.9;
        break;
      default:
        activityMultiplier = 1.2;
    }

    return bmr! * activityMultiplier;
  }

  double? get calculatedDailyCalories {
    if (tdee == null) return null;

    switch (goal) {
      case 'lose_weight':
        return tdee! - 500;
      case 'gain_weight':
        return tdee! + 300;
      case 'maintain':
      default:
        return tdee;
    }
  }

  double? get calculatedDailyProtein {
    if (weight == null) return null;

    double proteinPerKg;
    switch (goal) {
      case 'lose_weight':
        proteinPerKg = 2.2;
        break;
      case 'gain_weight':
        proteinPerKg = 1.8;
        break;
      case 'maintain':
      default:
        proteinPerKg = 1.6;
    }

    return weight! * proteinPerKg;
  }

  Map<String, double>? get macros {
    final calories = dailyCalorieGoal ?? calculatedDailyCalories;
    final protein = dailyProteinGoal ?? calculatedDailyProtein;
    if (calories == null || protein == null) return null;

    final fatGrams = (calories * 0.25) / 9;
    final proteinCalories = protein * 4;
    final fatCalories = fatGrams * 9;
    final carbGrams = (calories - proteinCalories - fatCalories) / 4;

    return {
      'protein': protein,
      'fat': fatGrams,
      'carbs': carbGrams > 0 ? carbGrams : 0,
    };
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'height': height,
      'weight': weight,
      'birthDate': birthDate?.toIso8601String(),
      'gender': gender,
      'activityLevel': activityLevel,
      'goal': goal,
      'dietaryType': dietaryType,
      'allergies': allergies?.join(','),
      'dailyCalorieGoal': dailyCalorieGoal ?? calculatedDailyCalories,
      'dailyProteinGoal': dailyProteinGoal ?? calculatedDailyProtein,
      'dailyWaterGoal': dailyWaterGoal,
      'aiBmiStatus': aiBmiStatus,
      'healthAnalysis': healthAnalysis,
    };
  }

  factory User.fromMap(Map<String, dynamic> map) {
    return User(
      uid: map['uid']?.toString() ?? '',
      email: map['email']?.toString() ?? '',
      height: (map['height'] as num?)?.toDouble(),
      weight: (map['weight'] as num?)?.toDouble(),
      birthDate: map['birthDate'] != null
          ? DateTime.tryParse(map['birthDate'].toString())
          : null,
      gender: map['gender'] as String?,
      activityLevel: map['activityLevel'] as String?,
      goal: map['goal'] as String?,
      dietaryType: map['dietaryType'] as String?,
      allergies: map['allergies'] != null &&
              map['allergies'].toString().isNotEmpty
          ? map['allergies'].toString().split(',')
          : [],
      dailyCalorieGoal: (map['dailyCalorieGoal'] as num?)?.toDouble(),
      dailyProteinGoal: (map['dailyProteinGoal'] as num?)?.toDouble(),
      dailyWaterGoal: (map['dailyWaterGoal'] as num?)?.toDouble(),
      aiBmiStatus: map['aiBmiStatus'] as String?,
      healthAnalysis: map['healthAnalysis'] as String?,
    );
  }

  Map<String, dynamic> toFirestoreMap() {
    return toMap();
  }

  factory User.fromFirestore(
    Map<String, dynamic> map,
    String uid,
    String email,
  ) {
    return User(
      uid: uid,
      email: email,
      height: (map['height'] as num?)?.toDouble(),
      weight: (map['weight'] as num?)?.toDouble(),
      birthDate: map['birthDate'] != null
          ? DateTime.tryParse(map['birthDate'].toString())
          : null,
      gender: map['gender'] as String?,
      activityLevel: map['activityLevel'] as String?,
      goal: map['goal'] as String?,
      dietaryType: map['dietaryType'] as String?,
      allergies: map['allergies'] != null &&
              map['allergies'].toString().isNotEmpty
          ? map['allergies'].toString().split(',')
          : [],
      dailyCalorieGoal: (map['dailyCalorieGoal'] as num?)?.toDouble(),
      dailyProteinGoal: (map['dailyProteinGoal'] as num?)?.toDouble(),
      dailyWaterGoal: (map['dailyWaterGoal'] as num?)?.toDouble(),
      aiBmiStatus: map['aiBmiStatus'] as String?,
      healthAnalysis: map['healthAnalysis'] as String?,
    );
  }
}
