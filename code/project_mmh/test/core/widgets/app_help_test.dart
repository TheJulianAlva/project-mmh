import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/presentation/widgets/app_help.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/app_harness.dart';

const _help = AppHelp(
  id: 'nota_general',
  title: 'Notas rápidas',
  body: 'Escribe lo que necesites; se guarda solo.',
);

void main() {
  testWidgets('la primera vez se ve la tarjeta de ayuda', (tester) async {
    await tester.pumpWidget(
      await appHarness(const Scaffold(body: AppHelpCard(help: _help))),
    );
    expect(find.text('Notas rápidas'), findsOneWidget);
    expect(
      find.text('Escribe lo que necesites; se guarda solo.'),
      findsOneWidget,
    );
  });

  testWidgets('Entendido la oculta y guarda que ya se vio', (tester) async {
    await tester.pumpWidget(
      await appHarness(const Scaffold(body: AppHelpCard(help: _help))),
    );
    await tester.tap(find.text('Entendido'));
    await tester.pumpAndSettle();

    expect(find.text('Notas rápidas'), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('help_seen_nota_general'), isTrue);
  });

  testWidgets('si ya se vio, no aparece', (tester) async {
    await tester.pumpWidget(
      await appHarness(
        const Scaffold(body: AppHelpCard(help: _help)),
        prefs: {'help_seen_nota_general': true},
      ),
    );
    expect(find.text('Notas rápidas'), findsNothing);
  });

  testWidgets('la hoja de ayuda muestra el contenido aunque ya se haya visto', (
    tester,
  ) async {
    await tester.pumpWidget(
      await appHarness(
        Scaffold(
          body: Builder(
            builder:
                (context) => ElevatedButton(
                  onPressed: () => showAppHelpSheet(context, _help),
                  child: const Text('?'),
                ),
          ),
        ),
        prefs: {'help_seen_nota_general': true},
      ),
    );
    await tester.tap(find.text('?'));
    await tester.pumpAndSettle();

    expect(find.text('Notas rápidas'), findsOneWidget);
    expect(
      find.text('Escribe lo que necesites; se guarda solo.'),
      findsOneWidget,
    );
  });
}
