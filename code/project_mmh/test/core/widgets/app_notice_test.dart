import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/presentation/widgets/app_notice.dart';

import '../../helpers/app_harness.dart';

void main() {
  testWidgets('muestra título y mensaje y OK lo cierra', (tester) async {
    var closed = false;
    await tester.pumpWidget(
      await appHarness(
        Builder(
          builder:
              (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () async {
                    await showAppNotice(
                      context,
                      title: 'Límite Alcanzado',
                      message: 'No se pueden agregar más sesiones.',
                    );
                    closed = true;
                  },
                  child: const Text('abrir'),
                ),
              ),
        ),
      ),
    );

    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Límite Alcanzado'), findsOneWidget);
    expect(find.text('No se pueden agregar más sesiones.'), findsOneWidget);
    expect(closed, isFalse);

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.text('Límite Alcanzado'), findsNothing);
    expect(closed, isTrue);
  });
}
