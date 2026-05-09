import 'package:hive_flutter/hive_flutter.dart';
import '../models/meal_log.dart';

class MealLogService {
  static const boxName = 'meal_logs';

  Future<void> ensureBoxOpen() async {
    if (!Hive.isBoxOpen(boxName)) await Hive.openBox(boxName);
  }

  Future<void> saveLog(dynamic log) async {
    await ensureBoxOpen();
    final box = Hive.box(boxName);
    String key;
    Map<String, dynamic> payload;
    if (log is MealLog) {
      key = log.date.toIso8601String();
      payload = log.toJson();
    } else if (log is Map) {
      key = log['date'] ?? DateTime.now().toIso8601String();
      payload = Map<String, dynamic>.from(log);
    } else {
      key = DateTime.now().toIso8601String();
      payload = {'date': key, 'raw': log.toString()};
    }
    await box.put(key, payload);
  }

  Future<List<Map<dynamic, dynamic>>> allLogs() async {
    await ensureBoxOpen();
    final box = Hive.box(boxName);
    return box.values.map((v) => Map<dynamic, dynamic>.from(v)).toList();
  }

  Future<int> logCount() async {
    await ensureBoxOpen();
    final box = Hive.box(boxName);
    return box.length;
  }
}
