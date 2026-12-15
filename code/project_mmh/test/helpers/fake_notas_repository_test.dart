import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';

import 'fake_notas_repository.dart';

Nota _nota(String contenido, {int? relacionada}) => Nota(
  tipo: NotaTipo.general,
  contenido: contenido,
  fecha: '2026-12-15T10:00:00',
  idNotaRelacionada: relacionada,
);

void main() {
  test('insertar devuelve ids consecutivos y se puede leer', () async {
    final repo = FakeNotasRepository();
    final a = await repo.insertNota(_nota('a'));
    final b = await repo.insertNota(_nota('b'));

    expect([a, b], [1, 2]);
    expect((await repo.getNotaById(b))?.contenido, 'b');
    expect(repo.insertCount, 2);
  });

  test('actualizar reemplaza y borrar quita (en cascada)', () async {
    final repo = FakeNotasRepository();
    final lista = await repo.insertNota(_nota('lista'));
    await repo.insertNota(_nota('cotización', relacionada: lista));

    await repo.updateNota(_nota('editada').copyWith(idNota: lista));
    expect((await repo.getNotaById(lista))?.contenido, 'editada');
    expect(repo.updateCount, 1);

    await repo.deleteNota(lista);
    expect(await repo.getAllNotas(), isEmpty);
  });

  test('failNext falla una sola vez', () async {
    final repo = FakeNotasRepository()..failNext = StateError('boom');

    await expectLater(repo.insertNota(_nota('a')), throwsStateError);
    expect(await repo.insertNota(_nota('a')), 1);
    expect(repo.insertCount, 1, reason: 'el intento fallido no cuenta');
  });

  test('las notas iniciales conservan su id', () async {
    final repo = FakeNotasRepository([_nota('x').copyWith(idNota: 7)]);

    expect((await repo.getNotaById(7))?.contenido, 'x');
    expect(await repo.insertNota(_nota('y')), 8);
  });
}
