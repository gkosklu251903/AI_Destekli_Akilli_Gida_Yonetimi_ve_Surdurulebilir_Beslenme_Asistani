import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import '../models/nutrition.dart';

class NutritionApiService {
  static const String _edamamUrl = 'https://api.edamam.com/api/food-database/v2/parser';
  
  static String get _appId => dotenv.env['EDAMAM_APP_ID'] ?? '';
  static String get _appKey => dotenv.env['EDAMAM_APP_KEY'] ?? '';

  static Future<List<Nutrition>> searchFood(String query) async {
    if (query.trim().isEmpty) return [];

    if (_appId.isNotEmpty && _appKey.isNotEmpty) {
      try {
        final uri = Uri.parse('$_edamamUrl?app_id=$_appId&app_key=$_appKey&ingr=${Uri.encodeComponent(query)}&nutrition-type=cooking');
        final response = await http.get(uri);
        
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final hints = data['hints'] as List;
          
          List<Nutrition> results = [];
          for (var hint in hints) {
            final food = hint['food'];
            final nutrients = food['nutrients'];
            
            // Edamam usually returns data per 100g. 
            results.add(Nutrition(
              foodName: food['label'] ?? query,
              calories: (nutrients['ENERC_KCAL'] ?? 0).toDouble(),
              protein: (nutrients['PROCNT'] ?? 0).toDouble(),
              carbs: (nutrients['CHOCDF'] ?? 0).toDouble(),
              fat: (nutrients['FAT'] ?? 0).toDouble(),
              fiber: (nutrients['FIBTG'] ?? 0).toDouble(),
            ));
          }
          if (results.isNotEmpty) return results;
        }
      } catch (e) {
        // Fallback to mock on error
      }
    }
    
    // Fallback Mock Data based on query
    return _searchMockData(query);
  }

  static List<Nutrition> _searchMockData(String query) {
    // Turkish mock database (values per 100g)
    final List<Nutrition> mockDb = [
      Nutrition(foodName: 'Tavuk Göğsü', calories: 165, protein: 31, carbs: 0, fat: 3.6),
      Nutrition(foodName: 'Yulaf Ezmesi', calories: 389, protein: 16.9, carbs: 66.3, fat: 6.9),
      Nutrition(foodName: 'Haşlanmış Yumurta', calories: 155, protein: 13, carbs: 1.1, fat: 11),
      Nutrition(foodName: 'Beyaz Pirinç (Pişmiş)', calories: 130, protein: 2.7, carbs: 28, fat: 0.3),
      Nutrition(foodName: 'Bulgur Pilavı', calories: 83, protein: 3.1, carbs: 18.6, fat: 0.2),
      Nutrition(foodName: 'Tam Buğday Ekmeği', calories: 247, protein: 13, carbs: 41, fat: 3.4),
      Nutrition(foodName: 'Süzme Yoğurt', calories: 96, protein: 9, carbs: 4, fat: 5),
      Nutrition(foodName: 'Mercimek Çorbası', calories: 56, protein: 2.8, carbs: 8.5, fat: 1.4),
      Nutrition(foodName: 'Muz', calories: 89, protein: 1.1, carbs: 22.8, fat: 0.3),
      Nutrition(foodName: 'Ceviz', calories: 654, protein: 15.2, carbs: 13.7, fat: 65.2),
      Nutrition(foodName: 'Zeytinyağlı Brokoli', calories: 55, protein: 2.8, carbs: 7, fat: 2),
      Nutrition(foodName: 'Kırmızı Et (Dana Sote)', calories: 250, protein: 26, carbs: 0, fat: 15),
      Nutrition(foodName: 'Somon Balığı', calories: 208, protein: 20, carbs: 0, fat: 13),
      Nutrition(foodName: 'Levrek', calories: 97, protein: 18, carbs: 0, fat: 2.5),
      Nutrition(foodName: 'Elma', calories: 52, protein: 0.3, carbs: 14, fat: 0.2),
      Nutrition(foodName: 'Süt (Tam Yağlı)', calories: 61, protein: 3.2, carbs: 4.8, fat: 3.3),
      Nutrition(foodName: 'Süt (Yarım Yağlı)', calories: 47, protein: 3.3, carbs: 4.8, fat: 1.6),
      Nutrition(foodName: 'Çilek', calories: 32, protein: 0.7, carbs: 7.7, fat: 0.3),
      Nutrition(foodName: 'Makarna (Pişmiş sade)', calories: 157, protein: 5.8, carbs: 31, fat: 0.9),
      Nutrition(foodName: 'Fıstık Ezmesi', calories: 588, protein: 25, carbs: 20, fat: 50),
    ];

    String lowerQuery = query.toLowerCase();
    return mockDb.where((food) => food.foodName.toLowerCase().contains(lowerQuery)).toList();
  }
}
