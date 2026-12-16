import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';
import 'package:project_mmh/features/notas/presentation/widgets/prepaciente_list_view.dart';

import '../../helpers/fake_notas_repository.dart';

Nota _p(int id, String nombre, {bool convertido = false}) => Nota(
  idNota: id,
  tipo: NotaTipo.prepaciente,
  fecha: '2026-12-01T09:00:00',
  nombreContacto: nombre,
  convertido: convertido,
);

Future<void> _open(WidgetTester t, List<Nota> notas) => pumpNotasScreen(
  t,
  const Scaffold(body: PrepacienteListView()),
  FakeNotasRepository(notas),
);

void main() {
  testWidgets('los convertidos se ocultan y el filtro los muestra', (t) async {
    await _open(t, [_p(1, 'Ana'), _p(2, 'Beto', convertido: true)]);

    expect(find.text('Ana'), findsOneWidget);
    expect(find.text('Beto'), findsNothing);

    await t.tap(find.text('Mostrar convertidos'));
    await t.pumpAndSettle();

    expect(find.text('Beto'), findsOneWidget);
    expect(find.text('Convertido'), findsOneWidget);
  });

  testWidgets('sin convertidos no se ofrece el filtro', (t) async {
    await _open(t, [_p(1, 'Ana')]);
    expect(find.text('Mostrar convertidos'), findsNothing);
  });

  testWidgets('si todos están convertidos lo explica y deja verlos', (t) async {
    await _open(t, [_p(2, 'Beto', convertido: true)]);

    expect(find.text('Beto'), findsNothing);
    expect(find.text('No hay prepacientes registrados.'), findsOneWidget);
    expect(find.text('Mostrar convertidos'), findsOneWidget);
  });
}
