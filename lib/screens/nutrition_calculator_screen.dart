import 'package:flutter/material.dart';
import '../models/nutrition.dart';
import '../models/user.dart';
import '../models/food.dart';
import '../models/daily_intake.dart';
import '../services/nutrition_service.dart';
import '../services/ai_service.dart';
import '../services/image_recognition_service.dart';
import '../database/db_helper.dart';
import 'package:fl_chart/fl_chart.dart';

class NutritionCalculatorScreen extends StatefulWidget {
  final String userId;
  final User user;
  const NutritionCalculatorScreen({
    super.key,
    required this.userId,
    required this.user,
  });

  @override
  State<NutritionCalculatorScreen> createState() =>
      _NutritionCalculatorScreenState();
}

class _NutritionCalculatorScreenState extends State<NutritionCalculatorScreen> {
  final TextEditingController _foodController = TextEditingController();
  final TextEditingController _amountController = TextEditingController(
    text: '100',
  );
  Nutrition? _selectedNutrition;
  NutritionInfo? _calculatedNutrition;
  bool _isLoading = false;
  String? _aiAdvice;
  bool _isAiLoading = false;
  
  final DatabaseHelper _dbHelper = DatabaseHelper();
  List<Food> _pantryFoods = [];
  double _todayCalories = 0;
  double _todayProtein = 0;
  double _todayCarbs = 0;
  double _todayFat = 0;
  bool _isImageLoading = false;
  final ImageRecognitionService _imageService = ImageRecognitionService();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final pantry = await _dbHelper.getFoodsForUser(widget.userId);
    final now = DateTime.now();
    final todayIntake = await _dbHelper.getDailyIntakeForUser(widget.userId, now);
    
    double totalCals = 0;
    double totalProtein = 0;
    double totalCarbs = 0;
    double totalFat = 0;
    
    for (var item in todayIntake) {
      totalCals += item.calories;
      totalProtein += item.protein;
      totalCarbs += item.carbs;
      totalFat += item.fat;
    }
    
