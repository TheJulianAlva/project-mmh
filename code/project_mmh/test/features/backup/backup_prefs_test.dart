import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/backup/data/backup_prefs.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;
  late BackupPrefs store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    store = BackupPrefs(prefs);
  });

  test('sin configurar: no hay clave ni fechas', () {
    expect(store.hasRecoveryKey, isFalse);
    expect(store.recoveryPublicKey, isNull);
    expect(store.lastBackupAt, isNull);
    expect(store.recoveryConfiguredAt, isNull);
    expect(store.reminderDismissedAt, isNull);
  });

  test('guarda la clave pública y la fecha de configuración', () async {
    final at = DateTime(2026, 12, 14, 9);
    await store.saveRecoveryPublicKey([1, 2, 3, 4], at);
    expect(store.hasRecoveryKey, isTrue);
    expect(store.recoveryPublicKey, [1, 2, 3, 4]);
    expect(store.recoveryConfiguredAt, at);
  });

  test('markBackupDelivered y dismissReminder guardan sus fechas', () async {
    final at = DateTime(2026, 12, 14, 9);
    await store.markBackupDelivered(at);
    await store.dismissReminder(at.add(const Duration(hours: 1)));
    expect(store.lastBackupAt, at);
    expect(store.reminderDismissedAt, at.add(const Duration(hours: 1)));
  });

  test('exportPortable incluye solo tema, periodo y recordatorios', () async {
    await prefs.setString('theme_mode', 'dark');
    await prefs.setInt('last_viewed_period_id', 3);
    await prefs.setBool('reminder_enabled', true);
    await prefs.setInt('reminder_hour', 8);
    await prefs.setString('backup_recovery_pub', 'secreto');
    await prefs.setString('otra', 'x');

    expect(store.exportPortable(), {
      'theme_mode': 'dark',
      'last_viewed_period_id': 3,
      'reminder_enabled': true,
      'reminder_hour': 8,
    });
  });

  test('importPortable reemplaza las portables y respeta el resto', () async {
    await prefs.setString('theme_mode', 'light');
    await prefs.setBool('reminder_enabled', true); // no viene en el respaldo
    await prefs.setString('backup_recovery_pub', 'conservar');

    await store.importPortable({
      'theme_mode': 'dark',
      'last_viewed_period_id': 7,
      'backup_recovery_pub': 'intruso', // no es portable: se ignora
      'desconocida': 'x', // no es portable: se ignora
    });

    expect(prefs.getString('theme_mode'), 'dark');
    expect(prefs.getInt('last_viewed_period_id'), 7);
    expect(prefs.containsKey('reminder_enabled'), isFalse);
    expect(prefs.getString('backup_recovery_pub'), 'conservar');
    expect(prefs.containsKey('desconocida'), isFalse);
  });

  test('el estado del bloqueo de la app no viaja en el respaldo', () async {
    await prefs.setBool('app_lock_enabled', true);
    await prefs.setString('theme_mode', 'dark');

    expect(store.exportPortable(), {'theme_mode': 'dark'});

    await store.importPortable({'app_lock_enabled': false});
    expect(prefs.getBool('app_lock_enabled'), isTrue);
  });
}
