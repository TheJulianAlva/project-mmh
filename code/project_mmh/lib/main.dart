import 'package:flutter/material.dart';
import 'package:project_mmh/core/presentation/widgets/app_focus.dart';
import 'package:project_mmh/features/app_lock/data/app_lock_session.dart';
import 'package:project_mmh/features/app_lock/presentation/providers/app_lock_providers.dart';
import 'package:project_mmh/features/app_lock/presentation/widgets/app_lock_gate.dart';
import 'package:project_mmh/core/presentation/widgets/restartable_provider_scope.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:project_mmh/core/router/app_router.dart';
import 'package:project_mmh/core/theme/app_theme.dart';
import 'package:project_mmh/core/services/notification_service.dart';
import 'package:project_mmh/core/services/image_service.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:path_provider/path_provider.dart';
import 'package:project_mmh/features/backup/data/backup_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';
import 'package:project_mmh/features/core/presentation/providers/theme_provider.dart';
import 'package:project_mmh/features/settings/presentation/providers/reminder_settings_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es_ES');
  await ImageService.init();
  await NotificationService.instance.init(
    onNotificationTap: (_) => appRouter.go('/agenda'),
  );
  final prefs = await SharedPreferences.getInstance();

  // Una sola vez por proceso: sobrevive al reinicio de providers.
  final lockSession = AppLockSession();

  runApp(
    RestartableProviderScope(
      create:
          () => ProviderContainer(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              appLockSessionProvider.overrideWithValue(lockSession),
            ],
          ),
      // Fuera del critical path del arranque (y tras cada restauración):
      // reprogramar recordatorios con los datos vigentes.
      onContainerReady:
          (container) =>
              container
                  .read(reminderSettingsProvider.notifier)
                  .refreshNotifications(),
      child: const MainApp(),
    ),
  );

  // Quita el respaldo que se compartió en la sesión anterior (ya no hace falta
  // y puede pesar mucho). Un fallo aquí no debe afectar al arranque.
  getTemporaryDirectory()
      .then(BackupService.deleteLeftovers)
      .catchError((Object _) {});

  // Procesar el tap de notificación que abrió la app en frío (una vez montado
  // el router).
  WidgetsBinding.instance.addPostFrameCallback((_) {
    NotificationService.instance.consumePendingLaunch();
  });
}

class MainApp extends ConsumerWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'Klinik',
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      routerConfig: appRouter,
      builder:
          (context, child) =>
              AppFocusDismisser(child: AppLockGate(child: child!)),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('es', 'ES')],
    );
  }
}
