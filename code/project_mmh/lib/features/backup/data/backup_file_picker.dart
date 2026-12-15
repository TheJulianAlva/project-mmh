import 'package:file_picker/file_picker.dart';

/// Adaptador del selector de archivos del sistema. Aislado para poder
/// sustituirlo en tests y para concentrar aquí cualquier cambio de API del
/// paquete.
class BackupFilePicker {
  const BackupFilePicker();

  /// Pide al usuario un archivo de respaldo y devuelve su ruta, o `null` si
  /// canceló. Se usa `FileType.any` porque `.klk` no tiene tipo MIME conocido.
  Future<String?> pickBackupFile() async {
    final result = await FilePicker.pickFiles();
    return result?.files.single.path;
  }
}
