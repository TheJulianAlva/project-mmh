import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_card.dart';
import 'package:project_mmh/core/presentation/widgets/app_sheet.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/core/theme/app_typography.dart';
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Contenido de la ayuda "cómo usar esto" de una pantalla. [id] identifica la
/// pantalla y decide si ya se vio (`help_seen_<id>`).
class AppHelp {
  const AppHelp({required this.id, required this.title, required this.body});

  final String id;
  final String title;
  final String body;
}

/// Si el usuario ya cerró la tarjeta de ayuda [id]. Se guarda en este teléfono
/// (no viaja en el respaldo).
class HelpSeenNotifier extends StateNotifier<bool> {
  HelpSeenNotifier(this._prefs, String id)
    : _key = 'help_seen_$id',
      super(_prefs.getBool('help_seen_$id') ?? false);

  final SharedPreferences _prefs;
  final String _key;

  Future<void> markSeen() async {
    state = true;
    await _prefs.setBool(_key, true);
  }
}

final helpSeenProvider =
    StateNotifierProvider.family<HelpSeenNotifier, bool, String>(
      (ref, id) => HelpSeenNotifier(ref.watch(sharedPreferencesProvider), id),
    );

/// Tarjeta que aparece la primera vez que se abre una pantalla. "Entendido"
/// la cierra para siempre; el icono "?" de la barra vuelve a mostrar el
/// contenido (ver [showAppHelpSheet]).
class AppHelpCard extends ConsumerWidget {
  const AppHelpCard({super.key, required this.help});

  final AppHelp help;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(helpSeenProvider(help.id))) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(help.title, style: AppText.cardTitle),
            const SizedBox(height: AppSpacing.sm),
            Text(help.body, style: AppText.body),
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: Alignment.centerRight,
              child: AppButton.text(
                label: 'Entendido',
                onPressed:
                    () =>
                        ref.read(helpSeenProvider(help.id).notifier).markSeen(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Muestra la ayuda en una hoja (icono "?" de la barra).
Future<void> showAppHelpSheet(BuildContext context, AppHelp help) {
  return showAppSheet<void>(
    context,
    title: help.title,
    builder:
        (_) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Text(help.body, style: AppText.body),
        ),
  );
}
