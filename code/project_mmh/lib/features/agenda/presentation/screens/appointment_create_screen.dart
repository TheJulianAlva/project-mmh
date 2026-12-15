import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:project_mmh/core/constants/app_constants.dart';
import 'package:project_mmh/core/errors/app_exceptions.dart';
import 'package:project_mmh/core/presentation/widgets/app_feedback.dart';
import 'package:project_mmh/core/presentation/widgets/app_form_screen.dart';
import 'package:project_mmh/core/presentation/widgets/app_notice.dart';
import 'package:project_mmh/core/presentation/widgets/app_section_header.dart';
import 'package:project_mmh/core/presentation/widgets/app_selector_field.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/features/agenda/application/appointment_plan.dart';
import 'package:project_mmh/features/agenda/presentation/providers/agenda_providers.dart';
import 'package:project_mmh/features/agenda/presentation/widgets/appointment_drafts.dart';
import 'package:project_mmh/features/agenda/presentation/widgets/grouped_rows.dart';
import 'package:project_mmh/features/agenda/presentation/widgets/sessions_section.dart';
import 'package:project_mmh/features/agenda/presentation/widgets/treatments_section.dart';
import 'package:project_mmh/features/clinicas_metas/domain/clinica.dart';
import 'package:project_mmh/features/clinicas_metas/domain/objetivo.dart';
import 'package:project_mmh/features/clinicas_metas/domain/periodo.dart';
import 'package:project_mmh/features/clinicas_metas/presentation/providers/clinicas_providers.dart';
import 'package:project_mmh/features/clinicas_metas/presentation/providers/objetivos_providers.dart'
    as obj_prov;
import 'package:project_mmh/features/core/presentation/providers/preferences_provider.dart';
import 'package:project_mmh/features/pacientes/domain/patient.dart';
import 'package:project_mmh/features/pacientes/presentation/providers/patients_provider.dart';

/// Registra uno o varios tratamientos para un paciente, con sus sesiones. Lo
/// que se pide guardar lo arma y valida [AppointmentPlan]; aquí solo se
/// recogen las elecciones del usuario.
class AppointmentCreateScreen extends ConsumerStatefulWidget {
  const AppointmentCreateScreen({
    super.key,
    this.initialDate,
    this.initialPatientId,
    this.initialClinicId,
  });

  final DateTime? initialDate;
  final String? initialPatientId;
  final int? initialClinicId;

  @override
  ConsumerState<AppointmentCreateScreen> createState() =>
      _AppointmentCreateScreenState();
}

