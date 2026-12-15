import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:project_mmh/core/presentation/widgets/app_async_detail.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_feedback.dart';
import 'package:project_mmh/core/presentation/widgets/app_form_screen.dart';
import 'package:project_mmh/core/presentation/widgets/app_help.dart';
import 'package:project_mmh/core/presentation/widgets/app_text_field.dart';
import 'package:project_mmh/core/services/whatsapp_launcher.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';
import 'package:project_mmh/features/notas/presentation/providers/notas_providers.dart';

const _help = AppHelp(
  id: 'prepaciente',
  title: 'Prepacientes',
  body:
      'Guarda aquí a quien todavía no es tu paciente: su nombre, teléfono y el '
      'tratamiento que podría necesitar. Se guarda solo en cuanto escribes el '
      'nombre.',
);

/// Prepaciente: crear (`notaId` nulo) y editar son la misma pantalla. Se crea
/// en cuanto hay un nombre y después se guarda sola.
class PrepacienteScreen extends ConsumerStatefulWidget {
  const PrepacienteScreen({super.key, this.notaId});

  final int? notaId;

  @override
  ConsumerState<PrepacienteScreen> createState() => _PrepacienteScreenState();
}

class _PrepacienteScreenState extends ConsumerState<PrepacienteScreen> {
  final _formKey = GlobalKey<FormBuilderState>();

  /// El prepaciente tal como está guardado (nulo mientras no se haya creado).
  Nota? _current;

  /// Valores con los que se siembran los campos, una sola vez.
  Nota? _seed;

  String _value(String name) =>
      (_formKey.currentState?.instantValue[name] as String?) ?? '';

  static String? _orNull(Object? value) {
    final text = value as String?;
    return (text == null || text.isEmpty) ? null : text;
  }

  Future<void> _save(Map<String, dynamic> v) async {
    final notifier = ref.read(notasProvider.notifier);
    final current = _current;
    if (current == null) {
      final nota = Nota(
        tipo: NotaTipo.prepaciente,
        fecha: DateTime.now().toIso8601String(),
        nombreContacto: v['nombre_contacto'] as String,
        telefono: _orNull(v['telefono']),
        tratamientoProbable: _orNull(v['tratamiento_probable']),
        contenido: _orNull(v['contenido']),
      );
      final id = await notifier.addNota(nota);
      _current = nota.copyWith(idNota: id);
    } else {
      final updated = current.copyWith(
        nombreContacto: v['nombre_contacto'] as String,
        telefono: _orNull(v['telefono']),
        tratamientoProbable: _orNull(v['tratamiento_probable']),
        contenido: _orNull(v['contenido']),
      );
      await notifier.updateNota(updated);
      _current = updated;
    }
    // Actualiza el título, el botón de borrar y el de WhatsApp.
    if (mounted) setState(() {});
  }

  Future<void> _openWhatsApp(String telefono) async {
    try {
      await launchWhatsApp(telefono);
    } catch (e) {
      if (mounted) showAppError(context, e, accion: 'abrir WhatsApp');
    }
  }

  Widget _form() {
    final current = _current;
    final id = current?.idNota;
    final seed = _seed;
    final telefono = current?.telefono;
    return AppFormScreen(
      title:
          current == null
              ? 'Nuevo prepaciente'
              : (current.nombreContacto ?? 'Prepaciente'),
      autosave: true,
      formKey: _formKey,
      help: _help,
      skip:
          () =>
              _current == null &&
              _value('nombre_contacto').trim().isEmpty &&
              _value('telefono').trim().isEmpty &&
              _value('tratamiento_probable').trim().isEmpty &&
              _value('contenido').trim().isEmpty,
      blockedReason:
          () => _value('nombre_contacto').isEmpty ? 'falta el nombre' : null,
      onSave: _save,
      onDelete:
          id == null
              ? null
              : () => ref.read(notasProvider.notifier).deleteNota(id),
      deleteTitle: 'Eliminar prepaciente',
      deleteMessage: 'Esta acción no se puede deshacer.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppTextField.singleLine(
            name: 'nombre_contacto',
            label: 'Nombre *',
            initialValue: seed?.nombreContacto,
            validator: (v) => (v == null || v.isEmpty) ? 'Requerido' : null,
          ),
          const SizedBox(height: AppSpacing.sm),
          AppTextField.phone(
            name: 'telefono',
            label: 'Teléfono',
            initialValue: seed?.telefono,
            maxLength: 10,
          ),
          const SizedBox(height: AppSpacing.sm),
          AppTextField.singleLine(
            name: 'tratamiento_probable',
            label: 'Tratamiento probable',
            initialValue: seed?.tratamientoProbable,
          ),
          const SizedBox(height: AppSpacing.sm),
          AppTextField.multiline(
            name: 'contenido',
            label: 'Observaciones',
            initialValue: seed?.contenido,
            maxLines: 5,
            minLines: 3,
          ),
          if (telefono != null) ...[
            const SizedBox(height: AppSpacing.lg),
            AppButton.primary(
              label: 'Contactar por WhatsApp',
              icon: Icons.chat,
              onPressed: () => _openWhatsApp(telefono),
            ),
          ],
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
      title: 'Prepaciente',
      notFoundMessage: 'Prepaciente no encontrado.',
      onRetry: () => ref.invalidate(notaByIdProvider(id)),
      builder: (context, nota) {
        if (_current == null) {
          _current = nota;
          _seed = nota;
        }
        return _form();
      },
    );
  }
}
