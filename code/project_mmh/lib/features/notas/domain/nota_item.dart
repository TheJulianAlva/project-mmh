// ignore_for_file: invalid_annotation_target
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:uuid/uuid.dart';

part 'nota_item.freezed.dart';
part 'nota_item.g.dart';

/// Texto de un nombre de ítem para compararlo: sin espacios sobrantes, en
/// minúsculas y con los espacios internos colapsados.
String normalizeItemName(String name) =>
    name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

@freezed
abstract class NotaItem with _$NotaItem {
  const NotaItem._();

  const factory NotaItem({
    /// Identificador estable. Los datos anteriores a la v5 pueden no tenerlo.
    String? id,
    required String nombre,
    required num cantidad,
    String? unidad,
    @JsonKey(name: 'precio_unitario') double? precioUnitario,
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

  factory NotaItem.fromJson(Map<String, dynamic> json) =>
      _$NotaItemFromJson(json);
}
