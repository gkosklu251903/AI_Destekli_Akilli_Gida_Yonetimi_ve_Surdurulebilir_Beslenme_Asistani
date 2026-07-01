import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../config/deepseek_config.dart';
import '../models/food.dart';
import '../models/user.dart';
import '../models/meal_plan.dart';

class AIService {
  static const String _chatUrl = 'https://api.deepseek.com/v1/chat/completions';
  static const String _model = 'deepseek-chat';

  static String get _apiKey => kDeepseekApiKey;

  static Future<String> getChatResponse(
    String userMessage,
    List<Food> availableFoods,
    User? user,
  ) async {
    const String safetyWarning =
        '\n\n⚠️ *Not: Alerjiniz olan gıdalar için içerik listesini manuel olarak da kontrol etmeyi lütfen unutmayın.*';

    if (_apiKey.isEmpty) {
      return _getMockChatResponse(userMessage, availableFoods) + safetyWarning;
    }

    try {
      String foodList = availableFoods.isNotEmpty
          ? 'Kullanıcının dolabında şu gıdalar var: ${availableFoods.map((f) => f.name).join(", ")}'
          : 'Kullanıcının dolabında şu anda gıda bulunmuyor.';

      String userInfo = '';
      if (user != null) {
        userInfo = 'Kullanıcı Profili:\n';
        if (user.dailyCalorieGoal != null) {
          userInfo += '- Günlük kalori hedefi: ${user.dailyCalorieGoal!.round()} kcal\n';
        }
        if (user.dietaryType != null) {
          userInfo += '- Beslenme Tarzı: ${user.dietaryType}\n';
        }
        if (user.allergies != null && user.allergies!.isNotEmpty) {
          userInfo += '- ALERJİLER: ${user.allergies!.join(", ")}\n';
        }
      }

      String prompt =
          '''
Sen bir yemek ve beslenme konusunda uzman AI asistansın. Kullanıcıya yardımcı ol.

$foodList
$userInfo

Kullanıcı sorusu: "$userMessage"

Lütfen Türkçe cevap ver. 
ÖNEMLİ KURALLAR:
1. Yemek önerileri yaparken mevcut gıdaları kullan. 
2. Beslenme tavsiyeleri verirken kullanıcının kalori ve makro ihtiyaçlarını göz önünde bulundur.
3. Eğer belirtilmişse, kullanıcının DİYET TİPİNE kesinlikle uy.
4. Eğer belirtilmişse, kullanıcının ALERJİLERİNİ KESİNLİKLE içeren gıdalar veya malzemeler önerme. Bu kural hayati önem taşır.
      ''';

      final response = await http.post(
        Uri.parse(_chatUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          'model': _model,
          'messages': [
            {
              'role': 'system',
              'content':
                  'Sen yardımcı bir yemek ve beslenme asistanısın. Kullanıcının diyetine ve alerjilerine %100 sadık kalmalısın. Türkçe konuş.',
            },
            {'role': 'user', 'content': prompt},
          ],
          'temperature': 0.7,
          'max_tokens': 1000,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['choices'][0]['message']['content'].trim() + safetyWarning;
      } else {
        return _getMockChatResponse(userMessage, availableFoods) + safetyWarning;
      }
    } catch (e) {
      return _getMockChatResponse(userMessage, availableFoods) + safetyWarning;
    }
  }

  static Future<List<String>> getMealSuggestions(List<Food> foods, [User? user]) async {
    if (_apiKey.isEmpty) {
      return _getMockSuggestions(foods);
    }

    try {
      String foodList = foods.map((f) => '${f.name} (${f.quantity})').join(', ');

      String userContext = '';
      if (user != null) {
        if (user.dietaryType != null) {
          userContext += 'Kullanıcı ${user.dietaryType} beslenmektedir. ';
        }
        if (user.allergies != null && user.allergies!.isNotEmpty) {
          userContext +=
              'Kullanıcının şu gıdalara ALERJİSİ VAR: ${user.allergies!.join(", ")}. ';
        }
      }

      String prompt =
          '''
Sen bir beslenme danışmanısın. Kullanıcının dolapında şu gıdalar var: $foodList
$userContext

Bu gıdaları kullanarak lezzetli ve sağlıklı 5 farklı tarif öner. Her önerinin başında "• " koy.
Önerileri Türkçe yap.

ÖNEMLİ: Eğer belirtilmişse alerjen gıdaları KESİNLİKLE kullanma ve diyet tipine uygun hareket et.
      ''';

      final response = await http.post(
        Uri.parse(_chatUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          'model': _model,
          'messages': [
            {'role': 'user', 'content': prompt},
          ],
          'temperature': 0.7,
          'max_tokens': 500,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        String content = data['choices'][0]['message']['content'];
        return content
            .split('\n')
            .where((line) => line.trim().isNotEmpty)
            .toList();
      } else {
        return _getMockSuggestions(foods);
      }
    } catch (e) {
      return _getMockSuggestions(foods);
    }
  }

  static Future<List<MealPlan>> generateWeeklyMealPlan(
    List<Food> availableFoods,
    User user,
  ) async {
    if (_apiKey.isEmpty) {
      return _getMockMealPlan(availableFoods, user);
    }

    try {
      String foodList =
          availableFoods.map((f) => '${f.name} (${f.quantity})').join(', ');

      String dietContext =
          user.dietaryType != null ? 'Kullanıcı diyeti: ${user.dietaryType}\n' : '';
      String allergyContext =
          (user.allergies != null && user.allergies!.isNotEmpty)
          ? 'Kullanıcı ALERJİLERİ (ASLA KULLANMA): ${user.allergies!.join(", ")}\n'
          : '';

      String prompt =
          '''
Sen bir beslenme uzmanısın. Kullanıcının haftalık yemek planı oluştur.

Mevcut gıdalar: $foodList
$dietContext
$allergyContext
Günlük kalori hedefi: ${user.dailyCalorieGoal?.round() ?? 2000} kcal

7 günlük yemek planı oluştur. Her gün için:
- Kahvaltı, Öğle yemeği, Akşam yemeği, 1 ara öğün

ÖNEMLİ TALİMATLAR:
1. ALERJİ VE DİYET: Kullanıcının alerjisi olan malzemeleri ASLA planlara dahil etme. Belirtilen diyet tipine uygun yemekler seç.
2. ÇEŞİTLİLİK: Her gün ve her hafta farklı yemekler öner. Mevcut haftanın tarihi: ${DateTime.now().toIso8601String()}.
3. MEVCUT GIDALAR: Öncelikle dolaptaki gıdaları kullan ($foodList). 
4. EKSİK MALZEMELER: Önerdiğin yemek için gerekli olan ancak dolapta (mevcut gıdalar listesinde) olmayan tüm malzemeleri "missingIngredients" listesine ekle.
5. JSON formatında cevap ver. 

Format:
{
  "meals": [
    {
      "day": "monday",
      "mealType": "breakfast",
      "mealName": "Yemek Adı",
      "ingredients": ["malzeme1", "malzeme2"],
      "missingIngredients": ["eksik1"],
      "estimatedCalories": 350,
      "estimatedProtein": 15
    }
  ]
}
      ''';

      final response = await http.post(
        Uri.parse(_chatUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          'model': _model,
          'messages': [
            {
              'role': 'system',
              'content':
                  'Sen bir diyetisyensin. Alerji ve diyet kısıtlamaları önceliğindir.',
            },
            {'role': 'user', 'content': prompt},
          ],
          'temperature': 0.8,
          'max_tokens': 2500,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        String content = data['choices'][0]['message']['content'];

        try {
          final jsonData = jsonDecode(content);
          List<MealPlan> mealPlans = [];

          for (var meal in jsonData['meals']) {
            mealPlans.add(
              MealPlan(
                userId: user.uid,
                dayOfWeek: meal['day'],
                mealType: meal['mealType'],
                mealName: meal['mealName'],
                ingredients: List<String>.from(meal['ingredients']),
                missingIngredients: meal['missingIngredients'] != null
                    ? List<String>.from(meal['missingIngredients'])
                    : [],
                estimatedCalories: meal['estimatedCalories']?.toDouble(),
                estimatedProtein: meal['estimatedProtein']?.toDouble(),
              ),
            );
          }

          return mealPlans;
        } catch (e) {
          return _getMockMealPlan(availableFoods, user);
        }
      } else {
        return _getMockMealPlan(availableFoods, user);
      }
    } catch (e) {
      return _getMockMealPlan(availableFoods, user);
    }
  }

  static Future<MealPlan> generateAlternativeMeal(
    List<Food> availableFoods,
    User user,
    MealPlan oldMeal,
  ) async {
    if (_apiKey.isEmpty) {
      return _getMockAlternativeMeal(availableFoods, user, oldMeal);
    }

    try {
      String foodList =
          availableFoods.map((f) => '${f.name} (${f.quantity})').join(', ');
      String constraints = '';
      if (user.dietaryType != null) constraints += 'Diyet: ${user.dietaryType}. ';
      if (user.allergies != null && user.allergies!.isNotEmpty) {
        constraints += 'Alerjiler (YASAK): ${user.allergies!.join(", ")}. ';
      }

      String prompt =
          '''
Sen bir beslenmeci AI'sın. Bir öğün için yeni bir alternatif öner.
$constraints
Mevcut gıdalar: $foodList

Değişecek öğün: ${oldMeal.mealType} (${oldMeal.mealName} olmayacak).
JSON dön: {"meal": {"mealName": "..", "ingredients": [..], "missingIngredients": [..], "estimatedCalories": 0, "estimatedProtein": 0}}
      ''';

      final response = await http.post(
        Uri.parse(_chatUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          'model': _model,
          'messages': [
            {'role': 'user', 'content': prompt},
          ],
          'temperature': 0.8,
          'max_tokens': 800,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        String content = data['choices'][0]['message']['content'];

        try {
          final jsonData = jsonDecode(content);
          final mealData = jsonData['meal'];

          return MealPlan(
            id: oldMeal.id,
            userId: oldMeal.userId,
            dayOfWeek: oldMeal.dayOfWeek,
            mealType: oldMeal.mealType,
            mealName: mealData['mealName'],
            ingredients: List<String>.from(mealData['ingredients']),
            missingIngredients: mealData['missingIngredients'] != null
                ? List<String>.from(mealData['missingIngredients'])
                : [],
            estimatedCalories: mealData['estimatedCalories']?.toDouble(),
            estimatedProtein: mealData['estimatedProtein']?.toDouble(),
            createdAt: oldMeal.createdAt,
            isCompleted: oldMeal.isCompleted,
          );
        } catch (e) {
          return _getMockAlternativeMeal(availableFoods, user, oldMeal);
        }
      } else {
        return _getMockAlternativeMeal(availableFoods, user, oldMeal);
      }
    } catch (e) {
      return _getMockAlternativeMeal(availableFoods, user, oldMeal);
    }
  }

  static Future<String> getNutritionAdvice({
    required String foodName,
    required double calories,
    required double protein,
    required double carbs,
    required double fat,
    required double todayCalories,
    required double todayProtein,
    required double todayCarbs,
    required double todayFat,
    required User user,
  }) async {
    const String safetyWarning =
        '\n\n⚠️ *Alerjiniz olan gıdalar için içerik listesini manuel kontrol etmeyi lütfen unutmayın.*';

    if (_apiKey.isEmpty) {
      return _getMockNutritionAdvice(foodName, calories, user) + safetyWarning;
    }

    try {
      double goal = user.dailyCalorieGoal ?? 2000;

      String medicalContext = '';
      if (user.dietaryType != null) medicalContext += 'Diyet: ${user.dietaryType}. ';
      if (user.allergies != null && user.allergies!.isNotEmpty) {
        medicalContext += 'ALERJİLER: ${user.allergies!.join(", ")}. ';
      }

      String prompt = '''
Sen bir uzman diyetisyensin. Kullanıcı profilindeki şu kısıtlamalara kesin uymalıyız: $medicalContext
Kullanıcı bir gıda eklemek istiyor: $foodName (Kalori: ${calories.round()}, P: ${protein.round()}, K: ${carbs.round()}, Y: ${fat.round()})

Bugünkü durum: Alınan ${todayCalories.round()} / Hedef ${goal.round()} kcal. 

Lütfen 3 cümlede şu soruları yanıtla:
1. Alerjen bir madde içeriyor mu? (Tahmin et ve uyar)
2. Diyete uygun mu?
3. Kalori limitine uygun mu?

Yanıt "✅", "⚠️" veya "❌" ile başlamalı.
''';

      final response = await http.post(
        Uri.parse(_chatUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          'model': _model,
          'messages': [
            {'role': 'user', 'content': prompt},
          ],
          'temperature': 0.7,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['choices'][0]['message']['content'].trim() + safetyWarning;
      } else {
        return _getMockNutritionAdvice(foodName, calories, user) + safetyWarning;
      }
    } catch (e) {
      return _getMockNutritionAdvice(foodName, calories, user) + safetyWarning;
    }
  }

  static String _getMockNutritionAdvice(String foodName, double calories, User user) {
    double goal = user.dailyCalorieGoal ?? 2000;
    if (calories > goal * 0.4) {
      return '⚠️ Dikkatli tüketmelisin! Bu tek başına günlük kalori limitinin büyük bir kısmını dolduruyor. Porsiyonu küçültmeyi düşünebilirsin.';
    } else if (calories < 100) {
      return '✅ Kesinlikle eklemelisin! Düşük kalorili ve sağlıklı bir seçim gibi görünüyor, günlük programına çok iyi uyum sağlar.';
    } else {
      return '✅ Eklenebilir. Bu gıda beslenme programına dahil edilebilir, ancak günün geri kalanındaki öğünlerini buna göre dengelemeyi unutma.';
    }
  }

  static String _getMockChatResponse(
    String userMessage,
    List<Food> availableFoods,
  ) {
    if (userMessage.toLowerCase().contains('ne yapabilirim') ||
        userMessage.toLowerCase().contains('yemek öner')) {
      if (availableFoods.isEmpty) {
        return 'Dolabınızda şu anda gıda bulunmuyor. Önce bazı gıdalar ekleyin!';
      } else {
        String foods = availableFoods.map((f) => f.name).join(', ');
        return 'Dolabınızdaki $foods ile şunları yapabilirsiniz:\n• Lezzetli bir salata\n• Besleyici bir çorba\n• Sağlıklı bir smoothie\n• Pratık bir sandviç';
      }
    }

    if (userMessage.toLowerCase().contains('kalori') ||
        userMessage.toLowerCase().contains('diyet')) {
      return 'Beslenme konusunda size yardımcı olabilirim! Profilinizden günlük kalori ihtiyacınızı hesaplayabilirim. Şu anda yaklaşık 2000 kcal hedefliyoruz.';
    }

    return 'Merhaba! Yemek ve beslenme konusunda sorularınızı yanıtlayabilirim. Dolabınızdaki malzemelerle ne yapmak istediğinizi söyleyin!';
  }

  static List<String> _getMockSuggestions(List<Food> foods) {
    if (foods.isEmpty) {
      return ['• Dolapta gıda ekleyerek başlayın!'];
    }

    String foodNames = foods.map((f) => f.name).join(', ');
    return [
      '• $foodNames ile yapılmış leziz bir salata',
      '• $foodNames kullanarak sağlıklı bir çorba',
      '• $foodNames ve baharatlarla hazırlanmış bir kavurma',
      '• $foodNames ile yapılmış bir makarna yemeği',
      '• $foodNames ve bazı baharat ile doyurucu bir pilaw',
    ];
  }

  static List<MealPlan> _getMockMealPlan(List<Food> availableFoods, User user) {
    List<String> days = MealPlan.getDaysOfWeek();
    List<String> mealTypes = MealPlan.getMealTypes();
    List<MealPlan> plans = [];

    Map<String, List<String>> mealSuggestions = {
      'breakfast': [
        'Yulaf ezmesi ile muz',
        'Menemen',
        'Omlet',
        'Smoothie bowl',
        'Peynirli tost',
        'Yoğurt parfé',
        'Kahvaltı salatası',
      ],
      'lunch': [
        'Sebze çorbası',
        'Tavuk salatası',
        'Mercimek köftesi',
        'Kısır',
        'Pilav üstü tavuk',
        'Makarna salatası',
        'Zeytinyağlı sarma',
      ],
      'dinner': [
        'Izgara tavuk',
        'Balık buğulama',
        'Karnıyarık',
        'Fırında sebze',
        'Et sote',
        'Sebzeli pilav',
        'Mercimek yemeği',
      ],
      'snack': [
        'Yoğurt',
        'Meyve salatası',
        'Kuruyemiş karışımı',
        'Peynir',
        'Smoothie',
        'Meyve',
        'Çiğ sebze',
      ],
    };

    for (int i = 0; i < days.length; i++) {
      String day = days[i];
      final dailySeed = DateTime.now().day + i;
      
      for (String mealType in mealTypes) {
        List<String> suggestions = List.from(mealSuggestions[mealType] ?? ['Sağlıklı öğün']);
        suggestions.shuffle(Random(dailySeed + mealType.length));
        String mealName = suggestions.first;
        
        List<String> allNeededIngredients = _getMockAllIngredients(mealName);
        
        // Daha hassas eşleşme (Fuzzy/Partial matching)
        List<String> ingredients = allNeededIngredients.where((ing) => 
          availableFoods.any((f) {
            final fName = f.name.toLowerCase();
            final iName = ing.toLowerCase();
            return iName.contains(fName) || fName.contains(iName);
          })
        ).toList();
        
        List<String> missingIngredients = allNeededIngredients.where((ing) => 
          !availableFoods.any((f) {
            final fName = f.name.toLowerCase();
            final iName = ing.toLowerCase();
            return iName.contains(fName) || fName.contains(iName);
          })
        ).toList();

        if (ingredients.isEmpty && allNeededIngredients.isNotEmpty) {
          ingredients = [allNeededIngredients.first];
          missingIngredients.removeAt(0);
        }

        plans.add(
          MealPlan(
            userId: user.uid,
            dayOfWeek: day,
            mealType: mealType,
            mealName: mealName,
            ingredients: ingredients,
            missingIngredients: missingIngredients,
            estimatedCalories: _getEstimatedCalories(mealType),
            estimatedProtein: _getEstimatedProtein(mealType),
          ),
        );
      }
    }

    return plans;
  }

  static double _getEstimatedCalories(String mealType) {
    switch (mealType) {
      case 'breakfast':
        return 350;
      case 'lunch':
        return 500;
      case 'dinner':
        return 450;
      case 'snack':
        return 150;
      default:
        return 300;
    }
  }

  static double _getEstimatedProtein(String mealType) {
    switch (mealType) {
      case 'breakfast':
        return 15;
      case 'lunch':
        return 25;
      case 'dinner':
        return 30;
      case 'snack':
        return 8;
      default:
        return 20;
    }
  }

  static List<String> _getMockAllIngredients(String mealName) {
    Map<String, List<String>> recipes = {
      'Menemen': ['Yumurta', 'Domates', 'Biber', 'Sıvı Yağ', 'Tuz'],
      'Peynirli tost': ['Ekmek', 'Kaşar Peyniri', 'Tereyağı'],
      'Yulaf ezmesi': ['Yulaf', 'Süt', 'Muz', 'Bal'],
      'Omlet': ['Yumurta', 'Süt', 'Peynir', 'Maydanoz'],
      'Sebze çorbası': ['Havuç', 'Patates', 'Kabak', 'Soğan', 'Et Suyu'],
      'Tavuk salatası': ['Tavuk Göğsü', 'Marul', 'Mısır', 'Zeytinyağı'],
      'Izgara tavuk': ['Tavuk', 'Baharat', 'Yoğurt', 'Salça'],
      'Karnıyarık': ['Patlıcan', 'Kıyma', 'Soğan', 'Domates', 'Salça'],
      'Mercimek yemeği': ['Mercimek', 'Soğan', 'Havuç', 'Sıvı Yağ'],
      'Et sote': ['Kuşbaşı Et', 'Biber', 'Domates', 'Sarımsak'],
    };

    return recipes[mealName] ?? ['Temel Malzemeler', 'Baharatlar'];
  }

  static MealPlan _getMockAlternativeMeal(List<Food> availableFoods, User user, MealPlan oldMeal) {
    Map<String, List<String>> mealSuggestions = {
      'breakfast': ['Menemen', 'Peynirli tost', 'Yulaf ezmesi', 'Omlet', 'Kahvaltı salatası'],
      'lunch': ['Sebze çorbası', 'Tavuk salatası', 'Makarna salatası', 'Kısır', 'Ton balıklı sandviç'],
      'dinner': ['Izgara tavuk', 'Balık buğulama', 'Karnıyarık', 'Mercimek yemeği', 'Et sote'],
      'snack': ['Yoğurt', 'Meyve', 'Smoothie', 'Kuruyemiş'],
    };

    List<String> suggestions = mealSuggestions[oldMeal.mealType] ?? ['Sağlıklı atıştırmalık', 'Salata'];

    List<String> alternatives = suggestions.where((s) => s != oldMeal.mealName).toList();
    if (alternatives.isEmpty) alternatives = ['Yeni Lezzet Alternatifi'];

    alternatives.shuffle();
    String newMealName = alternatives.first;

    List<String> allNeededIngredients = _getMockAllIngredients(newMealName);
    
    List<String> ingredients = allNeededIngredients.where((ing) => 
      availableFoods.any((f) => ing.toLowerCase().contains(f.name.toLowerCase()))
    ).toList();
    
    List<String> missingIngredients = allNeededIngredients.where((ing) => 
      !availableFoods.any((f) => ing.toLowerCase().contains(f.name.toLowerCase()))
    ).toList();

    return MealPlan(
      id: oldMeal.id,
      userId: oldMeal.userId,
      dayOfWeek: oldMeal.dayOfWeek,
      mealType: oldMeal.mealType,
      mealName: newMealName,
      ingredients: ingredients,
      missingIngredients: missingIngredients,
      estimatedCalories: _getEstimatedCalories(oldMeal.mealType),
      estimatedProtein: _getEstimatedProtein(oldMeal.mealType),
      createdAt: oldMeal.createdAt,
      isCompleted: oldMeal.isCompleted,
    );
  }

  /// Alışveriş listesindeki ürünleri market reyonlarına göre kategorize eder.
  static Future<Map<String, String>> categorizeShoppingItems(List<String> items) async {
    if (_apiKey.isEmpty || items.isEmpty) {
      return {};
    }

    try {
      final prompt = '''
Sana bir alışveriş listesi vereceğim. Bu ürünleri bir süpermarketteki reyonlara (Aisles) göre eşleştir.
Kullanabileceğin Reyonlar: Manav, Kasap, Şarküteri, Süt Ürünleri, Fırın/Pastane, Kuru Gıda, Dondurulmuş, İçecek, Atıştırmalık, Temizlik/Bakım.

Ürün Listesi: ${items.join(', ')}

SADECE aşağıdaki JSON formatında yanıt ver, başka hiçbir şey ekleme:
{
  "ürün_adı": "reyon_adı",
  ...
}
''';

      final response = await http.post(
        Uri.parse(_chatUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          'model': _model,
          'messages': [
            {'role': 'system', 'content': 'Sen bir market reyon düzenleme uzmanısın. Sadece JSON dönersin.'},
            {'role': 'user', 'content': prompt},
          ],
          'temperature': 0.1,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final content = data['choices']?[0]?['message']?['content'] as String?;
        if (content != null) {
          final jsonMatch = RegExp(r'\{[^{}]*\}', dotAll: true).firstMatch(content);
          if (jsonMatch != null) {
            final Map<String, dynamic> parsed = jsonDecode(jsonMatch.group(0)!);
            return parsed.map((key, value) => MapEntry(key, value.toString()));
          }
        }
      }
    } catch (e) {
      debugPrint('AI Kategorizasyon hatası: $e');
    }
    return {};
  }

  /// Alışveriş listesinin finansal ve besinsel etkisini analiz eder.
  static Future<Map<String, dynamic>> analyzeShoppingImpact(List<String> items) async {
    if (_apiKey.isEmpty || items.isEmpty) {
      return {};
    }

    try {
      final prompt = '''
Sana bir alışveriş listesi vereceğim. Bu listeyi iki açıdan analiz et:
1. Finansal: Türkiye market fiyatlarına göre tahmini toplam tutar (TL).
2. Besinsel: Listenin sağlık puanı, kısa bir uzman yorumu, bu puanın nedenleri (chips olarak gösterilecek kısa ifadeler) ve geliştirme önerileri.

Ürün Listesi: ${items.join(', ')}

SADECE aşağıdaki JSON formatında yanıt ver:
{
  "estimatedTotal": 540.50,
  "healthScore": "A+",
  "feedback": "Bu haftaki listeniz %60 sebze ağırlıklı, kalp dostu bir alışveriş!",
  "healthColor": "green",
  "reasons": ["%60 Sebze", "Düşük İşlenmiş Gıda", "Dengeli Makro"],
  "suggestions": ["Protein düşük -> yumurta ekle", "Lif az -> tam buğday ekmeği seç"]
}
''';

      final response = await http.post(
        Uri.parse(_chatUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          'model': _model,
          'messages': [
            {'role': 'system', 'content': 'Sen bir alışveriş ve beslenme analistisin. Sadece JSON dönersin.'},
            {'role': 'user', 'content': prompt},
          ],
          'temperature': 0.3,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final content = data['choices']?[0]?['message']?['content'] as String?;
        if (content != null) {
          final jsonMatch = RegExp(r'\{[^{}]*\}', dotAll: true).firstMatch(content);
          if (jsonMatch != null) {
            return jsonDecode(jsonMatch.group(0)!);
          }
        }
      }
    } catch (e) {
      debugPrint('AI Impact Analizi hatası: $e');
    }
    return {};
  }

  static Future<String> getHealthProfileAnalysis(User user) async {
    if (_apiKey.isEmpty) {
      return _getMockHealthAnalysis(user);
    }

    try {
      final bmi = user.bmi?.toStringAsFixed(1) ?? 'Belirtilmemiş';
      final status = user.bmiStatus;
      final age = user.age ?? 'Belirtilmemiş';
      final gender = user.gender == 'male' ? 'Erkek' : 'Kadın';
      final goal = user.goal == 'lose_weight'
          ? 'Kilo Vermek'
          : (user.goal == 'gain_weight' ? 'Kilo Almak' : 'Korumak');
      final activity = user.activityLevel ?? 'Belirtilmemiş';
      final diet = user.dietaryType ?? 'Klasik';
      final allergies =
          (user.allergies != null && user.allergies!.isNotEmpty) ? user.allergies!.join(', ') : 'Yok';

      String prompt = '''
Sen uzman bir diyetisyen ve beslenme uzmanısın. Aşağıdaki kullanıcı verilerine dayanarak kapsamlı ve kişiselleştirilmiş bir "Beslenme Profili" oluştur.

Kullanıcı Verileri:
- Boy/Kilo: ${user.height}cm / ${user.weight}kg (BMI: $bmi, Durum: $status)
- Yaş: $age, Cinsiyet: $gender
- Günlük Aktivite: $activity
- Hedef: $goal
- Beslenme Tercihi: $diet
- Alerjiler: $allergies

Lütfen şu bölümleri içeren Markdown formatında profesyonel bir rapor hazırla:

1. **Genel Değerlendirme**: Mevcut durumun kısa bir özeti.
2. **Nasıl Beslenmelisiniz?**: Hedefe ulaşmak için temel stratejiler (öğün düzeni, su tüketimi vb.).
3. **Günlük Besin Grubu Hedefleri**: Aşağıdaki gruplardan günlük kaç gram alınması gerektiğine dair tahminler ver:
   - Kompleks Karbonhidratlar (Tahıllar, baklagiller vb.)
   - Kaliteli Proteinler (Et, yumurta, bitkisel proteinler vb.)
   - Sağlıklı Yağlar
   - Sebze ve Meyveler
4. **Önemli İpuçları**: Kullanıcıya özel (alerji veya diyet tipine göre) pratik öneriler.

**KRİTİK TALİMAT:** Yanıtının EN SONUNA şu formatta bir metadata satırı ekle (bu verileri kendi analizinle hesapla, bmi_status için Normal, Zayıf, Fazla Kilolu, Obez değerlerinden birini seç):
[METRICS: {"calories": 2000, "protein": 140, "water": 2.5, "bmi_status": "Normal"}]

Yanıtın profesyonel, motive edici ve Türkçe olsun.
''';

      final response = await http.post(
        Uri.parse(_chatUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          'model': _model,
          'messages': [
            {
              'role': 'system',
              'content':
                  'Sen uzman bir diyetisyensin. Kullanıcı verilerine dayanarak tıbbi olmayan genel sağlık tavsiyeleri verirsin.',
            },
            {'role': 'user', 'content': prompt},
          ],
          'temperature': 0.7,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['choices'][0]['message']['content'].trim();
      } else {
        return _getMockHealthAnalysis(user);
      }
    } catch (e) {
      return _getMockHealthAnalysis(user);
    }
  }

  static Future<String> generateRecipe({
    required String mealName,
    required List<String> ingredients,
    User? user,
  }) async {
    if (_apiKey.isEmpty) {
      return _getMockRecipe(mealName);
    }

    try {
      String dietContext = '';
      if (user != null) {
        if (user.dietaryType != null) {
          dietContext += 'Kullanıcı Diyeti: ${user.dietaryType}. ';
        }
        if (user.allergies != null && user.allergies!.isNotEmpty) {
          dietContext += 'ALERJİLER (KESİNLİKLE KULLANMA): ${user.allergies!.join(", ")}. ';
        }
      }

      String prompt = '''
Sen uzman bir şef ve diyetisyensin. Aşağıdaki yemek için detaylı, sağlıklı ve adım adım bir tarif hazırla.
$dietContext
Yemek Adı: $mealName
Malzemeler: ${ingredients.join(', ')}

Lütfen şu formatta cevap ver:
1. Kısa bir giriş cümlesi.
2. Malzeme listesi (miktarlarıyla beraber tahmin et).
3. Adım adım hazırlanış süreci.
4. Sağlık/Beslenme notu (isteğe bağlı).

Dil: Türkçe. Yanıt Markdown formatında olsun.
''';

      final response = await http.post(
        Uri.parse(_chatUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          'model': _model,
          'messages': [
            {
              'role': 'system',
              'content': 'Sen yardımcı bir şefsin. Tariflerin pratik ve sağlıklı olmalı.',
            },
            {'role': 'user', 'content': prompt},
          ],
          'temperature': 0.7,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['choices'][0]['message']['content'].trim();
      } else {
        return _getMockRecipe(mealName);
      }
    } catch (e) {
      return _getMockRecipe(mealName);
    }
  }

  static String _getMockRecipe(String mealName) {
    return '''
### $mealName Tarifi

Bu lezzetli ve besleyici yemeği evinizdeki malzemelerle kolayca hazırlayabilirsiniz.

**Gerekli Malzemeler:**
- Mevcut ana malzemeleriniz
- Zeytinyağı veya tereyağı
- Bir tutam tuz ve karabiber
- İsteğe bağlı baharatlar

**Hazırlanışı:**
1. Malzemelerinizi yıkayıp hazırlayın.
2. Tavaya az miktarda yağ ekleyip ana malzemeleri soteleyin.
3. Kısık ateşte lezzetlerin birbirine geçmesini bekleyin.
4. Sıcak servis yapın.

*Afiyet olsun!*
''';
  }

  static String _getMockHealthAnalysis(User user) {
    final status = user.bmiStatus;
    if (status == 'Normal') {
      return 'BMI değeriniz ideal aralıkta! Mevcut beslenme düzeninizi koruyarak ve haftalık aktivite hedeflerinize sadık kalarak formunuzu koruyabilirsiniz. Harika gidiyorsunuz.';
    } else if (status == 'Fazla Kilolu' || status == 'Obez') {
      return 'Vücut kitle indeksiniz idealin biraz üzerinde. Kalori açığı oluşturarak ve lifli gıdalara odaklanarak sağlıklı bir şekilde kilo verebilirsiniz. Sabırlı ve kararlı olun!';
    } else {
      return 'Profil verileriniz başarıyla güncellendi. Hedeflerinize ulaşmanız için size özel yemek planlarımızı takip edebilir, günlük kalori ve protein limitlerinizi kontrol de tutabilirsiniz.';
    }
  }

  static Future<Map<String, dynamic>> getDynamicHealthRiskAnalysis({
    required double calories,
    required double protein,
    required double carbs,
    required double fat,
    required double fiber,
    required double vegetables,
    required User user,
    required List<String> topFoods,
  }) async {
    if (_apiKey.isEmpty) {
      return {
        'riskLevel': 'moderate',
        'recommendations': ['Veri yetersiz. AI bağlantısı kurulamadı.', 'Beslenmenizi çeşitlendirin.'],
      };
    }

    try {
      final goalCalories = user.dailyCalorieGoal ?? 2000;
      final goalProtein = user.dailyProteinGoal ?? 50;

      String prompt = '''
Sen bir uzman diyetisyensin. Kullanıcının son dönemdeki günlük ortalama beslenme verileri aşağıdadır:
- Kalori: ${calories.round()} kcal (Hedef: ${goalCalories.round()} kcal)
- Protein: ${protein.round()} g (Hedef: ${goalProtein.round()} g)
- Karbonhidrat: ${carbs.round()} g
- Yağ: ${fat.round()} g
- Lif: ${fiber.round()} g
- Sebze: ${vegetables.round()} g
- Sık tüketilenler: ${topFoods.join(', ')}

Kullanıcı Profili:
- Boy/Kilo: ${user.height}cm / ${user.weight}kg, Yaş: ${user.age ?? '-'}
- Hedef: ${user.goal}
- Diyet Tipi: ${user.dietaryType ?? 'Belirtilmemiş'}
- Alerjiler: ${(user.allergies?.isNotEmpty ?? false) ? user.allergies!.join(', ') : 'Yok'}

Bu verilere dayanarak kullanıcının genel sağlık risk seviyesini (low, moderate, high) belirle ve tam olarak 3 adet eyleme geçirilebilir, spesifik tavsiye ver. Tavsiyeler kullanıcının belirgin eksik veya fazlalıklarına odaklanmalı ve alerjilerini/diyetini gözetmelidir.

SADECE aşağıdaki JSON formatında yanıt ver:
{
  "riskLevel": "moderate",
  "recommendations": [
    "Protein alımınız hedefin altında. Kahvaltıya yumurta ekleyerek başlayabilirsiniz.",
    "...",
    "..."
  ]
}
''';

      final response = await http.post(
        Uri.parse(_chatUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          'model': _model,
          'messages': [
            {'role': 'system', 'content': 'Sen bir beslenme analistisin. Sadece JSON dönersin.'},
            {'role': 'user', 'content': prompt},
          ],
          'temperature': 0.7,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final content = data['choices']?[0]?['message']?['content'] as String?;
        if (content != null) {
          final jsonMatch = RegExp(r'\{[^{}]*\}', dotAll: true).firstMatch(content);
          if (jsonMatch != null) {
            return jsonDecode(jsonMatch.group(0)!);
          }
        }
      }
    } catch (e) {
      debugPrint('AI Health Risk Analizi hatası: \$e');
    }

    return {
      'riskLevel': 'moderate',
      'recommendations': ['Değerlendirme sırasında bir hata oluştu.', 'Dengeli beslenmeye devam edin.'],
    };
  }

  /// DeepSeek API kullanarak verilen besin adının besin değerlerini hesaplar.
  /// Gerçek anlamda AI destekli besin analizi: kalori, protein, karbonhidrat, yağ.
  static Future<Map<String, dynamic>?> analyzeNutritionByName({
    required String foodName,
    required double amountGrams,
  }) async {
    if (_apiKey.isEmpty) {
      return _getMockNutritionData(foodName, amountGrams);
    }

    try {
      final prompt = '''
Sen bir beslenme uzmanı yapay zekasın. Sana verilen besinin tam olarak $amountGrams gram'ı için besin değerlerini hesapla.

Besin: $foodName
Miktar: $amountGrams gram

SADECE aşağıdaki JSON formatında yanıt ver, başka hiçbir şey ekleme:
{
  "foodName": "$foodName",
  "calories": <kalori_değeri_kcal>,
  "protein": <protein_gram>,
  "carbs": <karbonhidrat_gram>,
  "fat": <yağ_gram>,
  "fiber": <lif_gram>
}

Tüm değerler $amountGrams gram için hesaplanmış sayısal değerler olmalıdır. Birim ekleme.
''';

      final response = await http.post(
        Uri.parse(_chatUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          'model': _model,
          'messages': [
            {
              'role': 'system',
              'content':
                  'Sen bir beslenme uzmanısın. Gıdaların besin değerlerini kesin ve doğru olarak hesaplarsın. SADECE JSON formatında yanıt verirsin.',
            },
            {'role': 'user', 'content': prompt},
          ],
          'temperature': 0.1,
          'max_tokens': 200,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final text = data['choices']?[0]?['message']?['content'] as String?;
        if (text != null) {
          // JSON bloğunu ayıkla (```json ... ``` veya düz JSON)
          String cleanedText = text.trim();
          final jsonMatch = RegExp(
            r'\{[^{}]*\}',
            dotAll: true,
          ).firstMatch(cleanedText);
          if (jsonMatch != null) {
            final parsed = jsonDecode(jsonMatch.group(0)!);
            return {
              'foodName': parsed['foodName'] ?? foodName,
              'calories': (parsed['calories'] as num?)?.toDouble() ?? 0.0,
              'protein': (parsed['protein'] as num?)?.toDouble() ?? 0.0,
              'carbs': (parsed['carbs'] as num?)?.toDouble() ?? 0.0,
              'fat': (parsed['fat'] as num?)?.toDouble() ?? 0.0,
              'fiber': (parsed['fiber'] as num?)?.toDouble() ?? 0.0,
            };
          }
        }
      }
    } catch (e) {
      debugPrint('DeepSeek besin analizi hatası: $e');
    }

    return _getMockNutritionData(foodName, amountGrams);
  }

  static Map<String, dynamic> _getMockNutritionData(
    String foodName,
    double amountGrams,
  ) {
    // 100g başına genel tahmin değerleri
    final ratio = amountGrams / 100.0;
    final name = foodName.toLowerCase();

    if (name.contains('tavuk') || name.contains('chicken')) {
      return {
        'foodName': foodName,
        'calories': 165 * ratio,
        'protein': 31 * ratio,
        'carbs': 0.0,
        'fat': 3.6 * ratio,
        'fiber': 0.0,
      };
    } else if (name.contains('elma') || name.contains('apple')) {
      return {
        'foodName': foodName,
        'calories': 52 * ratio,
        'protein': 0.3 * ratio,
        'carbs': 14 * ratio,
        'fat': 0.2 * ratio,
        'fiber': 2.4 * ratio,
      };
    } else if (name.contains('yumurta') || name.contains('egg')) {
      return {
        'foodName': foodName,
        'calories': 155 * ratio,
        'protein': 13 * ratio,
        'carbs': 1.1 * ratio,
        'fat': 11 * ratio,
        'fiber': 0.0,
      };
    } else if (name.contains('ekmek') || name.contains('bread')) {
      return {
        'foodName': foodName,
        'calories': 265 * ratio,
        'protein': 9 * ratio,
        'carbs': 49 * ratio,
        'fat': 3.2 * ratio,
        'fiber': 2.7 * ratio,
      };
    }
    // Varsayılan
    return {
      'foodName': foodName,
      'calories': 100 * ratio,
      'protein': 5 * ratio,
      'carbs': 15 * ratio,
      'fat': 3 * ratio,
      'fiber': 1 * ratio,
    };
  }
}
