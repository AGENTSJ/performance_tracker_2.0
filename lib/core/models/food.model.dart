import 'package:hive/hive.dart';
import 'package:performance_tracker/core/api/api_client.dart';

part 'generated/food.model.g.dart';

/// A named portion of a food, e.g. "1 cup" = 240 g. Every backend food has a
/// "grams" serving (1 g), which the app logs with.
class FoodServing {
  static const gramsName = 'grams';

  /// Backend id; 0 for a serving not saved yet (e.g. from AI generation).
  final int id;
  final String name;
  final double inGrams;

  const FoodServing({required this.id, required this.name, required this.inGrams});

  factory FoodServing.fromApi(Map<String, dynamic> json) => FoodServing(
    id: json['id'] as int,
    name: json['servingsName'] as String,
    inGrams: toDouble(json['inGrams']),
  );
}

/// A food, either from the catalog or as logged in a meal.
///
/// [macros] and [micros] are for [quantity] (grams) of the food: a catalog
/// food is 100 g; a logged food is the amount eaten, so its macros are what
/// was eaten.
class Food {
  /// Catalog id; null for a food not saved yet.
  final int? id;

  /// Owner; null for an app default food.
  final int? userId;
  final String name;
  final MacroNutrients macros;
  final MicroNutrients micros;
  final MeasuredUnit quantity;
  final String? imageUrl;
  final List<FoodServing> servings;

  /// Id of the logged-food entry when this food is part of a meal.
  int? loggedFoodId;

  /// For a server food not stored on the device yet (a server search
  /// result, [id] null): its API JSON, which FoodRepository.importServerFood
  /// stores before the food is logged.
  Map<String, dynamic>? serverJson;

  Food({
    this.id,
    this.userId,
    required this.name,
    required this.macros,
    required this.micros,
    required this.quantity,
    this.imageUrl,
    required this.servings,
    this.loggedFoodId,
    this.serverJson,
  });

  /// True for an app default food, which users can't delete.
  bool get isDefault => id != null && userId == null;

  /// The 1 g serving the app logs with.
  int? get gramsServingId => servings
      .where((s) => s.name == FoodServing.gramsName)
      .map((s) => s.id)
      .firstOrNull;

  /// A copy with its own macros, micros and quantity, not tied to any logged
  /// entry (so it can be logged again).
  Food clone({
    String? name,
    MacroNutrients? macros,
    MicroNutrients? micros,
    MeasuredUnit? quantity,
  }) {
    return Food(
      id: id,
      userId: userId,
      name: name ?? this.name,
      macros: macros ?? this.macros.clone(),
      micros: micros ?? this.micros.clone(),
      quantity: quantity ?? this.quantity.clone(),
      imageUrl: imageUrl,
      servings: servings,
      serverJson: serverJson,
    );
  }

  /// This server search result as a food that isn't on the device yet: no
  /// [id], with [json] (its API JSON) kept for importing it.
  Food asRemote(Map<String, dynamic> json) => Food(
    userId: userId,
    name: name,
    macros: macros,
    micros: micros,
    quantity: quantity,
    imageUrl: imageUrl,
    servings: servings,
    serverJson: json,
  );

  /// Whether this is a server food not stored on the device yet.
  bool get isRemote => id == null && serverJson != null;

  /// A catalog food from the API. Nutrients there are per 100 g.
  factory Food.fromApi(Map<String, dynamic> json) =>
      _fromApi(json, grams: 100);

  /// A food stored on the device, given in the API's JSON shape (nutrients
  /// per 100 g), scaled to [grams].
  factory Food.fromStored(Map<String, dynamic> json, {double grams = 100}) =>
      _fromApi(json, grams: grams);

