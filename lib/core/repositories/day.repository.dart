import 'package:hive_flutter/adapters.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/models/day.model.dart';
import 'package:performance_tracker/core/models/food.model.dart';
import 'package:performance_tracker/core/sync/sync_store.dart';
import 'package:performance_tracker/db.dart';
import 'package:performance_tracker/src/features/Nutrition/repositories/food.repository.dart';

/// The user's food log, kept on the device (synced through `/datasync`).
///
/// One record per date (key `yyyy-MM-dd`) with all five meals. A logged
/// food stores its food's local key (`_foodKey`), the serving's name and the
/// quantity of servings, plus a device-local id (`_localId`, the app's
/// [Food.loggedFoodId]).
class DayRepository {
  final store = SyncBox(SyncCollection.days);
  final _foods = SyncBox(SyncCollection.foods);

  /// How many days before a date [suggestFoods] looks at.
  static const suggestionDays = 5;

  /// The day for [date]; an unsaved empty day (id 0) if nothing is stored.
  Future<Day> getDay(DateTime date) async {
    final r = store.get(apiDate(date));
    return r == null ? Day(dayTime: _dateOnly(date)) : _dayFromRecord(r);
  }

  /// Stored days from [from] to [to] (inclusive), oldest first. Dates with
  /// nothing stored are left out.
  Future<List<Day>> getDays(DateTime from, DateTime to) async {
    final fromKey = apiDate(from);
    final toKey = apiDate(to);
    final keys = store.keys.cast<String>().where((k) => k.compareTo(fromKey) >= 0 && k.compareTo(toKey) <= 0).toList()
      ..sort();
    return [for (final k in keys) _dayFromRecord(store.get(k)!)];
  }

  /// The active foods eaten in [mealCode] over the [suggestionDays] days
  /// before [date], most recently eaten first, each with the amount last
  /// logged; or, when there are none, the first [pageLimit] active foods of
  /// the catalog at 100 g.
  Future<List<Food>> suggestFoods(DateTime date, MealCode mealCode) async {
    final suggestions = <int, Food>{}; // by food key, most recent first
    for (var i = 1; i <= suggestionDays; i++) {
      final r = store.get(apiDate(date.subtract(Duration(days: i))));
      if (r == null) continue;
      final meal = _meals(r).where((m) => m['mealCode'] == mealCode.value).firstOrNull;
      if (meal == null) continue;
      for (final lf in asJsonList(meal['loggedFoods']).reversed) {
        final foodKey = lf['_foodKey'] as int;
        if (suggestions.containsKey(foodKey)) continue;
        final food = _foods.get(foodKey);
        if (food == null || food['active'] != true) continue;
        suggestions[foodKey] = FoodRepository.foodFromRecord(foodKey, food, grams: _grams(food, lf));
      }
    }
    if (suggestions.isNotEmpty) return suggestions.values.take(pageLimit).toList();
    final catalog = await locator<FoodRepository>().getFoods();
    return catalog.items;
  }

  /// Logs [quantity] servings of [servingId] (a local serving id, see
  /// [FoodRepository.servingLocalId]) in [mealCode] on [date], creating the
  /// day if needed. Returns the logged food.
  Future<Food> addLoggedFood(
    DateTime date,
    MealCode mealCode,
    int servingId,
    double quantity,
  ) async {
    final (foodKey, servingName) = _serving(servingId);
    final key = apiDate(date);
    final r = store.get(key) ?? _newDay(key);
    final logged = <String, dynamic>{
      'clientId': newClientId(),
      'id': 0,
      '_localId': await nextLocalId(),
      '_foodKey': foodKey,
      'servingName': servingName,
      'quantity': quantity,
    };
    final meal = _meals(r).firstWhere((m) => m['mealCode'] == mealCode.value);
    (meal['loggedFoods'] as List).add(logged);
    await store.put(key, r);
    return _loggedFood(logged)!;
  }

  Future<Food> updateLoggedFood(
    int loggedFoodId,
    int servingId,
    double quantity,
  ) async {
    final (key, r, lf) = _findLogged(loggedFoodId);
    final (foodKey, servingName) = _serving(servingId);
    lf['_foodKey'] = foodKey;
    lf['servingName'] = servingName;
    lf['quantity'] = quantity;
    await store.put(key, r);
    return _loggedFood(lf)!;
  }

  Future<void> deleteLoggedFood(int loggedFoodId) async {
    final (key, r, lf) = _findLogged(loggedFoodId);
    for (final meal in _meals(r)) {
      (meal['loggedFoods'] as List).removeWhere((x) => x['_localId'] == lf['_localId']);
    }
    await store.put(key, r);
  }

  // -------------------------------------------------------------------------
  // Sync
  // -------------------------------------------------------------------------

  /// Days changed on the device after [since], as upload records (all five
  /// meals, logged foods pointing at their food by `{clientId, id}`).
  List<Map<String, dynamic>> pendingRecords(DateTime? since) => [
    for (final e in store.changedAfter(since))
      {
        'date': e.key,
        'meals': [
          for (final m in _meals(e.value))
            {
              'mealCode': m['mealCode'],
              'order': m['order'],
              'loggedFoods': [
                for (final lf in asJsonList(m['loggedFoods']))
                  if (_foods.refTo(lf['_foodKey']) case final food?)
                    {
                      'clientId': lf['clientId'],
                      'id': lf['id'] ?? 0,
                      'food': food,
                      'servingName': lf['servingName'],
                      'quantity': lf['quantity'],
                    },
              ],
            },
        ],
      },
  ];

