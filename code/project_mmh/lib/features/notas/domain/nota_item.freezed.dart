// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'nota_item.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$OfertaPrecio {

 String get id; String? get etiqueta; double get precio;@JsonKey(name: 'por_total') bool get porTotal;
/// Create a copy of OfertaPrecio
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OfertaPrecioCopyWith<OfertaPrecio> get copyWith => _$OfertaPrecioCopyWithImpl<OfertaPrecio>(this as OfertaPrecio, _$identity);

  /// Serializes this OfertaPrecio to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OfertaPrecio&&(identical(other.id, id) || other.id == id)&&(identical(other.etiqueta, etiqueta) || other.etiqueta == etiqueta)&&(identical(other.precio, precio) || other.precio == precio)&&(identical(other.porTotal, porTotal) || other.porTotal == porTotal));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,etiqueta,precio,porTotal);

@override
String toString() {
  return 'OfertaPrecio(id: $id, etiqueta: $etiqueta, precio: $precio, porTotal: $porTotal)';
}


}

/// @nodoc
abstract mixin class $OfertaPrecioCopyWith<$Res>  {
  factory $OfertaPrecioCopyWith(OfertaPrecio value, $Res Function(OfertaPrecio) _then) = _$OfertaPrecioCopyWithImpl;
@useResult
$Res call({
 String id, String? etiqueta, double precio,@JsonKey(name: 'por_total') bool porTotal
});




}
/// @nodoc
class _$OfertaPrecioCopyWithImpl<$Res>
    implements $OfertaPrecioCopyWith<$Res> {
  _$OfertaPrecioCopyWithImpl(this._self, this._then);

  final OfertaPrecio _self;
  final $Res Function(OfertaPrecio) _then;

/// Create a copy of OfertaPrecio
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? etiqueta = freezed,Object? precio = null,Object? porTotal = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,etiqueta: freezed == etiqueta ? _self.etiqueta : etiqueta // ignore: cast_nullable_to_non_nullable
as String?,precio: null == precio ? _self.precio : precio // ignore: cast_nullable_to_non_nullable
as double,porTotal: null == porTotal ? _self.porTotal : porTotal // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [OfertaPrecio].
extension OfertaPrecioPatterns on OfertaPrecio {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OfertaPrecio value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OfertaPrecio() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OfertaPrecio value)  $default,){
final _that = this;
switch (_that) {
case _OfertaPrecio():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OfertaPrecio value)?  $default,){
final _that = this;
switch (_that) {
case _OfertaPrecio() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String? etiqueta,  double precio, @JsonKey(name: 'por_total')  bool porTotal)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _OfertaPrecio() when $default != null:
return $default(_that.id,_that.etiqueta,_that.precio,_that.porTotal);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String? etiqueta,  double precio, @JsonKey(name: 'por_total')  bool porTotal)  $default,) {final _that = this;
switch (_that) {
case _OfertaPrecio():
return $default(_that.id,_that.etiqueta,_that.precio,_that.porTotal);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String? etiqueta,  double precio, @JsonKey(name: 'por_total')  bool porTotal)?  $default,) {final _that = this;
switch (_that) {
case _OfertaPrecio() when $default != null:
return $default(_that.id,_that.etiqueta,_that.precio,_that.porTotal);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _OfertaPrecio implements OfertaPrecio {
  const _OfertaPrecio({required this.id, this.etiqueta, required this.precio, @JsonKey(name: 'por_total') this.porTotal = false});
  factory _OfertaPrecio.fromJson(Map<String, dynamic> json) => _$OfertaPrecioFromJson(json);

@override final  String id;
@override final  String? etiqueta;
@override final  double precio;
@override@JsonKey(name: 'por_total') final  bool porTotal;

/// Create a copy of OfertaPrecio
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OfertaPrecioCopyWith<_OfertaPrecio> get copyWith => __$OfertaPrecioCopyWithImpl<_OfertaPrecio>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$OfertaPrecioToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _OfertaPrecio&&(identical(other.id, id) || other.id == id)&&(identical(other.etiqueta, etiqueta) || other.etiqueta == etiqueta)&&(identical(other.precio, precio) || other.precio == precio)&&(identical(other.porTotal, porTotal) || other.porTotal == porTotal));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,etiqueta,precio,porTotal);

@override
String toString() {
  return 'OfertaPrecio(id: $id, etiqueta: $etiqueta, precio: $precio, porTotal: $porTotal)';
}


}

