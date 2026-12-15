import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/features/agenda/data/repositories/agenda_repository.dart';
import 'package:project_mmh/features/agenda/domain/sesion.dart';
import 'package:project_mmh/features/agenda/domain/sesion_rich_model.dart';
import 'package:project_mmh/features/agenda/domain/tratamiento.dart';
import 'package:project_mmh/features/agenda/presentation/providers/agenda_providers.dart';
import 'package:project_mmh/features/clinicas_metas/presentation/providers/clinicas_providers.dart';

/// Cuenta cuántas veces se consulta cada dato.
class _CountingAgenda extends Fake implements AgendaRepository {
  final calls = <String, int>{};

  void _hit(String k) => calls[k] = (calls[k] ?? 0) + 1;

  @override
  Future<List<Sesion>> getAllSesiones() async {
    _hit('all');
    return [];
  }

  @override
  Future<List<SesionRichModel>> getEnrichedSesiones() async {
    _hit('enriched');
    return [];
  }

  @override
  Future<List<Sesion>> getSesionesByTratamiento(int id) async {
    _hit('byTratamiento');
    return [];
  }

  @override
  Future<Tratamiento?> getTratamientoById(int id) async {
    _hit('tratamiento');
    return null;
  }
}

// Borrar una clínica, un periodo o un objetivo borra en cascada tratamientos y
// sesiones; las pantallas que los muestran deben volver a consultarlos.
void main() {
  late _CountingAgenda agenda;
  late ProviderContainer container;

  setUp(() {
    agenda = _CountingAgenda();
    container = ProviderContainer(
      overrides: [agendaRepositoryProvider.overrideWithValue(agenda)],
    );
    addTearDown(container.dispose);
  });

  test('las sesiones se vuelven a consultar al cambiar clínicas', () async {
    final all = container.listen(allSesionesProvider, (_, __) {});
    final rich = container.listen(enrichedSesionesProvider, (_, __) {});
    final byT = container.listen(sesionesByTratamientoProvider(1), (_, __) {});
    final t = container.listen(tratamientoByIdProvider(1), (_, __) {});
    addTearDown(() {
      all.close();
      rich.close();
      byT.close();
      t.close();
    });
    await container.read(allSesionesProvider.future);
    await container.read(enrichedSesionesProvider.future);
    await container.read(sesionesByTratamientoProvider(1).future);
    await container.read(tratamientoByIdProvider(1).future);

    container.read(clinicasUpdateSignalProvider.notifier).state++;
    await container.read(allSesionesProvider.future);
    await container.read(enrichedSesionesProvider.future);
    await container.read(sesionesByTratamientoProvider(1).future);
    await container.read(tratamientoByIdProvider(1).future);

    expect(agenda.calls, {
      'all': 2,
      'enriched': 2,
      'byTratamiento': 2,
      'tratamiento': 2,
    });
  });
}
