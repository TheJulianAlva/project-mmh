import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/notas/data/repositories/notas_repository.dart';
import 'package:project_mmh/features/notas/domain/nota.dart';
import 'package:project_mmh/features/notas/domain/nota_imagen.dart';
import 'package:project_mmh/features/notas/presentation/providers/notas_providers.dart';
import 'package:project_mmh/features/pacientes/presentation/providers/patients_provider.dart';

import 'app_harness.dart';
import 'fakes.dart';

/// Repositorio de Notas en memoria, para tests de pantallas sin base de datos.
/// `failNext` hace fallar (una sola vez) el siguiente `insertNota` o
/// `updateNota`.
class FakeNotasRepository implements NotasRepository {
  FakeNotasRepository([Iterable<Nota> initial = const []]) {
    for (final nota in initial) {
      final id = nota.idNota ?? _nextId++;
      if (id >= _nextId) _nextId = id + 1;
      stored.add(nota.copyWith(idNota: id));
    }
  }

  final List<Nota> stored = [];
  final List<NotaImagen> imagenes = [];
  int _nextImagenId = 1;
  int insertCount = 0;
  int updateCount = 0;
  Object? failNext;
  int _nextId = 1;

  void _maybeFail() {
    final error = failNext;
    if (error != null) {
      failNext = null;
      throw error;
    }
  }

  @override
  Future<List<Nota>> getAllNotas() async => List.of(stored);

  @override
  Future<Nota?> getNotaById(int id) async {
    for (final nota in stored) {
      if (nota.idNota == id) return nota;
    }
    return null;
  }

  @override
  Future<int> insertNota(Nota nota) async {
    _maybeFail();
    insertCount++;
    final id = _nextId++;
    stored.add(nota.copyWith(idNota: id));
    return id;
  }

  @override
  Future<int> updateNota(Nota nota) async {
    _maybeFail();
    updateCount++;
    final index = stored.indexWhere((n) => n.idNota == nota.idNota);
    if (index < 0) return 0;
    stored[index] = nota;
    return 1;
  }

  @override
  Future<void> deleteNota(int id) async {
    stored.removeWhere((n) => n.idNota == id);
    // Como la base: borrar una lista borra sus cotizaciones (ON DELETE CASCADE).
    stored.removeWhere((n) => n.idNotaRelacionada == id);
    final vivos = {for (final n in stored) n.idNota};
    imagenes.removeWhere((i) => !vivos.contains(i.idNota));
  }

  @override
  Future<List<NotaImagen>> getImagenes(int idNota) async => [
    for (final i in imagenes)
      if (i.idNota == idNota) i,
  ];

  @override
  Future<int> insertImagen(NotaImagen imagen) async {
    _maybeFail();
    final id = _nextImagenId++;
    imagenes.add(imagen.copyWith(idImagen: id));
    return id;
  }

  @override
  Future<void> deleteImagen(int idImagen) async {
    imagenes.removeWhere((i) => i.idImagen == idImagen);
  }
}

/// Monta [screen] dentro de una pantalla "inicio" desde la que se abre, para
/// poder comprobar que se sale de ella. Devuelve cuando la pantalla ya está
/// abierta.
Future<void> pumpNotasScreen(
  WidgetTester tester,
  Widget screen,
  FakeNotasRepository repo, {
  Map<String, Object> prefs = const {},
  FakeImageService? images,
}) async {
  await tester.pumpWidget(
    await appHarness(
      Builder(
        builder:
            (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed:
                      () => Navigator.of(
                        context,
                      ).push(MaterialPageRoute<void>(builder: (_) => screen)),
                  child: const Text('abrir'),
                ),
              ),
            ),
      ),
      prefs: prefs,
      overrides: [
        notasRepositoryProvider.overrideWithValue(repo),
        imageServiceProvider.overrideWithValue(images ?? FakeImageService()),
      ],
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
}
