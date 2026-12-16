import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/presentation/widgets/app_scaffold.dart';
import 'package:project_mmh/core/theme/app_theme.dart';

void main() {
  testWidgets('AppScaffold muestra el título y el body', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const AppScaffold(
          title: 'Pacientes',
          showBack: false,
          body: Text('lista'),
        ),
      ),
    );
    expect(find.text('Pacientes'), findsWidgets);
    expect(find.text('lista'), findsOneWidget);
    expect(find.byType(AppBar), findsOneWidget);
    expect(find.byType(SliverAppBar), findsNothing);
  });

  testWidgets('la barra es compacta y no cambia al desplazar', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: AppScaffold(
          title: 'Pacientes',
          showBack: false,
          body: Column(
            children: [for (var i = 0; i < 40; i++) Text('fila $i')],
          ),
        ),
      ),
    );
    final before = t.getSize(find.byType(AppBar));
    expect(before.height, lessThanOrEqualTo(kToolbarHeight + 2));

    await t.drag(find.byType(SingleChildScrollView), const Offset(0, -600));
    await t.pump();

    expect(t.getSize(find.byType(AppBar)), before);
    expect(find.text('Pacientes'), findsOneWidget);
  });

  testWidgets('acepta slivers en vez de body', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: AppScaffold(
          title: 'Agenda',
          showBack: false,
          slivers: [
            SliverList.list(children: const [Text('a'), Text('b')]),
          ],
        ),
      ),
    );
    expect(find.text('a'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('el título va centrado a 21 px', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const AppScaffold(
          title: 'Pacientes',
          showBack: false,
          body: Text('lista'),
        ),
      ),
    );
    final title = t.widget<Text>(find.text('Pacientes'));
    expect(title.style!.fontSize, 21);
    expect(t.widget<AppBar>(find.byType(AppBar)).centerTitle, isTrue);
  });
}
