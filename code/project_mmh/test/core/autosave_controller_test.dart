import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:project_mmh/core/presentation/forms/autosave_controller.dart';

/// Guardado falso que cuenta llamadas y simultaneidad.
class _Saver {
  int calls = 0;
  int running = 0;
  int maxRunning = 0;
  Object? failNext;
  Completer<void>? gate;

  Future<void> save() async {
    calls++;
    running++;
    if (running > maxRunning) maxRunning = running;
    try {
      if (gate != null) await gate!.future;
      final error = failNext;
      if (error != null) {
        failNext = null;
        throw error;
      }
    } finally {
      running--;
    }
  }
}

const _pause = Duration(seconds: 2);

void main() {
  late _Saver saver;
  late String? blocked;
  late bool skip;
  late AutosaveController controller;

  setUp(() {
    saver = _Saver();
    blocked = null;
    skip = false;
    controller = AutosaveController(
      save: saver.save,
      skip: () => skip,
      blockedReason: () => blocked,
    );
  });

  tearDown(() => controller.dispose());

  testWidgets('una ráfaga de cambios produce un solo guardado', (tester) async {
    controller
      ..markChanged()
      ..markChanged()
      ..markChanged();
    expect(controller.status, AutosaveStatus.pending);

    await tester.pump(const Duration(seconds: 1));
    expect(saver.calls, 0);

    await tester.pump(const Duration(milliseconds: 1100));
    expect(saver.calls, 1);
    expect(controller.status, AutosaveStatus.saved);
    expect(controller.hasUnsaved, isFalse);
  });

  testWidgets('cada cambio reinicia la espera', (tester) async {
    controller.markChanged();
    await tester.pump(const Duration(seconds: 1));
    controller.markChanged();
    await tester.pump(const Duration(seconds: 1));
    controller.markChanged();
    await tester.pump(const Duration(seconds: 1));
    expect(saver.calls, 0);

    await tester.pump(const Duration(milliseconds: 1100));
    expect(saver.calls, 1);
  });

  testWidgets('un cambio durante un guardado deja un solo guardado en cola', (
    tester,
  ) async {
    saver.gate = Completer<void>();
    controller.markChanged();
    await tester.pump(_pause);
    expect(saver.calls, 1);
    expect(controller.status, AutosaveStatus.saving);

    controller
      ..markChanged()
      ..markChanged();
    saver.gate!.complete();
    saver.gate = null;
    await tester.pump(_pause);

    expect(saver.calls, 2);
    expect(saver.maxRunning, 1, reason: 'nunca dos guardados a la vez');
    expect(controller.status, AutosaveStatus.saved);
  });

  testWidgets('skip: no guarda y no hay nada sin guardar', (tester) async {
    skip = true;
    controller.markChanged();
    await tester.pump(_pause);

    expect(saver.calls, 0);
    expect(controller.hasUnsaved, isFalse);
    expect(controller.status, AutosaveStatus.idle);
  });

  testWidgets(
    'bloqueado: no guarda, explica el motivo y guarda al corregirlo',
    (tester) async {
      blocked = 'falta el nombre';
      controller.markChanged();
      await tester.pump(_pause);

      expect(saver.calls, 0);
      expect(controller.status, AutosaveStatus.blocked);
      expect(controller.blockedMessage, 'falta el nombre');
      expect(controller.hasUnsaved, isTrue);

      blocked = null;
      controller.markChanged();
      await tester.pump(_pause);
      expect(saver.calls, 1);
      expect(controller.status, AutosaveStatus.saved);
      expect(controller.blockedMessage, isNull);
    },
  );

  testWidgets('un fallo deja failed y retry() lo guarda', (tester) async {
    saver.failNext = StateError('boom');
    controller.markChanged();
    await tester.pump(_pause);

    expect(controller.status, AutosaveStatus.failed);
    expect(controller.hasUnsaved, isTrue);

    await controller.retry();
    expect(saver.calls, 2);
    expect(controller.status, AutosaveStatus.saved);
    expect(controller.hasUnsaved, isFalse);
  });

  testWidgets('flush() guarda de inmediato lo pendiente', (tester) async {
    controller.markChanged();
    await controller.flush();

    expect(saver.calls, 1);
    expect(controller.status, AutosaveStatus.saved);

    await tester.pump(_pause);
    expect(saver.calls, 1, reason: 'el temporizador ya no dispara otro');
  });

  testWidgets('flush() sin cambios no guarda nada', (tester) async {
    await controller.flush();
    expect(saver.calls, 0);
    expect(controller.status, AutosaveStatus.idle);
  });

  testWidgets('flush() con motivo de bloqueo no guarda y termina', (
    tester,
  ) async {
    blocked = 'falta el nombre';
    controller.markChanged();
    await controller.flush();

    expect(saver.calls, 0);
    expect(controller.status, AutosaveStatus.blocked);
  });

  testWidgets('flush() espera a un guardado en curso', (tester) async {
    saver.gate = Completer<void>();
    controller.markChanged();
    await tester.pump(_pause);
    expect(controller.status, AutosaveStatus.saving);

    var finished = false;
    final done = controller.flush().then((_) => finished = true);
    await tester.pump();
    expect(finished, isFalse);

    saver.gate!.complete();
    saver.gate = null;
    await done;
    expect(finished, isTrue);
    expect(saver.maxRunning, 1);
  });

  testWidgets('cancel() descarta lo pendiente', (tester) async {
    controller.markChanged();
    controller.cancel();
    await tester.pump(_pause);

    expect(saver.calls, 0);
    expect(controller.hasUnsaved, isFalse);
  });

  testWidgets('en silencio guarda sin avisar a los oyentes', (tester) async {
    var notifications = 0;
    controller.addListener(() => notifications++);

    controller.silent = true;
    controller.markChanged();
    await controller.flush();

    expect(saver.calls, 1);
    expect(controller.status, AutosaveStatus.saved);
    expect(notifications, 0);

    controller.silent = false;
    controller.markChanged();
    expect(notifications, 1, reason: 'al quitar el silencio vuelve a avisar');
    await tester.pump(_pause);
  });

  testWidgets('dispose() cancela el temporizador', (tester) async {
    final other = AutosaveController(save: saver.save);
    other.markChanged();
    other.dispose();
    await tester.pump(_pause);

    expect(saver.calls, 0);
  });
}
