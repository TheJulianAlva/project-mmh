import 'package:project_mmh/core/utils/validators.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:project_mmh/core/presentation/widgets/app_async_detail.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_card.dart';
import 'package:project_mmh/core/presentation/widgets/app_empty_state.dart';
import 'package:project_mmh/core/presentation/widgets/app_form_screen.dart';
import 'package:project_mmh/core/presentation/widgets/app_help.dart';
import 'package:project_mmh/core/presentation/widgets/app_section_header.dart';
import 'package:project_mmh/core/presentation/widgets/app_selection_sheet.dart';
import 'package:project_mmh/core/presentation/widgets/app_text_field.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/core/theme/app_typography.dart';
import 'package:project_mmh/features/clinicas_metas/domain/clinica.dart';
import 'package:project_mmh/features/clinicas_metas/presentation/providers/clinicas_providers.dart';
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';
import 'package:intl/intl.dart';
import 'package:project_mmh/features/notas/application/postponed_items.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_item.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';
import 'package:project_mmh/features/notas/presentation/providers/notas_providers.dart';
import 'package:project_mmh/features/notas/presentation/widgets/nota_images_section.dart';
import 'package:project_mmh/features/notas/presentation/widgets/nota_item_editor.dart';

const _help = AppHelp(
  id: 'lista_materiales',
  title: 'Listas de materiales',
  body:
      'Anota los materiales que necesitas con su cantidad. Se guarda sola en '
      'cuanto le pones nombre. Con la lista guardada puedes pedir cotizaciones '
      'a tus proveedores y comparar precios.',
);

/// Lista de materiales: crear (`listaId` nulo) y editar son la misma pantalla.
/// Se crea en cuanto tiene nombre y después se guarda sola.
class ListaMaterialesScreen extends ConsumerStatefulWidget {
  const ListaMaterialesScreen({super.key, this.listaId});

  final int? listaId;

  @override
  ConsumerState<ListaMaterialesScreen> createState() =>
      _ListaMaterialesScreenState();
}

class _ListaMaterialesScreenState extends ConsumerState<ListaMaterialesScreen> {
  final _formKey = GlobalKey<FormBuilderState>();
  final _pending = NotaImagesPending();

  /// La lista tal como está guardada (nula mientras no se haya creado).
  Nota? _current;

  /// Nombre con el que se siembra el campo, una sola vez.
  String? _seedNombre;

  List<NotaItem> _items = [];
  Clinica? _clinica;

  /// Cambia al traer ítems de otra lista para reconstruir el editor con ellos.
  int _itemsVersion = 0;

  /// Listas de las que ya se trajeron pospuestos.
  final Set<int> _broughtFrom = {};

  @override
  void dispose() {
    _pending.dispose();
    super.dispose();
  }

  String get _nombre =>
      (_formKey.currentState?.instantValue['contenido'] as String?) ?? '';

  Clinica? _findClinica(List<Clinica> clinicas, int? id) {
    if (id == null) return null;
    for (final c in clinicas) {
      if (c.idClinica == id) return c;
    }
    return null;
  }

  Future<void> _pickClinica(
    BuildContext scopeContext,
    List<Clinica> clinicas,
    Clinica? current,
  ) async {
    final scope = AppFormScope.of(scopeContext);
    final selected = await showAppSelectionSheet<Clinica>(
      scopeContext,
      title: 'Clínica',
      options: clinicas,
      labelOf: (c) => c.nombreClinica,
      selected: current,
    );
    if (selected == null || !mounted) return;
    setState(() => _clinica = selected);
    scope.markChanged();
  }

  Future<void> _save(Map<String, dynamic> v) async {
    final notifier = ref.read(notasProvider.notifier);
    final contenido = (v['contenido'] as String).trim();
    final current = _current;
    if (current == null) {
      final nota = Nota(
        tipo: NotaTipo.listaMateriales,
        fecha: DateTime.now().toIso8601String(),
        contenido: contenido,
        idClinica: _clinica?.idClinica,
        items: List.of(_items),
      );
      final id = await notifier.addNota(nota);
      _current = nota.copyWith(idNota: id);
      if (mounted) await flushNotaFotos(context, ref, _pending, id);
    } else {
      // El plan lo guarda el comparador: se toma el más reciente para no
      // pisarlo con el que había al abrir esta pantalla.
      final fresh = await ref
          .read(notasRepositoryProvider)
          .getNotaById(current.idNota!);
      final updated = current.copyWith(
        contenido: contenido,
        idClinica: _clinica?.idClinica ?? current.idClinica,
        items: List.of(_items),
        plan: fresh?.plan ?? current.plan,
      );
      await notifier.updateNota(updated);
      _current = updated;
    }
    // Actualiza el título, el borrado y la sección de cotizaciones.
    if (mounted) setState(() {});
  }

