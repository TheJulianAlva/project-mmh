// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'nota_item.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_OfertaPrecio _$OfertaPrecioFromJson(Map<String, dynamic> json) =>
    _OfertaPrecio(
      id: json['id'] as String,
      etiqueta: json['etiqueta'] as String?,
      precio: (json['precio'] as num).toDouble(),
      porTotal: json['por_total'] as bool? ?? false,
    );

Map<String, dynamic> _$OfertaPrecioToJson(_OfertaPrecio instance) =>
    <String, dynamic>{
      'id': instance.id,
      'etiqueta': instance.etiqueta,
      'precio': instance.precio,
      'por_total': instance.porTotal,
    };

_NotaItem _$NotaItemFromJson(Map<String, dynamic> json) => _NotaItem(
  id: json['id'] as String?,
  nombre: json['nombre'] as String,
  cantidad: json['cantidad'] as num,
  unidad: json['unidad'] as String?,
  precioUnitario: (json['precio_unitario'] as num?)?.toDouble(),
  etiquetaPrecio: json['etiqueta_precio'] as String?,
  precioTotal: (json['precio_total'] as num?)?.toDouble(),
  alternativas:
      (json['alternativas'] as List<dynamic>?)
          ?.map((e) => OfertaPrecio.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const [],
);

Map<String, dynamic> _$NotaItemToJson(_NotaItem instance) => <String, dynamic>{
  'id': instance.id,
  'nombre': instance.nombre,
  'cantidad': instance.cantidad,
  'unidad': instance.unidad,
  'precio_unitario': instance.precioUnitario,
  'etiqueta_precio': instance.etiquetaPrecio,
  'precio_total': instance.precioTotal,
  'alternativas': instance.alternativas.map((e) => e.toJson()).toList(),
};
