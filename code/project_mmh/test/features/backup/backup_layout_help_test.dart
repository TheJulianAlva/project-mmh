import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/backup/domain/backup_manifest.dart';

void main() {
  test('las claves help_seen_* son de este teléfono y no viajan', () {
    expect(BackupLayout.isPortablePref('help_seen_nota_general'), isFalse);
    expect(BackupLayout.isPortablePref('help_seen_cotizacion'), isFalse);
  });
}
