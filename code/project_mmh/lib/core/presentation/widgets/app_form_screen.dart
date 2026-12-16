import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:project_mmh/core/presentation/forms/autosave_controller.dart';
import 'package:project_mmh/core/presentation/widgets/app_button.dart';
import 'package:project_mmh/core/presentation/widgets/app_confirm.dart';
import 'package:project_mmh/core/presentation/widgets/app_feedback.dart';
import 'package:project_mmh/core/presentation/widgets/app_help.dart';
import 'package:project_mmh/core/presentation/widgets/app_scaffold.dart';
import 'package:project_mmh/core/theme/app_spacing.dart';
import 'package:project_mmh/core/theme/app_typography.dart';

/// Permite que un widget con estado propio (por ejemplo, una lista de ítems
/// editable) avise a [AppFormScreen] de que cambió algo. Los campos de
/// `FormBuilder` avisan solos.
class AppFormScope extends InheritedWidget {
  const AppFormScope({
    super.key,
    required this.markChanged,
    required this.flush,
    required super.child,
  });

  final VoidCallback markChanged;

  /// Guarda ya lo pendiente y espera. Devuelve `true` si no queda nada sin
  /// guardar (con guardado manual siempre es `true`). Úsalo antes de salir a
  /// otra pantalla que lea lo que se acaba de escribir.
  final Future<bool> Function() flush;

  static AppFormScope of(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppFormScope>();
    assert(scope != null, 'AppFormScope.of se usó fuera de un AppFormScreen');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppFormScope oldWidget) => false;
}

/// Pantalla base de formulario y detalle. Envuelve a [AppScaffold] y resuelve
/// lo que antes se copiaba en cada pantalla: guardado, errores, aviso al salir
/// con cambios sin guardar, borrado con confirmación, ayuda y un hueco para
/// adjuntos.
///
/// Dos modos:
/// - **manual** (`autosave: false`): botón "Guardar", validación al pulsarlo y
///   pregunta al salir si hay cambios.
/// - **autoguardado** (`autosave: true`): guarda solo poco después de dejar de
///   escribir, al salir y al pasar a segundo plano; sin botón "Guardar".
///
/// El formulario no se reinicia al guardar: la pantalla que lo usa debe sembrar
/// sus valores iniciales una sola vez.
class AppFormScreen extends ConsumerStatefulWidget {
  const AppFormScreen({
    super.key,
    required this.title,
    required this.child,
    required this.onSave,
    this.autosave = false,
    this.skip,
    this.blockedReason,
    this.onDelete,
    this.deleteTitle,
    this.deleteMessage,
    this.help,
    this.attachments,
    this.formKey,
    this.handlesNavigation = false,
  });

  final String title;

  /// Campos del formulario (se colocan dentro de un `FormBuilder`).
  final Widget child;

  /// Crea o actualiza, sin navegar. En modo manual la pantalla se cierra
  /// después de guardar con éxito.
  final Future<void> Function(Map<String, dynamic> values) onSave;

  final bool autosave;

  /// Autoguardado: si devuelve `true` no hay nada que guardar (p. ej. una nota
  /// nueva en blanco).
  final bool Function()? skip;

  /// Autoguardado: si devuelve un texto, todavía no se puede guardar y el
  /// indicador lo muestra ("falta el nombre"). Se suma a la validación de los
  /// campos del formulario.
  final String? Function()? blockedReason;

  /// Si es `null` no hay botón de borrar.
  final Future<void> Function()? onDelete;
  final String? deleteTitle;
  final String? deleteMessage;

  final AppHelp? help;

  /// Hueco para adjuntos (imágenes). Por ahora sin contenido en Notas.
  final Widget? attachments;

  final GlobalKey<FormBuilderState>? formKey;

  /// Si es `true`, `onSave` (modo manual) y `onDelete` navegan por su cuenta
  /// (p. ej. ir a otra ruta con `go_router`) y esta pantalla no hace `pop`
  /// después de guardar o borrar.
  final bool handlesNavigation;

  @override
  ConsumerState<AppFormScreen> createState() => _AppFormScreenState();
}

