import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/presentation/widgets/app_async_detail.dart';

import '../../helpers/app_harness.dart';

final _version = StateProvider<int>((_) => 1);

/// Con la versión 2 la carga no termina nunca (simula una recarga lenta).
final _data = FutureProvider<int?>((ref) async {
  final v = ref.watch(_version);
  if (v == 2) await Completer<void>().future;
  if (v == 0) return null;
  return v;
});

class _Host extends ConsumerWidget {
  const _Host({this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppAsyncDetail<int>(
      value: ref.watch(_data),
      title: 'Nota',
      notFoundMessage: 'Nota no encontrada.',
      onRetry: onRetry ?? () {},
      builder: (context, v) => Scaffold(body: Text('dato $v')),
    );
  }
}

void main() {
  testWidgets('mientras carga muestra un indicador', (tester) async {
    await tester.pumpWidget(await appHarness(const _Host()));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('dato 1'), findsOneWidget);
  });

  testWidgets('un valor nulo muestra el mensaje de no encontrado', (
    tester,
  ) async {
    await tester.pumpWidget(
      await appHarness(
        const _Host(),
        overrides: [_version.overrideWith((_) => 0)],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nota no encontrada.'), findsOneWidget);
  });

  testWidgets('un error muestra el reintento y lo llama', (tester) async {
    var retried = 0;
    await tester.pumpWidget(
      await appHarness(
        _Host(onRetry: () => retried++),
        overrides: [
          _data.overrideWith((ref) async => throw StateError('boom')),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.textContaining('boom'), findsNothing);

    await tester.tap(find.text('Reintentar'));
    expect(retried, 1);
  });

  testWidgets('una recarga no desmonta el contenido', (tester) async {
    await tester.pumpWidget(await appHarness(const _Host()));
    await tester.pumpAndSettle();
    expect(find.text('dato 1'), findsOneWidget);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(_Host)),
    );
    container.read(_version.notifier).state = 2; // recarga que no termina
    await tester.pump();

    expect(find.text('dato 1'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
