import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_form_screen.dart';
import 'package:project_mmh/core/presentation/widgets/app_help.dart';
import 'package:project_mmh/core/presentation/widgets/app_text_field.dart';

import '../../helpers/app_harness.dart';

/// Lo que el test controla y observa de la pantalla.
class _Probe {
  int saves = 0;
  final values = <Map<String, dynamic>>[];
  Object? failNext;
  bool skip = false;
  String? blocked;
  int deletes = 0;
  Object? deleteFails;
  Completer<void>? deleteGate;
}

const _help = AppHelp(
  id: 'prueba',
  title: 'Cómo usar',
  body: 'Escribe y se guarda solo.',
);

Widget _screen(
  _Probe p, {
  bool autosave = true,
  bool withDelete = false,
  AppHelp? help,
}) {
  return AppFormScreen(
    title: 'Nota',
    autosave: autosave,
    help: help,
    skip: () => p.skip,
    blockedReason: () => p.blocked,
    onSave: (values) async {
      p.saves++;
      p.values.add(values);
      final error = p.failNext;
      if (error != null) {
        p.failNext = null;
        throw error;
      }
    },
    onDelete:
        withDelete
            ? () async {
              p.deletes++;
              if (p.deleteGate != null) await p.deleteGate!.future;
              if (p.deleteFails != null) throw p.deleteFails!;
            }
            : null,
    deleteTitle: 'Eliminar nota',
    deleteMessage: 'Esta acción no se puede deshacer.',
    child: AppTextField.multiline(name: 'contenido', label: 'Contenido'),
  );
}

/// Abre la pantalla desde otra para poder comprobar que se sale de ella.
Future<void> _open(
  WidgetTester tester,
  _Probe p, {
  bool autosave = true,
  bool withDelete = false,
  AppHelp? help,
}) async {
  await tester.pumpWidget(
    await appHarness(
      Builder(
        builder:
            (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed:
                      () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder:
                              (_) => _screen(
                                p,
                                autosave: autosave,
                                withDelete: withDelete,
                                help: help,
                              ),
                        ),
                      ),
                  child: const Text('abrir'),
                ),
              ),
            ),
      ),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pump();
}

const _pause = Duration(seconds: 2);

