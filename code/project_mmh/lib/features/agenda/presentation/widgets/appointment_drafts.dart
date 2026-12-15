import 'package:flutter/widgets.dart';
import 'package:project_mmh/features/agenda/application/appointment_plan.dart';
import 'package:project_mmh/features/clinicas_metas/domain/objetivo.dart';

/// Borrador de una sesión adicional. La `key` es estable y no depende del
/// índice en la lista, de modo que quitar una del medio no corrompe las demás.
class SessionDraft {
  SessionDraft({required this.key, required this.inicio, required this.fin});

  final int key;
  DateTime inicio;
  DateTime fin;

  SessionSlot toSlot() => SessionSlot(inicio: inicio, fin: fin);
}

/// Borrador de un tratamiento del formulario. La `key` es estable por la misma
/// razón. El nombre vive en un controlador porque la lista es dinámica y queda
/// fuera de `FormBuilder`.
class TreatmentDraft {
  TreatmentDraft({required this.key});

  final int key;
  Objetivo? objetivo;
  final TextEditingController nombre = TextEditingController();

  TreatmentEntry toEntry() =>
      TreatmentEntry(objetivo: objetivo, nombre: nombre.text);
}
