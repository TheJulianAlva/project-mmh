import 'package:flutter/cupertino.dart' show CupertinoSwitch;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/theme/app_theme.dart';
import 'package:project_mmh/features/backup/data/recovery_key.dart';
import 'package:project_mmh/features/backup/presentation/widgets/create_backup_sheet.dart';
import 'package:project_mmh/features/backup/presentation/widgets/recovery_key_sheet.dart';
import 'package:project_mmh/features/backup/presentation/widgets/restore_credentials_sheet.dart';

Widget host(Widget Function(BuildContext) onTap) {
  return MaterialApp(
    theme: AppTheme.light(),
    home: Builder(
      builder:
          (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => onTap(context),
                child: const Text('abrir'),
              ),
            ),
          ),
    ),
  );
}

void main() {
  group('CreateBackupSheet', () {
    testWidgets('valida longitud y coincidencia de la contraseña', (
      tester,
    ) async {
      CreateBackupRequest? result;
      await tester.pumpWidget(
        host((context) {
          showCreateBackupSheet(context).then((r) => result = r);
          return const SizedBox();
        }),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).at(0), 'corta');
      await tester.enterText(find.byType(TextField).at(1), 'otra');
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(find.text('Mínimo 8 caracteres'), findsOneWidget);
      expect(result, isNull);

      await tester.enterText(find.byType(TextField).at(0), 'contraseña-larga');
      await tester.enterText(find.byType(TextField).at(1), 'distinta-larga');
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(find.text('Las contraseñas no coinciden'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(1), 'contraseña-larga');
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(result?.password, 'contraseña-larga');
      expect(result?.includeImages, isTrue);
    });

    testWidgets('el interruptor cambia el texto y el resultado', (
      tester,
    ) async {
      CreateBackupRequest? result;
      await tester.pumpWidget(
        host((context) {
          showCreateBackupSheet(context).then((r) => result = r);
          return const SizedBox();
        }),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Completo'), findsOneWidget);

      await tester.tap(find.byType(CupertinoSwitch));
      await tester.pumpAndSettle();
      expect(find.textContaining('Ligero'), findsOneWidget);

      await tester.enterText(find.byType(TextField).at(0), 'contraseña-larga');
      await tester.enterText(find.byType(TextField).at(1), 'contraseña-larga');
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(result?.includeImages, isFalse);
    });
  });

  group('RecoveryKeySheet', () {
    testWidgets('solo se puede continuar al escribir el último grupo', (
      tester,
    ) async {
      final key = RecoveryKey.generate();
      bool? confirmed;
      await tester.pumpWidget(
        host((context) {
          showRecoveryKeySheet(context, key).then((r) => confirmed = r);
          return const SizedBox();
        }),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      expect(find.text(key.display), findsOneWidget);
      final button = find.widgetWithText(FilledButton, 'Ya la guardé');
      expect(tester.widget<FilledButton>(button).onPressed, isNull);

      await tester.enterText(find.byType(TextField), 'ZZZZ');
      await tester.pump();
      expect(tester.widget<FilledButton>(button).onPressed, isNull);

      await tester.enterText(
        find.byType(TextField),
        key.lastGroup.toLowerCase(),
      );
      await tester.pump();
      expect(tester.widget<FilledButton>(button).onPressed, isNotNull);

      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(confirmed, isTrue);
    });
  });

  group('RestoreCredentialsSheet', () {
    testWidgets('devuelve la contraseña', (tester) async {
      RestoreCredentials? result;
      await tester.pumpWidget(
        host((context) {
          showRestoreCredentialsSheet(context).then((r) => result = r);
          return const SizedBox();
        }),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'mi-contraseña');
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();

      expect(result?.password, 'mi-contraseña');
      expect(result?.recoveryKey, isNull);
    });

    testWidgets('con clave de recuperación inválida muestra error', (
      tester,
    ) async {
      RestoreCredentials? result;
      await tester.pumpWidget(
        host((context) {
          showRestoreCredentialsSheet(context).then((r) => result = r);
          return const SizedBox();
        }),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Usar clave de recuperación'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'ABCD-EFGH');
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(find.text('La clave no es válida'), findsOneWidget);
      expect(result, isNull);

      final key = RecoveryKey.generate();
      await tester.enterText(find.byType(TextField), key.display);
      await tester.tap(find.text('Continuar'));
      await tester.pumpAndSettle();
      expect(result?.recoveryKey?.display, key.display);
    });
  });
}
