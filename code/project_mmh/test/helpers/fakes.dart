import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/services/image_service.dart';

/// Reemplaza al `ImageService` real (que necesita `path_provider`) y registra
/// las operaciones de disco que el repositorio de pacientes pide.
class FakeImageService extends Fake implements ImageService {
  final List<String> deleted = [];
  final List<(String, String)> moved = [];

  @override
  Future<void> deletePatientImages(String subDirectory) async =>
      deleted.add(subDirectory);

  @override
  Future<void> movePatientImages(String oldSub, String newSub) async =>
      moved.add((oldSub, newSub));
}
