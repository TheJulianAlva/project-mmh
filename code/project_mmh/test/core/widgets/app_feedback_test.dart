import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/errors/app_exceptions.dart';
import 'package:project_mmh/core/presentation/widgets/app_feedback.dart';
import 'package:project_mmh/features/backup/domain/backup_exceptions.dart';

import '_harness.dart';

Widget _button(void Function(BuildContext) onTap) => Builder(
  builder:
      (context) => ElevatedButton(
        onPressed: () => onTap(context),
        child: const Text('go'),
      ),
);

void main() {
  group('friendlyError', () {
    test('un UserFacingException muestra su propio mensaje', () {
      expect(
        friendlyError(const AppException('Ya existe'), accion: 'guardar'),
        'Ya existe',
      );
    });

    test('una BackupException muestra su mensaje', () {
      expect(
        friendlyError(const WrongCredentialsException(), accion: 'restaurar'),
        'La contraseña o la clave de recuperación no es correcta.',
      );
    });

    test('cualquier otro error da un texto amable sin detalle técnico', () {
      final text = friendlyError(
        StateError('SqliteException(1): no such table: notas'),
        accion: 'guardar',
      );
      expect(text, 'No se pudo guardar. Intenta de nuevo.');
      expect(text, isNot(contains('Sqlite')));
    });
  });

  group('avisos', () {
    testWidgets('showAppError muestra el texto amable y nada técnico', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          _button(
            (c) =>
                showAppError(c, StateError('boom interno'), accion: 'guardar'),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pump();

      expect(
        find.text('No se pudo guardar. Intenta de nuevo.'),
        findsOneWidget,
      );
      expect(find.textContaining('boom'), findsNothing);
    });

    testWidgets('showAppSuccess con onUndo ofrece Deshacer', (tester) async {
      var undone = 0;
      await tester.pumpWidget(
        wrap(
          _button(
            (c) => showAppSuccess(c, 'Imagen borrada', onUndo: () => undone++),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pump(); // arranca la animación
      await tester.pump(const Duration(milliseconds: 750));
      expect(find.text('Imagen borrada'), findsOneWidget);

      await tester.tap(find.text('Deshacer'));
      await tester.pump();
      expect(undone, 1);
    });

    testWidgets('las variantes On usan un messenger capturado antes', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          _button((c) {
            final messenger = ScaffoldMessenger.of(c);
            showAppSuccessOn(messenger, 'Hecho');
            showAppErrorOn(
              messenger,
              const AppException('Texto del usuario'),
              accion: 'guardar',
            );
          }),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Texto del usuario'), findsOneWidget);
      expect(find.text('Hecho'), findsNothing); // el último reemplaza
    });

    testWidgets('un aviso nuevo reemplaza al anterior', (tester) async {
      await tester.pumpWidget(
        wrap(
          _button((c) {
            showAppSuccess(c, 'Primero');
            showAppSuccess(c, 'Segundo');
          }),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Segundo'), findsOneWidget);
    });
  });
}
