import 'dart:async';
import 'dart:collection';

import 'package:project_mmh/features/app_lock/data/app_authenticator.dart';
import 'package:project_mmh/features/app_lock/domain/auth_outcome.dart';

/// Devuelve los resultados indicados en orden; cuando se acaban, `success`.
class FakeAppAuthenticator implements AppAuthenticator {
  FakeAppAuthenticator([Iterable<AuthOutcome> outcomes = const []])
    : _outcomes = Queue.of(outcomes);

  final Queue<AuthOutcome> _outcomes;
  final List<String> reasons = [];

  @override
  Future<AuthOutcome> authenticate(String reason) async {
    reasons.add(reason);
    return _outcomes.isEmpty ? AuthOutcome.success : _outcomes.removeFirst();
  }
}

/// No responde hasta que el test llame a [complete].
class PendingAuthenticator implements AppAuthenticator {
  final _completer = Completer<AuthOutcome>();

  void complete(AuthOutcome outcome) => _completer.complete(outcome);

  @override
  Future<AuthOutcome> authenticate(String reason) => _completer.future;
}