class _AppFormScreenState extends ConsumerState<AppFormScreen>
    with WidgetsBindingObserver {
  late final GlobalKey<FormBuilderState> _formKey =
      widget.formKey ?? GlobalKey<FormBuilderState>();
  late final AutosaveController _autosave;
  bool _manualDirty = false;
  bool _manualSaving = false;

  @override
  void initState() {
    super.initState();
    _autosave = AutosaveController(
      save: _save,
      skip: () => widget.skip?.call() ?? false,
      blockedReason: _blockedReason,
    );
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void deactivate() {
    // La pantalla puede salir del árbol por una vía que no es "atrás" (por
    // ejemplo `context.go` al tocar una notificación). Aquí el formulario sigue
    // montado, así que todavía se puede leer; en `dispose` ya no.
    if (widget.autosave && _autosave.status == AutosaveStatus.pending) {
      _autosave.silent = true; // la interfaz ya se está desmontando
      _autosave.flush();
    }
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _autosave.silent = false; // la pantalla volvió al árbol
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autosave.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (widget.autosave && state == AppLifecycleState.paused) {
      _autosave.flush();
    }
  }

  bool get _hasUnsaved => widget.autosave ? _autosave.hasUnsaved : _manualDirty;

  Map<String, dynamic> _values() {
    final form = _formKey.currentState;
    form?.save();
    return Map<String, dynamic>.of(form?.value ?? const {});
  }

  Future<void> _save() => widget.onSave(_values());

  /// Motivo externo y, si no hay, el primer error de validación de los campos.
  String? _blockedReason() {
    final external = widget.blockedReason?.call();
    if (external != null) return external;
    final form = _formKey.currentState;
    if (form == null) return null;
    for (final field in form.fields.values) {
      // `dynamic` a propósito: el validador de cada campo tiene su propio tipo
      // (p. ej. `String?`) y una lectura tipada como `dynamic` lanza un
      // TypeError en ejecución.
      final dynamic widget = field.widget;
      final dynamic validator = widget.validator;
      final message = validator?.call(field.value) as String?;
      if (message != null) return message;
    }
    return null;
  }

  Future<bool> _flushNow() async {
    if (!widget.autosave) return true;
    await _autosave.flush();
    return !_autosave.hasUnsaved;
  }

  void _changed() {
    if (widget.autosave) {
      _autosave.markChanged();
    } else if (!_manualDirty) {
      setState(() => _manualDirty = true);
    }
  }

  Future<void> _handleBack() async {
    if (widget.autosave) await _autosave.flush();
    if (!mounted) return;
    if (!_hasUnsaved) {
      Navigator.of(context).pop();
      return;
    }
    final leave = await showAppConfirm(
      context,
      title: 'Hay cambios sin guardar',
      message: '¿Salir sin guardar?',
      confirmLabel: 'Salir',
      cancelLabel: 'Seguir editando',
      destructive: true,
    );
    if (leave && mounted) Navigator.of(context).pop();
  }

  Future<void> _manualSave() async {
    if (_manualSaving) return; // un segundo toque antes de que se redibuje
    final form = _formKey.currentState;
    if (form == null || !form.saveAndValidate()) return;
    setState(() => _manualSaving = true);
    try {
      await widget.onSave(Map<String, dynamic>.of(form.value));
      if (!mounted) return;
      setState(() => _manualDirty = false);
      if (!widget.handlesNavigation) Navigator.of(context).pop();
    } catch (e, st) {
      if (mounted) showAppError(context, e, accion: 'guardar');
      debugPrintStack(stackTrace: st);
    } finally {
      if (mounted) setState(() => _manualSaving = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await showAppConfirm(
      context,
      title: widget.deleteTitle ?? 'Eliminar',
      message: widget.deleteMessage,
      confirmLabel: 'Eliminar',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    // Mientras se borra no se guarda; si el borrado falla, lo escrito vuelve a
    // guardarse solo.
    final hadUnsaved = _autosave.hasUnsaved;
    _autosave.cancel();
    try {
      await widget.onDelete!();
      if (mounted && !widget.handlesNavigation) Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      if (widget.autosave && hadUnsaved) _autosave.markChanged();
      showAppError(context, e, accion: 'eliminar');
    }
  }

  Widget _indicator(BuildContext context) {
    final style = AppText.caption.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    Widget label(String text) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: Center(child: Text(text, style: style)),
    );
    return switch (_autosave.status) {
      AutosaveStatus.pending || AutosaveStatus.saving => label('Guardando…'),
      AutosaveStatus.saved => label('Guardado'),
      AutosaveStatus.blocked => label(
        'Sin guardar · ${_autosave.blockedMessage}',
      ),
      AutosaveStatus.failed => AppButton.text(
        label: 'Sin guardar · Reintentar',
        onPressed: _autosave.retry,
      ),
      AutosaveStatus.idle => const SizedBox.shrink(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final help = widget.help;
    return ListenableBuilder(
      listenable: _autosave,
      builder:
          (context, _) => PopScope(
            canPop: !_hasUnsaved,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _handleBack();
            },
            child: AppFormScope(
              markChanged: _changed,
              flush: _flushNow,
              child: AppScaffold(
                title: widget.title,
                actions: [
                  if (widget.autosave) _indicator(context),
                  if (help != null)
                    IconButton(
                      icon: const Icon(Icons.help_outline),
                      tooltip: 'Cómo usar esto',
                      onPressed: () => showAppHelpSheet(context, help),
                    ),
                  if (widget.onDelete != null)
                    IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: 'Eliminar',
                      onPressed: _delete,
                    ),
                  if (!widget.autosave)
                    AppButton.text(
                      label: 'Guardar',
                      loading: _manualSaving,
                      onPressed: _manualSave,
                    ),
                ],
                body: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (help != null) AppHelpCard(help: help),
                      if (widget.attachments != null) widget.attachments!,
                      FormBuilder(
                        key: _formKey,
                        onChanged: _changed,
                        child: widget.child,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
    );
  }
}
