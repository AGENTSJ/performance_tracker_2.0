import 'package:shared_preferences/shared_preferences.dart';

/// When the device last synced, in two clocks so they are never compared
/// with each other:
///
/// * [serverTime]: the server's time of the last sync-down, sent back as
///   `since` so the server returns what changed after it.
/// * [deviceTime]: the device's time when the last sync finished. A local
///   record whose `_updatedAt` (device time) is after it is pending upload.
///
/// Both are null until the first sync.
class SyncPrefs {
  static const _serverKey = 'sync.lastSyncedServerTime';
  static const _deviceKey = 'sync.lastSyncedDeviceTime';

  Future<DateTime?> get serverTime => _read(_serverKey);
  Future<DateTime?> get deviceTime => _read(_deviceKey);

  Future<void> save({required DateTime serverTime, required DateTime deviceTime}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_serverKey, serverTime.toUtc().toIso8601String());
    await prefs.setString(_deviceKey, deviceTime.toUtc().toIso8601String());
  }

  /// Forgets both times, so the next sync starts from scratch.
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_serverKey);
    await prefs.remove(_deviceKey);
  }

  Future<DateTime?> _read(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(key);
    return value == null ? null : DateTime.parse(value);
  }
}
