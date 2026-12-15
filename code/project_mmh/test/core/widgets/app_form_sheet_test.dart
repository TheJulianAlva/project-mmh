import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_form_sheet.dart';
import 'package:project_mmh/core/presentation/widgets/app_text_field.dart';

import '../../helpers/app_harness.dart';

class _Harness {
  Object? result;
  bool closed = false;
  final submitted = <Map<String, dynamic>>[];
  int deletes = 0;
}

Future<_Harness> _open(
  WidgetTester tester, {
  Future<Object?> Function(Map<String, dynamic>)? onSubmit,
  Map<String, dynamic> initialValues = const {},
  bool withDelete = false,
}) async {
  final h = _Harness();
  await tester.pumpWidget(
    await appHarness(
      Builder(
        builder:
            (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    h.result = await showAppFormSheet<Object>(
                      context,
                      title: 'Nuevo Periodo',
                      initialValues: initialValues,
                      fields:
                          (_) => AppTextField.singleLine(
                            name: 'nombre',
                            label: 'Nombre',
                            validator:
                                (v) =>
                                    (v == null || v.isEmpty)
                                        ? 'Requerido'
                                        : null,
                          ),
                      onSubmit: (values) {
                        h.submitted.add(values);
                        return onSubmit?.call(values) ?? Future.value('ok');
                      },
                      onDelete:
                          withDelete
                              ? () async {
                                h.deletes++;
                              }
                              : null,
                      deleteTitle: '¿Eliminar periodo?',
                      deleteMessage: 'No se puede deshacer.',
                    );
                    h.closed = true;
                  },
                  child: const Text('abrir'),
                ),
              ),
            ),
      ),
    ),
  );
  await tester.tap(find.text('abrir'));
  await tester.pumpAndSettle();
  return h;
}

void main() {
  testWidgets('con un campo requerido vacío muestra el error y no envía', (
    tester,
  ) async {
    final h = await _open(tester);

    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('Requerido'), findsOneWidget);
    expect(h.submitted, isEmpty);
    expect(find.text('Nuevo Periodo'), findsOneWidget);
  });

  testWidgets(
    'con valores válidos envía el mapa, cierra y devuelve el resultado',
    (tester) async {
      final h = await _open(tester, onSubmit: (_) async => 'listo');

      await tester.enterText(find.byType(TextField), '2027-1');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(h.submitted.single['nombre'], '2027-1');
      expect(h.closed, isTrue);
      expect(h.result, 'listo');
    },
  );

  testWidgets('los valores iniciales aparecen en los campos', (tester) async {
    await _open(tester, initialValues: {'nombre': '2026-2'});

    expect(find.text('2026-2'), findsOneWidget);
  });

  testWidgets('Cancelar cierra sin enviar y devuelve null', (tester) async {
    final h = await _open(tester);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(h.closed, isTrue);
    expect(h.result, isNull);
    expect(h.submitted, isEmpty);
  });

  testWidgets('si falla, la hoja sigue abierta, avisa y deja reintentar', (
    tester,
  ) async {
    var calls = 0;
    final h = await _open(
      tester,
      onSubmit: (_) async {
        calls++;
        if (calls == 1) throw StateError('boom');
        return 'ok';
      },
    );

    await tester.enterText(find.byType(TextField), 'x');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(h.closed, isFalse);
    expect(find.text('No se pudo guardar. Intenta de nuevo.'), findsOneWidget);

    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
    expect(h.closed, isTrue);
    expect(calls, 2);
  });

  testWidgets('mientras guarda, un segundo toque no vuelve a enviar', (
    tester,
  ) async {
    final gate = Completer<Object?>();
    final h = await _open(tester, onSubmit: (_) => gate.future);

    await tester.enterText(find.byType(TextField), 'x');
    // Dos toques sin frame intermedio: el botón aún no se ha redibujado.
    await tester.tap(find.text('Guardar'));
    await tester.tap(find.byType(AppButton).last);
    await tester.pump();

    expect(h.submitted, hasLength(1));

    gate.complete('ok');
    await tester.pumpAndSettle();
    expect(h.closed, isTrue);
  });

  testWidgets('con onDelete pide confirmación, borra y cierra', (tester) async {
    final h = await _open(tester, withDelete: true);

    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    expect(find.text('¿Eliminar periodo?'), findsOneWidget);
    expect(find.text('No se puede deshacer.'), findsOneWidget);

    await tester.tap(find.text('Eliminar').last);
    await tester.pumpAndSettle();

    expect(h.deletes, 1);
    expect(h.closed, isTrue);
  });

  testWidgets('cancelar la confirmación no borra', (tester) async {
    final h = await _open(tester, withDelete: true);

    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar').last);
    await tester.pumpAndSettle();

    expect(h.deletes, 0);
    expect(h.closed, isFalse);
  });

  testWidgets('sin onDelete no hay botón Eliminar', (tester) async {
    await _open(tester);

    expect(find.text('Eliminar'), findsNothing);
  });
}
