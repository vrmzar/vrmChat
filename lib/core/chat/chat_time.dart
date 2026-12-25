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

/// Один ли это и тот же календарный день (в локальном времени).
bool isSameDay(DateTime a, DateTime b) {
  final la = a.toLocal();
  final lb = b.toLocal();
  return la.year == lb.year && la.month == lb.month && la.day == lb.day;
}

const List<String> _monthsGenitive = [
  'января',
  'февраля',
  'марта',
  'апреля',
  'мая',
  'июня',
  'июля',
  'августа',
  'сентября',
  'октября',
  'ноября',
  'декабря',
];

/// Подпись-разделитель дня для чата:
/// «Сегодня», «Вчера», «25 декабря» (в этом году) или «25 декабря 2025».
String formatDateSeparator(DateTime? time, {DateTime? now}) {
  if (time == null) return 'Сегодня';
  final local = time.toLocal();
  final current = (now ?? DateTime.now()).toLocal();

  final today = DateTime(current.year, current.month, current.day);
  final day = DateTime(local.year, local.month, local.day);
  final diffDays = today.difference(day).inDays;

  if (diffDays == 0) return 'Сегодня';
  if (diffDays == 1) return 'Вчера';

  final month = _monthsGenitive[local.month - 1];
  if (local.year == current.year) return '${local.day} $month';
  return '${local.day} $month ${local.year}';
}
