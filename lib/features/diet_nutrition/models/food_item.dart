class FoodItem {
  final String name;
  final int caloriesPer100g;
  final double proteinPer100g;
  final double carbsPer100g;
  final double fatsPer100g;
  final String type;
  final String region;

  FoodItem({
    required this.name,
    required this.caloriesPer100g,
    required this.proteinPer100g,
    required this.carbsPer100g,
    required this.fatsPer100g,
    required this.type,
    required this.region,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'caloriesPer100g': caloriesPer100g,
        'proteinPer100g': proteinPer100g,
        'carbsPer100g': carbsPer100g,
        'fatsPer100g': fatsPer100g,
        'type': type,
        'region': region,
      };

  static FoodItem fromJson(Map<dynamic, dynamic> json) => FoodItem(
        name: json['name'] as String,
        caloriesPer100g: json['caloriesPer100g'] as int,
        proteinPer100g: (json['proteinPer100g'] as num).toDouble(),
        carbsPer100g: (json['carbsPer100g'] as num).toDouble(),
        fatsPer100g: (json['fatsPer100g'] as num).toDouble(),
        type: json['type'] as String,
        region: json['region'] as String,
      );
}
