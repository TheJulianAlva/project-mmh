// ignore_for_file: invalid_annotation_target
import 'package:freezed_annotation/freezed_annotation.dart';

part 'nota_imagen.freezed.dart';
part 'nota_imagen.g.dart';

/// Una foto de una nota. `ruta` es relativa (`nota_images/<id_nota>/…`).
@freezed
abstract class NotaImagen with _$NotaImagen {
  const factory NotaImagen({
    @JsonKey(name: 'id_imagen') int? idImagen,
    @JsonKey(name: 'id_nota') required int idNota,
    required String ruta,
    required String fecha,
  }) = _NotaImagen;

  factory NotaImagen.fromJson(Map<String, dynamic> json) =>
      _$NotaImagenFromJson(json);
}
