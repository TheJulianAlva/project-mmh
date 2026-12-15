import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/backup/domain/backup_reminder.dart';

void main() {
  final now = DateTime(2026, 12, 14, 12);

  bool remind({DateTime? last, DateTime? dismissed, bool hasData = true}) =>
      shouldRemindBackup(
        now: now,
        lastBackupAt: last,
        dismissedAt: dismissed,
        hasData: hasData,
      );

  test('nunca respaldó y hay datos: avisa', () => expect(remind(), isTrue));

  test('sin datos no avisa', () => expect(remind(hasData: false), isFalse));

  test('respaldo reciente (14 días o menos) no avisa', () {
    expect(remind(last: now.subtract(const Duration(days: 14))), isFalse);
    expect(remind(last: now.subtract(const Duration(days: 2))), isFalse);
  });

  test('respaldo de hace más de 14 días avisa', () {
    expect(remind(last: now.subtract(const Duration(days: 15))), isTrue);
  });

  test('descartado hace menos de 7 días no avisa; hace 7 o más sí', () {
    final old = now.subtract(const Duration(days: 30));
    expect(
      remind(last: old, dismissed: now.subtract(const Duration(days: 3))),
      isFalse,
    );
    expect(
      remind(last: old, dismissed: now.subtract(const Duration(days: 7))),
      isTrue,
    );
  });

  test('lastBackupLabel describe el último respaldo', () {
    expect(lastBackupLabel(null, now), 'Nunca');
    expect(lastBackupLabel(now, now), 'Hoy');
    expect(lastBackupLabel(now.subtract(const Duration(days: 1)), now), 'Ayer');
    expect(
      lastBackupLabel(now.subtract(const Duration(days: 21)), now),
      'Hace 21 días',
    );
  });
}
