class ProgressEntry {
  final DateTime date;
  final double weightKg;
  final int caloriesConsumed;

  ProgressEntry({required this.date, required this.weightKg, required this.caloriesConsumed});

  Map<String, dynamic> toJson() => {
        'date': date.toIso8601String(),
        'weightKg': weightKg,
        'caloriesConsumed': caloriesConsumed,
      };
}
