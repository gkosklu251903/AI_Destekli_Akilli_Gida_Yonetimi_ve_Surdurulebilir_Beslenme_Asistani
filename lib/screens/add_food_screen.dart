import 'package:flutter/material.dart';
import '../models/food.dart';
import '../services/barcode_service.dart';
import '../services/image_recognition_service.dart';

class AddFoodScreen extends StatefulWidget {
  final String userId;
  final String? initialName;
  final double? initialQuantity;
  final String? initialCategory;

  const AddFoodScreen({
    super.key, 
    required this.userId, 
    this.initialName, 
    this.initialQuantity,
    this.initialCategory,
  });

  @override
  State<AddFoodScreen> createState() => _AddFoodScreenState();
}

class _AddFoodScreenState extends State<AddFoodScreen> {
  final _formKey = GlobalKey<FormState>();
  final _imageService = ImageRecognitionService();
  late TextEditingController _nameController;
  late TextEditingController _quantityController;

  String name = '';
  double quantity = 1.0;
  String unit = 'adet';
  DateTime expiryDate = DateTime.now().add(const Duration(days: 7));
  String category = 'Meyveler';
  String? barcode;
  String? imagePath;
  String source = 'manuel';
  double price = 0.0;
  double calories = 0.0;
  double protein = 0.0;
  double carbs = 0.0;
  double fat = 0.0;
  double fiber = 0.0;

  final List<String> categories = [
    'Meyveler',
    'Sebzeler',
    'Süt Ürünleri',
    'Et',
    'Tahıllar',
    'Diğer',
  ];

  @override
  void initState() {
    super.initState();
    name = widget.initialName ?? '';
    quantity = widget.initialQuantity ?? 1.0;
    
    // Kategori eşleştirme ve doğrulama
    String incomingCat = widget.initialCategory ?? 'Meyveler';
    if (incomingCat == 'Manav') incomingCat = 'Sebzeler';
    if (incomingCat == 'Kasap') incomingCat = 'Et';
    if (incomingCat == 'Şarküteri') incomingCat = 'Süt Ürünleri';
    if (incomingCat == 'Kuru Gıda') incomingCat = 'Tahıllar';
    
    // Eğer hala listede yoksa 'Diğer' yap (Hata önleyici)
    if (!categories.contains(incomingCat)) {
      category = 'Diğer';
    } else {
      category = incomingCat;
    }
    
    _nameController = TextEditingController(text: name);
    _quantityController = TextEditingController(text: quantity.toString());
  }


  Future<void> _recognizeFromImage() async {
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(child: CircularProgressIndicator()),
      );

      final capturedImagePath = await _imageService.takePhotoFromCamera();
      if (!mounted) return;
      Navigator.pop(context);

