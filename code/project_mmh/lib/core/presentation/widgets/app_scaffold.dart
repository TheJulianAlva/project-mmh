import 'package:flutter/material.dart';
import 'package:project_mmh/core/theme/app_opacity.dart';
import 'package:project_mmh/core/theme/app_typography.dart';

/// Encabezado único de pantalla: `AppBar` compacto y fijo (nunca se despliega),
/// con el título en Outfit, un hairline inferior y el botón atrás resuelto
/// solo (`Navigator.maybePop`) cuando hay ruta previa. Acepta `body` (se
/// desplaza solo) o `slivers` directamente.
/// Depende de: AppText, AppOpacity, ColorScheme.
class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.title,
    this.actions,
    this.body,
    this.slivers,
    this.showBack = true,
    this.floatingActionButton,
  }) : assert(
         body != null || slivers != null,
         'AppScaffold necesita body o slivers',
       );

  final String title;
  final List<Widget>? actions;
  final Widget? body;
  final List<Widget>? slivers;
  final bool showBack;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      floatingActionButton: floatingActionButton,
      appBar: AppBar(
        automaticallyImplyLeading: showBack,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: true,
        title: Text(
          title,
          style: AppText.appBarTitle.copyWith(color: scheme.onSurface),
        ),
        actions: actions,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: scheme.onSurface.withValues(alpha: AppOpacity.hairline),
          ),
        ),
      ),
      body:
          slivers != null
              ? CustomScrollView(slivers: slivers!)
              : SingleChildScrollView(child: body),
    );
  }
}