  /// A logged food from the API: `{id, quantity, serving, food}`. Its
  /// nutrients are scaled to the grams eaten.
  factory Food.fromLoggedApi(Map<String, dynamic> json) {
    final serving = FoodServing.fromApi(json['serving'] as Map<String, dynamic>);
    final grams = toDouble(json['quantity']) * serving.inGrams;
    return _fromApi(json['food'] as Map<String, dynamic>, grams: grams)
      ..loggedFoodId = json['id'] as int;
  }

  /// A meal suggestion from the API: `{food, lastServing, lastQuantity}`.
  /// Its amount is what was logged last time in that meal, or 100 g when it
  /// comes from the catalog (lastServing and lastQuantity null).
  factory Food.fromSuggestionApi(Map<String, dynamic> json) {
    final lastServing = json['lastServing'] as Map<String, dynamic>?;
    final lastQuantity = json['lastQuantity'];
    var grams = 100.0;
    if (lastServing != null && lastQuantity != null) {
      grams = toDouble(lastQuantity) * FoodServing.fromApi(lastServing).inGrams;
    }
    return _fromApi(json['food'] as Map<String, dynamic>, grams: grams);
  }

  static Food _fromApi(Map<String, dynamic> json, {required double grams}) {
    final factor = grams / 100;
    final macroValues = {
      for (final m in asJsonList(json['macros']))
        m['nutrient'] as String: toDouble(m['value']) * factor,
    };
    final micros = MicroNutrients.fromCodes({
      for (final m in asJsonList(json['micros']))
        m['nutrient'] as String: MeasuredUnit(
          value: toDouble(m['value']) * factor,
          unit: m['unit'] as String,
        ),
    });
    return Food(
      id: json['id'] as int,
      userId: json['userId'] as int?,
      name: json['name'] as String,
      imageUrl: json['imageUrl'] as String?,
      macros: MacroNutrients(
        macroValues['protein'] ?? 0,
        macroValues['carbohydrate'] ?? 0,
        macroValues['fat'] ?? 0,
        macroValues['fiber'] ?? 0,
        0,
      ),
      micros: micros,
      quantity: MeasuredUnit(value: grams, unit: 'g'),
      servings: asJsonList(json['servings']).map(FoodServing.fromApi).toList(),
    );
  }

  /// Body for `POST /nutrition/foods`: nutrients normalised to 100 g, micros
  /// in the unit the backend requires for each.
  Map<String, dynamic> toCreateRequest() {
    final grams = quantity.value > 0 ? quantity.value : 100;
    final factor = 100 / grams;
    double round(double v) => double.parse((v * factor).toStringAsFixed(4));
    return {
      'name': name.trim(),
      'imageUrl': imageUrl,
      'servings': [
        for (final s in servings)
          if (s.name.trim().isNotEmpty &&
              s.name.trim().toLowerCase() != FoodServing.gramsName &&
              s.inGrams > 0)
            {'servingsName': s.name.trim(), 'inGrams': s.inGrams},
      ],
      'macros': [
        {'nutrient': 'protein', 'value': round(macros.protein.clampMin)},
        {'nutrient': 'carbohydrate', 'value': round(macros.carbohydrate.clampMin)},
        {'nutrient': 'fat', 'value': round(macros.fat.clampMin)},
        {'nutrient': 'fiber', 'value': round(macros.fiber.clampMin)},
      ],
      'micros': [
        for (final e in micros.byCode.entries)
          if (e.value != null)
            if (MeasuredUnit.convert(e.value!, MicroNutrients.unitOf[e.key]!)
                case final value?)
              {
                'nutrient': e.key,
                'unit': MicroNutrients.unitOf[e.key],
                'value': round(value.clampMin),
              },
      ],
    };
  }
}

extension on double {
  /// NaN and negatives (which the backend rejects) become 0.
  double get clampMin => isNaN || this < 0 ? 0 : this;
}

/// Stored locally inside AI diet comments, so it keeps its Hive adapter.
@HiveType(typeId: 1)
class MacroNutrients {
  @HiveField(0)
  double protein;

  @HiveField(1)
  double fat;

