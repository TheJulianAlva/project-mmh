import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:project_mmh/features/backup/domain/backup_exceptions.dart';

/// Una entrada del contenedor: contenido en memoria o un archivo en disco.
class ContainerEntry {
  const ContainerEntry.bytes(this.name, List<int> this.bytes) : filePath = null;
  const ContainerEntry.file(this.name, String this.filePath) : bytes = null;

  final String name;
  final List<int>? bytes;
  final String? filePath;
}

/// Contenedor simple de entradas, sin compresión:
/// `"KLC1" | (u16 nombre | nombre | u64 tamaño | datos)* | u16 = 0`.
class BackupContainer {
  BackupContainer._();

  static const _magic = [0x4B, 0x4C, 0x43, 0x31]; // "KLC1"
  static const _copyBuffer = 64 * 1024;

  static Future<void> pack(
    String outputPath,
    List<ContainerEntry> entries,
  ) async {
    final out = await File(outputPath).open(mode: FileMode.write);
    try {
      await out.writeFrom(_magic);
      for (final entry in entries) {
        final name = utf8.encode(entry.name);
        if (name.isEmpty || name.length > 0xFFFF) {
          throw ArgumentError('Nombre de entrada inválido: ${entry.name}');
        }
        final size =
            entry.bytes?.length ?? await File(entry.filePath!).length();
        await out.writeFrom(_u16(name.length));
        await out.writeFrom(name);
        await out.writeFrom(_u64(size));
        if (entry.bytes != null) {
          await out.writeFrom(entry.bytes!);
        } else {
          await for (final chunk in File(entry.filePath!).openRead()) {
            await out.writeFrom(chunk);
          }
        }
      }
      await out.writeFrom(_u16(0));
    } finally {
      await out.close();
    }
  }

  static Future<void> unpack(String inputPath, String destDir) async {
    final input = await File(inputPath).open();
    try {
      final magic = await input.read(4);
      if (magic.length != 4 ||
          magic[0] != _magic[0] ||
          magic[1] != _magic[1] ||
          magic[2] != _magic[2] ||
          magic[3] != _magic[3]) {
        throw const CorruptBackupException();
      }
      final root = p.normalize(p.absolute(destDir));
      await Directory(root).create(recursive: true);
      while (true) {
        final nameLength = _readU16(await _readExact(input, 2));
        if (nameLength == 0) return;
        final name = utf8.decode(
          await _readExact(input, nameLength),
          allowMalformed: false,
        );
        var size = _readU64(await _readExact(input, 8));
        final target = _safeTarget(root, name);
        await Directory(p.dirname(target)).create(recursive: true);
        final out = await File(target).open(mode: FileMode.write);
        try {
          while (size > 0) {
            final n = size < _copyBuffer ? size : _copyBuffer;
            await out.writeFrom(await _readExact(input, n));
            size -= n;
          }
        } finally {
          await out.close();
        }
      }
    } on FormatException {
      throw const CorruptBackupException();
    } finally {
      await input.close();
    }
  }

  /// Resuelve [name] dentro de [root] rechazando rutas absolutas y `..`.
  static String _safeTarget(String root, String name) {
    if (name.contains('\\') || p.isAbsolute(name)) {
      throw const CorruptBackupException();
    }
    final target = p.normalize(p.join(root, name));
    if (!p.isWithin(root, target)) throw const CorruptBackupException();
    return target;
  }

  static Future<Uint8List> _readExact(RandomAccessFile file, int n) async {
    final bytes = await file.read(n);
    if (bytes.length != n) throw const CorruptBackupException();
    return bytes;
  }

  static Uint8List _u16(int v) =>
      Uint8List(2)..buffer.asByteData().setUint16(0, v);

  static Uint8List _u64(int v) =>
      Uint8List(8)..buffer.asByteData().setUint64(0, v);

  static int _readU16(Uint8List b) => b.buffer.asByteData().getUint16(0);

  static int _readU64(Uint8List b) => b.buffer.asByteData().getUint64(0);
}
