import 'dart:convert';

import 'package:project_mmh/features/backup/domain/backup_manifest.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Estado del respaldo (clave pública de recuperación y fechas) y manejo de las
/// preferencias que viajan dentro del respaldo.
class BackupPrefs {
  BackupPrefs(this._prefs);

  final SharedPreferences _prefs;

  static const _keyRecoveryPub = 'backup_recovery_pub';
  static const _keyRecoveryAt = 'backup_recovery_at';
  static const _keyLastAt = 'backup_last_at';
  static const _keyDismissedAt = 'backup_reminder_dismissed_at';

  List<int>? get recoveryPublicKey {
    final raw = _prefs.getString(_keyRecoveryPub);
    return raw == null ? null : base64Decode(raw);
  }

  bool get hasRecoveryKey => _prefs.getString(_keyRecoveryPub) != null;

  DateTime? get recoveryConfiguredAt => _readDate(_keyRecoveryAt);
  DateTime? get lastBackupAt => _readDate(_keyLastAt);
  DateTime? get reminderDismissedAt => _readDate(_keyDismissedAt);

  Future<void> saveRecoveryPublicKey(List<int> publicKey, DateTime at) async {
    await _prefs.setString(_keyRecoveryPub, base64Encode(publicKey));
    await _prefs.setString(_keyRecoveryAt, at.toIso8601String());
  }

  Future<void> markBackupDelivered(DateTime at) =>
      _prefs.setString(_keyLastAt, at.toIso8601String());

  Future<void> dismissReminder(DateTime at) =>
      _prefs.setString(_keyDismissedAt, at.toIso8601String());

  /// Preferencias que viajan en el respaldo (ver [BackupLayout.isPortablePref]).
  Map<String, Object> exportPortable() {
    final out = <String, Object>{};
    for (final key in _prefs.getKeys()) {
      if (!BackupLayout.isPortablePref(key)) continue;
      final value = _prefs.get(key);
      if (value != null) out[key] = value;
    }
    return out;
  }

  /// Reemplaza las preferencias portables por las del respaldo. Ignora
  /// cualquier clave que no sea portable.
  Future<void> importPortable(Map<String, dynamic> values) async {
    for (final key in _prefs.getKeys().toList()) {
      if (BackupLayout.isPortablePref(key)) await _prefs.remove(key);
    }
    for (final entry in values.entries) {
      if (!BackupLayout.isPortablePref(entry.key)) continue;
      final value = entry.value;
      switch (value) {
        case bool():
          await _prefs.setBool(entry.key, value);
        case int():
          await _prefs.setInt(entry.key, value);
        case double():
          await _prefs.setDouble(entry.key, value);
        case String():
          await _prefs.setString(entry.key, value);
        default:
          break;
      }
    }
  }

  DateTime? _readDate(String key) {
    final raw = _prefs.getString(key);
    return raw == null ? null : DateTime.tryParse(raw);
  }
}
