import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'save_data.dart';

/// Local save repository with a last-known-good fallback snapshot.
class SaveStore {
  SaveStore._();

  static const String _primaryKey = 'sunlit_ruins.save.v1';
  static const String _backupKey = 'sunlit_ruins.save.v1.bak';

  static Future<void> save(SaveData data) async {
    final preferences = await SharedPreferences.getInstance();
    final previous = preferences.getString(_primaryKey);
    if (previous != null) {
      final backupWritten = await preferences.setString(_backupKey, previous);
      if (!backupWritten) {
        throw StateError('Could not preserve the previous save snapshot.');
      }
    }

    final written = await preferences.setString(_primaryKey, data.toJsonString());
    if (!written) {
      throw StateError('Could not write the new save snapshot.');
    }
  }

  static bool _isFromFutureVersion(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map &&
          decoded['version'] is num &&
          (decoded['version'] as num).toInt() > SaveData.currentVersion;
    } catch (_) {
      return false;
    }
  }

  static Future<SaveData?> load() async {
    final preferences = await SharedPreferences.getInstance();
    final primaryRaw = preferences.getString(_primaryKey);
    if (primaryRaw != null) {
      final primary = SaveData.tryParse(primaryRaw);
      if (primary != null) return primary;
      // Never roll back a save written by a newer app version to an older backup.
      if (_isFromFutureVersion(primaryRaw)) return null;
    }

    final backupRaw = preferences.getString(_backupKey);
    if (backupRaw == null) return null;

    final backup = SaveData.tryParse(backupRaw);
    if (backup == null) return null;

    // Repair the primary slot after a successful fallback.
    await preferences.setString(_primaryKey, backupRaw);
    return backup;
  }
}