/// @nodoc
abstract mixin class _$OfertaPrecioCopyWith<$Res> implements $OfertaPrecioCopyWith<$Res> {
  factory _$OfertaPrecioCopyWith(_OfertaPrecio value, $Res Function(_OfertaPrecio) _then) = __$OfertaPrecioCopyWithImpl;
@override @useResult
$Res call({
 String id, String? etiqueta, double precio,@JsonKey(name: 'por_total') bool porTotal
});




}
/// @nodoc
class __$OfertaPrecioCopyWithImpl<$Res>
    implements _$OfertaPrecioCopyWith<$Res> {
  __$OfertaPrecioCopyWithImpl(this._self, this._then);

  final _OfertaPrecio _self;
  final $Res Function(_OfertaPrecio) _then;

/// Create a copy of OfertaPrecio
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? etiqueta = freezed,Object? precio = null,Object? porTotal = null,}) {
  return _then(_OfertaPrecio(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,etiqueta: freezed == etiqueta ? _self.etiqueta : etiqueta // ignore: cast_nullable_to_non_nullable
as String?,precio: null == precio ? _self.precio : precio // ignore: cast_nullable_to_non_nullable
as double,porTotal: null == porTotal ? _self.porTotal : porTotal // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$NotaItem {

/// Identificador estable. Los datos anteriores a la v5 pueden no tenerlo.
 String? get id; String get nombre; num get cantidad; String? get unidad;@JsonKey(name: 'precio_unitario') double? get precioUnitario;/// Etiqueta (marca o presentación) de la oferta principal.
@JsonKey(name: 'etiqueta_precio') String? get etiquetaPrecio;/// Si la oferta principal se capturó por total, ese total; el precio por
/// unidad es entonces total ÷ cantidad y sigue a la cantidad.
@JsonKey(name: 'precio_total') double? get precioTotal;/// Otras ofertas del mismo ítem.
 List<OfertaPrecio> get alternativas;
/// Create a copy of NotaItem
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$NotaItemCopyWith<NotaItem> get copyWith => _$NotaItemCopyWithImpl<NotaItem>(this as NotaItem, _$identity);

  /// Serializes this NotaItem to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is NotaItem&&(identical(other.id, id) || other.id == id)&&(identical(other.nombre, nombre) || other.nombre == nombre)&&(identical(other.cantidad, cantidad) || other.cantidad == cantidad)&&(identical(other.unidad, unidad) || other.unidad == unidad)&&(identical(other.precioUnitario, precioUnitario) || other.precioUnitario == precioUnitario)&&(identical(other.etiquetaPrecio, etiquetaPrecio) || other.etiquetaPrecio == etiquetaPrecio)&&(identical(other.precioTotal, precioTotal) || other.precioTotal == precioTotal)&&const DeepCollectionEquality().equals(other.alternativas, alternativas));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,nombre,cantidad,unidad,precioUnitario,etiquetaPrecio,precioTotal,const DeepCollectionEquality().hash(alternativas));

@override
String toString() {
  return 'NotaItem(id: $id, nombre: $nombre, cantidad: $cantidad, unidad: $unidad, precioUnitario: $precioUnitario, etiquetaPrecio: $etiquetaPrecio, precioTotal: $precioTotal, alternativas: $alternativas)';
}


}

/// @nodoc
abstract mixin class $NotaItemCopyWith<$Res>  {
  factory $NotaItemCopyWith(NotaItem value, $Res Function(NotaItem) _then) = _$NotaItemCopyWithImpl;
@useResult
$Res call({
 String? id, String nombre, num cantidad, String? unidad,@JsonKey(name: 'precio_unitario') double? precioUnitario,@JsonKey(name: 'etiqueta_precio') String? etiquetaPrecio,@JsonKey(name: 'precio_total') double? precioTotal, List<OfertaPrecio> alternativas
});




}
/// @nodoc
class _$NotaItemCopyWithImpl<$Res>
    implements $NotaItemCopyWith<$Res> {
  _$NotaItemCopyWithImpl(this._self, this._then);

  final NotaItem _self;
  final $Res Function(NotaItem) _then;

/// Create a copy of NotaItem
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = freezed,Object? nombre = null,Object? cantidad = null,Object? unidad = freezed,Object? precioUnitario = freezed,Object? etiquetaPrecio = freezed,Object? precioTotal = freezed,Object? alternativas = null,}) {
  return _then(_self.copyWith(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,nombre: null == nombre ? _self.nombre : nombre // ignore: cast_nullable_to_non_nullable
as String,cantidad: null == cantidad ? _self.cantidad : cantidad // ignore: cast_nullable_to_non_nullable
as num,unidad: freezed == unidad ? _self.unidad : unidad // ignore: cast_nullable_to_non_nullable
as String?,precioUnitario: freezed == precioUnitario ? _self.precioUnitario : precioUnitario // ignore: cast_nullable_to_non_nullable
as double?,etiquetaPrecio: freezed == etiquetaPrecio ? _self.etiquetaPrecio : etiquetaPrecio // ignore: cast_nullable_to_non_nullable
as String?,precioTotal: freezed == precioTotal ? _self.precioTotal : precioTotal // ignore: cast_nullable_to_non_nullable
as double?,alternativas: null == alternativas ? _self.alternativas : alternativas // ignore: cast_nullable_to_non_nullable
as List<OfertaPrecio>,
  ));
}

}