  @HiveField(2)
  double carbohydrate;

  @HiveField(3)
  double fiber;

  @HiveField(4)
  late double calories;

  MacroNutrients(
    this.protein,
    this.carbohydrate,
    this.fat,
    this.fiber,
    double calories,
  ) {
    this.calories = protein * 4 + carbohydrate * 4 + fat * 9;
  }

  MacroNutrients clone() {
    return MacroNutrients(
      this.protein,
      this.carbohydrate,
      this.fat,
      this.fiber,
      this.calories,
    );
  }

  Map<String, dynamic> toJson() => {
    'protein': protein,
    'fat': fat,
    'carbohydrate': carbohydrate,
    'fiber': fiber,
    'calories': calories,
  };

  factory MacroNutrients.fromJson(Map<String, dynamic> json) => MacroNutrients(
    toDouble(json['protein']),
    toDouble(json['carbohydrate']),
    toDouble(json['fat']),
    toDouble(json['fiber']),
    toDouble(json['calories']),
  );
}

class MicroNutrients {
  MeasuredUnit? vitaminA;
  MeasuredUnit? vitaminC;
  MeasuredUnit? vitaminD;
  MeasuredUnit? vitaminE;
  MeasuredUnit? vitaminK;
  MeasuredUnit? thiamin; // Vitamin B1
  MeasuredUnit? riboflavin; // Vitamin B2
  MeasuredUnit? niacin; // Vitamin B3
  MeasuredUnit? vitaminB6;
  MeasuredUnit? folate; // Vitamin B9
  MeasuredUnit? vitaminB12;
  MeasuredUnit? pantothenicAcid; // Vitamin B5
  MeasuredUnit? biotin; // Vitamin B7
  MeasuredUnit? calcium;
  MeasuredUnit? iron;
  MeasuredUnit? magnesium;
  MeasuredUnit? phosphorus;
  MeasuredUnit? potassium;
  MeasuredUnit? sodium;
  MeasuredUnit? zinc;
  MeasuredUnit? copper;
  MeasuredUnit? manganese;
  MeasuredUnit? selenium;
  MeasuredUnit? iodine;
  MeasuredUnit? chromium;
  MeasuredUnit? molybdenum;
  MeasuredUnit? fluoride;
  MeasuredUnit? chloride;

  /// Display name -> value.
  late Map<String, MeasuredUnit?> microMap;

  MicroNutrients({
    this.vitaminA,
    this.vitaminC,
    this.vitaminD,
    this.vitaminE,
    this.vitaminK,
    this.thiamin,
    this.riboflavin,
    this.niacin,
    this.vitaminB6,
    this.folate,
    this.vitaminB12,
    this.pantothenicAcid,
    this.biotin,
    this.calcium,
    this.iron,
    this.magnesium,
    this.phosphorus,
    this.potassium,
    this.sodium,
    this.zinc,
    this.copper,
    this.manganese,
    this.selenium,
    this.iodine,
    this.chromium,
    this.molybdenum,
    this.fluoride,
    this.chloride,
  }) : microMap = {
         'Vitamin A': vitaminA,
         'Vitamin C': vitaminC,
         'Vitamin D': vitaminD,
         'Vitamin E': vitaminE,
         'Vitamin K': vitaminK,
         'Thiamin': thiamin,
         'Riboflavin': riboflavin,
         'Niacin': niacin,
         'Vitamin B6': vitaminB6,
         'Folate': folate,
         'Vitamin B12': vitaminB12,
         'Pantothenic Acid': pantothenicAcid,
         'Biotin': biotin,
         'Calcium': calcium,
         'Iron': iron,
         'Magnesium': magnesium,
         'Phosphorus': phosphorus,
         'Potassium': potassium,
         'Sodium': sodium,
         'Zinc': zinc,
         'Copper': copper,
         'Manganese': manganese,
         'Selenium': selenium,
         'Iodine': iodine,
         'Chromium': chromium,
         'Molybdenum': molybdenum,
         'Fluoride': fluoride,
         'Chloride': chloride,
       };

