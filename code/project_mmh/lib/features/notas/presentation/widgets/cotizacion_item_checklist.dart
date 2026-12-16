import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'package:flutter/services.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:project_mmh/core/constants/app_constants.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_card.dart';
import 'package:project_mmh/core/presentation/widgets/app_selection_sheet.dart';
import 'package:project_mmh/core/presentation/widgets/app_empty_state.dart';
import 'package:project_mmh/core/presentation/widgets/app_sheet.dart';
import 'package:project_mmh/core/presentation/widgets/app_text_field.dart';
import 'package:project_mmh/core/theme/app_opacity.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/core/theme/app_typography.dart';
import 'package:project_mmh/features/notas/presentation/widgets/comparison_table.dart'
    show formatMoney;
import 'package:project_mmh/features/notas/domain/nota_item.dart';

/// Checklist de captura de precios de cotización: cada renglón trae el
/// nombre/cantidad del ítem (heredado de la lista de materiales al sembrar
/// la cotización, o de la propia cotización al editarla) y un campo de
/// precio en línea. El teclado encadena "siguiente" al precio del renglón
/// que sigue, para capturar precios sin volver a tocar la pantalla entre
/// uno y otro. Nombre/cantidad/unidad se corrigen aparte (ícono de lápiz),
/// sin abrir el precio.
class CotizacionItemChecklist extends StatefulWidget {
  const CotizacionItemChecklist({
    super.key,
    this.initialItems = const [],
    this.listaItems = const [],
    required this.onChanged,
  });

  final List<NotaItem> initialItems;

  /// Ítems de la lista de materiales de esta cotización: los que falten se
  /// ofrecen al agregar un ítem.
  final List<NotaItem> listaItems;
  final ValueChanged<List<NotaItem>> onChanged;

  @override
  State<CotizacionItemChecklist> createState() =>
      _CotizacionItemChecklistState();
}

/// Una oferta en edición: precio, etiqueta y si se captura por total.
class _OfferEdit {
  _OfferEdit({
    required this.id,
    String? etiqueta,
    double? precio,
    this.porTotal = false,
  }) : precio = TextEditingController(text: precio?.toString() ?? ''),
       etiqueta = TextEditingController(text: etiqueta ?? ''),
       focus = FocusNode();

  final String id;
  final TextEditingController precio;
  final TextEditingController etiqueta;
  final FocusNode focus;
  bool porTotal;

  double? get value => double.tryParse(precio.text);

  void dispose() {
    precio.dispose();
    etiqueta.dispose();
    focus.dispose();
  }
}

/// Un ítem de la cotización con sus ofertas en edición; la primera es la
/// principal.
class _Row {
  _Row(this.item)
    : offers = [
        _OfferEdit(
          id: kOfertaPrincipal,
          etiqueta: item.etiquetaPrecio,
          precio: item.precioTotal ?? item.precioUnitario,
          porTotal: item.precioTotal != null,
        ),
        for (final a in item.alternativas)
          _OfferEdit(
            id: a.id,
            etiqueta: a.etiqueta,
            precio: a.precio,
            porTotal: a.porTotal,
          ),
      ];

  NotaItem item;
  final List<_OfferEdit> offers;

  /// El ítem con lo que hay en los campos.
  NotaItem build() {
    final main = offers.first;
    final value = main.value;
    final label = main.etiqueta.text.trim();
    return item.copyWith(
      precioUnitario:
          value == null
              ? null
              : (main.porTotal
                  ? (item.cantidad > 0 ? value / item.cantidad : value)
                  : value),
      precioTotal: value != null && main.porTotal ? value : null,
      etiquetaPrecio: label.isEmpty ? null : label,
      alternativas: [
        for (final o in offers.skip(1))
          if (o.value != null)
            OfertaPrecio(
              id: o.id,
              etiqueta:
                  o.etiqueta.text.trim().isEmpty
                      ? null
                      : o.etiqueta.text.trim(),
              precio: o.value!,
              porTotal: o.porTotal,
            ),
      ],
    );
  }

  void dispose() {
    for (final o in offers) {
      o.dispose();
    }
  }
}

class _CotizacionItemChecklistState extends State<CotizacionItemChecklist> {
  late final List<_Row> _rows = widget.initialItems.map(_Row.new).toList();

  void _notify() => widget.onChanged([for (final r in _rows) r.build()]);