/// Adds pattern-matching-related methods to [NotaItem].
extension NotaItemPatterns on NotaItem {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _NotaItem value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _NotaItem() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _NotaItem value)  $default,){
final _that = this;
switch (_that) {
case _NotaItem():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _NotaItem value)?  $default,){
final _that = this;
switch (_that) {
case _NotaItem() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? id,  String nombre,  num cantidad,  String? unidad, @JsonKey(name: 'precio_unitario')  double? precioUnitario, @JsonKey(name: 'etiqueta_precio')  String? etiquetaPrecio, @JsonKey(name: 'precio_total')  double? precioTotal,  List<OfertaPrecio> alternativas)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _NotaItem() when $default != null:
return $default(_that.id,_that.nombre,_that.cantidad,_that.unidad,_that.precioUnitario,_that.etiquetaPrecio,_that.precioTotal,_that.alternativas);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? id,  String nombre,  num cantidad,  String? unidad, @JsonKey(name: 'precio_unitario')  double? precioUnitario, @JsonKey(name: 'etiqueta_precio')  String? etiquetaPrecio, @JsonKey(name: 'precio_total')  double? precioTotal,  List<OfertaPrecio> alternativas)  $default,) {final _that = this;
switch (_that) {
case _NotaItem():
return $default(_that.id,_that.nombre,_that.cantidad,_that.unidad,_that.precioUnitario,_that.etiquetaPrecio,_that.precioTotal,_that.alternativas);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? id,  String nombre,  num cantidad,  String? unidad, @JsonKey(name: 'precio_unitario')  double? precioUnitario, @JsonKey(name: 'etiqueta_precio')  String? etiquetaPrecio, @JsonKey(name: 'precio_total')  double? precioTotal,  List<OfertaPrecio> alternativas)?  $default,) {final _that = this;
switch (_that) {
case _NotaItem() when $default != null:
return $default(_that.id,_that.nombre,_that.cantidad,_that.unidad,_that.precioUnitario,_that.etiquetaPrecio,_that.precioTotal,_that.alternativas);case _:
  return null;

}
}

}

/// @nodoc

@JsonSerializable(explicitToJson: true)
class _NotaItem extends NotaItem {
  const _NotaItem({this.id, required this.nombre, required this.cantidad, this.unidad, @JsonKey(name: 'precio_unitario') this.precioUnitario, @JsonKey(name: 'etiqueta_precio') this.etiquetaPrecio, @JsonKey(name: 'precio_total') this.precioTotal, final  List<OfertaPrecio> alternativas = const []}): _alternativas = alternativas,super._();
  factory _NotaItem.fromJson(Map<String, dynamic> json) => _$NotaItemFromJson(json);

/// Identificador estable. Los datos anteriores a la v5 pueden no tenerlo.
@override final  String? id;
@override final  String nombre;
@override final  num cantidad;
@override final  String? unidad;
@override@JsonKey(name: 'precio_unitario') final  double? precioUnitario;
/// Etiqueta (marca o presentación) de la oferta principal.
@override@JsonKey(name: 'etiqueta_precio') final  String? etiquetaPrecio;
/// Si la oferta principal se capturó por total, ese total; el precio por
/// unidad es entonces total ÷ cantidad y sigue a la cantidad.
@override@JsonKey(name: 'precio_total') final  double? precioTotal;
/// Otras ofertas del mismo ítem.
 final  List<OfertaPrecio> _alternativas;
/// Otras ofertas del mismo ítem.
@override@JsonKey() List<OfertaPrecio> get alternativas {
  if (_alternativas is EqualUnmodifiableListView) return _alternativas;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_alternativas);
}


