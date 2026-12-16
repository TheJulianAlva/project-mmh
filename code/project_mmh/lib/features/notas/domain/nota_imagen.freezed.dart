// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'nota_imagen.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$NotaImagen {

@JsonKey(name: 'id_imagen') int? get idImagen;@JsonKey(name: 'id_nota') int get idNota; String get ruta; String get fecha;
/// Create a copy of NotaImagen
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$NotaImagenCopyWith<NotaImagen> get copyWith => _$NotaImagenCopyWithImpl<NotaImagen>(this as NotaImagen, _$identity);

  /// Serializes this NotaImagen to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is NotaImagen&&(identical(other.idImagen, idImagen) || other.idImagen == idImagen)&&(identical(other.idNota, idNota) || other.idNota == idNota)&&(identical(other.ruta, ruta) || other.ruta == ruta)&&(identical(other.fecha, fecha) || other.fecha == fecha));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,idImagen,idNota,ruta,fecha);

@override
String toString() {
  return 'NotaImagen(idImagen: $idImagen, idNota: $idNota, ruta: $ruta, fecha: $fecha)';
}


}

/// @nodoc
abstract mixin class $NotaImagenCopyWith<$Res>  {
  factory $NotaImagenCopyWith(NotaImagen value, $Res Function(NotaImagen) _then) = _$NotaImagenCopyWithImpl;
@useResult
$Res call({
@JsonKey(name: 'id_imagen') int? idImagen,@JsonKey(name: 'id_nota') int idNota, String ruta, String fecha
});




}
/// @nodoc
class _$NotaImagenCopyWithImpl<$Res>
    implements $NotaImagenCopyWith<$Res> {
  _$NotaImagenCopyWithImpl(this._self, this._then);

  final NotaImagen _self;
  final $Res Function(NotaImagen) _then;

/// Create a copy of NotaImagen
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? idImagen = freezed,Object? idNota = null,Object? ruta = null,Object? fecha = null,}) {
  return _then(_self.copyWith(
idImagen: freezed == idImagen ? _self.idImagen : idImagen // ignore: cast_nullable_to_non_nullable
as int?,idNota: null == idNota ? _self.idNota : idNota // ignore: cast_nullable_to_non_nullable
as int,ruta: null == ruta ? _self.ruta : ruta // ignore: cast_nullable_to_non_nullable
as String,fecha: null == fecha ? _self.fecha : fecha // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [NotaImagen].
extension NotaImagenPatterns on NotaImagen {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _NotaImagen value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _NotaImagen() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _NotaImagen value)  $default,){
final _that = this;
switch (_that) {
case _NotaImagen():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _NotaImagen value)?  $default,){
final _that = this;
switch (_that) {
case _NotaImagen() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function(@JsonKey(name: 'id_imagen')  int? idImagen, @JsonKey(name: 'id_nota')  int idNota,  String ruta,  String fecha)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _NotaImagen() when $default != null:
return $default(_that.idImagen,_that.idNota,_that.ruta,_that.fecha);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function(@JsonKey(name: 'id_imagen')  int? idImagen, @JsonKey(name: 'id_nota')  int idNota,  String ruta,  String fecha)  $default,) {final _that = this;
switch (_that) {
case _NotaImagen():
return $default(_that.idImagen,_that.idNota,_that.ruta,_that.fecha);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function(@JsonKey(name: 'id_imagen')  int? idImagen, @JsonKey(name: 'id_nota')  int idNota,  String ruta,  String fecha)?  $default,) {final _that = this;
switch (_that) {
case _NotaImagen() when $default != null:
return $default(_that.idImagen,_that.idNota,_that.ruta,_that.fecha);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _NotaImagen implements NotaImagen {
  const _NotaImagen({@JsonKey(name: 'id_imagen') this.idImagen, @JsonKey(name: 'id_nota') required this.idNota, required this.ruta, required this.fecha});
  factory _NotaImagen.fromJson(Map<String, dynamic> json) => _$NotaImagenFromJson(json);

@override@JsonKey(name: 'id_imagen') final  int? idImagen;
@override@JsonKey(name: 'id_nota') final  int idNota;
@override final  String ruta;
@override final  String fecha;

/// Create a copy of NotaImagen
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$NotaImagenCopyWith<_NotaImagen> get copyWith => __$NotaImagenCopyWithImpl<_NotaImagen>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$NotaImagenToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _NotaImagen&&(identical(other.idImagen, idImagen) || other.idImagen == idImagen)&&(identical(other.idNota, idNota) || other.idNota == idNota)&&(identical(other.ruta, ruta) || other.ruta == ruta)&&(identical(other.fecha, fecha) || other.fecha == fecha));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,idImagen,idNota,ruta,fecha);

@override
String toString() {
  return 'NotaImagen(idImagen: $idImagen, idNota: $idNota, ruta: $ruta, fecha: $fecha)';
}


}

/// @nodoc
abstract mixin class _$NotaImagenCopyWith<$Res> implements $NotaImagenCopyWith<$Res> {
  factory _$NotaImagenCopyWith(_NotaImagen value, $Res Function(_NotaImagen) _then) = __$NotaImagenCopyWithImpl;
@override @useResult
$Res call({
@JsonKey(name: 'id_imagen') int? idImagen,@JsonKey(name: 'id_nota') int idNota, String ruta, String fecha
});




}
/// @nodoc
class __$NotaImagenCopyWithImpl<$Res>
    implements _$NotaImagenCopyWith<$Res> {
  __$NotaImagenCopyWithImpl(this._self, this._then);

  final _NotaImagen _self;
  final $Res Function(_NotaImagen) _then;

/// Create a copy of NotaImagen
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? idImagen = freezed,Object? idNota = null,Object? ruta = null,Object? fecha = null,}) {
  return _then(_NotaImagen(
idImagen: freezed == idImagen ? _self.idImagen : idImagen // ignore: cast_nullable_to_non_nullable
as int?,idNota: null == idNota ? _self.idNota : idNota // ignore: cast_nullable_to_non_nullable
as int,ruta: null == ruta ? _self.ruta : ruta // ignore: cast_nullable_to_non_nullable
as String,fecha: null == fecha ? _self.fecha : fecha // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