      if (capturedImagePath != null) {
        setState(() {
          source = 'resim';
          imagePath = capturedImagePath;
        });

        final recognitionResult = await _imageService.analyzeNutritionFromImage(
          capturedImagePath,
        );

        if (recognitionResult != null) {
          setState(() {
            name = recognitionResult['name'] ?? '';
            category = recognitionResult['category'] ?? 'Diğer';
            quantity = (recognitionResult['count'] as num?)?.toDouble() ?? 1.0;
            calories = (recognitionResult['calories'] as num?)?.toDouble() ?? 0.0;
            protein = (recognitionResult['protein'] as num?)?.toDouble() ?? 0.0;
            carbs = (recognitionResult['carbs'] as num?)?.toDouble() ?? 0.0;
            fat = (recognitionResult['fat'] as num?)?.toDouble() ?? 0.0;
            fiber = (recognitionResult['fiber'] as num?)?.toDouble() ?? 0.0;
            
            _nameController.text = name;
            _quantityController.text = quantity.toString();
          });
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Fotoğraf başarıyla kaydedildi. Ürün bilgileri algılandı.',
              ),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 3),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Kamera kullanılamadı. Lütfen tekrar deneyin.'),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Hata: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  void dispose() {
    _imageService.dispose();
    _nameController.dispose();
    _quantityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gıda Ekle'),
        elevation: 0,
        backgroundColor: const Color(0xFF1F5D26),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFE8F5E8), Color(0xFFF5F7F3)],
          ),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            children: [
              // Quick add buttons
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _recognizeFromImage,
                      icon: const Icon(Icons.camera_alt),
                      label: const Text('Fotoğraf Çek'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1F5D26),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Kaynak: ${_getSourceLabel(source)}',
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF6B756B),
                  fontStyle: FontStyle.italic,
                ),
              ),
              const SizedBox(height: 24),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Ürün Bilgileri',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1F5D26),
                        ),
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
                      TextFormField(
                        controller: _nameController,
                        decoration: InputDecoration(
                          hintText: 'Örn: Süt, Domates, Tavuk',
                          filled: true,
                          fillColor: const Color(0xFFF5F7F3),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Lütfen bir isim girin';
                          }
                          return null;
                        },
                        onSaved: (value) => name = value!,
                      ),
                      const SizedBox(height: 18),
                      // Nutritional Information Section
                      ExpansionTile(
                        title: const Text(
                          'Besin Değerleri (Opsiyonel)',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF4F5D52),
                          ),
                        ),
                        leading: const Icon(Icons.analytics_outlined, color: Color(0xFF1F5D26)),
                        childrenPadding: const EdgeInsets.all(12),
                        expandedAlignment: Alignment.topLeft,
                        children: [
                          _buildNutritionalField('Kalori (kcal)', calories, (val) => calories = val),
                          _buildNutritionalField('Protein (g)', protein, (val) => protein = val),
                          _buildNutritionalField('Karbonhidrat (g)', carbs, (val) => carbs = val),
                          _buildNutritionalField('Yağ (g)', fat, (val) => fat = val),
                          _buildNutritionalField('Lif (g)', fiber, (val) => fiber = val),
                        ],
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Miktar ve Birim',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF4F5D52),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextFormField(
                              decoration: InputDecoration(
                                hintText: 'Miktar',
                                filled: true,
                                fillColor: const Color(0xFFF5F7F3),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              controller: _quantityController,
                              validator: (value) {
                                if (value == null ||
                                    double.tryParse(value.replaceAll(',', '.')) == null ||
                                    double.parse(value.replaceAll(',', '.')) <= 0) {
                                  return 'Geçersiz miktar';
                                }
                                return null;
                              },
                              onSaved: (value) => quantity = double.parse(value!.replaceAll(',', '.')),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 1,
                            child: DropdownButtonFormField<String>(
                              value: unit,
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: const Color(0xFFF5F7F3),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              items: ['adet', 'gram', 'kg', 'paket', 'litre'].map((u) {
                                return DropdownMenuItem(value: u, child: Text(u));
                              }).toList(),
                              onChanged: (value) => setState(() => unit = value!),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Fiyat (TL)',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF4F5D52),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        decoration: InputDecoration(
                          hintText: 'Fiyat girin (Örn: 25.50)',
                          filled: true,
                          fillColor: const Color(0xFFF5F7F3),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          prefixText: '₺ ',
                        ),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        validator: (value) {
                          if (value != null &&
                              value.isNotEmpty &&
                              double.tryParse(value.replaceAll(',', '.')) ==
                                  null) {
                            return 'Lütfen geçerli bir fiyat girin';
                          }
                          return null;
                        },
                        onSaved: (value) {
                          if (value != null && value.isNotEmpty) {
                            price = double.parse(value.replaceAll(',', '.'));
                          } else {
                            price = 0.0;
                          }
                        },
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Son Kullanma Tarihi',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF4F5D52),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5F7F3),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE0E8E0)),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              expiryDate.toLocal().toString().split(' ')[0],
                              style: const TextStyle(
                                fontSize: 14,
                                color: Color(0xFF4F5D52),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: expiryDate,
                                  firstDate: DateTime.now(),
                                  lastDate: DateTime.now().add(
                                    const Duration(days: 730),
                                  ),
                                );
                                if (picked != null) {
                                  setState(() {
                                    expiryDate = picked;
                                  });
                                }
                              },
                              icon: const Icon(Icons.calendar_today),
                              label: const Text('Değiştir'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Kategori',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF4F5D52),
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: category,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: const Color(0xFFF5F7F3),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        items: categories.map((cat) {
                          return DropdownMenuItem(value: cat, child: Text(cat));
                        }).toList(),
                        onChanged: (value) => setState(() => category = value!),
                      ),
                      const SizedBox(height: 28),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () {
                            if (_formKey.currentState!.validate()) {
                              _formKey.currentState!.save();
                              final food = Food(
                                userId: widget.userId,
                                name: name,
                                quantity: quantity,
                                unit: unit,
                                expiryDate: expiryDate,
                                category: category,
                                barcode: barcode,
                                imagePath: imagePath,
                                source: source,
                                price: price,
                                calories: calories,
                                protein: protein,
                                carbs: carbs,
                                fat: fat,
                                fiber: fiber,
                              );
                              Navigator.pop(context, food);
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1F5D26),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text(
                            'Kaydet',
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
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _getSourceLabel(String source) {
    switch (source) {
      case 'resim':
        return '📷 Fotoğraf Tanıması';
      default:
        return '✏️ Manuel Girdi';
    }
  }

  Widget _buildNutritionalField(String label, double initialValue, Function(double) onSaved) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(
        children: [
          Expanded(flex: 2, child: Text(label, style: const TextStyle(fontSize: 13))),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: TextFormField(
              initialValue: initialValue == 0 ? '' : initialValue.toStringAsFixed(1),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: const Color(0xFFF5F7F3),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
              ),
              onSaved: (value) {
                if (value != null && value.isNotEmpty) {
                  onSaved(double.parse(value.replaceAll(',', '.')));
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}
