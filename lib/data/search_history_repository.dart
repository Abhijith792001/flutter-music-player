import 'package:hive_ce/hive_ce.dart';

/// Hive CE storage for search history queries (newest first).
class SearchHistoryRepository {
  static const String boxName = 'search_history';
  static const int maxItems = 15;

  Box<String> get _box => Hive.box<String>(boxName);

  static Future<void> openBox() async {
    if (!Hive.isBoxOpen(boxName)) {
      await Hive.openBox<String>(boxName);
    }
  }

  List<String> getAll() {
    return _box.values.toList().reversed.toList(growable: false);
  }

  Future<void> add(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    final existing = _box.values
        .where((q) => q.toLowerCase() != trimmed.toLowerCase())
        .toList();
    existing.add(trimmed);
    if (existing.length > maxItems) {
      existing.removeRange(0, existing.length - maxItems);
    }
    await _box.clear();
    await _box.addAll(existing);
  }

  Future<void> remove(String query) async {
    final remaining = _box.values
        .where((q) => q.toLowerCase() != query.toLowerCase())
        .toList();
    await _box.clear();
    await _box.addAll(remaining);
  }

  Future<void> clear() async => _box.clear();
}
