/// Picture categories an ingredient can use. Built-in ingredients and custom
/// ones share this list, so a user-added "Oat Milk" can wear the dairy art.
class IngredientCategory {
  final String label;
  final String? imagePath;

  const IngredientCategory(this.label, this.imagePath);

  static const List<IngredientCategory> all = [
    IngredientCategory('Dairy', 'assets/ingredients/dairy.webp'),
    IngredientCategory('Meat', 'assets/ingredients/meat.webp'),
    IngredientCategory('Vegetables', 'assets/ingredients/vegetables.webp'),
    IngredientCategory('Fruit', 'assets/ingredients/fruit.webp'),
    IngredientCategory('Berries', 'assets/ingredients/berries.webp'),
    IngredientCategory('Other', null),
  ];

  /// The category whose picture is [imagePath], or "Other" if none match.
  static IngredientCategory forImage(String? imagePath) {
    return all.firstWhere(
      (category) => category.imagePath == imagePath,
      orElse: () => all.last,
    );
  }
}

class PantryItem {
  final String id;
  String name;
  String? imagePath;
  bool inFridge;

  /// Optional "use by" date. Only the calendar day matters; the time part is
  /// always midnight.
  DateTime? expirationDate;

  /// True for ingredients the user typed in themselves.
  final bool isCustom;

  PantryItem({
    required this.id,
    required this.name,
    this.imagePath,
    required this.inFridge,
    this.expirationDate,
    this.isCustom = false,
  });

  /// Whole days from [today] until this item expires. Negative once it has
  /// expired, 0 on the expiration day, null when no date is set.
  int? daysUntilExpiration([DateTime? today]) {
    final date = expirationDate;
    if (date == null) {
      return null;
    }
    final now = today ?? DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = DateTime(date.year, date.month, date.day);
    // Rounding absorbs the extra/missing hour on daylight-saving days.
    return (end.difference(start).inHours / 24).round();
  }

  // Converts the PantryItem into data that can be saved locally.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'imagePath': imagePath,
      'inFridge': inFridge,
      'expirationDate': expirationDate?.toIso8601String(),
      'isCustom': isCustom,
    };
  }

  // Creates a PantryItem from saved data.
  factory PantryItem.fromMap(Map<String, dynamic> map) {
    final savedDate = map['expirationDate'] as String?;
    return PantryItem(
      id: map['id'] as String,
      name: map['name'] as String,
      imagePath: map['imagePath'] as String?,
      inFridge: map['inFridge'] as bool,
      expirationDate: savedDate == null ? null : DateTime.tryParse(savedDate),
      isCustom: map['isCustom'] as bool? ?? false,
    );
  }
}
