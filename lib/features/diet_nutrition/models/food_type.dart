enum FoodType {
  protein,
  carb,
  fat,
  mixed,
  fruit,
  dairy,
  vegetable,
}

extension FoodTypeX on FoodType {
  String toValue() {
    return toString().split('.').last;
  }

  static FoodType fromString(String s) {
    final value = s.toLowerCase();
    switch (value) {
      case 'protein':
        return FoodType.protein;
      case 'carb':
        return FoodType.carb;
      case 'fat':
        return FoodType.fat;
      case 'mixed':
        return FoodType.mixed;
      case 'fruit':
        return FoodType.fruit;
      case 'dairy':
        return FoodType.dairy;
      case 'vegetable':
        return FoodType.vegetable;
      default:
        return FoodType.mixed;
    }
  }
}
