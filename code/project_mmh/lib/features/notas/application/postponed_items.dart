import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_item.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';
import 'package:project_mmh/features/notas/domain/purchase_plan.dart';

/// Una lista de materiales con ítems pospuestos en su plan de compra.
class PostponedSource {
  const PostponedSource({required this.lista, required this.items});

  final Nota lista;

  /// Los ítems pospuestos que siguen en la lista.
  final List<NotaItem> items;
}

List<NotaItem> _postponedOf(Nota lista) => [
  for (final i in lista.items)
    if (i.id != null &&
        lista.plan.entryFor(i.id!)?.estado == PlanEstado.pospuesto)
      i,
];

/// Listas con al menos un ítem pospuesto, la más reciente primero.
List<PostponedSource> postponedSources(List<Nota> notas) {
  final sources = [
    for (final n in notas)
      if (n.tipo == NotaTipo.listaMateriales)
        if (_postponedOf(n).isNotEmpty)
          PostponedSource(lista: n, items: _postponedOf(n)),
  ];
  sources.sort((a, b) => b.lista.fecha.compareTo(a.lista.fecha));
  return sources;
}

/// Copia de los ítems pospuestos de [lista] para una lista nueva: sin
/// precios y con ids nuevos. La lista original no se modifica.
List<NotaItem> copyPostponed(Nota lista) => [
  for (final i in _postponedOf(lista))
    NotaItem.withNewId(
      nombre: i.nombre,
      cantidad: i.cantidad,
      unidad: i.unidad,
    ),
];
