import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/models/food.model.dart';
import 'package:performance_tracker/core/sync/sync_store.dart';

/// The food catalog, kept on the device (synced through `/datasync`).
///
/// It holds the user's own foods and copies of the app default foods the
/// user picked (from a server search) or logged. A food's local key is its
/// [Food.id]; servings get local ids `key * 1000 + index`
/// ([servingLocalId]). Searching the server's catalog is the only call that
/// needs the backend ([searchServer]).
class FoodRepository {
  final _api = locator<ApiClient>();
  final store = SyncBox(SyncCollection.foods);

  // -------------------------------------------------------------------------
  // Catalog
  // -------------------------------------------------------------------------

  /// A page of active local foods by name, or of those whose name matches
  /// [search] (best match first). With [myFoodsOnly] the app default foods
  /// are left out.
  Future<Paged<Food>> getFoods({
    String? search,
    bool myFoodsOnly = false,
    int page = 1,
  }) async {
    final query = (search ?? '').trim().toLowerCase();
    final matches = <(int, String, Food)>[];
    for (final e in store.entries) {
      final r = e.value;
      if (r['active'] != true) continue;
      if (myFoodsOnly && r['isDefault'] == true) continue;
      final name = (r['name'] as String).toLowerCase();
      final rank = query.isEmpty ? 0 : _rank(name, query);
      if (rank < 0) continue;
      matches.add((rank, name, foodFromRecord(e.key as int, r)));
    }
    matches.sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2));
    final start = (page - 1) * pageLimit;
    final items = matches.skip(start).take(pageLimit).map((m) => m.$3).toList();
    return Paged(
      items: items,
      page: page,
      limit: pageLimit,
      totalPages: (matches.length / pageLimit).ceil(),
      totalRecords: matches.length,
    );
  }

  /// How well [name] matches [query], like the server's search: names
  /// starting with it first, then a word starting with it, then containing
  /// it; -1 when it doesn't match.
  static int _rank(String name, String query) {
    if (name.startsWith(query)) return 0;
    if (' $name'.contains(' $query')) return 1;
    if (name.contains(query)) return 2;
    return -1;
  }

  Future<Food> getFood(int id) async {
    final r = store.get(id);
    if (r == null) {
      throw ApiException(code: ApiException.badResponse, message: 'Food not found');
    }
    return foodFromRecord(id, r);
  }

  /// The local food with key [id], or null.
  Food? findFood(int id) {
    final r = store.get(id);
    return r == null ? null : foodFromRecord(id, r);
  }

  /// Adds [food] to the user's catalog and returns it as stored (with ids and
  /// its grams serving).
  Future<Food> addFood(Food food) async {
    final req = food.toCreateRequest();
    final record = <String, dynamic>{
      'isDefault': false,
      'name': req['name'],
      'imageUrl': req['imageUrl'],
      'active': true,
      'servings': [
        {'servingsName': FoodServing.gramsName, 'inGrams': 1.0},
        ...req['servings'] as List,
      ],
      'macros': [
        for (final m in req['macros'] as List) {...m as Map, 'unit': 'g'},
      ],
      'micros': req['micros'],
    };
    final key = await store.add(record);
    return foodFromRecord(key, store.get(key)!);
  }

  /// Removes a custom food from the catalog (soft delete: logged days keep
  /// it, and sync tells the server).
  Future<void> removeFood(int id) async {
    final r = store.get(id);
    if (r == null || r['isDefault'] == true) return;
    r['active'] = false;
    await store.put(id, r);
  }

  // -------------------------------------------------------------------------
  // Server catalog
  // -------------------------------------------------------------------------

  /// The server's active foods matching [search] (first page) that aren't on
  /// the device yet. They have no [Food.id]; [Food.serverJson] holds what
  /// [importServerFood] needs to store one.
  Future<List<Food>> searchServer(String search, {bool myFoodsOnly = false}) async {
    final query = search.trim();
    final data = await _api.get(
      '/nutrition/foods',
      query: {
        'search': query.isEmpty ? null : query,
        'myFoodsOnly': myFoodsOnly ? 'true' : null,
        ...pageQuery(1),
      },
    );
    final page = data as Map<String, dynamic>;
    final local = {
      for (final e in store.entries)
        if ((e.value['id'] as int? ?? 0) > 0) e.value['id'] as int,
    };
    return [
      for (final json in asJsonList(page['items']))
        if (!local.contains(json['id']))
          Food.fromApi(json).asRemote(json),
    ];
  }

  /// Stores a copy of a server food from [searchServer] and returns it as a
  /// local food. If it is already on the device, returns that one.
  Future<Food> importServerFood(Food remote) async {
    final json = remote.serverJson!;
    final serverId = json['id'] as int;
    final existing = store.keyOf(id: serverId);
    if (existing != null) return foodFromRecord(existing as int, store.get(existing)!);

    final record = <String, dynamic>{
      'id': serverId,
      'isDefault': json['userId'] == null,
      'name': json['name'],
      'imageUrl': json['imageUrl'],
      'active': true,
      'servings': [
        for (final s in asJsonList(json['servings']))
          {'servingsName': s['servingsName'], 'inGrams': s['inGrams']},
      ],
      'macros': [
        for (final m in asJsonList(json['macros']))
          {'nutrient': m['nutrient'], 'unit': 'g', 'value': m['value']},
      ],
      'micros': [
        for (final m in asJsonList(json['micros']))
          {'nutrient': m['nutrient'], 'unit': m['unit'], 'value': m['value']},
      ],
    };
    // A copy of a server row, not a local change: nothing to upload.
    record['clientId'] = newClientId();
    final key = await store.add(record);
    final stored = store.get(key)!..remove('_updatedAt');
    await store.put(key, stored, touch: false);
    return foodFromRecord(key, stored);
  }

  // -------------------------------------------------------------------------
  // Sync
  // -------------------------------------------------------------------------

  /// The user's own foods changed after [since], as upload records.
  List<Map<String, dynamic>> pendingRecords(DateTime? since) => [
    for (final e in store.changedAfter(since))
      if (e.value['isDefault'] != true) _uploadRecord(e.value),
  ];

  /// Applies foods from sync-down. A food changed on the device after
  /// [since] keeps its local version (it is uploaded next).
  Future<void> applyDown(List<Map<String, dynamic>> records, DateTime? since) async {
    for (final rec in records) {
      final key = store.keyOf(clientId: rec['clientId'] as String?, id: rec['id'] as int?);
      final local = key == null ? null : store.get(key);
      if (local != null && isChangedAfter(local, since)) continue;
      final record = {...rec, 'clientId': rec['clientId'] ?? local?['clientId'] ?? newClientId()};
      if (key == null) {
        final newKey = await store.add(record);
        final stored = store.get(newKey)!..remove('_updatedAt');
        await store.put(newKey, stored, touch: false);
      } else {
        await store.put(key, record, touch: false);
      }
    }
  }

  /// Stores the server IDs sync-up returned (`[{clientId, id}]`).
  Future<void> applyIds(List<Map<String, dynamic>> ids) => applyServerIds(store, ids);

  static Map<String, dynamic> _uploadRecord(Map<String, dynamic> r) => {
    'clientId': r['clientId'],
    'id': r['id'] ?? 0,
    'name': r['name'],
    'imageUrl': r['imageUrl'],
    'active': r['active'] ?? true,
    'servings': r['servings'] ?? const [],
    'macros': r['macros'] ?? const [],
    'micros': r['micros'] ?? const [],
  };

  // -------------------------------------------------------------------------
  // Mapping
  // -------------------------------------------------------------------------

  /// The local id of serving [index] of the food with local key [key].
  static int servingLocalId(int key, int index) => key * 1000 + index;

  /// The record [r] (key [key]) as an app food at 100 g.
  static Food foodFromRecord(int key, Map<String, dynamic> r, {double grams = 100}) =>
      Food.fromStored(apiJson(key, r), grams: grams);

  /// [r] in the shape of the API's food JSON, with local ids.
  static Map<String, dynamic> apiJson(int key, Map<String, dynamic> r) {
    final servings = asJsonList(r['servings']);
    return {
      'id': key,
      // Only "default or not" matters to the app; own foods get owner 0.
      'userId': r['isDefault'] == true ? null : 0,
      'name': r['name'],
      'imageUrl': r['imageUrl'],
      'servings': [
        for (var i = 0; i < servings.length; i++)
          {...servings[i], 'id': servingLocalId(key, i)},
      ],
      'macros': r['macros'] ?? const [],
      'micros': r['micros'] ?? const [],
    };
  }
}

/// Stores the server IDs sync-up returned (`[{clientId, id}]`) on the
/// records of [store], without marking them changed.
Future<void> applyServerIds(SyncBox store, List<Map<String, dynamic>> ids) async {
  for (final synced in ids) {
    final key = store.keyOf(clientId: synced['clientId'] as String?);
    if (key == null) continue;
    final r = store.get(key)!;
    r['id'] = synced['id'];
    await store.put(key, r, touch: false);
  }
}
