import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:project_mmh/core/presentation/widgets/app_error_view.dart';
import 'package:project_mmh/core/presentation/widgets/app_scaffold.dart';

/// Resuelve el `AsyncValue` de una pantalla de detalle: cargando, error con
/// reintento, "no encontrado" (valor nulo) y el contenido.
///
/// Una **recarga** (por ejemplo, tras guardar) conserva el contenido en
/// pantalla en lugar de volver a "cargando": así el autoguardado no reinicia
/// lo que el usuario está escribiendo.
class AppAsyncDetail<T> extends StatelessWidget {
  const AppAsyncDetail({
    super.key,
    required this.value,
    required this.title,
    required this.notFoundMessage,
    required this.onRetry,
    required this.builder,
  });

  final AsyncValue<T?> value;
  final String title;
  final String notFoundMessage;
  final VoidCallback onRetry;
  final Widget Function(BuildContext context, T data) builder;

  @override
  Widget build(BuildContext context) {
    return value.when(
      skipLoadingOnReload: true,
      skipLoadingOnRefresh: true,
      data: (data) {
        if (data == null) {
          return AppScaffold(
            title: title,
            body: Center(child: Text(notFoundMessage)),
          );
        }
        return builder(context, data);
      },
      loading:
          () => AppScaffold(
            title: title,
            body: const Center(child: CircularProgressIndicator()),
          ),
      error:
          (error, _) => AppScaffold(
            title: title,
            body: AppErrorView(
              message: 'No se pudo cargar. Intenta de nuevo.',
              onRetry: onRetry,
            ),
          ),
    );
  }
}
