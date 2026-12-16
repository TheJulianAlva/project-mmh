import 'package:project_mmh/core/utils/validators.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:project_mmh/core/presentation/widgets/app_async_detail.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_feedback.dart';
import 'package:project_mmh/core/presentation/widgets/app_form_screen.dart';
import 'package:project_mmh/core/presentation/widgets/app_help.dart';
import 'package:project_mmh/core/presentation/widgets/app_text_field.dart';
import 'package:project_mmh/core/services/whatsapp_launcher.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/core/theme/app_typography.dart';
import 'package:project_mmh/features/notas/application/prepaciente_conversion.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';
import 'package:project_mmh/features/notas/presentation/providers/notas_providers.dart';
import 'package:project_mmh/features/notas/presentation/widgets/nota_images_section.dart';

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
  final _pending = NotaImagesPending();

  /// El prepaciente tal como está guardado (nulo mientras no se haya creado).
  Nota? _current;

  /// Valores con los que se siembran los campos, una sola vez.
  Nota? _seed;

  @override
  void dispose() {
    _pending.dispose();
    super.dispose();
  }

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
        nombreContacto: (v['nombre_contacto'] as String).trim(),
        telefono: _orNull(v['telefono']),
        tratamientoProbable: _orNull(v['tratamiento_probable']),
        contenido: _orNull(v['contenido']),
      );
      final id = await notifier.addNota(nota);
      _current = nota.copyWith(idNota: id);
      if (mounted) await flushNotaFotos(context, ref, _pending, id);
    } else {
      // Parte de la versión guardada más reciente: la conversión a paciente
      // marca el prepaciente desde otra pantalla y no debe deshacerse aquí.
      final base =
          await ref
              .read(notasRepositoryProvider)
              .getNotaById(current.idNota!) ??
          current;
      final updated = base.copyWith(
        nombreContacto: (v['nombre_contacto'] as String).trim(),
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

  /// Abre el formulario de paciente con lo que hay escrito y las fotos.
  Future<void> _convert(Nota current) async {
    try {
      final fotos = await ref.read(
        notaImagenesProvider(current.idNota!).future,
      );
      final snapshot = current.copyWith(
        nombreContacto: _value('nombre_contacto'),
        telefono: _orNull(_value('telefono')),
        tratamientoProbable: _orNull(_value('tratamiento_probable')),
        contenido: _orNull(_value('contenido')),
      );
      if (!mounted) return;
      await context.push(
        '/patient-create',
        extra: prefillFromPrepaciente(snapshot, fotos),
      );
    } catch (e) {
      if (mounted) showAppError(context, e, accion: 'convertir en paciente');
    }
  }

  Widget _conversionSection(Nota current) {
    final scheme = Theme.of(context).colorScheme;
    final id = current.idNota!;
    final shown = ref.watch(notaByIdProvider(id)).valueOrNull ?? current;
    if (!shown.convertido) {
      return AppButton.secondary(
        label: 'Convertir en paciente',
        icon: Icons.person_add_alt_1,
        onPressed: () => _convert(current),
      );
    }
    final paciente = shown.idPacienteConvertido;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.check_circle_outline, color: scheme.primary, size: 20),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'Convertido',
              style: AppText.body.copyWith(color: scheme.primary),
            ),
          ],
        ),
        if (paciente != null) ...[
          const SizedBox(height: AppSpacing.sm),
          AppButton.secondary(
            label: 'Ver paciente',
            icon: Icons.person_outline,
            onPressed: () => context.go('/pacientes/$paciente'),
          ),
        ],
      ],
    );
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
    final convertido =
        id != null &&
        (ref.watch(notaByIdProvider(id)).valueOrNull ?? current)!.convertido;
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
              _value('contenido').trim().isEmpty &&
              _pending.files.isEmpty,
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
          // Un prepaciente ya convertido es de solo lectura (salvo borrarlo).
          AbsorbPointer(
            key: const ValueKey('prepaciente-campos'),
            absorbing: convertido,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppTextField.singleLine(
                  name: 'nombre_contacto',
                  label: 'Nombre *',
                  initialValue: seed?.nombreContacto,
                  validator: requiredText,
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
              ],
            ),
          ),
          NotaImagesSection(notaId: id, pending: _pending),
          if (current != null) ...[
            const SizedBox(height: AppSpacing.lg),
            _conversionSection(current),
          ],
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
