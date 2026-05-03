class FoodItem {
  final String id;
  final String name;
  final List<String> alternativeNames;
  final String category;
  final List<String> regions;
  final int servingAmount;
  final String servingUnit;
  final String servingDescription;
  final int caloriesPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatsPer100g;
  final double fiberPer100g;
  final double sugarPer100g;
  final double sodiumMgPer100g;
  final double satFatPer100g;

  FoodItem({
    String? id,
    required this.name,
    List<String>? alternativeNames,
    String? category,
    List<String>? regions,
    int? servingAmount,
    String? servingUnit,
    String? servingDescription,
    required this.caloriesPer100g,
    required this.proteinPer100g,
    required this.carbsPer100g,
    required this.fatsPer100g,
    double? fiberPer100g,
    double? sugarPer100g,
    double? sodiumMgPer100g,
    double? satFatPer100g,
    String? type,
    String? region,
  })  : id = id ?? _slugify(name),
        alternativeNames = List.unmodifiable(alternativeNames ?? const []),
        category = category ?? type ?? 'mixed',
        regions = List.unmodifiable(
          regions ?? (region != null ? [region] : const <String>[]),
        ),
        servingAmount = servingAmount ?? 100,
        servingUnit = servingUnit ?? 'g',
        servingDescription = servingDescription ?? '',
        fiberPer100g = fiberPer100g ?? 0,
        sugarPer100g = sugarPer100g ?? 0,
        sodiumMgPer100g = sodiumMgPer100g ?? 0,
        satFatPer100g = satFatPer100g ?? 0;

  String get type => category;

  String get region => regions.isEmpty ? 'global' : regions.first;

  bool supportsRegion(String candidateRegion) {
    final normalized = candidateRegion.toLowerCase().trim();
    final normalizedRegions = regions.map((value) => value.toLowerCase().trim());
    if (normalizedRegions.isEmpty) {
      return normalized == 'global';
    }
    return normalizedRegions.contains(normalized) ||
        normalizedRegions.contains('global');
  }

  bool get isLikelyVegetarian {
    final searchableText = [
      id,
      name,
      category,
      ...alternativeNames,
    ].join(' ').toLowerCase();
    const nonVegHints = [
      'chicken',
      'steak',
      'egg',
      'beef',
      'pork',
      'mutton',
      'fish',
      'meat',
      'tuna',
      'salmon',
      'shrimp',
      'prawn',
    ];
    return nonVegHints.every((hint) => !searchableText.contains(hint));
  }

  bool matchesQuery(String query) {
    final normalizedQuery = query.toLowerCase().trim();
    return id.toLowerCase() == normalizedQuery ||
        name.toLowerCase() == normalizedQuery ||
        alternativeNames.any(
          (alternativeName) => alternativeName.toLowerCase() == normalizedQuery,
        );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'alternativeNames': alternativeNames,
        'category': category,
        'regions': regions,
        'region': region,
        'type': type,
        'serving': {
          'amount': servingAmount,
          'unit': servingUnit,
          'description': servingDescription,
        },
        'servingAmount': servingAmount,
        'servingUnit': servingUnit,
        'servingDescription': servingDescription,
        'nutritionPer100g': {
          'calories': caloriesPer100g,
          'protein': proteinPer100g,
          'carbs': carbsPer100g,
          'fat': fatsPer100g,
          'fiber': fiberPer100g,
          'sugar': sugarPer100g,
          'sodiumMg': sodiumMgPer100g,
          'satFat': satFatPer100g,
        },
        'caloriesPer100g': caloriesPer100g,
        'proteinPer100g': proteinPer100g,
        'carbsPer100g': carbsPer100g,
        'fatsPer100g': fatsPer100g,
        'fiberPer100g': fiberPer100g,
        'sugarPer100g': sugarPer100g,
        'sodiumMgPer100g': sodiumMgPer100g,
        'satFatPer100g': satFatPer100g,
      };

  static FoodItem fromJson(Map<dynamic, dynamic> json) {
    final name = json['name'] as String;
    final serving = _readMap(json['serving']);
    final nutrition = _readMap(json['nutritionPer100g']);
    final regions = _readStringList(json['regions'] ?? json['region']);
    final alternativeNames = _readStringList(json['alternativeNames']);

    return FoodItem(
      id: json['id'] as String? ?? _slugify(name),
      name: name,
      alternativeNames: alternativeNames,
      category: (json['category'] as String?) ?? (json['type'] as String?) ?? 'mixed',
      regions: regions,
      servingAmount: _readInt(serving['amount'] ?? json['servingAmount'], fallback: 100),
      servingUnit: (serving['unit'] as String?) ?? (json['servingUnit'] as String?) ?? 'g',
      servingDescription: (serving['description'] as String?) ??
          (json['servingDescription'] as String?) ??
          '',
      caloriesPer100g: _readInt(nutrition['calories'] ?? json['caloriesPer100g']),
      proteinPer100g: _readDouble(nutrition['protein'] ?? json['proteinPer100g']),
      carbsPer100g: _readDouble(nutrition['carbs'] ?? json['carbsPer100g']),
      fatsPer100g: _readDouble(nutrition['fat'] ?? json['fatsPer100g']),
      fiberPer100g: _readDouble(nutrition['fiber'] ?? json['fiberPer100g']),
      sugarPer100g: _readDouble(nutrition['sugar'] ?? json['sugarPer100g']),
      sodiumMgPer100g:
          _readDouble(nutrition['sodiumMg'] ?? json['sodiumMgPer100g']),
      satFatPer100g: _readDouble(nutrition['satFat'] ?? json['satFatPer100g']),
    );
  }

  static Map<String, dynamic> _readMap(dynamic value) {
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }
    return <String, dynamic>{};
  }

  static List<String> _readStringList(dynamic value) {
    if (value is List) {
      return value.map((entry) => entry.toString()).toList();
    }
    if (value is String && value.isNotEmpty) {
      return [value];
    }
    return const <String>[];
  }

  static int _readInt(dynamic value, {int fallback = 0}) {
    if (value is num) {
      return value.round();
    }
    return fallback;
  }

  static double _readDouble(dynamic value, {double fallback = 0}) {
    if (value is num) {
      return value.toDouble();
    }
    return fallback;
  }

  static String _slugify(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
  }
}
