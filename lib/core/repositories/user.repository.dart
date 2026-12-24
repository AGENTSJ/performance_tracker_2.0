import 'package:performance_tracker/core/api/api_client.dart';
import 'package:performance_tracker/core/models/user.model.dart';
import 'package:performance_tracker/core/sync/sync_store.dart';

/// The user's details and physical profile history, kept on the device
/// (synced through `/datasync`).
///
/// The user is one record in the meta box (`user`); profiles are records of
/// their own box (local key = [PhysicalProfile.id]); the active profile is a
/// pointer in the meta box (`activeProfile`: `{key, _updatedAt}`).
class UserRepository {
  final _meta = SyncBox(SyncCollection.meta);
  final profiles = SyncBox(SyncCollection.profiles);

  static const _userKey = 'user';
  static const _activeKey = 'activeProfile';

  /// Whether the user has set up their profile on this device.
  bool get hasUser => _meta.get(_userKey) != null;

  /// Saves the user's details made on this device (onboarding). Returns the
  /// user's payload, like [getMe].
  Future<Map<String, dynamic>> registerMe({
    required String name,
    required String email,
    required Gender gender,
    required DateTime dateOfBirth,
  }) async {
    await _meta.put(_userKey, {
      'name': name.trim(),
      'email': email.trim(),
      'gender': gender.name,
      'dateOfBirth': apiDate(dateOfBirth),
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    });
    return getMe();
  }

  /// The user's details, in the API's JSON shape. Throws a not-registered
  /// [ApiException] when the user hasn't set up their profile yet.
  Future<Map<String, dynamic>> getMe() async {
    final u = _meta.get(_userKey);
    if (u == null) {
      throw ApiException(code: ApiException.notRegistered, status: 403, message: 'Set up your profile first');
    }
    return {
      'id': 1,
      'name': u['name'],
      'email': u['email'] ?? '',
      'gender': u['gender'],
      'dateOfBirth': u['dateOfBirth'],
      'createdAt': u['createdAt'] ?? DateTime.now().toUtc().toIso8601String(),
    };
  }

  Future<Map<String, dynamic>> updateMe({
    required String name,
    required Gender gender,
    required DateTime dateOfBirth,
  }) async {
    final u = _meta.get(_userKey) ?? {'createdAt': DateTime.now().toUtc().toIso8601String()};
    u
      ..['name'] = name.trim()
      ..['gender'] = gender.name
      ..['dateOfBirth'] = apiDate(dateOfBirth);
    await _meta.put(_userKey, u);
    return getMe();
  }

  /// Sets the name and email from the login (Auth0), keeping the rest.
  Future<void> setIdentity({String? name, String? email}) async {
    final u = _meta.get(_userKey);
    if (u == null) return;
    final newName = (name ?? '').trim().isEmpty ? u['name'] : name!.trim();
    final newEmail = (email ?? '').trim().isEmpty ? u['email'] : email!.trim();
    if (newName == u['name'] && newEmail == u['email']) return;
    u
      ..['name'] = newName
      ..['email'] = newEmail;
    await _meta.put(_userKey, u);
  }

  /// The current physical profile, or null if the user has none.
  Future<PhysicalProfile?> getActiveProfile() async {
    final key = _meta.get(_activeKey)?['key'];
    final r = key == null ? null : profiles.get(key);
    return r == null ? null : _profile(key as int, r);
  }

  /// The profile in effect on [date]: the latest one made by the end of that
  /// day, or null.
  Future<PhysicalProfile?> getProfileOn(DateTime date) async {
    final end = DateTime(date.year, date.month, date.day + 1);
    PhysicalProfile? best;
    for (final p in await listProfiles()) {
      if (p.createdAt.isBefore(end) && (best == null || p.createdAt.isAfter(best.createdAt))) best = p;
    }
    return best;
  }

