import 'dart:convert';

import 'package:project_mmh/features/notas/domain/nota_item.dart';

enum PlanEstado {
  /// El ítem se compra con la cotización indicada.
  asignado,

  /// No se compra ahora; se ofrece traerlo a la próxima lista.
  pospuesto,
}

/// Decisión de compra de un ítem de la lista. Un ítem sin entrada está «sin
/// decidir».
class PlanEntry {
  const PlanEntry({
    required this.idItem,
    this.idCotizacion,
    this.proveedor,
    this.idOferta,
    required this.estado,
  });

  final String idItem;
  final int? idCotizacion;

  /// Nombre del proveedor al decidir: sirve para avisar si la cotización se
  /// borra después.
  final String? proveedor;

  /// Oferta elegida del proveedor; nulo = la más barata.
  final String? idOferta;
  final PlanEstado estado;

  Map<String, Object?> toJson() => {
    'id_item': idItem,
    if (idCotizacion != null) 'id_cotizacion': idCotizacion,
    if (proveedor != null) 'proveedor': proveedor,
    if (idOferta != null) 'id_oferta': idOferta,
    'estado': estado.name,
  };

  factory PlanEntry.fromJson(Map<String, dynamic> json) => PlanEntry(
    idItem: json['id_item'] as String,
    idCotizacion: json['id_cotizacion'] as int?,
    proveedor: json['proveedor'] as String?,
    idOferta: json['id_oferta'] as String?,
    estado: PlanEstado.values.firstWhere(
      (e) => e.name == json['estado'],
      orElse: () => PlanEstado.pospuesto,
    ),
  );
}

/// Qué cambió entre un plan guardado y la lista actual.
class PlanDiff {
  const PlanDiff({
    this.sinDecidir = const [],
    this.sobrantes = const [],
    this.cotizacionPerdida = const [],
  });

  /// Ítems de la lista sin entrada en el plan.
  final List<NotaItem> sinDecidir;

  /// Entradas de ítems que ya no están en la lista.
  final List<PlanEntry> sobrantes;

  /// Entradas asignadas a una cotización que ya no existe.
  final List<PlanEntry> cotizacionPerdida;

  bool get hasChanges =>
      sinDecidir.isNotEmpty ||
      sobrantes.isNotEmpty ||
      cotizacionPerdida.isNotEmpty;
}

/// Plan de compra de una lista de materiales: una entrada por ítem decidido.
/// Es un valor inmutable; se guarda como JSON en `notas.plan_json`.
class PurchasePlan {
  const PurchasePlan({this.entries = const [], this.decididoEn});

  final List<PlanEntry> entries;

  /// Cuándo se decidió (ISO 8601); se actualiza al cambiar el plan.
  final String? decididoEn;

  bool get isEmpty => entries.isEmpty;

  PlanEntry? entryFor(String idItem) {
    for (final e in entries) {
      if (e.idItem == idItem) return e;
    }
    return null;
  }

  PurchasePlan withEntry(PlanEntry entry, {String? decididoEn}) => PurchasePlan(
    entries: [...entries.where((e) => e.idItem != entry.idItem), entry],
    decididoEn: decididoEn ?? this.decididoEn,
  );

  PurchasePlan withoutEntry(String idItem, {String? decididoEn}) =>
      PurchasePlan(
        entries: entries.where((e) => e.idItem != idItem).toList(),
        decididoEn: decididoEn ?? this.decididoEn,
      );

  /// Compara el plan con la lista actual y las cotizaciones que existen.
  PlanDiff diff({
    required List<NotaItem> items,
    required Set<int> idsCotizaciones,
  }) {
    final ids = {
      for (final i in items)
        if (i.id != null) i.id!,
    };
    return PlanDiff(
      sinDecidir: [
        for (final i in items)
          if (i.id != null && entryFor(i.id!) == null) i,
      ],
      sobrantes: [
        for (final e in entries)
          if (!ids.contains(e.idItem)) e,
      ],
      cotizacionPerdida: [
        for (final e in entries)
          if (ids.contains(e.idItem) &&
              e.estado == PlanEstado.asignado &&
              !idsCotizaciones.contains(e.idCotizacion))
            e,
      ],
    );
  }

  Map<String, Object?> toJson() => {
    if (decididoEn != null) 'decidido_en': decididoEn,
    'entradas': [for (final e in entries) e.toJson()],
  };

  /// Lee el JSON guardado: acepta el texto de la columna, un mapa o `null`.
  static PurchasePlan fromJson(Object? raw) {
    if (raw == null) return const PurchasePlan();
    final Object? decoded =
        raw is String ? (raw.trim().isEmpty ? null : jsonDecode(raw)) : raw;
    if (decoded is! Map) return const PurchasePlan();
    final map = Map<String, dynamic>.from(decoded);
    return PurchasePlan(
      decididoEn: map['decidido_en'] as String?,
      entries: [
        for (final e in (map['entradas'] as List? ?? const []))
          PlanEntry.fromJson(Map<String, dynamic>.from(e as Map)),
      ],
    );
  }
}