void main() {
  group('autoguardado', () {
    testWidgets('guarda tras la pausa y lo indica', (tester) async {
      final p = _Probe();
      await _open(tester, p);

      await _type(tester, 'hola');
      expect(find.text('Guardando…'), findsOneWidget);
      await tester.pump(_pause);
      await tester.pump();

      expect(p.saves, 1);
      expect(p.values.single['contenido'], 'hola');
      expect(find.text('Guardado'), findsOneWidget);
    });

    testWidgets('dos escrituras seguidas producen un solo guardado', (
      tester,
    ) async {
      final p = _Probe();
      await _open(tester, p);

      await _type(tester, 'a');
      await tester.pump(const Duration(seconds: 1));
      await _type(tester, 'ab');
      await tester.pump(_pause);

      expect(p.saves, 1);
      expect(p.values.single['contenido'], 'ab');
    });

    testWidgets('skip: no guarda ni muestra indicador', (tester) async {
      final p = _Probe()..skip = true;
      await _open(tester, p);

      await _type(tester, 'hola');
      await tester.pump(_pause);
      await tester.pump();

      expect(p.saves, 0);
      expect(find.text('Guardado'), findsNothing);
      expect(find.text('Guardando…'), findsNothing);
    });

    testWidgets('bloqueado: no guarda y dice qué falta', (tester) async {
      final p = _Probe()..blocked = 'falta el nombre';
      await _open(tester, p);

      await _type(tester, 'hola');
      await tester.pump(_pause);
      await tester.pump();

      expect(p.saves, 0);
      expect(find.text('Sin guardar · falta el nombre'), findsOneWidget);
    });

    testWidgets('un fallo conserva el texto, no muestra aviso y se reintenta', (
      tester,
    ) async {
      final p = _Probe()..failNext = StateError('SqliteException boom');
      await _open(tester, p);

      await _type(tester, 'hola');
      await tester.pump(_pause);
      await tester.pump();

      expect(find.text('Sin guardar · Reintentar'), findsOneWidget);
      expect(find.text('hola'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.textContaining('boom'), findsNothing);

      await tester.tap(find.text('Sin guardar · Reintentar'));
      await tester.pump();
      await tester.pump();

      expect(p.saves, 2);
      expect(find.text('Guardado'), findsOneWidget);
    });

    testWidgets('al pasar a segundo plano guarda lo pendiente', (tester) async {
      final p = _Probe();
      await _open(tester, p);

      await _type(tester, 'hola');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();

      expect(p.saves, 1);
    });

    testWidgets('después de guardar, el texto no se reinicia al reconstruir', (
      tester,
    ) async {
      final p = _Probe();
      final version = ValueNotifier<int>(1);
      await tester.pumpWidget(
        await appHarness(
          ValueListenableBuilder<int>(
            valueListenable: version,
            builder: (_, v, __) => _screen(p),
          ),
        ),
      );

      await _type(tester, 'hola');
      await tester.pump(_pause);
      await tester.pump();
      expect(p.saves, 1);

      version.value = 2; // el padre se reconstruye, como tras recargar la nota
      await tester.pump();

      expect(find.text('hola'), findsOneWidget);
      await _type(tester, 'hola mundo');
      expect(find.text('hola mundo'), findsOneWidget);
    });
  });

  testWidgets('un campo obligatorio vacío bloquea el guardado con su mensaje', (
    tester,
  ) async {
    final p = _Probe();
    await tester.pumpWidget(
      await appHarness(
        AppFormScreen(
          title: 'Prepaciente',
          autosave: true,
          onSave: (v) async => p.saves++,
          child: Column(
            children: [
              AppTextField.singleLine(
                name: 'nombre',
                label: 'Nombre',
                validator: (v) => (v == null || v.isEmpty) ? 'Requerido' : null,
              ),
              AppTextField.singleLine(name: 'otro', label: 'Otro'),
            ],
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField).at(1), 'algo');
    await tester.pump(_pause);
    await tester.pump();

    expect(p.saves, 0);
    expect(find.text('Sin guardar · Requerido'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'Ana');
    await tester.pump(_pause);
    await tester.pump();
    expect(p.saves, 1);
  });

  testWidgets('si la pantalla se reemplaza con algo pendiente, se guarda', (
    tester,
  ) async {
    // Salir por otra vía que no es "atrás" (p. ej. un context.go al tocar una
    // notificación) no debe perder lo escrito en los últimos segundos.
    final p = _Probe();
    final screen = ValueNotifier<bool>(true);
    await tester.pumpWidget(
      await appHarness(
        ValueListenableBuilder<bool>(
          valueListenable: screen,
          builder: (_, show, __) => show ? _screen(p) : const SizedBox(),
        ),
      ),
    );

    await _type(tester, 'urgente');
    screen.value = false; // la pantalla desaparece antes de los 2 s
    await tester.pump();
    await tester.pump(_pause);

    expect(p.saves, 1);
    expect(p.values.single['contenido'], 'urgente');
  });

  group('salir', () {
    testWidgets('con un guardado pendiente guarda y sale sin preguntar', (
      tester,
    ) async {
      final p = _Probe();
      await _open(tester, p);

      await _type(tester, 'hola');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(p.saves, 1);
      expect(find.text('abrir'), findsOneWidget);
      expect(find.text('Hay cambios sin guardar'), findsNothing);
    });

    testWidgets('con todo guardado sale sin preguntar', (tester) async {
      final p = _Probe();
      await _open(tester, p);

      await _type(tester, 'hola');
      await tester.pump(_pause);
      await tester.pump();
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('abrir'), findsOneWidget);
      expect(find.text('Hay cambios sin guardar'), findsNothing);
    });

    testWidgets(
      'con un fallo pregunta; Seguir editando se queda y Salir sale',
      (tester) async {
        final p = _Probe()..failNext = StateError('boom');
        await _open(tester, p);

        await _type(tester, 'hola');
        await tester.pump(_pause);
        await tester.pump();
        await tester.pageBack();
        await tester.pumpAndSettle();

        expect(find.text('Hay cambios sin guardar'), findsOneWidget);
        await tester.tap(find.text('Seguir editando'));
        await tester.pumpAndSettle();
        expect(find.text('abrir'), findsNothing);

        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Salir'));
        await tester.pumpAndSettle();
        expect(find.text('abrir'), findsOneWidget);
      },
    );
  });

  group('borrar', () {
    testWidgets('confirma, cancela lo pendiente, borra y sale', (tester) async {
      final p = _Probe();
      await _open(tester, p, withDelete: true);

      await _type(tester, 'hola');
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      expect(find.text('Eliminar nota'), findsOneWidget);

      await tester.tap(find.text('Eliminar'));
      await tester.pumpAndSettle();

      expect(p.deletes, 1);
      expect(p.saves, 0, reason: 'lo pendiente se cancela antes de borrar');
      expect(find.text('abrir'), findsOneWidget);
    });

    testWidgets('mientras se borra no se guarda lo pendiente', (tester) async {
      final p = _Probe()..deleteGate = Completer<void>();
      await _open(tester, p, withDelete: true);

      await _type(tester, 'hola');
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eliminar'));
      await tester.pump(const Duration(seconds: 3)); // borrado en curso

      expect(p.saves, 0);

      p.deleteGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('abrir'), findsOneWidget);
    });

    testWidgets('si borrar falla, lo escrito sigue guardándose solo', (
      tester,
    ) async {
      final p = _Probe()..deleteFails = StateError('boom');
      await _open(tester, p, withDelete: true);

      await _type(tester, 'hola');
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eliminar'));
      await tester.pump();
      await tester.pump(_pause);

      expect(p.saves, 1);
    });

    testWidgets('si borrar falla muestra un error amable y se queda', (
      tester,
    ) async {
      final p = _Probe()..deleteFails = StateError('SqliteException boom');
      await _open(tester, p, withDelete: true);

      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eliminar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(
        find.text('No se pudo eliminar. Intenta de nuevo.'),
        findsOneWidget,
      );
      expect(find.textContaining('boom'), findsNothing);
      expect(find.text('abrir'), findsNothing);
    });

    testWidgets('sin onDelete no hay botón de borrar', (tester) async {
      final p = _Probe();
      await _open(tester, p);
      expect(find.byIcon(Icons.delete_outline), findsNothing);
    });
  });

  group('modo manual', () {
    testWidgets('Guardar llama onSave y sale', (tester) async {
      final p = _Probe();
      await _open(tester, p, autosave: false);

      await _type(tester, 'hola');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(p.saves, 1);
      expect(p.values.single['contenido'], 'hola');
      expect(find.text('abrir'), findsOneWidget);
    });

    testWidgets('dos toques seguidos en Guardar llaman onSave una sola vez', (
      tester,
    ) async {
      final gate = Completer<void>();
      var saves = 0;
      await tester.pumpWidget(
        await appHarness(
          AppFormScreen(
            title: 'Paciente',
            onSave: (_) {
              saves++;
              return gate.future;
            },
            child: AppTextField.singleLine(name: 'nombre', label: 'Nombre'),
          ),
        ),
      );

      // Sin frame entre los toques: el botón aún no se ha redibujado.
      await tester.tap(find.text('Guardar'));
      await tester.tap(find.byType(AppButton).last);
      await tester.pump();

      expect(saves, 1);
      gate.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('handlesNavigation: guardar y borrar no cierran la pantalla', (
      tester,
    ) async {
      var saves = 0;
      var deletes = 0;
      await tester.pumpWidget(
        await appHarness(
          Builder(
            builder:
                (context) => Scaffold(
                  body: ElevatedButton(
                    onPressed:
                        () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder:
                                (_) => AppFormScreen(
                                  title: 'Paciente',
                                  handlesNavigation: true,
                                  onSave: (_) async => saves++,
                                  onDelete: () async => deletes++,
                                  deleteTitle: 'Eliminar paciente',
                                  child: AppTextField.singleLine(
                                    name: 'nombre',
                                    label: 'Nombre',
                                  ),
                                ),
                          ),
                        ),
                    child: const Text('abrir'),
                  ),
                ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(saves, 1);
      expect(find.text('Paciente'), findsWidgets, reason: 'sigue abierta');

      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Eliminar').last);
      await tester.pumpAndSettle();
      expect(deletes, 1);
      expect(find.text('Paciente'), findsWidgets, reason: 'sigue abierta');
    });

    testWidgets('con cambios pregunta al salir; sin cambios no', (
      tester,
    ) async {
      final p = _Probe();
      await _open(tester, p, autosave: false);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('abrir'), findsOneWidget);

      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      await _type(tester, 'hola');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Hay cambios sin guardar'), findsOneWidget);

      await tester.tap(find.text('Salir'));
      await tester.pumpAndSettle();
      expect(find.text('abrir'), findsOneWidget);
      expect(p.saves, 0);
    });
  });

  group('ayuda', () {
    testWidgets('muestra la tarjeta y el ? reabre la ayuda', (tester) async {
      final p = _Probe();
      await _open(tester, p, help: _help);

      expect(find.text('Escribe y se guarda solo.'), findsOneWidget);
      await tester.tap(find.text('Entendido'));
      await tester.pumpAndSettle();
      expect(find.text('Escribe y se guarda solo.'), findsNothing);

      await tester.tap(find.byIcon(Icons.help_outline));
      await tester.pumpAndSettle();
      expect(find.text('Escribe y se guarda solo.'), findsOneWidget);
    });

    testWidgets('sin help no hay icono ?', (tester) async {
      final p = _Probe();
      await _open(tester, p);
      expect(find.byIcon(Icons.help_outline), findsNothing);
    });
  });

  testWidgets('AppFormScope.markChanged inicia el autoguardado', (
    tester,
  ) async {
    final p = _Probe();
    late BuildContext inner;
    await tester.pumpWidget(
      await appHarness(
        AppFormScreen(
          title: 'Lista',
          autosave: true,
          onSave: (v) async => p.saves++,
          child: Builder(
            builder: (context) {
              inner = context;
              return const Text('contenido propio');
            },
          ),
        ),
      ),
    );

    AppFormScope.of(inner).markChanged();
    await tester.pump(_pause);

    expect(p.saves, 1);
  });
}