  /// Applies days from sync-down (after foods, which they point at). A day
  /// changed on the device after [since] keeps its local version.
  Future<void> applyDown(List<Map<String, dynamic>> records, DateTime? since) async {
    for (final rec in records) {
      final key = rec['date'] as String;
      final local = store.get(key);
      if (local != null && isChangedAfter(local, since)) continue;
      // Keep the local ids of logged foods the device already has.
      final localIds = <String, int>{
        if (local != null)
          for (final m in _meals(local))
            for (final lf in asJsonList(m['loggedFoods'])) lf['clientId'] as String: lf['_localId'] as int,
      };
      final meals = [];
      for (final m in asJsonList(rec['meals'])) {
        final logged = [];
        for (final lf in asJsonList(m['loggedFoods'])) {
          final foodKey = _foods.keyOfRef(lf['food'] as Map<String, dynamic>?);
          if (foodKey == null) continue; // food not on the device
          final clientId = lf['clientId'] as String? ?? newClientId();
          logged.add({
            'clientId': clientId,
            'id': lf['id'],
            '_localId': localIds[clientId] ?? await nextLocalId(),
            '_foodKey': foodKey,
            'servingName': lf['servingName'],
            'quantity': lf['quantity'],
          });
        }
        meals.add({'mealCode': m['mealCode'], 'order': m['order'], 'loggedFoods': logged});
      }
      await store.put(key, {'date': key, 'id': rec['id'], 'meals': meals}, touch: false);
    }
  }

  // -------------------------------------------------------------------------
  // Mapping
  // -------------------------------------------------------------------------

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// A day record with five empty meals.
  static Map<String, dynamic> _newDay(String key) => {
    'date': key,
    'id': 0,
    'meals': [
      for (final code in MealCode.values)
        {'mealCode': code.value, 'order': code.index, 'loggedFoods': []},
    ],
  };

  static List<Map<String, dynamic>> _meals(Map<String, dynamic> r) => asJsonList(r['meals']);

  /// The food key and serving name of local serving id [servingId].
  (int, String) _serving(int servingId) {
    final foodKey = servingId ~/ 1000;
    final food = _foods.get(foodKey);
    final servings = food == null ? const [] : asJsonList(food['servings']);
    final index = servingId % 1000;
    if (index >= servings.length) {
      throw ApiException(code: ApiException.badResponse, message: 'Unknown serving');
    }
    return (foodKey, servings[index]['servingsName'] as String);
  }

  /// The day record, its key and the logged food with local id [id].
  (String, Map<String, dynamic>, Map<String, dynamic>) _findLogged(int id) {
    for (final e in store.entries) {
      for (final m in _meals(e.value)) {
        for (final lf in asJsonList(m['loggedFoods'])) {
          if (lf['_localId'] == id) return (e.key as String, e.value, lf);
        }
      }
    }
    throw ApiException(code: ApiException.badResponse, message: 'Logged food not found');
  }

  /// Grams eaten in logged food [lf] of [food].
  static double _grams(Map<String, dynamic> food, Map<String, dynamic> lf) {
    final serving = asJsonList(food['servings']).where((s) => s['servingsName'] == lf['servingName']).firstOrNull;
    return toDouble(lf['quantity']) * toDouble(serving?['inGrams'] ?? 1);
  }

  /// Logged food [lf] as an app food scaled to the amount eaten, or null if
  /// its food isn't on the device.
  Food? _loggedFood(Map<String, dynamic> lf) {
    final foodKey = lf['_foodKey'] as int;
    final food = _foods.get(foodKey);
    if (food == null) return null;
    return FoodRepository.foodFromRecord(foodKey, food, grams: _grams(food, lf))
      ..loggedFoodId = lf['_localId'] as int;
  }

  Day _dayFromRecord(Map<String, dynamic> r) {
    final meals = <Meal>[];
    for (final m in _meals(r)) {
      final code = MealCode.fromValue(m['mealCode'] as String?) ?? MealCode.breakFast;
      final foods = [
        for (final lf in asJsonList(m['loggedFoods']))
          if (_loggedFood(lf) case final food?) food,
      ];
      meals.add(Meal(
        mealName: code.displayName,
        mealCode: code,
        order: m['order'] as int? ?? code.index,
        foods: foods,
        calories: foods.fold<double>(0, (sum, f) => sum + f.macros.calories),
      ));
    }
    meals.sort((a, b) => a.order.compareTo(b.order));
    // Any non-zero id marks a stored day; the app doesn't use its value.
    return Day(id: -1, dayTime: parseApiDate(r['date'] as String), meals: meals);
  }
}

/// AI comments on days. They stay on the device (never sent to the backend),
/// keyed by the day's DATE_KEY.
class DayCommentsRepository {
  final _box = Hive.box<DayComments>(Collections.dayComments.value);

  DayComments? get(String dateKey) => _box.get(dateKey);

  Future<void> put(String dateKey, DayComments comments) async {
    await _box.put(dateKey, comments);
  }

  Future<void> clearAll() async {
    await _box.clear();
  }
}
