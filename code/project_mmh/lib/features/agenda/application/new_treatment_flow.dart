import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:project_mmh/core/presentation/widgets/app_notice.dart';
import 'package:project_mmh/features/agenda/presentation/providers/agenda_providers.dart';

/// Abre el formulario de nuevo tratamiento, o explica que primero hace falta
/// una clínica. Espera a que cargue la lista de clínicas (puede estar fría);
/// si no se puede cargar, deja pasar al formulario, que lo vuelve a intentar.
Future<void> openNewTreatment(BuildContext context, WidgetRef ref) async {
  var sinClinicas = false;
  try {
    sinClinicas = (await ref.read(clinicasProvider.future)).isEmpty;
  } catch (_) {
    // Sin lista no se puede afirmar que no haya clínicas.
  }
  if (!context.mounted) return;
  if (sinClinicas) {
    await showAppNotice(
      context,
      title: 'Sin Clínicas',
      message:
          'No se pueden crear tratamientos sin clínicas registradas. '
          'Por favor, registre una clínica primero en Configuración.',
    );
  } else {
    context.push('/treatment-create');
  }
}
