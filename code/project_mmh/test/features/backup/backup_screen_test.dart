import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:project_mmh/core/theme/app_theme.dart';
import 'package:project_mmh/features/backup/presentation/screens/backup_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';

Future<void> pumpScreen(WidgetTester tester, Map<String, Object> prefs) async {
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(sp)],
      child: MaterialApp(theme: AppTheme.light(), home: const BackupScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('es_ES'));

  testWidgets('sin respaldo ni clave: muestra Nunca y Sin configurar', (
    tester,
  ) async {
    await pumpScreen(tester, {});

    expect(find.text('Datos y respaldo'), findsWidgets);
    expect(find.text('Nunca'), findsOneWidget);
    expect(find.text('Crear respaldo'), findsOneWidget);
    expect(find.text('Restaurar desde archivo'), findsOneWidget);
    expect(find.text('Sin configurar'), findsOneWidget);
    expect(find.text('Generar una nueva'), findsNothing);
  });

  testWidgets('con clave y respaldo: muestra fechas y permite regenerar', (
    tester,
  ) async {
    final now = DateTime.now();
    await pumpScreen(tester, {
      'backup_recovery_pub': 'AAAA',
      'backup_recovery_at': DateTime(2026, 12, 14).toIso8601String(),
      'backup_last_at': now.toIso8601String(),
    });

    expect(find.text('Hoy'), findsOneWidget);
    expect(find.textContaining('Configurada el 14 dic 2026'), findsOneWidget);
    expect(find.text('Generar una nueva'), findsOneWidget);
  });

  testWidgets('advierte que restaurar reemplaza los datos', (tester) async {
    await pumpScreen(tester, {});
    expect(
      find.textContaining('Reemplaza todo lo que hay en este teléfono'),
      findsOneWidget,
    );
  });
}
