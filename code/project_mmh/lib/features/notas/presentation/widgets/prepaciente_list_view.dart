import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:project_mmh/core/presentation/widgets/app_empty_state.dart';
import 'package:project_mmh/core/presentation/widgets/app_entity_card.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/core/theme/app_typography.dart';
import 'package:project_mmh/features/notas/domain/nota_tipo.dart';
import 'package:project_mmh/features/notas/presentation/providers/notas_providers.dart';

/// Lista de prepacientes. Los ya convertidos en paciente se ocultan salvo que
/// se active «Mostrar convertidos».
class PrepacienteListView extends ConsumerWidget {
  const PrepacienteListView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final todos = ref.watch(notasPorTipoProvider(NotaTipo.prepaciente));
    final mostrar = ref.watch(mostrarConvertidosProvider);
    final hayConvertidos = todos.any((p) => p.convertido);
    final prepacientes = [
      for (final p in todos)
        if (mostrar || !p.convertido) p,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hayConvertidos)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            child: FilterChip(
              label: const Text('Mostrar convertidos'),
              selected: mostrar,
              onSelected:
                  (v) =>
                      ref.read(mostrarConvertidosProvider.notifier).state = v,
            ),
          ),
        Expanded(
          child:
              prepacientes.isEmpty
                  ? const AppEmptyState(
                    icon: Icons.person_search_outlined,
                    title: 'No hay prepacientes registrados.',
                  )
                  : ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    itemCount: prepacientes.length,
                    itemBuilder: (context, index) {
                      final p = prepacientes[index];
                      final partes = [
                        if (p.telefono != null) p.telefono!,
                        if (p.tratamientoProbable != null)
                          p.tratamientoProbable!,
                      ];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: AppEntityCard(
                          title: p.nombreContacto ?? '(Sin nombre)',
                          onTap:
                              () => context.push(
                                '/notas/prepacientes/${p.idNota}',
                              ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                partes.isEmpty
                                    ? 'Sin datos adicionales'
                                    : partes.join(' · '),
                              ),
                              if (p.convertido)
                                Text(
                                  'Convertido',
                                  style: AppText.caption.copyWith(
                                    color: scheme.primary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
        ),
      ],
    );
  }
}
