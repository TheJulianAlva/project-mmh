import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:project_mmh/core/constants/app_constants.dart';
import 'package:project_mmh/core/errors/app_exceptions.dart';
import 'package:project_mmh/features/notas/domain/nota_imagen.dart';
import 'package:project_mmh/features/notas/domain/purchase_plan.dart';
import 'package:project_mmh/features/pacientes/presentation/providers/patients_provider.dart';
import 'package:project_mmh/features/notas/data/repositories/notas_repository.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';

final notasRepositoryProvider = Provider<NotasRepository>((ref) {
  return NotasRepository();
});

final notasProvider = AsyncNotifierProvider<NotasNotifier, List<Nota>>(
  NotasNotifier.new,
);

class NotasNotifier extends AsyncNotifier<List<Nota>> {
  @override
  Future<List<Nota>> build() async {
    return ref.watch(notasRepositoryProvider).getAllNotas();
  }

  Future<void> _reloadInPlace() async {
    final notas = await ref.read(notasRepositoryProvider).getAllNotas();
    state = AsyncData(notas);
  }

  Future<int> addNota(Nota nota) async {
    final id = await ref.read(notasRepositoryProvider).insertNota(nota);
    await _reloadInPlace();
    return id;
  }

  Future<void> updateNota(Nota nota) async {
    await ref.read(notasRepositoryProvider).updateNota(nota);
    ref.invalidate(notaByIdProvider(nota.idNota!));
    await _reloadInPlace();
  }

  /// Guarda el plan de compra de una lista sobre su versión más reciente.
  Future<void> savePlan(int idLista, PurchasePlan plan) async {
    final nota = await ref.read(notasRepositoryProvider).getNotaById(idLista);
    if (nota == null) return;
    await updateNota(nota.copyWith(plan: plan));
  }

  /// Marca un prepaciente como convertido en el paciente [idExpediente] y
  /// borra sus fotos: ya viven en el expediente (se mueven, no se duplican).
  Future<void> markConverted(int idNota, String idExpediente) async {
    final repo = ref.read(notasRepositoryProvider);
    final nota = await repo.getNotaById(idNota);
    if (nota == null) return;
    await updateNota(
      nota.copyWith(convertido: true, idPacienteConvertido: idExpediente),
    );
    for (final foto in await repo.getImagenes(idNota)) {
      await repo.deleteImagen(foto.idImagen!);
    }
    try {
      await ref.read(imageServiceProvider).deleteNotaImages(idNota);
    } catch (e) {
      debugPrint('No se pudo borrar la carpeta de fotos $idNota: $e');
    }
    ref.invalidate(notaImagenesProvider(idNota));
  }

  Future<void> deleteNota(int id) async {
    // Una lista arrastra sus cotizaciones (ON DELETE CASCADE): sus fotos
    // también se borran.
    final todas =
        state.valueOrNull ??
        await ref.read(notasRepositoryProvider).getAllNotas();
    final ids = [
      id,
      for (final n in todas)
        if (n.idNotaRelacionada == id && n.idNota != null) n.idNota!,
    ];
    await ref.read(notasRepositoryProvider).deleteNota(id);
    final images = ref.read(imageServiceProvider);
    for (final folder in ids) {
      try {
        await images.deleteNotaImages(folder);
      } catch (e) {
        // La nota ya no existe: un archivo que no se pudo borrar no debe
        // hacer parecer que falló el borrado.
        debugPrint('No se pudo borrar la carpeta de fotos $folder: $e');
      }
    }
    ref.invalidate(notaByIdProvider(id));
    await _reloadInPlace();
  }
}

/// Fotos de una nota. Cada una se guarda y se borra por separado.
/// Si la lista de prepacientes muestra también los ya convertidos en paciente.
final mostrarConvertidosProvider = StateProvider<bool>((ref) => false);

final notaImagenesProvider =
    AsyncNotifierProvider.family<NotaImagenesNotifier, List<NotaImagen>, int>(
      NotaImagenesNotifier.new,
    );

class NotaImagenesNotifier extends FamilyAsyncNotifier<List<NotaImagen>, int> {
  @override
  Future<List<NotaImagen>> build(int arg) =>
      ref.watch(notasRepositoryProvider).getImagenes(arg);

  Future<void> add(XFile file) => addAll([file]);

  /// Guarda varias fotos. No guarda ninguna si pasarían del máximo.
  Future<void> addAll(List<XFile> files) async {
    if (files.isEmpty) return;
    final actuales = (state.valueOrNull ?? await future).length;
    if (actuales + files.length > kMaxImagenesPorNota) {
      throw const AppException('Máximo $kMaxImagenesPorNota fotos por nota');
    }
    final repo = ref.read(notasRepositoryProvider);
    final images = ref.read(imageServiceProvider);
    for (final file in files) {
      final ruta = await images.saveNotaImage(file, arg);
      try {
        await repo.insertImagen(
          NotaImagen(
            idNota: arg,
            ruta: ruta,
            fecha: DateTime.now().toIso8601String(),
          ),
        );
      } catch (_) {
        await images.deleteImage(ruta);
        rethrow;
      }
    }
    state = AsyncData(await repo.getImagenes(arg));
  }

  Future<void> remove(int idImagen) async {
    final repo = ref.read(notasRepositoryProvider);
    final actuales = state.valueOrNull ?? await future;
    final target = actuales.firstWhere((i) => i.idImagen == idImagen);
    await repo.deleteImagen(idImagen);
    await ref.read(imageServiceProvider).deleteImage(target.ruta);
    state = AsyncData(await repo.getImagenes(arg));
  }
}

final notaByIdProvider = FutureProvider.family<Nota?, int>((ref, id) {
  return ref.watch(notasRepositoryProvider).getNotaById(id);
});

final notasPorTipoProvider = Provider.family<List<Nota>, NotaTipo>((ref, tipo) {
  final notas = ref.watch(notasProvider).asData?.value ?? [];
  return notas.where((n) => n.tipo == tipo).toList();
});

final cotizacionesDeListaProvider = Provider.family<List<Nota>, int>((
  ref,
  idLista,
) {
  final notas = ref.watch(notasProvider).asData?.value ?? [];
  return notas
      .where(
        (n) => n.tipo == NotaTipo.cotizacion && n.idNotaRelacionada == idLista,
      )
      .toList();
});
