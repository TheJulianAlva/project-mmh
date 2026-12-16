import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:project_mmh/core/services/image_service.dart';

void main() {
  late Directory root;
  late Directory source;
  late ImageService service;

  setUp(() {
    root = Directory.systemTemp.createTempSync('klinik_img_root_');
    source = Directory.systemTemp.createTempSync('klinik_img_src_');
    ImageService.debugSetRoot(root.path);
    service = ImageService();
  });

  tearDown(() {
    root.deleteSync(recursive: true);
    source.deleteSync(recursive: true);
  });

  XFile pic(String name) {
    final f = File(p.join(source.path, name))..writeAsBytesSync([1, 2, 3]);
    return XFile(f.path);
  }

  test('toRelativePath reconoce nota_images y patient_images', () {
    expect(
      ImageService.toRelativePath('/data/user/0/app/nota_images/3/a.jpg'),
      'nota_images/3/a.jpg',
    );
    expect(
      ImageService.toRelativePath('/x/patient_images/EXP-1/a.jpg'),
      'patient_images/EXP-1/a.jpg',
    );
    expect(
      ImageService.toRelativePath('nota_images/3/a.jpg'),
      'nota_images/3/a.jpg',
    );
  });

  test(
    'saveNotaImage guarda bajo nota_images/<id> y devuelve ruta relativa',
    () async {
      final rel = await service.saveNotaImage(pic('foto.jpg'), 7);

      expect(rel, startsWith('nota_images/7/'));
      expect(rel, endsWith('.jpg'));
      expect(ImageService.resolveFile(rel).existsSync(), isTrue);
      expect(File(p.join(root.path, rel)).existsSync(), isTrue);
    },
  );

  test('deleteNotaImages borra solo la carpeta de esa nota', () async {
    final a = await service.saveNotaImage(pic('a.jpg'), 1);
    final b = await service.saveNotaImage(pic('b.jpg'), 2);
    final patient = File(p.join(root.path, 'patient_images', 'EXP-1', 'x.jpg'))
      ..createSync(recursive: true);

    await service.deleteNotaImages(1);

    expect(ImageService.resolveFile(a).existsSync(), isFalse);
    expect(
      Directory(p.join(root.path, 'nota_images', '1')).existsSync(),
      isFalse,
    );
    expect(ImageService.resolveFile(b).existsSync(), isTrue);
    expect(patient.existsSync(), isTrue);
  });

  test('deleteNotaImages de una nota sin fotos no falla', () async {
    await service.deleteNotaImages(99);
  });

  test(
    'deleteImage borra un archivo suelto y tolera uno inexistente',
    () async {
      final rel = await service.saveNotaImage(pic('a.jpg'), 1);
      await service.deleteImage(rel);
      expect(ImageService.resolveFile(rel).existsSync(), isFalse);
      await service.deleteImage(rel);
    },
  );
}
