import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:project_mmh/core/services/image_service.dart';

/// Reemplaza al `ImageService` real (que necesita `path_provider`) y registra
/// las operaciones de disco que el repositorio de pacientes pide.
class FakeImageService extends Fake implements ImageService {
  final List<String> deleted = [];
  final List<(String, String)> moved = [];

  /// Rutas de imágenes sueltas borradas con `deleteImage`.
  final List<String> deletedImages = [];

  /// Imágenes guardadas con `saveImage`: (nombre de archivo, subcarpeta).
  final List<(String, String)> saved = [];

  /// Fotos de notas guardadas: (nombre de archivo, id de nota).
  final List<(String, int)> savedNota = [];

  /// Carpetas de notas borradas con `deleteNotaImages`.
  final List<int> deletedNotaFolders = [];

  /// Lo que devolverá `pickImage` (nulo = el usuario canceló).
  XFile? pickResult;

  @override
  Future<XFile?> pickImage(ImageSource source) async => pickResult;

  @override
  Future<String> saveImage(
    XFile imageFile,
    String subDirectory, {
    String root = 'patient_images',
  }) async {
    saved.add((imageFile.name, subDirectory));
    return 'patient_images/$subDirectory/${imageFile.name}';
  }

  @override
  Future<XFile?> pickNotaImage(ImageSource source) async => pickResult;

  @override
  Future<String> saveNotaImage(XFile imageFile, int idNota) async {
    savedNota.add((imageFile.name, idNota));
    return 'nota_images/$idNota/${imageFile.name}';
  }

  @override
  Future<void> deleteNotaImages(int idNota) async =>
      deletedNotaFolders.add(idNota);

  @override
  Future<void> deleteImage(String storedPath) async =>
      deletedImages.add(storedPath);

  @override
  Future<void> deletePatientImages(String subDirectory) async =>
      deleted.add(subDirectory);

  @override
  Future<void> movePatientImages(String oldSub, String newSub) async =>
      moved.add((oldSub, newSub));
}
