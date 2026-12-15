/// ¿Debe la app recordar que hay que respaldar?
///
/// Avisa si hay datos y pasaron más de [staleAfterDays] días desde el último
/// respaldo (o nunca se hizo uno). Si el usuario descartó el aviso, se calla
/// durante [snoozeDays] días.
bool shouldRemindBackup({
  required DateTime now,
  required DateTime? lastBackupAt,
  required DateTime? dismissedAt,
  required bool hasData,
  int staleAfterDays = 14,
  int snoozeDays = 7,
}) {
  if (!hasData) return false;
  if (dismissedAt != null &&
      now.difference(dismissedAt) < Duration(days: snoozeDays)) {
    return false;
  }
  if (lastBackupAt == null) return true;
  return now.difference(lastBackupAt) > Duration(days: staleAfterDays);
}

/// Texto corto del último respaldo: `Nunca`, `Hoy`, `Ayer` o `Hace N días`.
String lastBackupLabel(DateTime? last, DateTime now) {
  if (last == null) return 'Nunca';
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(last.year, last.month, last.day);
  final days = today.difference(day).inDays;
  if (days <= 0) return 'Hoy';
  if (days == 1) return 'Ayer';
  return 'Hace $days días';
}
