import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:project_mmh/core/constants/app_constants.dart';
import 'package:project_mmh/core/errors/app_exceptions.dart';
import 'package:project_mmh/core/presentation/widgets/app_feedback.dart';
import 'package:project_mmh/core/presentation/widgets/app_form_screen.dart';
import 'package:project_mmh/core/presentation/widgets/app_image_strip.dart';
import 'package:project_mmh/core/presentation/widgets/app_section_header.dart';
import 'package:project_mmh/features/notas/presentation/providers/notas_providers.dart';
import 'package:project_mmh/features/pacientes/presentation/providers/patients_provider.dart';

/// Fotos elegidas en una nota que todavía no existe. Viven en memoria hasta
/// que la nota se crea; entonces [flushTo] las guarda.
class NotaImagesPending extends ChangeNotifier {
  final List<XFile> _files = [];

  List<XFile> get files => List.unmodifiable(_files);

  void add(XFile file) {
    if (_files.length >= kMaxImagenesPorNota) {
      throw const AppException('Máximo $kMaxImagenesPorNota fotos por nota');
    }
    _files.add(file);
    notifyListeners();
  }

  void removeAt(int index) {
    _files.removeAt(index);
    notifyListeners();
  }

  /// Guarda las fotos pendientes en la nota [idNota]. Las que se guardan salen
  /// de la lista; si alguna falla se conserva y el error se relanza al final.
  Future<void> flushTo(int idNota, WidgetRef ref) async {
    Object? error;
    StackTrace? stack;
    for (final file in List.of(_files)) {
      try {
        await ref.read(notaImagenesProvider(idNota).notifier).addAll([file]);
        _files.remove(file);
      } catch (e, s) {
        error ??= e;
        stack ??= s;
      }
    }
    notifyListeners();
    if (error != null) Error.throwWithStackTrace(error, stack!);
  }
}

/// Sección "Fotos" de una nota. Sin [notaId] las fotos esperan en [pending];
/// con él se guardan y se borran al instante.
class NotaImagesSection extends ConsumerWidget {
  const NotaImagesSection({super.key, this.notaId, required this.pending});

  final int? notaId;
  final NotaImagesPending pending;

  Future<void> _pick(
    BuildContext context,
    WidgetRef ref,
    ImageSource source,
  ) async {
    try {
      final file = await ref.read(imageServiceProvider).pickNotaImage(source);
      if (file == null || !context.mounted) return;
      final id = notaId;
      if (id == null) {
        pending.add(file);
        AppFormScope.of(context).markChanged();
      } else {
        await ref.read(notaImagenesProvider(id).notifier).add(file);
      }
    } catch (e) {
      if (context.mounted) {
        showAppError(context, e, accion: 'guardar la foto');
      }
    }
  }

  Future<void> _remove(BuildContext context, WidgetRef ref, int index) async {
    try {
      final id = notaId;
      if (id == null) {
        pending.removeAt(index);
        return;
      }
      final list = ref.read(notaImagenesProvider(id)).valueOrNull ?? const [];
      await ref
          .read(notaImagenesProvider(id).notifier)
          .remove(list[index].idImagen!);
    } catch (e) {
      if (context.mounted) {
        showAppError(context, e, accion: 'borrar la foto');
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = notaId;
    Widget strip(List<AppImageSource> images, {String? hint}) => AppImageStrip(
      images: images,
      max: kMaxImagenesPorNota,
      hint: hint,
      onAdd: (source) => _pick(context, ref, source),
      onRemove: (i) => _remove(context, ref, i),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppSectionHeader('Fotos'),
        if (id == null)
          ListenableBuilder(
            listenable: pending,
            builder:
                (_, __) => strip([
                  for (final f in pending.files) AppImageSource.picked(f),
                ], hint: 'Se guardan al ponerle nombre'),
          )
        else
          ref
              .watch(notaImagenesProvider(id))
              .when(
                data:
                    (list) => strip([
                      for (final i in list) AppImageSource.stored(i.ruta),
                    ]),
                loading: () => const SizedBox.shrink(),
                error: (e, _) => const SizedBox.shrink(),
              ),
      ],
    );
  }
}

/// Guarda las fotos que esperaban a que la nota existiera. Si alguna falla, avisa
/// sin deshacer la nota recién creada (reintentar la duplicaría).
Future<void> flushNotaFotos(
  BuildContext context,
  WidgetRef ref,
  NotaImagesPending pending,
  int idNota,
) async {
  try {
    await pending.flushTo(idNota, ref);
  } catch (e) {
    if (context.mounted) showAppError(context, e, accion: 'guardar las fotos');
  }
}
