import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/presentation/widgets/app_selector_field.dart';

import '../../helpers/app_harness.dart';

Future<GlobalKey<FormBuilderState>> _pump(
  WidgetTester tester, {
  String? initialValue,
  bool enabled = true,
  String? disabledMessage,
  bool searchable = false,
  String? Function(String?)? validator,
  ValueChanged<String?>? onChanged,
  String? noneLabel,
}) async {
  final key = GlobalKey<FormBuilderState>();
  await tester.pumpWidget(
    await appHarness(
      Scaffold(
        body: FormBuilder(
          key: key,
          child: AppSelectorField<String>(
            name: 'sexo',
            label: 'Sexo',
            icon: Icons.person,
            options: const ['Femenino', 'Masculino'],
            labelOf: (o) => o,
            initialValue: initialValue,
            enabled: enabled,
            disabledMessage: disabledMessage,
            searchable: searchable,
            validator: validator,
            onChanged: onChanged,
            noneLabel: noneLabel,
          ),
        ),
      ),
    ),
  );
  return key;
}

void main() {
  testWidgets('sin valor muestra la etiqueta y el texto de ayuda', (
    tester,
  ) async {
    await _pump(tester);

    expect(find.text('Sexo'), findsOneWidget);
    expect(find.text('Seleccionar'), findsOneWidget);
  });

  testWidgets('el valor inicial se muestra de entrada', (tester) async {
    final key = await _pump(tester, initialValue: 'Masculino');

    expect(find.text('Masculino'), findsOneWidget);
    expect(key.currentState!.fields['sexo']!.value, 'Masculino');
  });

  testWidgets('elegir una opción la muestra y la guarda en el formulario', (
    tester,
  ) async {
    String? changed;
    final key = await _pump(tester, onChanged: (v) => changed = v);

    await tester.tap(find.text('Sexo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Femenino'));
    await tester.pumpAndSettle();

    expect(find.text('Femenino'), findsOneWidget);
    expect(key.currentState!.fields['sexo']!.value, 'Femenino');
    expect(changed, 'Femenino');
  });

  testWidgets('un validador muestra su error bajo la fila', (tester) async {
    final key = await _pump(
      tester,
      validator: (v) => v == null ? 'Requerido' : null,
    );

    expect(key.currentState!.saveAndValidate(), isFalse);
    await tester.pump();

    expect(find.text('Requerido'), findsOneWidget);
  });

  testWidgets('deshabilitado muestra el mensaje y no abre la hoja', (
    tester,
  ) async {
    await _pump(
      tester,
      enabled: false,
      disabledMessage: 'Primero elige una clínica',
    );

    expect(find.text('Primero elige una clínica'), findsOneWidget);
    await tester.tap(find.text('Sexo'));
    await tester.pumpAndSettle();
    expect(find.text('Femenino'), findsNothing);
  });

  testWidgets('con noneLabel sin valor muestra esa etiqueta', (tester) async {
    await _pump(tester, noneLabel: 'Ninguno (Personalizado)');

    expect(find.text('Ninguno (Personalizado)'), findsOneWidget);
    expect(find.text('Seleccionar'), findsNothing);
  });

  testWidgets('con noneLabel se puede volver a ninguno', (tester) async {
    String? changed = 'sin llamar';
    final key = await _pump(
      tester,
      initialValue: 'Masculino',
      noneLabel: 'Ninguno',
      onChanged: (v) => changed = v,
    );

    await tester.tap(find.text('Sexo'));
    await tester.pumpAndSettle();
    // La opción "Ninguno" va primero en la hoja.
    await tester.tap(find.text('Ninguno'));
    await tester.pumpAndSettle();

    expect(key.currentState!.fields['sexo']!.value, isNull);
    expect(changed, isNull);
    expect(find.text('Masculino'), findsNothing);
  });

  testWidgets('con noneLabel elegir una opción real sigue funcionando', (
    tester,
  ) async {
    final key = await _pump(tester, noneLabel: 'Ninguno');

    await tester.tap(find.text('Sexo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Femenino'));
    await tester.pumpAndSettle();

    expect(key.currentState!.fields['sexo']!.value, 'Femenino');
  });

  testWidgets('con búsqueda la hoja ofrece el campo Buscar', (tester) async {
    await _pump(tester, searchable: true);

    await tester.tap(find.text('Sexo'));
    await tester.pumpAndSettle();

    expect(find.text('Buscar'), findsOneWidget);
  });
}
