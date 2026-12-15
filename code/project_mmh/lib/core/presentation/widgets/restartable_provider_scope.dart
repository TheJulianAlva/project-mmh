import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Raíz de Riverpod que se puede reiniciar: descarta el `ProviderContainer`
/// (con todo su estado en caché) y crea uno nuevo. Se usa tras restaurar un
/// respaldo, para que toda la app relea los datos.
/// Uso: `RestartableProviderScope.restart(context)`.
class RestartableProviderScope extends StatefulWidget {
  const RestartableProviderScope({
    super.key,
    required this.create,
    required this.child,
    this.onContainerReady,
  });

  /// Crea un contenedor nuevo (con sus overrides).
  final ProviderContainer Function() create;
  final Widget child;

  /// Se invoca tras el primer frame y tras cada reinicio, con el contenedor
  /// vigente.
  final void Function(ProviderContainer container)? onContainerReady;

  static void restart(BuildContext context) {
    context
        .findAncestorStateOfType<_RestartableProviderScopeState>()
        ?._restart();
  }

  @override
  State<RestartableProviderScope> createState() =>
      _RestartableProviderScopeState();
}

class _RestartableProviderScopeState extends State<RestartableProviderScope> {
  late ProviderContainer _container = widget.create();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => widget.onContainerReady?.call(_container),
    );
  }

  void _restart() {
    final old = _container;
    setState(() => _container = widget.create());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      old.dispose();
      widget.onContainerReady?.call(_container);
    });
  }

  @override
  void dispose() {
    _container.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return UncontrolledProviderScope(
      container: _container,
      child: widget.child,
    );
  }
}
