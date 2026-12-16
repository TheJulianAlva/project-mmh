// ignore_for_file: invalid_annotation_target
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:uuid/uuid.dart';

part 'nota_item.freezed.dart';
part 'nota_item.g.dart';

/// Texto de un nombre de ítem para compararlo: sin espacios sobrantes, en
/// minúsculas y con los espacios internos colapsados.
String normalizeItemName(String name) =>
    name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// Id de la oferta principal de un ítem (la de `precioUnitario`/`precioTotal`).
const kOfertaPrincipal = 'principal';

/// Precio alternativo de un ítem (otra marca o presentación), guardado dentro
/// del ítem. `precio` es lo que se capturó: por unidad o, si `porTotal`, el
/// total por la cantidad del ítem.
@freezed
abstract class OfertaPrecio with _$OfertaPrecio {
  const factory OfertaPrecio({
    required String id,
    String? etiqueta,
    required double precio,
    @JsonKey(name: 'por_total') @Default(false) bool porTotal,
  }) = _OfertaPrecio;

  factory OfertaPrecio.fromJson(Map<String, dynamic> json) =>
      _$OfertaPrecioFromJson(json);
}

/// Una oferta ya calculada: su precio por unidad según la cantidad del ítem.
class OfertaItem {
  const OfertaItem({
    required this.id,
    this.etiqueta,
    required this.unitario,
    required this.precio,
    required this.porTotal,
  });

  final String id;
  final String? etiqueta;
  final double unitario;

  /// Lo que se capturó (por unidad o total).
  final double precio;
  final bool porTotal;
}

@freezed
abstract class NotaItem with _$NotaItem {
  const NotaItem._();

  @JsonSerializable(explicitToJson: true)
  const factory NotaItem({
    /// Identificador estable. Los datos anteriores a la v5 pueden no tenerlo.
    String? id,
    required String nombre,
    required num cantidad,
    String? unidad,
    @JsonKey(name: 'precio_unitario') double? precioUnitario,

    /// Etiqueta (marca o presentación) de la oferta principal.
    @JsonKey(name: 'etiqueta_precio') String? etiquetaPrecio,

    /// Si la oferta principal se capturó por total, ese total; el precio por
    /// unidad es entonces total ÷ cantidad y sigue a la cantidad.
    @JsonKey(name: 'precio_total') double? precioTotal,

    /// Otras ofertas del mismo ítem.
    @Default([]) List<OfertaPrecio> alternativas,
  }) = _NotaItem;

  /// Ítem con un id nuevo.
  factory NotaItem.withNewId({
    required String nombre,
    required num cantidad,
    String? unidad,
    double? precioUnitario,
  }) => NotaItem(
    id: const Uuid().v4(),
    nombre: nombre,
    cantidad: cantidad,
    unidad: unidad,
    precioUnitario: precioUnitario,
  );

  /// Precio por unidad de la oferta principal.
  double? get unitPrice =>
      precioTotal != null && cantidad > 0
          ? precioTotal! / cantidad
          : precioUnitario;

  /// Todas las ofertas con su precio por unidad: la principal (si hay precio)
  /// y después las alternativas.
  List<OfertaItem> get ofertas => [
    if (unitPrice != null)
      OfertaItem(
        id: kOfertaPrincipal,
        etiqueta: etiquetaPrecio,
        unitario: unitPrice!,
        precio: precioTotal ?? precioUnitario!,
        porTotal: precioTotal != null,
      ),
    for (final a in alternativas)
      if (!a.porTotal || cantidad > 0)
        OfertaItem(
          id: a.id,
          etiqueta: a.etiqueta,
          unitario: a.porTotal ? a.precio / cantidad : a.precio,
          precio: a.precio,
          porTotal: a.porTotal,
        ),
  ];

  /// La oferta de menor precio por unidad (la primera si empatan).
  OfertaItem? get masBarata {
    OfertaItem? best;
    for (final o in ofertas) {
      if (best == null || o.unitario < best.unitario) best = o;
    }
    return best;
  }

  factory NotaItem.fromJson(Map<String, dynamic> json) =>
      _$NotaItemFromJson(json);
}
