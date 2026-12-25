/// Форматирует время сообщения/чата в локальном времени:
/// сегодня — `HH:mm`, в другой день — `dd.MM HH:mm`.
String formatChatTime(DateTime? time, {DateTime? now}) {
  if (time == null) return '';
  final local = time.toLocal();
  final current = (now ?? DateTime.now()).toLocal();

  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');

  final sameDay = local.year == current.year &&
      local.month == current.month &&
      local.day == current.day;
  if (sameDay) return '$hh:$mm';

  final dd = local.day.toString().padLeft(2, '0');
  final mo = local.month.toString().padLeft(2, '0');
  return '$dd.$mo $hh:$mm';
}
