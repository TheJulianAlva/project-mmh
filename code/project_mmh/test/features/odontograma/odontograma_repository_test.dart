import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/database/database_helper.dart';
import 'package:project_mmh/features/odontograma/data/odontograma_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/seed.dart';
import '../../helpers/test_database.dart';

void main() {
  setUpAll(initSqfliteFfi);

  late TestDb testDb;
  late DatabaseHelper helper;
  late OdontogramaRepository repo;

  setUp(() async {
    testDb = TestDb.create();
    helper = testDb.helper();
    repo = OdontogramaRepository(helper);
    await seedBase(helper); // paciente EXP-001
  });

  tearDown(() async {
    await helper.close();
    testDb.dispose();
  });

  test(
    'la primera lectura crea el odontograma con las 52 piezas ISO',
    () async {
      final piezas = await repo.getOdontograma('EXP-001');

      expect(piezas, hasLength(52));
      expect(piezas.map((p) => p.iso), contains(36));
      expect(piezas.map((p) => p.iso), contains(85));
      // Ordenadas por número de pieza.
      final isos = piezas.map((p) => p.iso).toList();
      expect(isos, [...isos]..sort());
      expect(piezas.every((p) => p.estadoGeneral == 'Sano'), isTrue);
    },
  );

  test('leer dos veces no duplica odontograma ni piezas', () async {
    await repo.getOdontograma('EXP-001');
    final piezas = await repo.getOdontograma('EXP-001');

    final db = await helper.database;
    expect(piezas, hasLength(52));
    expect(await db.query('odontogramas'), hasLength(1));
    expect(await db.query('piezas_dentales'), hasLength(52));
  });

  test('updatePieza persiste estado general, superficie y sellador', () async {
    final piezas = await repo.getOdontograma('EXP-001');
    final original = piezas.firstWhere((p) => p.iso == 36);

    await repo.updatePieza(
      original.copyWith(
        estadoGeneral: 'ProtesisFija',
        estadoOclusal: 'Caries',
        tieneSellador: true,
      ),
    );

    final releida = (await repo.getOdontograma(
      'EXP-001',
    )).firstWhere((p) => p.iso == 36);
    expect(releida.estadoGeneral, 'ProtesisFija');
    expect(releida.estadoOclusal, 'Caries');
    expect(releida.estadoMesial, 'Sano');
    expect(releida.tieneSellador, isTrue);
  });

  test('solo puede haber un odontograma por paciente', () async {
    await repo.getOdontograma('EXP-001');
    final db = await helper.database;

    await expectLater(
      db.insert('odontogramas', {'id_expediente': 'EXP-001'}),
      throwsA(isA<DatabaseException>()),
    );
  });

  test('borrar al paciente borra su odontograma y sus piezas', () async {
    await repo.getOdontograma('EXP-001');
    final db = await helper.database;

    await db.delete(
      'pacientes',
      where: 'id_expediente = ?',
      whereArgs: ['EXP-001'],
    );

    expect(await db.query('odontogramas'), isEmpty);
    expect(await db.query('piezas_dentales'), isEmpty);
  });
}
