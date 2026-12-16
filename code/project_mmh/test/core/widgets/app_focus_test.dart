import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/presentation/widgets/app_focus.dart';

/// App mínima con el mismo cableado que la real: el descarte del foco envuelve
/// la app y el observador va en el navegador.
Widget _app({required FocusNode node}) => MaterialApp(
  navigatorObservers: [AppFocusObserver()],
  builder: (context, child) => AppFocusDismisser(child: child!),
  home: Builder(
    builder:
        (context) => Scaffold(
          body: Column(
            children: [
              TextField(focusNode: node),
              const SizedBox(height: 300, child: Center(child: Text('vacío'))),
              ElevatedButton(
                onPressed:
                    () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder:
                            (_) => Scaffold(
                              appBar: AppBar(),
                              body: const Text('otra'),
                            ),
                      ),
                    ),
                child: const Text('ir'),
              ),
            ],
          ),
        ),
  ),
);

void main() {
  testWidgets('tocar fuera del campo le quita el foco', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(_app(node: node));
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(node.hasFocus, isTrue);

    await tester.tap(find.text('vacío'));
    await tester.pump();

    expect(node.hasFocus, isFalse);
  });

  testWidgets('tocar el propio campo no le quita el foco', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(_app(node: node));
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.tap(find.byType(TextField));
    await tester.pump();

    expect(node.hasFocus, isTrue);
  });

  testWidgets('al bajar el teclado el campo pierde el foco', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(_app(node: node));
    await tester.tap(find.byType(TextField));
    await tester.pump();

    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.resetViewInsets);
    await tester.pump();
    expect(node.hasFocus, isTrue, reason: 'con el teclado arriba sigue');

    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pump();

    expect(node.hasFocus, isFalse);
  });

  testWidgets('al abrir otra pantalla el foco se suelta y no vuelve', (
    tester,
  ) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(_app(node: node));
    await tester.tap(find.byType(TextField));
    await tester.pump();

    await tester.tap(find.text('ir'));
    await tester.pumpAndSettle();
    expect(node.hasFocus, isFalse);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(node.hasFocus, isFalse, reason: 'al volver no reabre el teclado');
  });
}