class _AppointmentCreateScreenState
    extends ConsumerState<AppointmentCreateScreen> {
  int? _periodId;
  int? _clinicaId;
  String? _patientId;

  // Con clave estable (no depende del índice en la lista).
  final List<SessionDraft> _sessions = [];
  final List<TreatmentDraft> _treatments = [];
  int _keyCounter = 0;

  @override
  void initState() {
    super.initState();
    _patientId = widget.initialPatientId;
    _clinicaId = widget.initialClinicId;
    _periodId = ref.read(lastViewedPeriodIdProvider);
    _treatments.add(TreatmentDraft(key: _keyCounter++));
  }

  @override
  void dispose() {
    for (final t in _treatments) {
      t.nombre.dispose();
    }
    super.dispose();
  }

  Future<void> _save(Map<String, dynamic> values) async {
    final inicio = values['fecha_inicio'] as DateTime? ?? DateTime.now();
    final plan = AppointmentPlan(
      patientId: _patientId,
      clinicaId: _clinicaId,
      inicio: inicio,
      fin: values['fecha_fin'] as DateTime?,
      treatments: [for (final t in _treatments) t.toEntry()],
      extraSessions: [for (final s in _sessions) s.toSlot()],
    );
    final problem = plan.validate();
    if (problem != null) throw AppException(problem);

    final tratamientos = plan.buildTratamientos(
      DateTime.now().toIso8601String(),
    );
    await ref
        .read(agendaRepositoryProvider)
        .createTratamientosEnLote(tratamientos, plan.buildSesiones());
    ref.invalidate(allSesionesProvider);
    ref.invalidate(allTratamientosRichProvider);
    ref.invalidate(enrichedSesionesProvider);

    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    context.pop();
    showAppSuccessOn(
      messenger,
      AppointmentPlan.successMessage(tratamientos.length),
    );
  }

  void _addTreatment() {
    if (_treatments.length >= kMaxTratamientosPorRegistro) {
      showAppNotice(
        context,
        title: 'Límite Alcanzado',
        message:
            'No se pueden registrar más de $kMaxTratamientosPorRegistro '
            'tratamientos a la vez.',
      );
      return;
    }
    setState(() => _treatments.add(TreatmentDraft(key: _keyCounter++)));
  }

  void _addSession(DateTime base) {
    // Límite: 1 sesión inicial + adicionales.
    if (1 + _sessions.length >= kMaxSesionesPorTratamiento) {
      showAppNotice(
        context,
        title: 'Límite Alcanzado',
        message:
            'No se pueden agregar más de $kMaxSesionesPorTratamiento '
            'sesiones a un tratamiento.',
      );
      return;
    }
    final inicio = (_sessions.isNotEmpty ? _sessions.last.inicio : base).add(
      const Duration(days: 7),
    );
    setState(
      () => _sessions.add(
        SessionDraft(
          key: _keyCounter++,
          inicio: inicio,
          fin: inicio.add(kDuracionSesionDefault),
        ),
      ),
    );
  }

  void _onObjetivoChanged(TreatmentDraft draft, Objetivo? objetivo) {
    final anterior = draft.objetivo?.nombreTratamiento;
    draft.objetivo = objetivo;
    // Solo prellenar el nombre si el usuario no lo ha personalizado (campo
    // vacío o aún igual al objetivo elegido antes).
    final actual = draft.nombre.text.trim();
    if (objetivo != null && (actual.isEmpty || actual == anterior)) {
      draft.nombre.text = objetivo.nombreTratamiento;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Sin periodo guardado, usar el primero en cuanto la lista esté cargada.
    final periodos = ref.watch(periodosProvider).valueOrNull ?? const [];
    if (_periodId == null && periodos.isNotEmpty) {
      _periodId = periodos.first.idPeriodo;
    }

    return AppFormScreen(
      title: 'Nuevo Tratamiento',
      onSave: _save,
      handlesNavigation: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Header('INFORMACIÓN BÁSICA'),
          GroupedSection(
            children: [_patientField(), const GroupedDivider(), _periodField()],
          ),
          const SizedBox(height: AppSpacing.xl),
          const _Header('TRATAMIENTO'),
          if (_periodId != null) _clinicaAndTreatments(_periodId!),
          const SizedBox(height: AppSpacing.xl),
          const _Header('PLANIFICACIÓN'),
          SessionsSection(
            initialDate: widget.initialDate,
            additional: _sessions,
            onAdd: (base) => _addSession(base),
            onRemove: (d) => setState(() => _sessions.remove(d)),
            onChanged: () => setState(() {}),
          ),
          const SizedBox(height: 50),
        ],
      ),
    );
  }

  Widget _patientField() {
    final patients = ref.watch(patientsProvider).valueOrNull;
    final selected =
        patients?.where((p) => p.idExpediente == _patientId).firstOrNull;
    return AppSelectorField<Patient>(
      // Se recrea al cargar la lista para mostrar al paciente inicial.
      key: ValueKey('paciente_${patients != null}'),
      name: 'paciente',
      label: 'Paciente',
      icon: CupertinoIcons.person_fill,
      options: patients ?? const [],
      labelOf: (p) => '${p.nombre} ${p.primerApellido}',
      sublabelOf: (p) => p.idExpediente,
      initialValue: selected,
      searchable: true,
      onChanged: (p) => _patientId = p?.idExpediente,
    );
  }

  Widget _periodField() {
    return ref
        .watch(periodosProvider)
        .when(
          data: (periodos) {
            final selected =
                periodos.where((p) => p.idPeriodo == _periodId).firstOrNull ??
                periodos.firstOrNull;
            return AppSelectorField<Periodo>(
              name: 'periodo',
              label: 'Periodo',
              icon: CupertinoIcons.calendar,
              options: periodos,
              labelOf: (p) => p.nombrePeriodo,
              initialValue: selected,
              placeholder: 'Sin Periodos',
              onChanged: (p) {
                if (p == null || p.idPeriodo == _periodId) return;
                setState(() {
                  _periodId = p.idPeriodo;
                  _clinicaId = null; // reset de clínica al cambiar periodo
                });
              },
            );
          },
          loading: () => const GroupedMessageRow('Cargando periodos...'),
          error:
              (_, __) =>
                  const GroupedMessageRow('Error en periodos', isError: true),
        );
  }

  Widget _clinicaAndTreatments(int periodId) {
    return ref
        .watch(clinicasByPeriodoProvider(periodId))
        .when(
          data: (clinicas) {
            final selected =
                clinicas.where((c) => c.idClinica == _clinicaId).firstOrNull;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                GroupedSection(
                  children: [
                    AppSelectorField<Clinica>(
                      // Al cambiar de periodo se parte de una clínica vacía: el
                      // nombre cambia porque FormBuilder devuelve el valor
                      // anterior a un campo nuevo con el mismo nombre.
                      key: ValueKey('clinica_$periodId'),
                      name: 'clinica_$periodId',
                      label: 'Clínica',
                      icon: CupertinoIcons.building_2_fill,
                      options: clinicas,
                      labelOf: (c) => c.nombreClinica,
                      initialValue: selected,
                      placeholder: 'Seleccionar Clínica',
                      onChanged:
                          (c) => setState(() => _clinicaId = c?.idClinica),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                if (_clinicaId == null)
                  const GroupedSection(
                    children: [
                      GroupedMessageRow('Seleccione una clínica primero'),
                    ],
                  )
                else
                  _treatmentsFor(_clinicaId!),
              ],
            );
          },
          loading:
              () => const GroupedSection(
                children: [GroupedMessageRow('Cargando clínicas...')],
              ),
          error:
              (_, __) => const GroupedSection(
                children: [
                  GroupedMessageRow('Error al cargar clínicas', isError: true),
                ],
              ),
        );
  }

  Widget _treatmentsFor(int clinicaId) {
    return ref
        .watch(obj_prov.objetivosByClinicaProvider(clinicaId))
        .when(
          data:
              (objetivos) => TreatmentsSection(
                drafts: _treatments,
                objetivos: objetivos,
                onAdd: _addTreatment,
                onRemove:
                    (d) => setState(() {
                      _treatments.remove(d);
                      d.nombre.dispose();
                    }),
                onObjetivoChanged: _onObjetivoChanged,
              ),
          loading:
              () => const GroupedSection(
                children: [GroupedMessageRow('Cargando objetivos...')],
              ),
          error:
              (_, __) => const GroupedSection(
                children: [
                  GroupedMessageRow('Error al cargar objetivos', isError: true),
                ],
              ),
        );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return AppSectionHeader(
      title,
      padding: const EdgeInsets.only(
        left: AppSpacing.xl,
        bottom: AppSpacing.sm,
      ),
    );
  }
}
