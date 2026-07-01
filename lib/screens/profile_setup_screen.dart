import 'package:flutter/material.dart';
import 'dart:convert';
import '../models/user.dart';
import '../services/user_profile_service.dart';
import '../services/ai_service.dart';
import 'package:intl/intl.dart';

class ProfileSetupScreen extends StatefulWidget {
  final String userId;

  const ProfileSetupScreen({super.key, required this.userId});

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = true;
  User? _user;
  bool _isAiLoading = false;
  String? _currentAiAnalysis;

  // Form controllers & state
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();
  DateTime? _selectedBirthDate;
  String? _selectedGender;
  String? _selectedActivityLevel;
  String? _selectedGoal;
  String? _selectedDietaryType = 'classic';
  List<String> _selectedAllergies = [];

  final List<String> _genders = ['male', 'female'];
  final List<Map<String, String>> _dietaryTypes = [
    {'value': 'classic', 'label': 'Klasik'},
    {'value': 'vegetarian', 'label': 'Vejetaryen'},
    {'value': 'vegan', 'label': 'Vegan'},
    {'value': 'keto', 'label': 'Keto'},
    {'value': 'paleo', 'label': 'Paleo'},
  ];

  final List<String> _allergyList = [
    'Gluten',
    'Süt',
    'Fındık',
    'Yumurta',
    'Soya',
    'Deniz Ürünleri'
  ];

  final List<Map<String, String>> _activityLevels = [
    {'value': 'sedentary', 'label': 'Hareketsiz', 'desc': 'Masa başı iş, az egzersiz', 'icon': '🪑'},
    {'value': 'light', 'label': 'Hafif Aktif', 'desc': 'Haftada 1-3 gün hafif egzersiz', 'icon': '🚶'},
    {'value': 'moderate', 'label': 'Orta Aktif', 'desc': 'Haftada 3-5 gün orta egzersiz', 'icon': '🏃'},
    {'value': 'active', 'label': 'Çok Aktif', 'desc': 'Haftada 6-7 gün yoğun egzersiz', 'icon': '🏋️'},
    {'value': 'very_active', 'label': 'Aşırı Aktif', 'desc': 'Günlük 2 kez yoğun egzersiz', 'icon': '🚴'},
  ];

  final List<Map<String, String>> _goals = [
    {'value': 'lose_weight', 'label': 'Kilo Vermek', 'icon': '📉'},
    {'value': 'maintain', 'label': 'Kilo Korumak', 'icon': '⚖️'},
    {'value': 'gain_weight', 'label': 'Kilo Almak', 'icon': '📈'},
  ];

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
    