  void _bringPostponed(BuildContext scopeContext, Nota source) {
    final scope = AppFormScope.of(scopeContext);
    setState(() {
      _items = [..._items, ...copyPostponed(source)];
      _itemsVersion++;
      _broughtFrom.add(source.idNota!);
    });
    scope.markChanged();
  }

  Future<void> _pickPostponed(
    BuildContext scopeContext,
    List<PostponedSource> sources,
  ) async {
    final picked = await showAppSelectionSheet<PostponedSource>(
      scopeContext,
      title: 'Traer pospuestos de',
      options: sources,
      labelOf: (s) => s.lista.contenido ?? 'Lista de materiales',
      sublabelOf: (s) => _fecha(s.lista.fecha),
    );
    if (picked == null || !mounted || !scopeContext.mounted) return;
    _bringPostponed(scopeContext, picked.lista);
  }

  static String _fecha(String iso) =>
      DateFormat('d MMM y', 'es_ES').format(DateTime.parse(iso));

  Widget _postponedOffer(BuildContext scopeContext) {
    final sources = [
      for (final s in postponedSources(
        ref.watch(notasProvider).valueOrNull ?? const [],
      ))
        if (!_broughtFrom.contains(s.lista.idNota)) s,
    ];
    if (sources.isEmpty) return const SizedBox.shrink();
    final single = sources.length == 1 ? sources.single : null;
    final scheme = Theme.of(context).colorScheme;
    // Texto largo (nombre de la lista y fecha): se parte en líneas en vez de
    // desbordar como lo haría un botón.
    return InkWell(
      onTap:
          () =>
              single == null
                  ? _pickPostponed(scopeContext, sources)
                  : _bringPostponed(scopeContext, single.lista),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: [
            Icon(Icons.history, color: scheme.primary, size: 20),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                single == null
                    ? 'Traer pospuestos de otra lista'
                    : 'Traer pospuestos de «${single.lista.contenido}» '
                        '(${_fecha(single.lista.fecha)})',
                style: AppText.body.copyWith(color: scheme.primary),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Guarda lo pendiente de la lista y solo entonces abre [route]: esa
  /// pantalla lee la lista guardada. Si no se pudo guardar, se queda aquí (el
  /// motivo ya se muestra en el estado de guardado).
  Future<void> _saveThenPush(BuildContext scopeContext, String route) async {
    final router = GoRouter.of(context);
    final saved = await AppFormScope.of(scopeContext).flush();
    if (saved && mounted) router.push(route);
  }

  String _deleteMessage(int cotizaciones) {
    if (cotizaciones == 0) return 'Esta acción no se puede deshacer.';
    if (cotizaciones == 1) {
      return 'Esta acción no se puede deshacer y también eliminará su '
          'cotización.';
    }
    return 'Esta acción no se puede deshacer y también eliminará sus '
        '$cotizaciones cotizaciones.';
  }

  Widget _cotizacionCard(BuildContext context, int listaId, Nota c) {
    return SizedBox(
      width: 220,
      child: AppCard(
        onTap:
            () => context.push(
              '/notas/materiales/$listaId/cotizacion/${c.idNota}',
            ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              c.proveedor ?? '(Sin proveedor)',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: ListView(
                children:
                    c.items
                        .map(
                          (i) => Text(
                            '${i.nombre} x${i.cantidad}'
                            '${i.precioUnitario != null ? ' — \$${i.precioUnitario}' : ''}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        )
                        .toList(),
              ),
            ),
            const Divider(),
            Text(
              'Total: \$${c.totalCotizacion.toStringAsFixed(2)}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _form() {
    final current = _current;
    final id = current?.idNota;
    final cotizaciones =
        id == null
            ? const <Nota>[]
            : ref.watch(cotizacionesDeListaProvider(id));
    final periodId = ref.watch(lastViewedPeriodIdProvider);
    final clinicasAsync =
        periodId == null
            ? const AsyncValue<List<Clinica>>.data([])
            : ref.watch(clinicasByPeriodoProvider(periodId));

    return AppFormScreen(
      title:
          current == null
              ? 'Nueva lista de materiales'
              : (current.contenido ?? 'Lista de materiales'),
      autosave: true,
      formKey: _formKey,
      help: _help,
      skip:
          () =>
              _current == null &&
              _nombre.trim().isEmpty &&
              _items.isEmpty &&
              _clinica == null &&
              _pending.files.isEmpty,
      blockedReason:
          () => _nombre.trim().isEmpty ? 'falta el nombre de la lista' : null,
      onSave: _save,
      onDelete:
          id == null
              ? null
              : () => ref.read(notasProvider.notifier).deleteNota(id),
      deleteTitle: 'Eliminar lista de materiales',
      deleteMessage: _deleteMessage(cotizaciones.length),
      child: Builder(
        builder:
            (scopeContext) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppTextField.singleLine(
                  name: 'contenido',
                  label: 'Nombre de la lista *',
                  initialValue: _seedNombre,
                  validator: requiredText,
                ),
                const SizedBox(height: AppSpacing.sm),
                clinicasAsync.when(
                  data: (clinicas) {
                    final selected =
                        _clinica ?? _findClinica(clinicas, current?.idClinica);
                    return AppButton.secondary(
                      label:
                          selected?.nombreClinica ??
                          'Asociar clínica (opcional)',
                      onPressed:
                          clinicas.isEmpty
                              ? null
                              : () => _pickClinica(
                                scopeContext,
                                clinicas,
                                selected,
                              ),
                    );
                  },
                  loading: () => const SizedBox.shrink(),
                  error: (e, s) => const SizedBox.shrink(),
                ),
                NotaImagesSection(notaId: id, pending: _pending),
                const AppSectionHeader('Ítems'),
                if (widget.listaId == null && id == null)
                  _postponedOffer(scopeContext),
                NotaItemEditor(
                  key: ValueKey(_itemsVersion),
                  initialItems: _items,
                  onChanged: (items) {
                    _items = items;
                    AppFormScope.of(scopeContext).markChanged();
                  },
                ),
                if (id != null) ...[
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const AppSectionHeader('Cotizaciones'),
                      AppButton.text(
                        label: 'Agregar cotización',
                        icon: Icons.add,
                        onPressed:
                            () => _saveThenPush(
                              scopeContext,
                              '/notas/materiales/$id/cotizacion-nueva',
                            ),
                      ),
                    ],
                  ),
                  if (cotizaciones.isEmpty)
                    const AppEmptyState(
                      icon: Icons.request_quote_outlined,
                      title: 'Aún no hay cotizaciones.',
                    )
                  else
                    SizedBox(
                      height: 260,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: cotizaciones.length,
                        separatorBuilder:
                            (_, __) => const SizedBox(width: AppSpacing.md),
                        itemBuilder:
                            (context, index) => _cotizacionCard(
                              context,
                              id,
                              cotizaciones[index],
                            ),
                      ),
                    ),
                  if (cotizaciones.length >= 2) ...[
                    const SizedBox(height: AppSpacing.md),
                    AppButton.secondary(
                      label: 'Comparar cotizaciones',
                      icon: Icons.compare_arrows,
                      onPressed:
                          () => _saveThenPush(
                            scopeContext,
                            '/notas/materiales/$id/comparar',
                          ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                ],
              ],
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.listaId;
    if (id == null) return _form();
    return AppAsyncDetail<Nota>(
      value: ref.watch(notaByIdProvider(id)),
      title: 'Lista de materiales',
      notFoundMessage: 'Lista no encontrada.',
      onRetry: () => ref.invalidate(notaByIdProvider(id)),
      builder: (context, lista) {
        if (_current == null) {
          _current = lista;
          _seedNombre = lista.contenido;
          _items = List.of(lista.items);
        }
        return _form();
      },
    );
  }
}