  @override
  void dispose() {
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  void _onOfferChanged() {
    setState(() {});
    _notify();
  }

  void _focusNext(_OfferEdit current) {
    final all = [
      for (final r in _rows)
        for (final o in r.offers) o,
    ];
    final i = all.indexOf(current);
    if (i >= 0 && i < all.length - 1) {
      FocusScope.of(context).requestFocus(all[i + 1].focus);
    } else {
      FocusScope.of(context).unfocus();
    }
  }

  void _addOffer(_Row row) {
    if (row.offers.length >= kMaxOfertasPorItem) return;
    setState(() => row.offers.add(_OfferEdit(id: const Uuid().v4())));
    _notify();
  }

  void _removeOffer(_Row row, _OfferEdit offer) {
    setState(() {
      row.offers.remove(offer);
      offer.dispose();
    });
    _notify();
  }

  /// Ítems de la lista que la cotización ya no tiene (por id o, si falta, por
  /// nombre).
  List<NotaItem> _missing() => [
    for (final l in widget.listaItems)
      if (!_rows.any((r) => _sameItem(r.item, l))) l,
  ];

  static bool _sameItem(NotaItem a, NotaItem b) =>
      (a.id != null && b.id != null)
          ? a.id == b.id
          : normalizeItemName(a.nombre) == normalizeItemName(b.nombre);

  /// «Agregar ítem»: primero los de la lista que faltan; si no falta ninguno,
  /// directo al formulario.
  Future<void> _addItem() async {
    final missing = _missing();
    if (missing.isEmpty) return _editDetails();
    final options = [
      for (final m in missing) _AddChoice(m),
      const _AddChoice(null),
    ];
    final pick = await showAppSelectionSheet<_AddChoice>(
      context,
      title: 'Agregar ítem',
      options: options,
      labelOf: (c) => c.item?.nombre ?? 'Escribir otro ítem',
      sublabelOf:
          (c) =>
              c.item == null
                  ? null
                  : '${c.item!.cantidad}'
                      '${c.item!.unidad != null ? ' ${c.item!.unidad}' : ''}',
    );
    if (pick == null || !mounted) return;
    final item = pick.item;
    if (item == null) return _editDetails();
    setState(
      () => _rows.add(
        _Row(
          item.copyWith(
            precioUnitario: null,
            precioTotal: null,
            etiquetaPrecio: null,
            alternativas: const [],
          ),
        ),
      ),
    );
    _notify();
  }

  Future<void> _editDetails({NotaItem? existing, int? index}) async {
    final formKey = GlobalKey<FormBuilderState>();
    final result = await showAppSheet<NotaItem>(
      context,
      title: existing == null ? 'Nuevo ítem' : 'Editar ítem',
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: FormBuilder(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextField.singleLine(
                  name: 'nombre',
                  label: 'Nombre *',
                  initialValue: existing?.nombre,
                  validator:
                      (v) => (v == null || v.isEmpty) ? 'Requerido' : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: AppTextField.decimal(
                        name: 'cantidad',
                        label: 'Cantidad *',
                        initialValue: existing?.cantidad.toString(),
                        validator:
                            (v) =>
                                (v == null || v.isEmpty) ? 'Requerido' : null,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: AppTextField.singleLine(
                        name: 'unidad',
                        label: 'Unidad',
                        initialValue: existing?.unidad,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                AppButton.primary(
                  label: 'Guardar',
                  onPressed: () {
                    if (formKey.currentState?.saveAndValidate() ?? false) {
                      final v = formKey.currentState!.value;
                      Navigator.of(ctx).pop(
                        NotaItem(
                          id: existing?.id ?? const Uuid().v4(),
                          nombre: v['nombre'] as String,
                          cantidad: num.parse(v['cantidad'] as String),
                          unidad:
                              (v['unidad'] as String?)?.isEmpty ?? true
                                  ? null
                                  : v['unidad'] as String,
                          precioUnitario: existing?.precioUnitario,
                          precioTotal: existing?.precioTotal,
                          etiquetaPrecio: existing?.etiquetaPrecio,
                          alternativas: existing?.alternativas ?? const [],
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );

    if (result == null || !mounted) return;
    setState(() {
      if (index != null) {
        _rows[index].item = result;
      } else {
        _rows.add(_Row(result));
      }
    });
    _notify();
  }

  void _removeAt(int index) {
    setState(() => _rows.removeAt(index).dispose());
    _notify();
  }

  Widget _priceField(_OfferEdit o, int i, int j, {required bool isLast}) {
    return SizedBox(
      width: 90,
      child: TextField(
        key: Key('oferta-precio-$i-$j'),
        controller: o.precio,
        focusNode: o.focus,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
        ],
        textInputAction: isLast ? TextInputAction.done : TextInputAction.next,
        decoration: const InputDecoration(
          prefixText: '\$',
          isDense: true,
          hintText: '0.00',
        ),
        onChanged: (_) => _onOfferChanged(),
        onSubmitted: (_) => _focusNext(o),
      ),
    );
  }

  Widget _modeToggle(_OfferEdit o, int i, int j) {
    return SegmentedButton<bool>(
      key: Key('oferta-modo-$i-$j'),
      showSelectedIcon: false,
      style: const ButtonStyle(
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      segments: const [
        ButtonSegment(value: false, label: Text('c/u')),
        ButtonSegment(value: true, label: Text('total')),
      ],
      selected: {o.porTotal},
      onSelectionChanged: (v) {
        o.porTotal = v.first;
        _onOfferChanged();
      },
    );
  }

  /// «= $120.00 c/u» cuando se capturó por total.
  Widget? _equivalent(BuildContext context, _OfferEdit o, num cantidad) {
    final v = o.value;
    if (!o.porTotal || v == null || cantidad <= 0) return null;
    final scheme = Theme.of(context).colorScheme;
    return Text(
      '= ${formatMoney(v / cantidad)} c/u',
      style: AppText.caption.copyWith(color: scheme.onSurfaceVariant),
    );
  }

  /// Un precio dentro de su recuadro: título, etiqueta, monto y c/u / total.
  Widget _offerCard(BuildContext context, _Row row, int i, int j) {
    final scheme = Theme.of(context).colorScheme;
    final o = row.offers[j];
    final isLast = i == _rows.length - 1 && j == row.offers.length - 1;
    final equivalent = _equivalent(context, o, row.item.cantidad);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: AppCard(
        tint: scheme.primary,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Precio ${j + 1}',
                    style: AppText.body.copyWith(
                      fontWeight: FontWeight.w600,
                      color: scheme.primary,
                    ),
                  ),
                ),
                IconButton(
                  key: Key('oferta-quitar-$i-$j'),
                  icon: const Icon(Icons.close, size: 20),
                  onPressed: () => _removeOffer(row, o),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: Key('oferta-etiqueta-$i-$j'),
                    controller: o.etiqueta,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      isDense: true,
                      hintText: 'Marca o presentación',
                    ),
                    onChanged: (_) => _onOfferChanged(),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                _priceField(o, i, j, isLast: isLast),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (equivalent != null) ...[
                  equivalent,
                  const SizedBox(width: AppSpacing.sm),
                ],
                if (row.item.cantidad > 1) _modeToggle(o, i, j),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_rows.isEmpty)
          const AppEmptyState(
            icon: Icons.checklist_rtl,
            title: 'Sin ítems todavía',
          )
        else
          ..._rows.asMap().entries.map((entry) {
            final i = entry.key;
            final row = entry.value;
            final item = row.item;
            final main = row.offers.first;
            final single = row.offers.length == 1;
            final equivalent = _equivalent(context, main, item.cantidad);
            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (i > 0) const Divider(),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.nombre,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            Text(
                              '${item.cantidad}'
                              '${item.unidad != null ? ' ${item.unidad}' : ''}',
                              style: Theme.of(
                                context,
                              ).textTheme.bodySmall?.copyWith(
                                color: scheme.onSurface.withValues(
                                  alpha: AppOpacity.muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (single)
                        _priceField(main, i, 0, isLast: i == _rows.length - 1),
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 20),
                        onPressed:
                            () => _editDetails(existing: row.item, index: i),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 20),
                        onPressed: () => _removeAt(i),
                      ),
                    ],
                  ),
                  if (single)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (equivalent != null) ...[
                          equivalent,
                          const SizedBox(width: AppSpacing.sm),
                        ],
                        if (item.cantidad > 1) _modeToggle(main, i, 0),
                      ],
                    )
                  else
                    for (var j = 0; j < row.offers.length; j++)
                      _offerCard(context, row, i, j),
                  if (row.offers.length < kMaxOfertasPorItem)
                    Align(
                      alignment: Alignment.centerRight,
                      child: KeyedSubtree(
                        key: Key('otro-precio-$i'),
                        child: AppButton.text(
                          label: 'Otro precio',
                          icon: Icons.add,
                          onPressed: () => _addOffer(row),
                        ),
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.sm),
                      child: Text(
                        'Máximo $kMaxOfertasPorItem precios por ítem',
                        textAlign: TextAlign.end,
                        style: AppText.caption.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            );
          }),
        const SizedBox(height: AppSpacing.sm),
        AppButton.secondary(
          label: 'Agregar ítem',
          icon: Icons.add,
          onPressed: _addItem,
        ),
      ],
    );
  }
}

/// Opción de la hoja «Agregar ítem»: un ítem de la lista, o `null` para
/// escribir uno nuevo.
class _AddChoice {
  const _AddChoice(this.item);

  final NotaItem? item;
}
