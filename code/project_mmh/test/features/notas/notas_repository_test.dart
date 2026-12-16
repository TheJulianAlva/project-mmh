import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:project_mmh/features/notas/data/repositories/notas_repository.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_imagen.dart';
import 'package:project_mmh/features/notas/domain/nota_item.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';
import 'package:project_mmh/features/notas/domain/purchase_plan.dart';

import '../../helpers/test_database.dart';

void main() {
  setUpAll(initSqfliteFfi);

  late TestDb testDb;
  late DatabaseHelper helper;
  late NotasRepository repo;

  setUp(() {
    testDb = TestDb.create();
    helper = testDb.helper();
    repo = NotasRepository(dbHelper: helper);
  });

  tearDown(() async {
    await helper.close();
    testDb.dispose();
  });

  Nota lista({String fecha = '2026-09-01T10:00:00.000'}) => Nota(
    tipo: NotaTipo.listaMateriales,
    contenido: 'Materiales endodoncia',
    fecha: fecha,
    items: const [
      NotaItem(nombre: 'Resina', cantidad: 3, unidad: 'pza'),
      NotaItem(nombre: 'Lima', cantidad: 1.5, precioUnitario: 25.5),
    ],
  );

  test('items_json hace ida y vuelta por la base', () async {
    final id = await repo.insertNota(lista());

    final leida = await repo.getNotaById(id);

    expect(leida, isNotNull);
    expect(leida!.tipo, NotaTipo.listaMateriales);
    expect(leida.items, lista().items);
  });

  test(
    'el total de una cotización se calcula desde los items guardados',
    () async {
      final idLista = await repo.insertNota(lista());
      final idCot = await repo.insertNota(
        Nota(
          tipo: NotaTipo.cotizacion,
          fecha: '2026-09-02T10:00:00.000',
          idNotaRelacionada: idLista,
          proveedor: 'Dental Sur',
          items: const [
            NotaItem(nombre: 'Resina', cantidad: 3, precioUnitario: 10),
            NotaItem(nombre: 'Lima', cantidad: 2, precioUnitario: 5.5),
          ],
        ),
      );

      final cot = await repo.getNotaById(idCot);

      expect(cot!.totalCotizacion, closeTo(41.0, 0.0001));
    },
  );

  test('borrar una lista de materiales borra sus cotizaciones', () async {
    final idLista = await repo.insertNota(lista());
    final idCot = await repo.insertNota(
      Nota(
        tipo: NotaTipo.cotizacion,
        fecha: '2026-09-02T10:00:00.000',
        idNotaRelacionada: idLista,
        proveedor: 'Dental Sur',
      ),
    );
    final idOtra = await repo.insertNota(
      const Nota(
        tipo: NotaTipo.general,
        contenido: 'x',
        fecha: '2026-09-03T10:00:00',
      ),
    );

    await repo.deleteNota(idLista);

    expect(await repo.getNotaById(idCot), isNull);
    expect(await repo.getNotaById(idOtra), isNotNull);
  });

  test('convertido se guarda y se lee como booleano', () async {
    final id = await repo.insertNota(
      const Nota(
        tipo: NotaTipo.prepaciente,
        fecha: '2026-09-01T10:00:00.000',
        nombreContacto: 'Luis',
        telefono: '5512345678',
        convertido: true,
      ),
    );

    final leida = await repo.getNotaById(id);

    expect(leida!.convertido, isTrue);
    expect(leida.nombreContacto, 'Luis');
  });

  test('getAllNotas ordena de la más reciente a la más antigua', () async {
    await repo.insertNota(lista()); // fecha por defecto: 2026-09-01
    await repo.insertNota(lista(fecha: '2026-09-03T10:00:00.000'));
    await repo.insertNota(lista(fecha: '2026-09-02T10:00:00.000'));

    final fechas = (await repo.getAllNotas()).map((n) => n.fecha).toList();

    expect(fechas, [
      '2026-09-03T10:00:00.000',
      '2026-09-02T10:00:00.000',
      '2026-09-01T10:00:00.000',
    ]);
  });

  test('updateNota modifica el contenido', () async {
    final id = await repo.insertNota(
      const Nota(
        tipo: NotaTipo.general,
        contenido: 'antes',
        fecha: '2026-09-01T10:00:00.000',
      ),
    );
    final nota = (await repo.getNotaById(id))!;

    await repo.updateNota(nota.copyWith(contenido: 'después'));

    expect((await repo.getNotaById(id))!.contenido, 'después');
  });

  test('plan_json hace ida y vuelta por la base', () async {
    final id = await repo.insertNota(
      lista().copyWith(
        plan: const PurchasePlan(
          decididoEn: '2026-12-15T10:00:00',
          entries: [
            PlanEntry(
              idItem: 'r',
              idCotizacion: 3,
              estado: PlanEstado.asignado,
            ),
          ],
        ),
      ),
    );

    final back = (await repo.getNotaById(id))!;

    expect(back.plan.decididoEn, '2026-12-15T10:00:00');
    expect(back.plan.entryFor('r')!.idCotizacion, 3);
  });

  test('una nota sin plan guarda plan_json nulo', () async {
    final id = await repo.insertNota(lista());
    final db = await helper.database;
    final row =
        (await db.query('notas', where: 'id_nota = ?', whereArgs: [id])).single;
    expect(row['plan_json'], isNull);
  });

  group('imágenes', () {
    test('inserta, lista por nota en orden y borra una', () async {
      final a = await repo.insertNota(lista());
      final b = await repo.insertNota(lista());
      final i1 = await repo.insertImagen(
        NotaImagen(
          idNota: a,
          ruta: 'nota_images/$a/1.jpg',
          fecha: '2026-12-01T10:00:00',
        ),
      );
      await repo.insertImagen(
        NotaImagen(
          idNota: a,
          ruta: 'nota_images/$a/2.jpg',
          fecha: '2026-12-01T10:01:00',
        ),
      );
      await repo.insertImagen(
        NotaImagen(
          idNota: b,
          ruta: 'nota_images/$b/1.jpg',
          fecha: '2026-12-01T10:02:00',
        ),
      );

      expect((await repo.getImagenes(a)).map((i) => i.ruta), [
        'nota_images/$a/1.jpg',
        'nota_images/$a/2.jpg',
      ]);

      await repo.deleteImagen(i1);

      expect((await repo.getImagenes(a)).map((i) => i.ruta), [
        'nota_images/$a/2.jpg',
      ]);
      expect(await repo.getImagenes(b), hasLength(1));
    });

    test('borrar la nota borra sus imágenes', () async {
      final a = await repo.insertNota(lista());
      await repo.insertImagen(
        NotaImagen(
          idNota: a,
          ruta: 'nota_images/$a/1.jpg',
          fecha: '2026-12-01T10:00:00',
        ),
      );

      await repo.deleteNota(a);

      expect(await repo.getImagenes(a), isEmpty);
    });
  });

  group('prepaciente convertido', () {
    Future<void> insertPaciente() async {
      final db = await helper.database;
      await db.insert('pacientes', {
        'id_expediente': 'EXP-1',
        'nombre': 'Ana',
        'primer_apellido': 'López',
        'edad': 30,
        'sexo': 'F',
      });
    }

    Nota prepaciente() => const Nota(
      tipo: NotaTipo.prepaciente,
      fecha: '2026-12-01T09:00:00',
      nombreContacto: 'Ana López',
      convertido: true,
      idPacienteConvertido: 'EXP-1',
    );

    test('guarda y lee convertido con el expediente', () async {
      await insertPaciente();
      final id = await repo.insertNota(prepaciente());

      final back = (await repo.getNotaById(id))!;

      expect(back.convertido, isTrue);
      expect(back.idPacienteConvertido, 'EXP-1');
    });

    test('borrar el prepaciente convertido no toca al paciente', () async {
      await insertPaciente();
      final id = await repo.insertNota(prepaciente());

      await repo.deleteNota(id);

      final db = await helper.database;
      expect(await db.query('pacientes'), hasLength(1));
    });

    test('borrar al paciente deja el prepaciente sin enlace', () async {
      await insertPaciente();
      final id = await repo.insertNota(prepaciente());

      final db = await helper.database;
      await db.delete('pacientes');

      final back = (await repo.getNotaById(id))!;
      expect(back.convertido, isTrue);
      expect(back.idPacienteConvertido, isNull);
    });
  });
}
