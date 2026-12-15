import 'dart:async';

import 'package:flutter/foundation.dart';

/// Estado del autoguardado de un formulario.
enum AutosaveStatus {
  /// Nada que guardar (o lo pendiente se descartó).
  idle,

  /// Hay cambios y se espera la pausa del usuario.
  pending,

  /// Guardando ahora mismo.
  saving,

  /// Todo guardado.
  saved,

  /// El guardado falló; lo escrito sigue en pantalla.
  failed,

  /// No se puede guardar todavía (por ejemplo, falta un campo obligatorio).
  blocked,
}

/// Lógica del autoguardado, sin interfaz: espera una pausa tras el último
/// cambio, guarda de a uno (un cambio durante un guardado deja exactamente un
/// guardado en cola) y explica por qué no guarda cuando no puede.
class AutosaveController extends ChangeNotifier {
  AutosaveController({
    required this.save,
    this.skip,
    this.blockedReason,
    this.delay = const Duration(seconds: 2),
  });

  /// Crea o actualiza. Debe ser seguro llamarlo varias veces seguidas.
  final Future<void> Function() save;

  /// Si devuelve `true` no hay nada que guardar (p. ej. una nota nueva en
  /// blanco).
  final bool Function()? skip;

  /// Si devuelve un texto, todavía no se puede guardar y ese texto explica por
  /// qué (p. ej. "falta el nombre").
  final String? Function()? blockedReason;

  final Duration delay;

  AutosaveStatus _status = AutosaveStatus.idle;
  String? _blockedMessage;
  Timer? _timer;
  Future<void>? _running;
  bool _queued = false;
  bool _disposed = false;

  /// Mientras sea `true` el estado se actualiza pero no se avisa a los
  /// oyentes. Sirve para guardar mientras la interfaz se está desmontando.
  bool silent = false;

  AutosaveStatus get status => _status;

  /// Motivo mostrado mientras [status] es [AutosaveStatus.blocked].
  String? get blockedMessage => _blockedMessage;

  /// Hay algo que el usuario escribió y que todavía no está guardado.
  bool get hasUnsaved => switch (_status) {
    AutosaveStatus.pending ||
    AutosaveStatus.saving ||
    AutosaveStatus.failed ||
    AutosaveStatus.blocked => true,
    AutosaveStatus.idle || AutosaveStatus.saved => false,
  };

  /// Avisa de un cambio del usuario y reinicia la espera.
  void markChanged() {
    if (_disposed) return;
    if (_running != null) {
      _queued = true;
      return;
    }
    _timer?.cancel();
    _timer = Timer(delay, () {
      _timer = null;
      _attempt();
    });
    _setStatus(AutosaveStatus.pending);
  }

  /// Guarda ya lo pendiente y espera a que termine (usar al salir).
  Future<void> flush() async {
    _timer?.cancel();
    _timer = null;
    final running = _running;
    if (running != null) await running;
    if (_status == AutosaveStatus.pending) await _attempt();
  }

  /// Vuelve a intentar tras un fallo o un bloqueo.
  Future<void> retry() {
    _timer?.cancel();
    _timer = null;
    return _attempt();
  }

  /// Descarta lo pendiente (p. ej. antes de borrar la nota).
  void cancel() {
    _timer?.cancel();
    _timer = null;
    _queued = false;
    _blockedMessage = null;
    _setStatus(AutosaveStatus.idle);
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _attempt() {
    final running = _running;
    if (running != null) {
      _queued = true;
      return running;
    }
    return _running = _execute().whenComplete(() => _running = null);
  }

  Future<void> _execute() async {
    while (true) {
      _queued = false;
      if (skip?.call() ?? false) {
        _blockedMessage = null;
        _setStatus(AutosaveStatus.idle);
        return;
      }
      final reason = blockedReason?.call();
      if (reason != null) {
        _blockedMessage = reason;
        _setStatus(AutosaveStatus.blocked);
        return;
      }
      _blockedMessage = null;
      _setStatus(AutosaveStatus.saving);
      try {
        await save();
      } catch (e) {
        debugPrint('Autoguardado falló: $e');
        _setStatus(AutosaveStatus.failed);
        return;
      }
      if (!_queued) {
        _setStatus(AutosaveStatus.saved);
        return;
      }
    }
  }

  void _setStatus(AutosaveStatus value) {
    _status = value;
    if (!_disposed && !silent) notifyListeners();
  }
}