  /// Builds micros from backend nutrient codes (`vitaminA`, `iron`, ...).
  factory MicroNutrients.fromCodes(Map<String, MeasuredUnit?> byCode) =>
      MicroNutrients(
        vitaminA: byCode['vitaminA'],
        vitaminC: byCode['vitaminC'],
        vitaminD: byCode['vitaminD'],
        vitaminE: byCode['vitaminE'],
        vitaminK: byCode['vitaminK'],
        thiamin: byCode['thiamin'],
        riboflavin: byCode['riboflavin'],
        niacin: byCode['niacin'],
        vitaminB6: byCode['vitaminB6'],
        folate: byCode['folate'],
        vitaminB12: byCode['vitaminB12'],
        pantothenicAcid: byCode['pantothenicAcid'],
        biotin: byCode['biotin'],
        calcium: byCode['calcium'],
        iron: byCode['iron'],
        magnesium: byCode['magnesium'],
        phosphorus: byCode['phosphorus'],
        potassium: byCode['potassium'],
        sodium: byCode['sodium'],
        zinc: byCode['zinc'],
        copper: byCode['copper'],
        manganese: byCode['manganese'],
        selenium: byCode['selenium'],
        iodine: byCode['iodine'],
        chromium: byCode['chromium'],
        molybdenum: byCode['molybdenum'],
        fluoride: byCode['fluoride'],
        chloride: byCode['chloride'],
      );

  /// Backend nutrient code -> value.
  Map<String, MeasuredUnit?> get byCode => {
    'vitaminA': vitaminA,
    'vitaminC': vitaminC,
    'vitaminD': vitaminD,
    'vitaminE': vitaminE,
    'vitaminK': vitaminK,
    'thiamin': thiamin,
    'riboflavin': riboflavin,
    'niacin': niacin,
    'vitaminB6': vitaminB6,
    'folate': folate,
    'vitaminB12': vitaminB12,
    'pantothenicAcid': pantothenicAcid,
    'biotin': biotin,
    'calcium': calcium,
    'iron': iron,
    'magnesium': magnesium,
    'phosphorus': phosphorus,
    'potassium': potassium,
    'sodium': sodium,
    'zinc': zinc,
    'copper': copper,
    'manganese': manganese,
    'selenium': selenium,
    'iodine': iodine,
    'chromium': chromium,
    'molybdenum': molybdenum,
    'fluoride': fluoride,
    'chloride': chloride,
  };

  /// The unit the backend stores each micro in (same as [microRDA]).
  static const Map<String, String> unitOf = {
    'vitaminA': 'mcg',
    'vitaminC': 'mg',
    'vitaminD': 'mcg',
    'vitaminE': 'mg',
    'vitaminK': 'mcg',
    'thiamin': 'mg',
    'riboflavin': 'mg',
    'niacin': 'mg',
    'vitaminB6': 'mg',
    'folate': 'mcg',
    'vitaminB12': 'mcg',
    'pantothenicAcid': 'mg',
    'biotin': 'mcg',
    'calcium': 'mg',
    'iron': 'mg',
    'magnesium': 'mg',
    'phosphorus': 'mg',
    'potassium': 'mg',
    'sodium': 'mg',
    'zinc': 'mg',
    'copper': 'mg',
    'manganese': 'mg',
    'selenium': 'mcg',
    'iodine': 'mcg',
    'chromium': 'mcg',
    'molybdenum': 'mcg',
    'fluoride': 'mcg',
    'chloride': 'mg',
  };

  MicroNutrients clone() {
    return MicroNutrients.fromCodes(
      byCode.map((code, value) => MapEntry(code, value?.clone())),
    );
  }

  Map<String, dynamic> toJson() =>
      byCode.map((code, value) => MapEntry(code, value?.toJson()));

