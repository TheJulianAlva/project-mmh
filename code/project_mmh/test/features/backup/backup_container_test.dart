import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:project_mmh/features/backup/data/backup_container.dart';
import 'package:project_mmh/features/backup/domain/backup_exceptions.dart';

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('klinik_cont_test_'));
  tearDown(() => dir.deleteSync(recursive: true));

  String path(String name) => p.join(dir.path, name);

  test('ida y vuelta de entradas de bytes y de archivos', () async {
    final source = File(path('foto.jpg'))
      ..writeAsBytesSync(List.generate(100000, (i) => i % 251));
    final container = path('c.bin');

    await BackupContainer.pack(container, [
      const ContainerEntry.bytes('manifest.json', [1, 2, 3]),
      ContainerEntry.file('images/EXP-001/foto.jpg', source.path),
      const ContainerEntry.bytes('vacio.txt', []),
      const ContainerEntry.bytes('database/ñandú.db', [9]),
    ]);
    await BackupContainer.unpack(container, path('out'));

    expect(File(path('out/manifest.json')).readAsBytesSync(), [1, 2, 3]);
    expect(
      File(path('out/images/EXP-001/foto.jpg')).readAsBytesSync(),
      source.readAsBytesSync(),
    );
    expect(File(path('out/vacio.txt')).readAsBytesSync(), isEmpty);
    expect(File(path('out/database/ñandú.db')).readAsBytesSync(), [9]);
  });

  test('rechaza nombres que escapan del destino', () async {
    final container = path('c.bin');
    await BackupContainer.pack(container, [
      const ContainerEntry.bytes('../fuera.txt', [1]),
    ]);
    await expectLater(
      BackupContainer.unpack(container, path('out')),
      throwsA(isA<CorruptBackupException>()),
    );
    expect(File(path('fuera.txt')).existsSync(), isFalse);
  });

  test('rechaza rutas absolutas', () async {
    final container = path('c.bin');
    await BackupContainer.pack(container, [
      const ContainerEntry.bytes('/tmp/x.txt', [1]),
    ]);
    await expectLater(
      BackupContainer.unpack(container, path('out')),
      throwsA(isA<CorruptBackupException>()),
    );
  });

  test('un contenedor truncado lanza CorruptBackupException', () async {
    final container = path('c.bin');
    await BackupContainer.pack(container, [
      ContainerEntry.bytes('a.bin', List.filled(1000, 5)),
    ]);
    final bytes = File(container).readAsBytesSync();
    File(container).writeAsBytesSync(bytes.sublist(0, bytes.length - 50));
    await expectLater(
      BackupContainer.unpack(container, path('out')),
      throwsA(isA<CorruptBackupException>()),
    );
  });

  test('un archivo con otra marca lanza CorruptBackupException', () async {
    File(path('c.bin')).writeAsBytesSync(List.filled(64, 7));
    await expectLater(
      BackupContainer.unpack(path('c.bin'), path('out')),
      throwsA(isA<CorruptBackupException>()),
    );
  });
}
