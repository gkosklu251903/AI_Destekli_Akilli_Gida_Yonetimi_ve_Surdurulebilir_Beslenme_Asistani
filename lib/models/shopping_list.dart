import 'package:intl/intl.dart';

class ShoppingListItem {
  int? id;
  int? shoppingListId;
  String itemName;
  double quantity;
  String unit; // 'kg', 'litre', 'pieces', 'package', etc.
  String? category;
  bool? isChecked;
  String reason; // 'meal_plan', 'pantry_missing', 'expiring_soon'
  double price;

  ShoppingListItem({
    this.id,
    this.shoppingListId,
    required this.itemName,
    required this.quantity,
    required this.unit,
    this.category,
    this.isChecked = false,
    required this.reason,
    this.price = 0.0,
  });

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'id': id,
      'itemName': itemName,
      'quantity': quantity,
      'unit': unit,
      'category': category,
      'isChecked': (isChecked ?? false) ? 1 : 0,
      'reason': reason,
      'price': price,
    };
    if (shoppingListId != null) {
      map['shoppingListId'] = shoppingListId;
    }
    return map;
  }

  factory ShoppingListItem.fromMap(Map<String, dynamic> map) {
    return ShoppingListItem(
      id: map['id'],
      shoppingListId: map['shoppingListId'],
      itemName: map['itemName'],
      quantity: map['quantity'],
      unit: map['unit'],
      category: map['category'],
      isChecked: map['isChecked'] == 1,
      reason: map['reason'],
      price: (map['price'] ?? 0.0).toDouble(),
    );
  }
}

class ShoppingList {
  int? id;
  String userId;
  DateTime generatedDate;
  DateTime forWeekStarting;
  List<ShoppingListItem> items;
  double? estimatedBudget;
  double budgetGoal;
  bool isActive;

  ShoppingList({
    this.id,
    required this.userId,
    DateTime? generatedDate,
    required this.forWeekStarting,
    required this.items,
    this.estimatedBudget,
    this.budgetGoal = 1000.0,
    this.isActive = true,
  }) : generatedDate = generatedDate ?? DateTime.now();

  // Get items grouped by category
  Map<String, List<ShoppingListItem>> get itemsByCategory {
    final grouped = <String, List<ShoppingListItem>>{};
    for (var item in items) {
      final category = item.category ?? 'Diğer';
      grouped.putIfAbsent(category, () => []);
      grouped[category]!.add(item);
    }
    return grouped;
  }

  // Get unchecked items count
  int get uncheckedItemsCount {
    return items.where((item) => item.isChecked == false).length;
  }

  // Get checked items count
  int get checkedItemsCount {
    return items.where((item) => item.isChecked == true).length;
  }

  String get weekString {
    final endDate = forWeekStarting.add(const Duration(days: 6));
    final formatter = DateFormat('d MMMM', 'tr_TR');
    return '${formatter.format(forWeekStarting)} - ${formatter.format(endDate)}';
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'generatedDate': generatedDate.toIso8601String(),
      'forWeekStarting': forWeekStarting.toIso8601String(),
      'estimatedBudget': estimatedBudget,
      'budgetGoal': budgetGoal,
      'isActive': isActive ? 1 : 0,
    };
  }

  factory ShoppingList.fromMap(Map<String, dynamic> map) {
    return ShoppingList(
      id: map['id'],
      userId: map['userId']?.toString() ?? '',
      generatedDate: DateTime.parse(map['generatedDate']),
      forWeekStarting: DateTime.parse(map['forWeekStarting']),
      items: [],
      estimatedBudget: map['estimatedBudget'],
      budgetGoal: (map['budgetGoal'] ?? 1000.0).toDouble(),
      isActive: map['isActive'] == 1,
    );
  }
}
