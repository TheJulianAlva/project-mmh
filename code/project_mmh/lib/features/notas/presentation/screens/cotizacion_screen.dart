import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:project_mmh/core/presentation/widgets/app_async_detail.dart';
import 'package:project_mmh/core/presentation/widgets/app_form_screen.dart';
import 'package:project_mmh/core/presentation/widgets/app_help.dart';
import 'package:project_mmh/core/presentation/widgets/app_section_header.dart';
import 'package:project_mmh/core/presentation/widgets/app_text_field.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_item.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';
import 'package:project_mmh/features/notas/presentation/providers/notas_providers.dart';
import 'package:project_mmh/features/notas/presentation/widgets/nota_images_section.dart';
import 'package:project_mmh/features/notas/presentation/widgets/cotizacion_item_checklist.dart';

const _help = AppHelp(
  id: 'cotizacion',
  title: 'Cotizaciones',
  body:
      'Escribe el proveedor y ve poniendo el precio de cada ítem; quita los '
      'que ese proveedor no ofrece. Se guarda sola en cuanto hay proveedor.',
);

/// Cotización: crear desde una lista (`listaId`) y editar una existente
/// (`cotizacionId`) son la misma pantalla. Se crea en cuanto hay proveedor y
/// algún dato, y después se guarda sola.
class CotizacionScreen extends ConsumerStatefulWidget {
  const CotizacionScreen({super.key, this.listaId, this.cotizacionId})
    : assert(
        (listaId == null) != (cotizacionId == null),
        'Se indica la lista (nueva) o la cotización (existente), no ambas',
      );

  final int? listaId;
  final int? cotizacionId;

  @override
  ConsumerState<CotizacionScreen> createState() => _CotizacionScreenState();
}

class _CotizacionScreenState extends ConsumerState<CotizacionScreen> {
  final _formKey = GlobalKey<FormBuilderState>();
  final _pending = NotaImagesPending();

  /// La cotización tal como está guardada (nula mientras no se haya creado).
  Nota? _current;

  /// Proveedor con el que se siembra el campo, una sola vez.
  String? _seedProveedor;

  List<NotaItem> _items = [];
  bool _seeded = false;

  @override
  void dispose() {
    _pending.dispose();
    super.dispose();
  }

  String get _proveedor =>
      (_formKey.currentState?.instantValue['proveedor'] as String?) ?? '';

  Future<void> _save(Map<String, dynamic> v) async {
    final notifier = ref.read(notasProvider.notifier);
    final proveedor = v['proveedor'] as String;
    final current = _current;
    if (current == null) {
      final nota = Nota(
        tipo: NotaTipo.cotizacion,
        fecha: DateTime.now().toIso8601String(),
        idNotaRelacionada: widget.listaId,
        proveedor: proveedor,
        items: List.of(_items),
      );
      final id = await notifier.addNota(nota);
      _current = nota.copyWith(idNota: id);
      if (mounted) await flushNotaFotos(context, ref, _pending, id);
    } else {
      final updated = current.copyWith(
        proveedor: proveedor,
        items: List.of(_items),
      );
      await notifier.updateNota(updated);
      _current = updated;
    }
    // Actualiza el título y el botón de borrar.
    if (mounted) setState(() {});
  }

  Widget _form() {
    final current = _current;
    final id = current?.idNota;
    return AppFormScreen(
      title:
          current == null
              ? 'Nueva cotización'
              : (current.proveedor ?? 'Cotización'),
      autosave: true,
      formKey: _formKey,
      help: _help,
      skip:
          () =>
              _current == null &&
              _proveedor.trim().isEmpty &&
              !_items.any((i) => i.precioUnitario != null) &&
              _pending.files.isEmpty,
      blockedReason: () => _proveedor.isEmpty ? 'falta el proveedor' : null,
      onSave: _save,
      onDelete:
          id == null
              ? null
              : () => ref.read(notasProvider.notifier).deleteNota(id),
      deleteTitle: 'Eliminar cotización',
      deleteMessage: 'Esta acción no se puede deshacer.',
      child: Builder(
        builder:
            (scopeContext) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppTextField.singleLine(
                  name: 'proveedor',
                  label: 'Proveedor *',
                  initialValue: _seedProveedor,
                  validator:
                      (v) => (v == null || v.isEmpty) ? 'Requerido' : null,
                ),
                NotaImagesSection(notaId: id, pending: _pending),
                const AppSectionHeader('Ítems'),
                CotizacionItemChecklist(
                  initialItems: _items,
                  onChanged: (items) {
                    _items = items;
                    AppFormScope.of(scopeContext).markChanged();
                  },
                ),
              ],
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cotizacionId = widget.cotizacionId;
    if (cotizacionId != null) {
      return AppAsyncDetail<Nota>(
        value: ref.watch(notaByIdProvider(cotizacionId)),
        title: 'Cotización',
        notFoundMessage: 'Cotización no encontrada.',
        onRetry: () => ref.invalidate(notaByIdProvider(cotizacionId)),
        builder: (context, nota) {
          if (!_seeded) {
            _seeded = true;
            _current = nota;
            _seedProveedor = nota.proveedor;
            _items = List.of(nota.items);
          }
          return _form();
        },
      );
    }

    final listaId = widget.listaId!;
    return AppAsyncDetail<Nota>(
      value: ref.watch(notaByIdProvider(listaId)),
      title: 'Nueva cotización',
      notFoundMessage: 'Lista no encontrada.',
      onRetry: () => ref.invalidate(notaByIdProvider(listaId)),
      builder: (context, lista) {
        if (!_seeded) {
          // Copia por valor de los ítems de la lista, sin precios: así no se
          // pierden si el usuario no toca ninguno.
          _seeded = true;
          _items =
              lista.items.map((i) => i.copyWith(precioUnitario: null)).toList();
        }
        return _form();
      },
    );
  }
}