    if (mounted) {
      setState(() {
        _pantryFoods = pantry;
        _todayCalories = totalCals;
        _todayProtein = totalProtein;
        _todayCarbs = totalCarbs;
        _todayFat = totalFat;
      });
    }
  }

  Future<void> _addToJournal() async {
    if (_selectedNutrition == null || _calculatedNutrition == null) return;

    final intake = DailyIntake(
      userId: widget.userId,
      foodName: _foodController.text,
      calories: _calculatedNutrition!.calories,
      protein: _calculatedNutrition!.protein,
      carbs: _calculatedNutrition!.carbs,
      fat: _calculatedNutrition!.fat,
      amount: double.tryParse(_amountController.text) ?? 100,
      date: DateTime.now(),
    );

    await _dbHelper.insertDailyIntake(intake);
    await _loadData();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Beslenme günlüğüne eklendi!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  @override
  void dispose() {
    _foodController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _calculateNutrition() async {
    final foodName = _foodController.text.trim();
    final amountText = _amountController.text.trim();

    if (foodName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen bir gıda adı girin')),
      );
      return;
    }

    final amount = double.tryParse(amountText);
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lütfen geçerli bir miktar girin')),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final nutrition = await NutritionService.getNutritionInfo(foodName);
      if (!mounted) return;
      if (nutrition != null) {
        setState(() {
          _selectedNutrition = nutrition;
          _calculatedNutrition = nutrition.calculateForAmount(amount);
          _aiAdvice = null;
        });
        _getAiAdvice(nutrition, amount);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bu gıda için beslenme bilgisi bulunamadı'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Hesaplama hatası: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _getAiAdvice(Nutrition nutrition, double amount) async {
    final calculated = nutrition.calculateForAmount(amount);
    
    setState(() {
      _isAiLoading = true;
    });

    try {
      final advice = await AIService.getNutritionAdvice(
        foodName: _foodController.text,
        calories: calculated.calories,
        protein: calculated.protein,
        carbs: calculated.carbs,
        fat: calculated.fat,
        todayCalories: _todayCalories,
        todayProtein: _todayProtein,
        todayCarbs: _todayCarbs,
        todayFat: _todayFat,
        user: widget.user,
      );
      
      if (mounted) {
        setState(() {
          _aiAdvice = advice;
        });
      }
    } catch (e) {
      debugPrint('AI Advice Error: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isAiLoading = false;
        });
      }
    }
  }

  Future<void> _analyzePhoto() async {
    // Kaynak seç: kamera veya galeri
    final source = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                '📸 Besin Fotoğrafı',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Fotoğraf çekin — AI yiyeceği tanımlayıp kalori ve makro değerlerini otomatik hesaplayacak.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.grey),
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFE8F5E8),
                child: Icon(Icons.camera_alt, color: Color(0xFF1F5D26)),
              ),
              title: const Text('Kamera ile Çek'),
              subtitle: const Text('Yemeğe yakın, net bir fotoğraf çekin'),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFE8F5E8),
                child: Icon(Icons.photo_library, color: Color(0xFF1F5D26)),
              ),
              title: const Text('Galeriden Seç'),
              subtitle: const Text('Daha önce çekilen fotoğraflardan seçin'),
              onTap: () => Navigator.pop(ctx, 'gallery'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (source == null || !mounted) return;

    // Fotoğrafı al
    String? imagePath;
    if (source == 'camera') {
      imagePath = await _imageService.takePhotoFromCamera();
    } else {
      imagePath = await _imageService.pickImageFromGallery();
    }
    if (imagePath == null || !mounted) return;

    // Yükleme başlat
    setState(() => _isImageLoading = true);

    try {
      // TAM OTOMATİK: Gemini → yiyeceği tanımla + DeepSeek → kalori hesapla
      final result =
          await _imageService.analyzeNutritionFromImage(imagePath);

      if (result != null && mounted) {
        final foodName = result['name'] as String;
        final amount = (result['amount'] as num).toDouble();

        setState(() {
          _foodController.text = foodName;
          _amountController.text = amount.toStringAsFixed(0);
          _calculatedNutrition = NutritionInfo(
            calories: (result['calories'] as num?)?.toDouble() ?? 0.0,
            protein: (result['protein'] as num?)?.toDouble() ?? 0.0,
            carbs: (result['carbs'] as num?)?.toDouble() ?? 0.0,
            fat: (result['fat'] as num?)?.toDouble() ?? 0.0,
            fiber: (result['fiber'] as num?)?.toDouble() ?? 0.0,
            sugar: 0,
          );
          _selectedNutrition = Nutrition(
            foodName: foodName,
            calories:
                ((result['calories'] as num?)?.toDouble() ?? 0.0) / amount * 100,
            protein:
                ((result['protein'] as num?)?.toDouble() ?? 0.0) / amount * 100,
            carbs:
                ((result['carbs'] as num?)?.toDouble() ?? 0.0) / amount * 100,
            fat: ((result['fat'] as num?)?.toDouble() ?? 0.0) / amount * 100,
          );
          _aiAdvice = null;
        });

        // Danışman tavsiyesini arkaplanda al
        _getAiAdvice(_selectedNutrition!, amount);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Text('🤖 ', style: TextStyle(fontSize: 18)),
                  Expanded(
                    child: Text(
                      'AI Tespit: $foodName (${amount.round()}g) — '
                      '${(_calculatedNutrition!.calories).round()} kcal',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              backgroundColor: const Color(0xFF1F5D26),
              duration: const Duration(seconds: 4),
            ),
          );
        }
      } else if (mounted) {
        // Gemini API key yoksa veya tanımlama başarısız
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '⚠️ Görüntü analizi yapılamadı',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 4),
                Text(
                  'Gemini API key gerekli. lib/config/deepseek_config.dart dosyasına kGeminiApiKey ekleyin.',
                  style: TextStyle(fontSize: 11),
                ),
              ],
            ),
            backgroundColor: Colors.orange.shade700,
            duration: const Duration(seconds: 6),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Analiz hatası: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isImageLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kalori Hesaplama'),
        elevation: 0,
        backgroundColor: const Color(0xFF1F5D26),
      ),
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFE8F5E8), Color(0xFFF5F7F3)],
              ),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDailyStatus(),
                  const SizedBox(height: 16),
                  if (_todayProtein > 0 || _todayCarbs > 0 || _todayFat > 0)
                    _buildMacroChart(),
                  const SizedBox(height: 16),
                  _buildCalculatorCard(),
                  if (_selectedNutrition != null && _calculatedNutrition != null)
                    _buildNutritionResult(),
                  if (_isAiLoading || _aiAdvice != null)
                    _buildAiAdviceCard(),
                  const SizedBox(height: 24),
                  _buildCommonFoods(),
                ],
              ),
            ),
          ),
          if (_isImageLoading)
            Container(
              color: Colors.black.withValues(alpha: 0.5),
              child: Center(
                child: Card(
                  margin: const EdgeInsets.all(32),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(color: Color(0xFF1F5D26)),
                        const SizedBox(height: 16),
                        const Text(
                          'Fotoğraf Analiz Ediliyor...',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'AI yemeğinizi tanımlıyor ve besin değerlerini hesaplıyor.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDailyStatus() {
    final double goal = widget.user.dailyCalorieGoal ?? 2000;
    final double remaining = goal - _todayCalories;
    final double progress = (_todayCalories / goal).clamp(0.0, 1.0);
    
    String message;
    Color messageColor;
    if (remaining > 0) {
      message = 'Bugün ${remaining.round()} kcal daha tüketebilirsiniz';
      messageColor = const Color(0xFF1F5D26);
    } else {
      message = 'Günlük kalori hedefinizi aştınız';
      messageColor = Colors.red;
    }

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE0E8E0)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Bugünkü Özet',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF6B756B),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        message,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: messageColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 60,
                      height: 60,
                      child: CircularProgressIndicator(
                        value: progress,
                        backgroundColor: const Color(0xFFE8F5E8),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          remaining > 0 ? const Color(0xFF1F5D26) : Colors.red,
                        ),
                        strokeWidth: 8,
                      ),
                    ),
                    Text(
                      '${(progress * 100).round()}%',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1F5D26),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildStatusItem('Alınan', '${_todayCalories.round()}', 'kcal'),
                _buildStatusItem('Hedef', '${goal.round()}', 'kcal'),
                _buildStatusItem(
                  remaining > 0 ? 'Kalan' : 'Aşım',
                  '${remaining.abs().round()}',
                  'kcal',
                  color: remaining > 0 ? Colors.blue : Colors.red,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusItem(String label, String value, String unit, {Color? color}) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: Color(0xFF6B756B)),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: color ?? const Color(0xFF1F5D26),
              ),
            ),
            const SizedBox(width: 2),
            Text(
              unit,
              style: const TextStyle(fontSize: 10, color: Color(0xFF6B756B)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildCalculatorCard() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Beslenme Hesaplayıcı',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1F5D26),
                  ),
                ),
                IconButton(
                  onPressed: _isImageLoading ? null : _analyzePhoto,
                  icon: const Icon(Icons.camera_alt, color: Color(0xFF1F5D26)),
                  tooltip: 'Fotoğraftan Analiz Et',
                  style: IconButton.styleFrom(
                    backgroundColor: const Color(0xFFE8F5E8),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Gıda Adı',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF4F5D52),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _foodController,
              decoration: InputDecoration(
                hintText: 'Örn: domates, tavuk, elma',
                filled: true,
                fillColor: const Color(0xFFF5F7F3),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
              onSubmitted: (_) => _calculateNutrition(),
            ),
            const SizedBox(height: 16),
            const Text(
              'Miktar (gram)',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF4F5D52),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                hintText: '100',
                filled: true,
                fillColor: const Color(0xFFF5F7F3),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
              onSubmitted: (_) => _calculateNutrition(),
            ),
            const SizedBox(height: 12),
            _buildPortionPresets(),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _calculateNutrition,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1F5D26),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      )
                    : const Text(
                        'Hesapla',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMacroChart() {
    final double total = _todayProtein + _todayCarbs + _todayFat;
    if (total == 0) return const SizedBox.shrink();

    final double pPercent = (_todayProtein / total) * 100;
    final double cPercent = (_todayCarbs / total) * 100;
    final double fPercent = (_todayFat / total) * 100;

    return Card(
      elevation: 0,
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE0E8E0)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Günlük Makro Dağılımı',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1F5D26),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                SizedBox(
                  height: 140,
                  width: 140,
                  child: PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 40,
                      sections: [
                        PieChartSectionData(
                          color: Colors.blue,
                          value: _todayProtein,
                          title: '${pPercent.round()}%',
                          radius: 50,
                          titleStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        PieChartSectionData(
                          color: Colors.green,
                          value: _todayCarbs,
                          title: '${cPercent.round()}%',
                          radius: 50,
                          titleStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        PieChartSectionData(
                          color: Colors.purple,
                          value: _todayFat,
                          title: '${fPercent.round()}%',
                          radius: 50,
                          titleStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: Column(
                    children: [
                      _buildMacroLegend('Protein', '${_todayProtein.round()}g', Colors.blue),
                      const SizedBox(height: 12),
                      _buildMacroLegend('Karbonhidrat', '${_todayCarbs.round()}g', Colors.green),
                      const SizedBox(height: 12),
                      _buildMacroLegend('Yağ', '${_todayFat.round()}g', Colors.purple),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMacroLegend(String label, String value, Color color) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 13, color: Color(0xFF4F5D52)),
          ),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1F5D26)),
        ),
      ],
    );
  }

  Widget _buildPortionPresets() {
    final presets = [50, 100, 200, 500];
    return Row(
      children: presets.map((p) {
        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: InkWell(
            onTap: () {
              setState(() {
                _amountController.text = p.toString();
              });
              _calculateNutrition();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: _amountController.text == p.toString()
                    ? const Color(0xFF1F5D26)
                    : const Color(0xFFE8F5E8),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${p}g',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: _amountController.text == p.toString()
                      ? Colors.white
                      : const Color(0xFF1F5D26),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildNutritionResult() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.restaurant_menu,
                  color: Color(0xFF1F5D26),
                  size: 24,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${_foodController.text} (${_amountController.text}g)',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1F5D26),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFE8F5E8),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildNutritionValue(
                        'Kalori',
                        '${_calculatedNutrition!.calories.round()}',
                        'kcal',
                        Icons.local_fire_department,
                        Colors.orange,
                      ),
                      _buildNutritionValue(
                        'Protein',
                        '${_calculatedNutrition!.protein.round()}',
                        'g',
                        Icons.fitness_center,
                        Colors.blue,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildNutritionValue(
                        'Karbonhidrat',
                        '${_calculatedNutrition!.carbs.round()}',
                        'g',
                        Icons.grain,
                        Colors.green,
                      ),
                      _buildNutritionValue(
                        'Yağ',
                        '${_calculatedNutrition!.fat.round()}',
                        'g',
                        Icons.opacity,
                        Colors.purple,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              '100g başına beslenme değerleri:',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF4F5D52),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Kalori: ${_selectedNutrition!.calories.round()} kcal\n'
              'Protein: ${_selectedNutrition!.protein.round()} g\n'
              'Karbonhidrat: ${_selectedNutrition!.carbs.round()} g\n'
              'Yağ: ${_selectedNutrition!.fat.round()} g',
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF4F5D52),
                height: 1.5,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isLoading ? null : _addToJournal,
                icon: const Icon(Icons.add_task),
                label: const Text('Beslenme Günlüğüme Ekle'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4C8D53),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAiAdviceCard() {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(top: 16),
      color: const Color(0xFFF0FDF4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: const Color(0xFF1F5D26).withValues(alpha: 0.1)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.auto_awesome, color: Color(0xFF1F5D26), size: 24),
                const SizedBox(width: 8),
                const Text(
                  'AI Beslenme Danışmanı',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1F5D26),
                  ),
                ),
                const Spacer(),
                if (_isAiLoading)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF1F5D26)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (_isAiLoading)
              const Text(
                'Hesaplanıyor, lütfen bekleyin...',
                style: TextStyle(
                  fontSize: 14,
                  fontStyle: FontStyle.italic,
                  color: Color(0xFF4F5D52),
                ),
              )
            else if (_aiAdvice != null)
              Text(
                _aiAdvice!,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: Color(0xFF4F5D52),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildNutritionValue(
    String label,
    String value,
    String unit,
    IconData icon,
    Color color,
  ) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          unit,
          style: TextStyle(fontSize: 12, color: color.withValues(alpha: 0.7)),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: color.withValues(alpha: 0.7),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildCommonFoods() {
    final Set<String> uniqueFoods = {};
    for (var food in _pantryFoods) {
      uniqueFoods.add(food.name);
    }
    
    final commonFoods = [
      'Domates',
      'Tavuk',
      'Süt',
      'Peynir',
      'Yumurta',
      'Ekmek',
      'Elma',
      'Muz',
      'Portakal',
      'Makarna',
      'Pirinç',
      'Patates',
    ];

    final displayFoods = uniqueFoods.toList();
    for (var food in commonFoods) {
      if (displayFoods.length < 15 && !displayFoods.any((element) => element.toLowerCase() == food.toLowerCase())) {
        displayFoods.add(food);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Sık Kullanılan & Dolaptakiler',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF1F5D26),
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Dolabınızdaki ürünler önceliklidir',
          style: TextStyle(fontSize: 12, color: Color(0xFF6B756B)),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: displayFoods.map((food) {
            final bool isFromPantry = _pantryFoods.any((element) => element.name.toLowerCase() == food.toLowerCase());
            return ElevatedButton.icon(
              onPressed: () {
                setState(() {
                  _foodController.text = food;
                });
                _calculateNutrition();
              },
              icon: isFromPantry ? const Icon(Icons.kitchen, size: 14) : const SizedBox.shrink(),
              style: ElevatedButton.styleFrom(
                backgroundColor: isFromPantry ? const Color(0xFFE8F5E8) : Colors.white,
                foregroundColor: const Color(0xFF4F5D52),
                elevation: 1,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(
                    color: isFromPantry ? const Color(0xFF1F5D26) : const Color(0xFFE0E8E0),
                  ),
                ),
              ),
              label: Text(food),
            );
          }).toList(),
        ),
      ],
    );
  }
}
