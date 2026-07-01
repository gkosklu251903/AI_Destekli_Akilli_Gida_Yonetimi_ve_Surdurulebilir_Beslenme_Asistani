import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../config/deepseek_config.dart';

/// Fotoğraftan tam otomatik besin analizi:
/// 1. Gemini Vision  → yiyeceği tanımla + gram tahmin et
/// 2. DeepSeek Text  → kalori / protein / karbonhidrat / yağ hesapla
class ImageRecognitionService {
  final ImagePicker _picker = ImagePicker();

  static const String _geminiUrl =
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash-lite:generateContent';
  static const String _deepseekUrl =
      'https://api.deepseek.com/v1/chat/completions';

  // ────────────────────────────────────────────────
  // Kamera & Galeri
  // ────────────────────────────────────────────────

  Future<String?> takePhotoFromCamera() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );
      return image?.path;
    } catch (e) {
      debugPrint('Kamera hatası: $e');
      return null;
    }
  }

  Future<String?> pickImageFromGallery() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );
      return image?.path;
    } catch (e) {
      debugPrint('Galeri hatası: $e');
      return null;
    }
  }

  void dispose() {}

  // ────────────────────────────────────────────────
  // ANA METOD: Fotoğraftan tam besin analizi
  // Dönen map: {name, amount, calories, protein, carbs, fat, fiber}
  // ────────────────────────────────────────────────

  Future<Map<String, dynamic>?> analyzeNutritionFromImage(
      String imagePath) async {
    try {
      final imageBytes = await File(imagePath).readAsBytes();
      final base64Image = base64Encode(imageBytes);
      final mimeType = _getMimeType(imagePath);

      // ADIM 1: Gemini Vision ile yiyeceği tanımla
      final identified = await _identifyFoodWithGemini(base64Image, mimeType);
      if (identified == null) return null;

      final foodName = identified['name'] as String;
      final amountGrams = (identified['amount'] as num).toDouble();

      // ADIM 2: DeepSeek ile besin değerlerini hesapla
      final nutrition = await _calculateNutritionWithDeepSeek(
        foodName: foodName,
        amountGrams: amountGrams,
      );

      if (nutrition == null) return null;

      return {
        'name': foodName,
        'amount': amountGrams,
        'count': identified['count'] ?? 1,
        'category': _guessCategory(foodName),
        'calories': nutrition['calories'],
        'protein': nutrition['protein'],
        'carbs': nutrition['carbs'],
        'fat': nutrition['fat'],
        'fiber': nutrition['fiber'],
      };
    } catch (e) {
      debugPrint('Besin analizi hatası: $e');
      return null;
    }
  }

  // ────────────────────────────────────────────────
  // ADIM 1: Gemini Vision → yiyeceği tanımla
  // ────────────────────────────────────────────────

  Future<Map<String, dynamic>?> _identifyFoodWithGemini(
      String base64Image, String mimeType) async {
    if (kGeminiApiKey.isEmpty) {
      debugPrint('Gemini API key eksik.');
      return null;
    }

    try {
      const prompt = '''
Bu fotoğraftaki yiyeceği veya içeceği analiz et.

KURALLAR:
- Yalnızca yiyecek/içecek görselleri kabul edilir.
- Türkçe isim kullan.
- Porsiyon boyutunu tahmin et (gram cinsinden).

SADECE şu JSON formatında yanıt ver (başka hiçbir şey ekleme):
{
  "name": "Türkçe yiyecek adı",
  "amount": tahmini_gram_sayısı,
  "count": fotoğraftaki_yiyecek_adedi
}

Örnekler:
{"name": "Haşlanmış yumurta", "amount": 60, "count": 1}
{"name": "Tavuk göğsü ızgara", "amount": 150, "count": 1}
{"name": "Elma", "amount": 364, "count": 2}
{"name": "Pilav", "amount": 200, "count": 1}
''';

      final response = await http.post(
        Uri.parse('$_geminiUrl?key=$kGeminiApiKey'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'contents': [
            {
              'parts': [
                {'text': prompt},
                {
                  'inline_data': {
                    'mime_type': mimeType,
                    'data': base64Image,
                  }
                }
              ]
            }
          ],
          'generationConfig': {
            'temperature': 0.1,
            'maxOutputTokens': 150,
          },
        }),
      );

      debugPrint('Gemini status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final text = data['candidates']?[0]?['content']?['parts']?[0]?['text']
            as String?;
        if (text != null) {
          debugPrint('Gemini response: $text');
          final jsonMatch =
              RegExp(r'\{[^{}]+\}', dotAll: true).firstMatch(text);
          if (jsonMatch != null) {
            final parsed = jsonDecode(jsonMatch.group(0)!);
            final name = parsed['name']?.toString();
            final amount = (parsed['amount'] as num?)?.toDouble();
            final count = (parsed['count'] as num?)?.toInt() ?? 1;
            if (name != null && amount != null && amount > 0) {
              return {'name': name, 'amount': amount, 'count': count};
            }
          }
        }
      } else {
        debugPrint('Gemini hata: ${response.body}');
      }
    } catch (e) {
      debugPrint('Gemini hatası: $e');
    }
    return null;
  }

  // ────────────────────────────────────────────────
  // ADIM 2: DeepSeek → besin değerleri
  // ────────────────────────────────────────────────

  Future<Map<String, dynamic>?> _calculateNutritionWithDeepSeek({
    required String foodName,
    required double amountGrams,
  }) async {
    if (kDeepseekApiKey.isEmpty) {
      return _localNutritionFallback(foodName, amountGrams);
    }

    try {
      final prompt = '''
Beslenme uzmanısın. "$foodName" besininin tam olarak ${amountGrams.round()} gramı için besin değerlerini hesapla.

SADECE şu JSON formatında yanıt ver (başka hiçbir şey ekleme, birim yazma):
{
  "calories": <kcal>,
  "protein": <gram>,
  "carbs": <gram>,
  "fat": <gram>,
  "fiber": <gram>
}
''';

      final response = await http.post(
        Uri.parse(_deepseekUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $kDeepseekApiKey',
        },
        body: jsonEncode({
          'model': 'deepseek-chat',
          'messages': [
            {
              'role': 'system',
              'content':
                  'Sen bir beslenme uzmanısın. Kesin ve doğru besin değerleri verirsin. SADECE JSON formatında yanıt verirsin.',
            },
            {'role': 'user', 'content': prompt},
          ],
          'temperature': 0.1,
          'max_tokens': 200,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final text =
            data['choices']?[0]?['message']?['content'] as String?;
        if (text != null) {
          final jsonMatch =
              RegExp(r'\{[^{}]+\}', dotAll: true).firstMatch(text);
          if (jsonMatch != null) {
            final parsed = jsonDecode(jsonMatch.group(0)!);
            return {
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
      debugPrint('DeepSeek hatası: $e');
    }

    return _localNutritionFallback(foodName, amountGrams);
  }

  // ────────────────────────────────────────────────
  // Pantry ürün tanıma (AddFoodScreen — önceki akış)
  // ────────────────────────────────────────────────

  Future<Map<String, dynamic>?> recognizeProductFromImage(
      String imagePath) async {
    try {
      final imageBytes = await File(imagePath).readAsBytes();
      final base64Image = base64Encode(imageBytes);
      final mimeType = _getMimeType(imagePath);

      final identified =
          await _identifyFoodWithGemini(base64Image, mimeType);
      if (identified != null) {
        return {
          'name': identified['name'],
          'category': _guessCategory(identified['name'].toString()),
        };
      }
    } catch (e) {
      debugPrint('Pantry tanıma hatası: $e');
    }
    return null;
  }

  // ────────────────────────────────────────────────
  // Yardımcı metodlar
  // ────────────────────────────────────────────────

  String _getMimeType(String path) {
    final ext = path.toLowerCase().split('.').last;
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'gif':
        return 'image/gif';
      default:
        return 'image/jpeg';
    }
  }

  Map<String, dynamic> _localNutritionFallback(
      String foodName, double amountGrams) {
    final ratio = amountGrams / 100.0;
    final name = foodName.toLowerCase();

    if (name.contains('tavuk') || name.contains('chicken')) {
      return {
        'calories': 165 * ratio,
        'protein': 31 * ratio,
        'carbs': 0.0,
        'fat': 3.6 * ratio,
        'fiber': 0.0,
      };
    } else if (name.contains('yumurta') || name.contains('egg')) {
      return {
        'calories': 155 * ratio,
        'protein': 13 * ratio,
        'carbs': 1.1 * ratio,
        'fat': 11 * ratio,
        'fiber': 0.0,
      };
    } else if (name.contains('elma') || name.contains('apple')) {
      return {
        'calories': 52 * ratio,
        'protein': 0.3 * ratio,
        'carbs': 14 * ratio,
        'fat': 0.2 * ratio,
        'fiber': 2.4 * ratio,
      };
    } else if (name.contains('ekmek') || name.contains('bread')) {
      return {
        'calories': 265 * ratio,
        'protein': 9 * ratio,
        'carbs': 49 * ratio,
        'fat': 3.2 * ratio,
        'fiber': 2.7 * ratio,
      };
    } else if (name.contains('pirinç') || name.contains('pilav') ||
        name.contains('rice')) {
      return {
        'calories': 130 * ratio,
        'protein': 2.7 * ratio,
        'carbs': 28 * ratio,
        'fat': 0.3 * ratio,
        'fiber': 0.4 * ratio,
      };
    }
    return {
      'calories': 100 * ratio,
      'protein': 5 * ratio,
      'carbs': 15 * ratio,
      'fat': 3 * ratio,
      'fiber': 1 * ratio,
    };
  }

  String _guessCategory(String name) {
    final n = name.toLowerCase();
    if (['elma', 'muz', 'portakal', 'çilek', 'kiraz', 'üzüm', 'armut']
        .any(n.contains)) {
      return 'Meyveler';
    }
    if (['domates', 'salatalık', 'biber', 'patlıcan', 'kabak', 'havuç', 'soğan']
        .any(n.contains)) {
      return 'Sebzeler';
    }
    if (['tavuk', 'et', 'köfte', 'sosis', 'sucuk', 'balık'].any(n.contains)) {
      return 'Et';
    }
    if (['süt', 'peynir', 'yoğurt', 'tereyağ'].any(n.contains)) {
      return 'Süt Ürünleri';
    }
    if (['makarna', 'pirinç', 'ekmek', 'un', 'bulgur'].any(n.contains)) {
      return 'Tahıllar';
    }
    return 'Diğer';
  }
}
