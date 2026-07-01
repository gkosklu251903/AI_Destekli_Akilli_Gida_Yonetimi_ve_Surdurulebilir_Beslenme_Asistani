class Food {
  int? id;
  String userId;
  String name;
  double quantity;
  String unit;
  DateTime expiryDate;
  String category;
  String? barcode;
  String? imagePath;
  String source;
  DateTime dateAdded;
  bool notificationSent;
  String status; // 'pantry', 'consumed', 'wasted'
  double price;
  String? wasteReason; // 'Unutuldu', 'Fazla alındı', 'Beğenilmedi', 'Bozuldu'
  double calories;
  double protein;
  double carbs;
  double fat;
  double fiber;

  Food({
    this.id,
    required this.userId,
    required this.name,
    required this.quantity,
    this.unit = 'adet',
    required this.expiryDate,
    required this.category,
    this.barcode,
    this.imagePath,
    this.source = 'manuel',
    DateTime? dateAdded,
    this.notificationSent = false,
    this.status = 'pantry',
    this.price = 0.0,
    this.wasteReason,
    this.calories = 0.0,
    this.protein = 0.0,
    this.carbs = 0.0,
    this.fat = 0.0,
    this.fiber = 0.0,
  }) : dateAdded = dateAdded ?? DateTime.now();

  int get daysUntilExpiry {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final expiry = DateTime(expiryDate.year, expiryDate.month, expiryDate.day);
    return expiry.difference(today).inDays;
  }

  bool get isExpiringSoon => daysUntilExpiry <= 3 && daysUntilExpiry >= 0;

  bool get isExpired => daysUntilExpiry < 0;

  String get expirationStatus {
    if (isExpired) return 'Süresi Dolmuş';
    if (isExpiringSoon) return '$daysUntilExpiry gün kaldı';
    return 'Güvende';
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'name': name,
      'quantity': quantity,
      'unit': unit,
      'expiryDate': expiryDate.toIso8601String(),
      'category': category,
      'barcode': barcode,
      'imagePath': imagePath,
      'source': source,
      'dateAdded': dateAdded.toIso8601String(),
      'notificationSent': notificationSent ? 1 : 0,
      'status': status,
      'price': price,
      'waste_reason': wasteReason,
      'calories': calories,
      'protein': protein,
      'carbs': carbs,
      'fat': fat,
      'fiber': fiber,
    };
  }

  factory Food.fromMap(Map<String, dynamic> map) {
    return Food(
      id: map['id'],
      userId: map['userId']?.toString() ?? '',
      name: map['name'],
      quantity: (map['quantity'] ?? 0.0).toDouble(),
      unit: map['unit'] ?? 'adet',
      expiryDate: DateTime.parse(map['expiryDate']),
      category: map['category'],
      barcode: map['barcode'],
      imagePath: map['imagePath'],
      source: map['source'] ?? 'manuel',
      dateAdded: map['dateAdded'] != null
          ? DateTime.parse(map['dateAdded'])
          : DateTime.now(),
      notificationSent: map['notificationSent'] == 1,
      status: map['status'] ?? 'pantry',
      price: (map['price'] ?? 0.0).toDouble(),
      wasteReason: map['waste_reason'],
      calories: (map['calories'] ?? 0.0).toDouble(),
      protein: (map['protein'] ?? 0.0).toDouble(),
      carbs: (map['carbs'] ?? 0.0).toDouble(),
      fat: (map['fat'] ?? 0.0).toDouble(),
      fiber: (map['fiber'] ?? 0.0).toDouble(),
    );
  }
}
