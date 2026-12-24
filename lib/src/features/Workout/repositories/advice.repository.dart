import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/repositories/user.repository.dart';
import 'package:performance_tracker/core/sync/sync_store.dart';
import 'package:performance_tracker/src/features/Workout/models/advice.model.dart';

/// Coaching advices, kept on the device (synced through `/datasync`). The
/// local key is [Advice.id].
class AdviceRepository {
  final store = SyncBox(SyncCollection.advices);

  /// All of the user's advices, newest first.
  Future<List<Advice>> getAllAdvices() async {
    final list = [
      for (final e in store.entries)
        if (e.value['active'] == true) e,
    ]..sort((a, b) {
        final c = (b.value['createdAt'] as String).compareTo(a.value['createdAt'] as String);
        return c != 0 ? c : (b.key as int).compareTo(a.key as int);
      });
    return [for (final e in list) _advice(e.key as int, e.value)];
  }

  Future<Advice> addAdvice(Advice advice) async {
    final key = await store.add({
      ...advice.toCreateRequest(),
      'active': true,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    });
    return _advice(key, store.get(key)!);
  }

  Future<Advice> updateStatus(int id, AdviceStatus status) async {
    final r = _live(id);
    r['status'] = status.name;
    await store.put(id, r);
    return _advice(id, r);
  }

  /// Removes an advice (soft delete until synced).
  Future<void> deleteAdvice(int id) async {
    final r = _live(id);
    r['active'] = false;
    await store.put(id, r);
  }

  Map<String, dynamic> _live(int id) {
    final r = store.get(id);
    if (r == null || r['active'] != true) {
      throw ApiException(code: 'NOT_FOUND', status: 404, message: 'Advice not found');
    }
    return r;
  }

  static Advice _advice(int key, Map<String, dynamic> r) => Advice.fromApi({...r, 'id': key});

  // -------------------------------------------------------------------------
  // Sync
  // -------------------------------------------------------------------------

  /// Advices changed after [since], as upload records.
  List<Map<String, dynamic>> pendingRecords(DateTime? since) => [
    for (final e in store.changedAfter(since))
      {
        'clientId': e.value['clientId'],
        'id': e.value['id'] ?? 0,
        'title': e.value['title'],
        'description': e.value['description'],
        'conditions': e.value['conditions'],
        'category': e.value['category'],
        'status': e.value['status'],
        'active': e.value['active'] ?? true,
        'createdAt': e.value['createdAt'],
      },
  ];

  /// Applies advices from sync-down; one changed on the device after
  /// [since] keeps its local version.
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

  Future<void> applyIds(List<Map<String, dynamic>> ids) => applyServerIdsTo(store, ids);

  /// Drops deleted advices that are synced (unchanged after [since]).
  Future<void> purgeDeleted(DateTime? since) async {
    for (final e in store.entries.toList()) {
      if (e.value['active'] == false && !isChangedAfter(e.value, since)) await store.delete(e.key!);
    }
  }
}
