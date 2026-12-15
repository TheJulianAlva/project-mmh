import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/presentation/widgets/restartable_provider_scope.dart';

final _counter = StateProvider<int>((ref) => 0);

class _Probe extends ConsumerWidget {
  const _Probe();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      children: [
        Text('valor: ${ref.watch(_counter)}'),
        TextButton(
          onPressed: () => ref.read(_counter.notifier).state++,
          child: const Text('sumar'),
        ),
        TextButton(
          onPressed: () => RestartableProviderScope.restart(context),
          child: const Text('reiniciar'),
        ),
      ],
    );
  }
}

void main() {
  testWidgets('reiniciar crea un contenedor nuevo y avisa que está listo', (
    tester,
  ) async {
    var created = 0;
    var ready = 0;
    await tester.pumpWidget(
      RestartableProviderScope(
        create: () {
          created++;
          return ProviderContainer();
        },
        onContainerReady: (_) => ready++,
        child: const MaterialApp(home: Scaffold(body: _Probe())),
      ),
    );
    await tester.pump();
    expect(created, 1);
    expect(ready, 1);

    await tester.tap(find.text('sumar'));
    await tester.tap(find.text('sumar'));
    await tester.pump();
    expect(find.text('valor: 2'), findsOneWidget);

    await tester.tap(find.text('reiniciar'));
    await tester.pump(); // reconstruye con el contenedor nuevo
    await tester.pump(); // callback posterior al frame

    expect(created, 2);
    expect(ready, 2);
    expect(find.text('valor: 0'), findsOneWidget);
  });
}