/// Create a copy of NotaItem
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$NotaItemCopyWith<_NotaItem> get copyWith => __$NotaItemCopyWithImpl<_NotaItem>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$NotaItemToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _NotaItem&&(identical(other.id, id) || other.id == id)&&(identical(other.nombre, nombre) || other.nombre == nombre)&&(identical(other.cantidad, cantidad) || other.cantidad == cantidad)&&(identical(other.unidad, unidad) || other.unidad == unidad)&&(identical(other.precioUnitario, precioUnitario) || other.precioUnitario == precioUnitario)&&(identical(other.etiquetaPrecio, etiquetaPrecio) || other.etiquetaPrecio == etiquetaPrecio)&&(identical(other.precioTotal, precioTotal) || other.precioTotal == precioTotal)&&const DeepCollectionEquality().equals(other._alternativas, _alternativas));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,nombre,cantidad,unidad,precioUnitario,etiquetaPrecio,precioTotal,const DeepCollectionEquality().hash(_alternativas));

@override
String toString() {
  return 'NotaItem(id: $id, nombre: $nombre, cantidad: $cantidad, unidad: $unidad, precioUnitario: $precioUnitario, etiquetaPrecio: $etiquetaPrecio, precioTotal: $precioTotal, alternativas: $alternativas)';
}


}

/// @nodoc
abstract mixin class _$NotaItemCopyWith<$Res> implements $NotaItemCopyWith<$Res> {
  factory _$NotaItemCopyWith(_NotaItem value, $Res Function(_NotaItem) _then) = __$NotaItemCopyWithImpl;
@override @useResult
$Res call({
 String? id, String nombre, num cantidad, String? unidad,@JsonKey(name: 'precio_unitario') double? precioUnitario,@JsonKey(name: 'etiqueta_precio') String? etiquetaPrecio,@JsonKey(name: 'precio_total') double? precioTotal, List<OfertaPrecio> alternativas
});




}
/// @nodoc
class __$NotaItemCopyWithImpl<$Res>
    implements _$NotaItemCopyWith<$Res> {
  __$NotaItemCopyWithImpl(this._self, this._then);

  final _NotaItem _self;
  final $Res Function(_NotaItem) _then;

/// Create a copy of NotaItem
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = freezed,Object? nombre = null,Object? cantidad = null,Object? unidad = freezed,Object? precioUnitario = freezed,Object? etiquetaPrecio = freezed,Object? precioTotal = freezed,Object? alternativas = null,}) {
  return _then(_NotaItem(
id: freezed == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String?,nombre: null == nombre ? _self.nombre : nombre // ignore: cast_nullable_to_non_nullable
as String,cantidad: null == cantidad ? _self.cantidad : cantidad // ignore: cast_nullable_to_non_nullable
as num,unidad: freezed == unidad ? _self.unidad : unidad // ignore: cast_nullable_to_non_nullable
as String?,precioUnitario: freezed == precioUnitario ? _self.precioUnitario : precioUnitario // ignore: cast_nullable_to_non_nullable
as double?,etiquetaPrecio: freezed == etiquetaPrecio ? _self.etiquetaPrecio : etiquetaPrecio // ignore: cast_nullable_to_non_nullable
as String?,precioTotal: freezed == precioTotal ? _self.precioTotal : precioTotal // ignore: cast_nullable_to_non_nullable
as double?,alternativas: null == alternativas ? _self._alternativas : alternativas // ignore: cast_nullable_to_non_nullable
as List<OfertaPrecio>,
  ));
}


}

// dart format on
