import 'package:flutter/material.dart';

/// Quita el foco del campo de texto activo (y con él el teclado).
void unfocusCurrent() => FocusManager.instance.primaryFocus?.unfocus();

/// Envuelve la app para que el foco no se quede pegado a un campo:
/// - tocar fuera de un campo (en un área sin nada tocable) le quita el foco;
/// - al bajar el teclado, el campo pierde el foco.
/// Uso: `MaterialApp(builder: (c, child) => AppFocusDismisser(child: child!))`.
/// Complemento: [AppFocusObserver] en el navegador, para no reabrir el teclado
/// al volver a una pantalla.
class AppFocusDismisser extends StatefulWidget {
  const AppFocusDismisser({super.key, required this.child});

  final Widget child;

  @override
  State<AppFocusDismisser> createState() => _AppFocusDismisserState();
}

class _AppFocusDismisserState extends State<AppFocusDismisser>
    with WidgetsBindingObserver {
  double _keyboard = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeMetrics() {
    final view = View.maybeOf(context);
    if (view == null) return;
    final bottom = view.viewInsets.bottom;
    // El teclado estaba arriba y ya no: el campo deja de estar activo.
    if (_keyboard > 0 && bottom == 0) unfocusCurrent();
    _keyboard = bottom;
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.translucent,
    onTap: unfocusCurrent,
    child: widget.child,
  );
}

/// Suelta el foco al abrir una pantalla o una hoja: así, al volver, el campo
/// no recupera el foco ni vuelve a abrir el teclado.
class AppFocusObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      unfocusCurrent();
}
