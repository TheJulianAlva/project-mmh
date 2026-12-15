import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:project_mmh/core/theme/app_theme.dart';
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App mínima con tema real, `SharedPreferences` simuladas y los overrides que
/// se pidan, para los tests de widget que usan providers.
Future<Widget> appHarness(
  Widget home, {
  Map<String, Object> prefs = const {},
  List<Override> overrides = const [],
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  return ProviderScope(
    overrides: [sharedPreferencesProvider.overrideWithValue(sp), ...overrides],
    child: MaterialApp(theme: AppTheme.light(), home: home),
  );
}