  /// Profile history, newest first.
  Future<List<PhysicalProfile>> listProfiles() async {
    final list = [for (final e in profiles.entries) _profile(e.key as int, e.value)]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  /// Records a new profile, which becomes the active one.
  Future<PhysicalProfile> addProfile({
    required double height,
    required double weight,
    required ActivityLevel activityLevel,
  }) async {
    final key = await profiles.add({
      'height': height,
      'weight': weight,
      'activityLevel': activityLevel.name,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    });
    await _meta.put(_activeKey, {'key': key});
    return _profile(key, profiles.get(key)!);
  }

  static PhysicalProfile _profile(int key, Map<String, dynamic> r) => PhysicalProfile.fromApi({...r, 'id': key});

  // -------------------------------------------------------------------------
  // Sync
  // -------------------------------------------------------------------------

  /// The user's details if changed after [since], as an upload record.
  Map<String, dynamic>? pendingUser(DateTime? since) {
    final u = _meta.get(_userKey);
    if (u == null || !isChangedAfter(u, since)) return null;
    return {'name': u['name'], 'gender': u['gender'], 'dateOfBirth': u['dateOfBirth']};
  }

  /// Profiles made after [since] (they never change once made).
  List<Map<String, dynamic>> pendingProfiles(DateTime? since) => [
    for (final e in profiles.changedAfter(since))
      {
        'clientId': e.value['clientId'],
        'id': e.value['id'] ?? 0,
        'height': e.value['height'],
        'weight': e.value['weight'],
        'activityLevel': e.value['activityLevel'],
        'createdAt': e.value['createdAt'],
      },
  ];

  /// The active profile if switched after [since], as a reference.
  Map<String, dynamic>? pendingActiveProfile(DateTime? since) => _pendingPointer(_meta, _activeKey, profiles, since);

  /// Applies the user, profiles and active profile from sync-down. Local
  /// changes after [since] win, except on the first sync ([since] null) into
  /// an account that already has a profile: then the server's user and
  /// active profile win, and profiles only made on this device are dropped.
  Future<void> applyDown({
    Map<String, dynamic>? user,
    required List<Map<String, dynamic>> records,
    Map<String, dynamic>? activeProfile,
    required DateTime? since,
  }) async {
    final firstSync = since == null;
    if (user != null) {
      final local = _meta.get(_userKey);
      if (local == null || firstSync || !isChangedAfter(local, since)) {
        await _meta.put(_userKey, {
          ...?local,
          'name': user['name'],
          'email': user['email'],
          'gender': user['gender'],
          'dateOfBirth': user['dateOfBirth'],
          'createdAt': local?['createdAt'] ?? DateTime.now().toUtc().toIso8601String(),
        }..remove('_updatedAt'), touch: false);
      }
    }
    await applyDownHistory(profiles, records);
    if (activeProfile != null) {
      await applyDownPointer(_meta, _activeKey, profiles, activeProfile, since);
      if (firstSync) await dropUnsynced(profiles);
    }
  }

  Future<void> applyIds(List<Map<String, dynamic>> ids) => applyServerIdsTo(profiles, ids);
}

// ---------------------------------------------------------------------------
// Helpers shared with goals: append-only history and active pointers.
// ---------------------------------------------------------------------------

/// A pointer (`{key, _updatedAt}`) in [meta] under [name] as a reference to
/// its record in [target], if switched after [since].
Map<String, dynamic>? _pendingPointer(SyncBox meta, String name, SyncBox target, DateTime? since) {
  final p = meta.get(name);
  if (p == null || !isChangedAfter(p, since)) return null;
  return target.refTo(p['key']);
}

/// The pending active pointer [name] of [meta] as a reference (see
/// [UserRepository.pendingActiveProfile]).
Map<String, dynamic>? pendingPointer(SyncBox meta, String name, SyncBox target, DateTime? since) =>
    _pendingPointer(meta, name, target, since);

/// Adds history records (goals or profiles) from sync-down that aren't on
/// the device yet. History rows never change, so known ones are left alone.
Future<void> applyDownHistory(SyncBox box, List<Map<String, dynamic>> records) async {
  for (final rec in records) {
    if (box.keyOf(clientId: rec['clientId'] as String?, id: rec['id'] as int?) != null) continue;
    final key = await box.add({...rec, 'clientId': rec['clientId'] ?? newClientId()});
    final stored = box.get(key)!..remove('_updatedAt');
    await box.put(key, stored, touch: false);
  }
}

/// Points [name] of [meta] at the record of [target] that [ref] refers to,
/// unless the pointer was switched on the device after [since] (on the first
/// sync, [since] null, the server's pointer wins).
Future<void> applyDownPointer(SyncBox meta, String name, SyncBox target, Map<String, dynamic> ref, DateTime? since) async {
  final local = meta.get(name);
  if (local != null && since != null && isChangedAfter(local, since)) return;
  final key = target.keyOfRef(ref);
  if (key == null) return;
  await meta.put(name, {'key': key}, touch: false);
}

/// Removes records of [box] never synced (no server id), except those whose
/// key is in [keep]. Used on the first sync into an existing account, so the
/// onboarding profile or goal made on this device doesn't join its history.
Future<void> dropUnsynced(SyncBox box, {Set<Object?> keep = const {}}) async {
  for (final e in box.entries.toList()) {
    if ((e.value['id'] as int? ?? 0) == 0 && !keep.contains(e.key)) await box.delete(e.key!);
  }
}

/// Stores the server IDs sync-up returned on the records of [box].
Future<void> applyServerIdsTo(SyncBox box, List<Map<String, dynamic>> ids) async {
  for (final synced in ids) {
    final key = box.keyOf(clientId: synced['clientId'] as String?);
    if (key == null) continue;
    final r = box.get(key)!;
    r['id'] = synced['id'];
    await box.put(key, r, touch: false);
  }
}
