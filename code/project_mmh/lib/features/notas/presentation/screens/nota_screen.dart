import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:project_mmh/core/presentation/widgets/app_async_detail.dart';
import 'package:project_mmh/core/presentation/widgets/app_form_screen.dart';
import 'package:project_mmh/core/presentation/widgets/app_help.dart';
import 'package:project_mmh/core/presentation/widgets/app_text_field.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';
import 'package:project_mmh/features/notas/presentation/providers/notas_providers.dart';
import 'package:project_mmh/features/notas/presentation/widgets/nota_images_section.dart';

const _help = AppHelp(
  id: 'nota_general',
  title: 'Notas rápidas',
  body:
      'Escribe lo que necesites: la nota se guarda sola mientras escribes. '
      'Para quitarla, usa la papelera de arriba.',
);

/// Nota general: crear (`notaId` nulo) y editar son la misma pantalla. Una nota
/// nueva no existe hasta que se escribe algo; después se guarda sola.
class NotaScreen extends ConsumerStatefulWidget {
  const NotaScreen({super.key, this.notaId});

  final int? notaId;

  @override
  ConsumerState<NotaScreen> createState() => _NotaScreenState();
}

class _NotaScreenState extends ConsumerState<NotaScreen> {
  final _formKey = GlobalKey<FormBuilderState>();
  final _pending = NotaImagesPending();

  /// La nota tal como está guardada (nula mientras no se haya creado).
  Nota? _current;

  /// Contenido con el que se siembra el campo, una sola vez.
  String? _seed;

  @override
  void dispose() {
    _pending.dispose();
    super.dispose();
  }

  String get _contenido =>
      (_formKey.currentState?.instantValue['contenido'] as String?) ?? '';

  Future<void> _save(Map<String, dynamic> values) async {
    final contenido = values['contenido'] as String?;
    final notifier = ref.read(notasProvider.notifier);
    final current = _current;
    if (current == null) {
      final nota = Nota(
        tipo: NotaTipo.general,
        contenido: contenido,
        fecha: DateTime.now().toIso8601String(),
      );
      final id = await notifier.addNota(nota);
      _current = nota.copyWith(idNota: id);
      if (mounted) await flushNotaFotos(context, ref, _pending, id);
      if (mounted) setState(() {}); // aparece el botón de borrar
    } else {
      final updated = current.copyWith(contenido: contenido);
      await notifier.updateNota(updated);
      _current = updated;
    }
  }

  Widget _form() {
    final id = _current?.idNota;
    return AppFormScreen(
      title: id == null ? 'Nueva nota' : 'Nota',
      autosave: true,
      formKey: _formKey,
      help: _help,
      skip:
          () =>
              _current == null &&
              _contenido.trim().isEmpty &&
              _pending.files.isEmpty,
      onSave: _save,
      onDelete:
          id == null
              ? null
              : () => ref.read(notasProvider.notifier).deleteNota(id),
      deleteTitle: 'Eliminar nota',
      deleteMessage: 'Esta acción no se puede deshacer.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppTextField.multiline(
            name: 'contenido',
            label: 'Escribe tu nota',
            initialValue: _seed,
            maxLines: 12,
            minLines: 6,
          ),
          NotaImagesSection(notaId: id, pending: _pending),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.notaId;
    if (id == null) return _form();
    return AppAsyncDetail<Nota>(
      value: ref.watch(notaByIdProvider(id)),
      title: 'Nota',
      notFoundMessage: 'Nota no encontrada.',
      onRetry: () => ref.invalidate(notaByIdProvider(id)),
      builder: (context, nota) {
        if (_current == null) {
          _current = nota;
          _seed = nota.contenido;
        }
        return _form();
      },
    );
  }
}
