// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'nota_imagen.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_NotaImagen _$NotaImagenFromJson(Map<String, dynamic> json) => _NotaImagen(
  idImagen: (json['id_imagen'] as num?)?.toInt(),
  idNota: (json['id_nota'] as num).toInt(),
  ruta: json['ruta'] as String,
  fecha: json['fecha'] as String,
);

Map<String, dynamic> _$NotaImagenToJson(_NotaImagen instance) =>
    <String, dynamic>{
      'id_imagen': instance.idImagen,
      'id_nota': instance.idNota,
      'ruta': instance.ruta,
      'fecha': instance.fecha,
    };