    // Refresh UI on text change for dynamic preview
    _heightController.addListener(() => setState(() {}));
    _weightController.addListener(() => setState(() {}));
  }

  Future<void> _loadUserProfile() async {
    try {
      final user =
          await UserProfileService.instance.getProfile(widget.userId) ??
          User(uid: widget.userId, email: '');

      if (!mounted) return;
      setState(() {
        _user = user;
        _heightController.text = user.height?.toString() ?? '';
        _weightController.text = user.weight?.toString() ?? '';
        _selectedBirthDate = user.birthDate;
        _selectedGender = user.gender;
        _selectedActivityLevel = user.activityLevel;
        _selectedGoal = user.goal;
        _selectedDietaryType = user.dietaryType ?? 'classic';
        _selectedAllergies = List.from(user.allergies ?? []);
        _currentAiAnalysis = user.healthAnalysis;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Profil yüklenirken hata: $e')),
      );
    }
  }

  User _getCurrentUserPreview() {
    // Virgülü noktaya çevirerek güvenli parse işlemi
    double? parseValue(String text) {
      final sanitized = text.replaceAll(',', '.');
      return double.tryParse(sanitized);
    }

    return User(
      uid: _user?.uid ?? widget.userId,
      email: _user?.email ?? '',
      height: parseValue(_heightController.text),
      weight: parseValue(_weightController.text),
      birthDate: _selectedBirthDate,
      gender: _selectedGender,
      activityLevel: _selectedActivityLevel,
      goal: _selectedGoal,
      dietaryType: _selectedDietaryType,
      allergies: _selectedAllergies,
      healthAnalysis: _currentAiAnalysis,
      dailyCalorieGoal: _user?.dailyCalorieGoal,
      dailyProteinGoal: _user?.dailyProteinGoal,
      dailyWaterGoal: _user?.dailyWaterGoal,
      aiBmiStatus: _user?.aiBmiStatus,
    );
  }

  Future<void> _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedBirthDate ?? DateTime(2000),
      firstDate: DateTime(1930),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF1F5D26),
              onPrimary: Colors.white,
              onSurface: Color(0xFF1F5D26),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _selectedBirthDate) {
      setState(() => _selectedBirthDate = picked);
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    // Seçimli alanların doğrulanması
    String? missingField;
    if (_selectedBirthDate == null) missingField = 'Doğum Tarihi';
    else if (_selectedGender == null) missingField = 'Cinsiyet';
    else if (_selectedActivityLevel == null) missingField = 'Aktivite Seviyesi';
    else if (_selectedGoal == null) missingField = 'Hedef';

    if (missingField != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Lütfen $missingField alanını doldurun.'),
          backgroundColor: Colors.orange.shade800,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final updatedUser = _getCurrentUserPreview();

      // AI Analizini başlat
      String rawAnalysis = await AIService.getHealthProfileAnalysis(updatedUser);
      
      // AI verilerini ayıkla (varsayılan değerler)
      double aiCalories = updatedUser.calculatedDailyCalories ?? 0;
      double aiProtein = updatedUser.calculatedDailyProtein ?? 0;
      double aiWater = (updatedUser.waterGoal ?? 0) / 1000;
      String aiBmiStatus = updatedUser.bmiStatus;

      final metricsRegExp = RegExp(r'\[METRICS: ({.*?})\]');
      final match = metricsRegExp.firstMatch(rawAnalysis);
      
      String cleanedAnalysis = rawAnalysis;
      if (match != null) {
        try {
          final jsonStr = match.group(1);
          if (jsonStr != null) {
            final Map<String, dynamic> data = jsonDecode(jsonStr);
            aiCalories = (data['calories'] as num).toDouble();
            aiProtein = (data['protein'] as num).toDouble();
            aiWater = (data['water'] as num).toDouble();
            aiBmiStatus = data['bmi_status']?.toString() ?? updatedUser.bmiStatus;
          }
          // Metadata satırını rapordan temizle
          cleanedAnalysis = rawAnalysis.replaceFirst(metricsRegExp, '').trim();
        } catch (e) {
          debugPrint('AI metrik ayrıştırma hatası: $e');
        }
      }

      updatedUser.healthAnalysis = cleanedAnalysis;
      updatedUser.dailyCalorieGoal = aiCalories;
      updatedUser.dailyProteinGoal = aiProtein;
      updatedUser.dailyWaterGoal = aiWater * 1000;
      updatedUser.aiBmiStatus = aiBmiStatus;

      // Hem yerel hem Firebase'e kaydet
      await UserProfileService.instance.saveProfile(updatedUser);

      if (!mounted) return;
      setState(() {
        _user = updatedUser;
        _currentAiAnalysis = cleanedAnalysis;
        _isLoading = false;
      });

      if (mounted) {
        _showNutritionReportDialog(
          updatedUser, 
          aiCalories.toDouble(), 
          aiProtein.toDouble(), 
          aiWater.toDouble()
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Profil oluşturulurken hata: $e')),
      );
    }
  }

  Future<void> _updateAiAnalysis() async {
    setState(() => _isAiLoading = true);
    try {
      final analysis = await AIService.getHealthProfileAnalysis(_getCurrentUserPreview());
      
      if (!mounted) return;
      setState(() {
        _currentAiAnalysis = analysis;
        _isAiLoading = false;
      });
      
      // Auto-save the analysis if user exists
      if (_user != null) {
        final updatedUser = _getCurrentUserPreview();
        await UserProfileService.instance.saveProfile(updatedUser);
        _user = updatedUser;
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isAiLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Analiz oluşturulurken hata: $e')),
      );
    }
  }

  void _showNutritionSummary(User user) {
    final calorieGoal = user.calculatedDailyCalories?.round() ?? 0;
    final proteinGoal = user.calculatedDailyProtein?.round() ?? 0;
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.check_circle_outline, color: Color(0xFF1F5D26)),
            SizedBox(width: 8),
            Text('Profil Kaydedildi'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Günlük Hedefleriniz:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey[700])),
            const SizedBox(height: 12),
            _buildSummaryRow(Icons.local_fire_department, '$calorieGoal kcal', 'Enerji'),
            _buildSummaryRow(Icons.fitness_center, '${proteinGoal}g', 'Protein'),
            const SizedBox(height: 16),
            const Text(
              'Beslenme önerileriniz profilinize göre güncellenmiştir. Harika bir gün dileriz!',
              style: TextStyle(fontSize: 13, height: 1.4),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tamam', style: TextStyle(color: Color(0xFF1F5D26))),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(IconData icon, String value, String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 20, color: const Color(0xFF1F5D26)),
          const SizedBox(width: 8),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 13)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator(color: Color(0xFF1F5D26))));
    }

    final previewUser = _getCurrentUserPreview();

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7F3),
      appBar: AppBar(
        title: const Text('Beslenme Profili', style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: const Color(0xFF1F5D26),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDynamicResultCard(previewUser),
              const SizedBox(height: 12),
              _buildAiAnalysisCard(),
              const SizedBox(height: 24),
              _buildPersonalInfoSection(),
              const SizedBox(height: 16),
              _buildDietarySection(),
              const SizedBox(height: 16),
              _buildActivitySection(),
              const SizedBox(height: 16),
              _buildGoalSection(),
              const SizedBox(height: 32),
              _buildSaveButton(),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAiAnalysisCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF1F5D26).withOpacity(0.1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome, color: Color(0xFF1F5D26), size: 20),
              const SizedBox(width: 8),
              const Text(
                'AI Beslenme Rehberi',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1F5D26),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_currentAiAnalysis != null)
            Text(
              _currentAiAnalysis!,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF4F5D52),
                height: 1.5,
                fontStyle: FontStyle.italic,
              ),
            )
          else
            const Text(
              'Profilinizi analiz ederek size özel sağlık tavsiyeleri almak için yukarıdaki butona basın.',
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey,
                height: 1.5,
              ),
            ),
          const SizedBox(height: 12),
          const Row(
            children: [
              Icon(Icons.info_outline, size: 12, color: Colors.grey),
              SizedBox(width: 4),
              Expanded(
                child: Text(
                  'Bu analiz bilgilendirme amaçlıdır, tıbbi tavsiye yerine geçmez.',
                  style: TextStyle(fontSize: 10, color: Colors.grey),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDynamicResultCard(User user) {
    final calorieGoal = (user.dailyCalorieGoal ?? user.calculatedDailyCalories)?.round() ?? '---';
    final bmi = user.bmi?.toStringAsFixed(1) ?? '---';
    final bmiStatus = user.displayBmiStatus;
    final water = user.waterGoal != null ? '${(user.waterGoal! / 1000).toStringAsFixed(1)}L' : '---';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1F5D26),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1F5D26).withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildMetricItem(
                'Hedef Kalori', 
                '$calorieGoal', 
                'kcal', 
                Icons.local_fire_department,
                isAi: user.dailyCalorieGoal != null,
              ),
              Container(width: 1, height: 40, color: Colors.white24),
              _buildMetricItem(
                'BMI', 
                bmi, 
                bmiStatus, 
                Icons.speed,
                isAi: user.aiBmiStatus != null,
              ),
              Container(width: 1, height: 40, color: Colors.white24),
              _buildMetricItem(
                'Su Hedefi', 
                water, 
                'günlük', 
                Icons.water_drop,
                isAi: user.dailyWaterGoal != null,
              ),
            ],
          ),
          if (user.macros != null) ...[
            const SizedBox(height: 20),
            _buildMacroBar(user.macros!),
          ],
        ],
      ),
    );
  }

  Widget _buildMetricItem(String label, String value, String sub, IconData icon, {bool isAi = false}) {
    return Column(
      children: [
        Stack(
          alignment: Alignment.topRight,
          children: [
            Icon(icon, color: Colors.white70, size: 20),
            if (isAi)
              const Positioned(
                right: -4,
                top: -4,
                child: Icon(Icons.auto_awesome, color: Colors.amberAccent, size: 10),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10)),
        Text(
          sub, 
          style: TextStyle(
            color: isAi ? Colors.amberAccent.withOpacity(0.8) : Colors.white54, 
            fontSize: 10, 
            fontWeight: isAi ? FontWeight.bold : FontWeight.w500
          )
        ),
      ],
    );
  }

  Widget _buildMacroBar(Map<String, double> macros) {
    final total = macros['protein']! + macros['fat']! + macros['carbs']!;
    if (total == 0) return const SizedBox.shrink();
    
    final pWidth = macros['protein']! / total;
    final fWidth = macros['fat']! / total;
    final cWidth = macros['carbs']! / total;

    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            height: 8,
            child: Row(
              children: [
                Expanded(flex: (pWidth * 100).round(), child: Container(color: Colors.orange)),
                Expanded(flex: (fWidth * 100).round(), child: Container(color: Colors.redAccent)),
                Expanded(flex: (cWidth * 100).round(), child: Container(color: Colors.lightBlueAccent)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildMacroLabel('P', Colors.orange, '${macros['protein']!.round()}g'),
            const SizedBox(width: 12),
            _buildMacroLabel('Y', Colors.redAccent, '${macros['fat']!.round()}g'),
            const SizedBox(width: 12),
            _buildMacroLabel('K', Colors.lightBlueAccent, '${macros['carbs']!.round()}g'),
          ],
        )
      ],
    );
  }

  Widget _buildMacroLabel(String label, Color color, String value) {
    return Row(
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text('$label: $value', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w500)),
      ],
    );
  }

  Widget _buildPersonalInfoSection() {
    return _buildSectionCard(
      title: 'Kişisel Bilgiler',
      icon: Icons.person_outline,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _buildTextField(
                  'Boy (cm)',
                  _heightController,
                  '170',
                  TextInputType.number,
                  (value) {
                    if (value == null || value.isEmpty) return null;
                    final h = double.tryParse(value);
                    if (h == null || h < 100 || h > 250) return '100-250 arası';
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildTextField(
                  'Kilo (kg)',
                  _weightController,
                  '70',
                  TextInputType.number,
                  (value) {
                    if (value == null || value.isEmpty) return null;
                    final w = double.tryParse(value);
                    if (w == null || w < 30 || w > 300) return '30-300 arası';
                    return null;
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Doğum Tarihi', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF4F5D52))),
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: _selectDate,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5F7F3),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_today, size: 18, color: Color(0xFF1F5D26)),
                            const SizedBox(width: 8),
                            Text(
                              _selectedBirthDate != null 
                                ? DateFormat('dd/MM/yyyy').format(_selectedBirthDate!) 
                                : 'Seçiniz',
                              style: const TextStyle(fontSize: 14),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Cinsiyet', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF4F5D52))),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _buildGenderButton('male', 'Erkek', Icons.male),
                        const SizedBox(width: 8),
                        _buildGenderButton('female', 'Kadın', Icons.female),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGenderButton(String value, String label, IconData icon) {
    bool isSelected = _selectedGender == value;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _selectedGender = value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF1F5D26) : const Color(0xFFF5F7F3),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isSelected ? const Color(0xFF1F5D26) : Colors.transparent),
          ),
          child: Column(
            children: [
              Icon(icon, size: 18, color: isSelected ? Colors.white : const Color(0xFF1F5D26)),
              Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: isSelected ? Colors.white : const Color(0xFF1F5D26))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDietarySection() {
    return _buildSectionCard(
      title: 'Beslenme Tercihleri',
      icon: Icons.restaurant,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Beslenme Tarzı', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 0,
            children: _dietaryTypes.map((type) {
              return ChoiceChip(
                label: Text(type['label']!),
                selected: _selectedDietaryType == type['value'],
                onSelected: (val) => setState(() => _selectedDietaryType = val ? type['value'] : _selectedDietaryType),
                selectedColor: const Color(0xFF1F5D26),
                labelStyle: TextStyle(color: _selectedDietaryType == type['value'] ? Colors.white : const Color(0xFF1F5D26), fontSize: 12),
                backgroundColor: const Color(0xFFE8F5E8),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          const Text('Alerjiler / Kısıtlamalar', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 0,
            children: _allergyList.map((allergy) {
              final isSelected = _selectedAllergies.contains(allergy);
              return FilterChip(
                label: Text(allergy),
                selected: isSelected,
                onSelected: (val) {
                  setState(() {
                    if (val) _selectedAllergies.add(allergy);
                    else _selectedAllergies.remove(allergy);
                  });
                },
                selectedColor: Colors.orange[100],
                checkmarkColor: Colors.orange[800],
                labelStyle: TextStyle(color: isSelected ? Colors.orange[900] : Colors.grey[700], fontSize: 12),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildActivitySection() {
    return _buildSectionCard(
      title: 'Aktivite Seviyesi',
      icon: Icons.bolt,
      child: Column(
        children: _activityLevels.map((lvl) {
          final isSelected = _selectedActivityLevel == lvl['value'];
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFFE8F5E8) : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: isSelected ? const Color(0xFF1F5D26) : Colors.grey[200]!),
            ),
            child: RadioListTile<String>(
              value: lvl['value']!,
              groupValue: _selectedActivityLevel,
              onChanged: (val) => setState(() => _selectedActivityLevel = val),
              activeColor: const Color(0xFF1F5D26),
              title: Text('${lvl['icon']} ${lvl['label']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              subtitle: Text(lvl['desc']!, style: const TextStyle(fontSize: 12)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildGoalSection() {
    return _buildSectionCard(
      title: 'Hedefiniz',
      icon: Icons.track_changes,
      child: Row(
        children: _goals.map((g) {
          final isSelected = _selectedGoal == g['value'];
          return Expanded(
            child: InkWell(
              onTap: () => setState(() => _selectedGoal = g['value']),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFF1F5D26) : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: isSelected ? const Color(0xFF1F5D26) : Colors.grey[200]!),
                ),
                child: Column(
                  children: [
                    Text(g['icon']!, style: const TextStyle(fontSize: 20)),
                    const SizedBox(height: 4),
                    Text(
                      g['label']!,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: isSelected ? Colors.white : Colors.grey[700]),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSectionCard({required String title, required IconData icon, required Widget child}) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: Colors.grey[200]!)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: const Color(0xFF1F5D26)),
                const SizedBox(width: 8),
                Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1F5D26))),
              ],
            ),
            const Divider(height: 24),
            child,
          ],
        ),
      ),
    );
  }

  Widget _buildTextField(String label, TextEditingController controller, String hint, TextInputType kType, String? Function(String?)? val) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFF4F5D52))),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: kType,
          style: const TextStyle(fontSize: 14),
          decoration: InputDecoration(
            hintText: hint,
            filled: true,
            fillColor: const Color(0xFFF5F7F3),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          validator: val,
        ),
      ],
    );
  }

  Widget _buildSaveButton() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: const Color(0xFF1F5D26).withOpacity(0.3), blurRadius: 10, offset: const Offset(0, 5)),
        ],
      ),
      child: ElevatedButton(
        onPressed: _isLoading ? null : _saveProfile,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF1F5D26),
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 56),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 0,
        ),
        child: _isLoading 
          ? const CircularProgressIndicator(color: Colors.white)
          : const Text('Beslenme profili oluştur', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ),
    );
  }

  void _showNutritionReportDialog(User user, double calories, double protein, double water) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            const Icon(Icons.auto_awesome, color: Color(0xFF1F5D26)),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                'Kişiselleştirilmiş Beslenme Rehberiniz',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1F5D26).withOpacity(0.05),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildDialogMetric('🔥 Kalori', '${calories.round()}'),
                      _buildDialogMetric('💪 Protein', '${protein.round()}g'),
                      _buildDialogMetric('💧 Su', '${water.toStringAsFixed(1)}L'),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  user.healthAnalysis ?? 'Analiz oluşturulurken bir hata oluştu.',
                  style: const TextStyle(height: 1.6, fontSize: 14, color: Color(0xFF4F5D52)),
                ),
                const SizedBox(height: 20),
                const Divider(),
                const SizedBox(height: 10),
                const Text(
                  '⚠️ Bu rehber yapay zeka tarafından oluşturulmuştur ve tıbbi tavsiye niteliği taşımaz.',
                  style: TextStyle(fontSize: 11, color: Colors.grey, fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1F5D26),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Anladım, Uygula'),
          ),
        ],
      ),
    );
  }

  Widget _buildDialogMetric(String label, String value) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF1F5D26))),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ],
    );
  }

  @override
  void dispose() {
    _heightController.dispose();
    _weightController.dispose();
    super.dispose();
  }
}