  factory MicroNutrients.fromJson(Map<String, dynamic> json) =>
      MicroNutrients.fromCodes(
        json.map(
          (code, value) => MapEntry(
            code,
            value == null
                ? null
                : MeasuredUnit.fromJson(value as Map<String, dynamic>),
          ),
        ),
      );

  static final Map<String, MeasuredUnit> microRDA = {
    // Vitamins
    'Vitamin A': MeasuredUnit(value: 900.0, unit: 'mcg'),
    'Vitamin C': MeasuredUnit(value: 90.0, unit: 'mg'),
    'Vitamin D': MeasuredUnit(value: 15.0, unit: 'mcg'),
    'Vitamin E': MeasuredUnit(value: 15.0, unit: 'mg'),
    'Vitamin K': MeasuredUnit(value: 120.0, unit: 'mcg'),
    'Thiamin': MeasuredUnit(value: 1.2, unit: 'mg'),
    'Riboflavin': MeasuredUnit(value: 1.3, unit: 'mg'),
    'Niacin': MeasuredUnit(value: 16.0, unit: 'mg'),
    'Vitamin B6': MeasuredUnit(value: 1.3, unit: 'mg'),
    'Folate': MeasuredUnit(value: 400.0, unit: 'mcg'),
    'Vitamin B12': MeasuredUnit(value: 2.4, unit: 'mcg'),
    'Pantothenic Acid': MeasuredUnit(value: 5.0, unit: 'mg'),
    'Biotin': MeasuredUnit(value: 30.0, unit: 'mcg'),

    // Minerals
    'Calcium': MeasuredUnit(value: 1000.0, unit: 'mg'),
    'Iron': MeasuredUnit(value: 8.0, unit: 'mg'),
    'Magnesium': MeasuredUnit(value: 400.0, unit: 'mg'),
    'Phosphorus': MeasuredUnit(value: 700.0, unit: 'mg'),
    'Potassium': MeasuredUnit(value: 4700.0, unit: 'mg'),
    'Sodium': MeasuredUnit(value: 1500.0, unit: 'mg'),
    'Zinc': MeasuredUnit(value: 11.0, unit: 'mg'),
    'Copper': MeasuredUnit(value: 0.9, unit: 'mg'),
    'Manganese': MeasuredUnit(value: 2.3, unit: 'mg'),
    'Selenium': MeasuredUnit(value: 55.0, unit: 'mcg'),
    'Iodine': MeasuredUnit(value: 150.0, unit: 'mcg'),
    'Chromium': MeasuredUnit(value: 35.0, unit: 'mcg'),
    'Molybdenum': MeasuredUnit(value: 45.0, unit: 'mcg'),
    'Fluoride': MeasuredUnit(value: 4000.0, unit: 'mcg'),
    'Chloride': MeasuredUnit(value: 2300.0, unit: 'mg'),
  };
}

class MeasuredUnit {
  double value;
  String unit;

  MeasuredUnit({required this.value, required this.unit});

  MeasuredUnit clone() {
    return MeasuredUnit(value: this.value, unit: this.unit);
  }

  /// [m]'s value in [targetUnit] (g, mg or mcg), or null if it can't be
  /// converted.
  static double? convert(MeasuredUnit m, String targetUnit) {
    const toMcg = {'g': 1000000.0, 'mg': 1000.0, 'mcg': 1.0};
    var unit = m.unit.trim().toLowerCase();
    if (unit == 'µg' || unit == 'ug' || unit == 'μg') unit = 'mcg';
    final from = toMcg[unit];
    final to = toMcg[targetUnit];
    if (from == null || to == null) return null;
    return m.value * from / to;
  }

  Map<String, dynamic> toJson() => {
    'value': value,
    'unit': unit,
  };

  factory MeasuredUnit.fromJson(Map<String, dynamic> json) => MeasuredUnit(
    value: toDouble(json['value']),
    unit: json['unit'] as String,
  );
}
