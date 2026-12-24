import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';
import 'package:uuid/uuid.dart';

/// Hive boxes holding the data that syncs with the backend (`/datasync`).
///
/// Each box stores plain JSON maps in the backend's sync-record shape
/// (`clientId`, `id` = server id, ...) plus local fields that start with `_`:
/// `_updatedAt` (device time of the last local change) and, where a record
/// points at another one, the other record's local key. Records never hold
/// app model objects, so the boxes need no adapters.
///
/// Records of foods, workouts, sets, routines, goals, profiles, journeys and
/// advices are keyed by an auto-increment int: the local key, which the app
/// uses as the model's `id` and which never leaves the device. Days,
/// sessions and activities are keyed by their date (`yyyy-MM-dd`).
enum SyncCollection {
  foods('sync_foods'),
  workouts('sync_workouts'),
  sets('sync_sets'),
  routines('sync_routines'),
  days('sync_days'),
  sessions('sync_sessions'),
  goals('sync_goals'),
  profiles('sync_profiles'),
  journeys('sync_journeys'),
  advices('sync_advices'),
  activities('sync_activities'),

  /// Single values: the user, the active goal and profile, counters.
  meta('sync_meta');

  final String boxName;
  const SyncCollection(this.boxName);
}

/// Opens every sync box. Call once at startup, after `Hive.initFlutter()`.
Future<void> openSyncBoxes() async {
  for (final c in SyncCollection.values) {
    await Hive.openBox<Map>(c.boxName);
  }
}

/// Empties every sync box (sign-out wipes the account's synced data).
Future<void> clearSyncBoxes() async {
  for (final c in SyncCollection.values) {
    await Hive.box<Map>(c.boxName).clear();
  }
}

const _uuid = Uuid();

/// A new client ID (UUID v4, lower case) for a record made on this device.
String newClientId() => _uuid.v4();

/// Now, as stored in `_updatedAt`.
String nowStamp() => DateTime.now().toUtc().toIso8601String();

/// [value] (a map or list read from Hive) as plain JSON types, with
/// `Map<String, dynamic>` maps all the way down.
dynamic jsonCopy(Object? value) => jsonDecode(jsonEncode(value));

/// One sync box. Reads give copies, so changing a record means [put]ting it
/// back.
class SyncBox {
  final SyncCollection collection;
  SyncBox(this.collection);

  Box<Map> get _box => Hive.box<Map>(collection.boxName);

  Map<String, dynamic>? get(Object? key) {
    final value = _box.get(key);
    return value == null ? null : jsonCopy(value) as Map<String, dynamic>;
  }

  Iterable<Object?> get keys => _box.keys;

  /// Every record with its key.
  Iterable<MapEntry<Object?, Map<String, dynamic>>> get entries =>
      _box.keys.map((k) => MapEntry(k, get(k)!));

  /// Stores a new record made on this device: gives it a client ID (unless it
  /// has one), no server ID yet and a fresh `_updatedAt`. Returns its key.
  Future<int> add(Map<String, dynamic> record) async {
    record['clientId'] ??= newClientId();
    record['id'] ??= 0;
    record['_updatedAt'] = nowStamp();
    // Keys start at 1: the app treats an id of 0 as "not saved".
    final key = _box.keys.whereType<int>().fold(0, (a, b) => a > b ? a : b) + 1;
    await _box.put(key, record);
    return key;
  }

  /// Saves [record] under [key]. With [touch] (a local change) it gets a
  /// fresh `_updatedAt`, so the next sync uploads it; without (a record
  /// from the server) its `_updatedAt` is left as given.
  Future<void> put(Object key, Map<String, dynamic> record, {bool touch = true}) async {
    if (touch) record['_updatedAt'] = nowStamp();
    await _box.put(key, record);
  }

  Future<void> delete(Object key) => _box.delete(key);

  /// The key of the record with [clientId], else of the one with server
  /// [id] (when > 0), else null.
  Object? keyOf({String? clientId, int? id}) {
    Object? byId;
    for (final k in _box.keys) {
      final r = _box.get(k)!;
      if (clientId != null && r['clientId'] == clientId) return k;
      if (byId == null && id != null && id > 0 && r['id'] == id) byId = k;
    }
    return byId;
  }

  /// The local key a sync reference (`{clientId, id}`) points at, if stored.
  Object? keyOfRef(Map<String, dynamic>? ref) => ref == null
      ? null
      : keyOf(clientId: ref['clientId'] as String?, id: ref['id'] as int?);

  /// A sync reference (`{clientId, id}`) to the record under [key], or null
  /// when there is none.
  Map<String, dynamic>? refTo(Object? key) {
    final r = key == null ? null : _box.get(key);
    if (r == null) return null;
    return {'clientId': r['clientId'], 'id': r['id'] ?? 0};
  }

  /// Records changed on this device after [since] (all of them when null).
  Iterable<MapEntry<Object?, Map<String, dynamic>>> changedAfter(DateTime? since) =>
      entries.where((e) => isChangedAfter(e.value, since));
}

/// Whether [record] was changed on this device after [since] (always when
/// [since] is null: nothing has been synced yet).
bool isChangedAfter(Map<String, dynamic> record, DateTime? since, {String field = '_updatedAt'}) {
  if (since == null) return true;
  final stamp = record[field] as String?;
  return stamp != null && DateTime.parse(stamp).isAfter(since);
}

/// A new device-local int ID from a counter in the meta box, for child
/// records the app needs to address on their own (logged foods).
Future<int> nextLocalId() async {
  final box = Hive.box<Map>(SyncCollection.meta.boxName);
  final counter = box.get('counter') ?? {'next': 1};
  final id = counter['next'] as int;
  await box.put('counter', {'next': id + 1});
  return id;
}
