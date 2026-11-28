const _months = [
  'Oca',
  'Şub',
  'Mar',
  'Nis',
  'May',
  'Haz',
  'Tem',
  'Ağu',
  'Eyl',
  'Eki',
  'Kas',
  'Ara',
];

/// İlan detayındaki tam tarih: "30 Eki 2026, 14:05" (yerel saat).
String formatDateTime(DateTime date) {
  final d = date.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.day} ${_months[d.month - 1]} ${d.year}, '
      '${two(d.hour)}:${two(d.minute)}';
}

/// İlan kartlarındaki göreli tarih: "Az önce", "5 dk önce", "3 saat önce",
/// "Dün", "4 gün önce"; bir haftadan eskiyse "12 Eki" (başka yılsa "12 Eki 2025").
/// [now] testler için verilebilir.
String formatRelative(DateTime date, {DateTime? now}) {
  final local = date.toLocal();
  final current = (now ?? DateTime.now()).toLocal();
  final diff = current.difference(local);

  if (diff.inMinutes < 1) return 'Az önce';
  if (diff.inHours < 1) return '${diff.inMinutes} dk önce';

  final days = DateTime(
    current.year,
    current.month,
    current.day,
  ).difference(DateTime(local.year, local.month, local.day)).inDays;
  if (days == 0) return '${diff.inHours} saat önce';
  if (days == 1) return 'Dün';
  if (days < 7) return '$days gün önce';

  final dayMonth = '${local.day} ${_months[local.month - 1]}';
  return local.year == current.year ? dayMonth : '$dayMonth ${local.year}';
}

/// Olay tarihi (kaybolma / bulunma) bir takvim günüdür; web saat tutmaz ve
/// API `2026-11-29T00:00:00Z` döndürür. Gün, UTC değerse UTC bileşenlerinden
/// okunur; böylece saat dilimi farkı günü kaydırmaz.
DateTime eventDay(DateTime date) => DateTime(date.year, date.month, date.day);

/// "29 Kas 2026".
String formatDate(DateTime date) {
  final d = eventDay(date);
  return '${d.day} ${_months[d.month - 1]} ${d.year}';
}

/// Olay tarihinin göreli hali: "Bugün", "Dün", "3 gün önce"; bir haftadan
/// eskiyse "12 Eki" (başka yılsa "12 Eki 2025"). [now] testler için verilebilir.
String formatEventRelative(DateTime date, {DateTime? now}) {
  final day = eventDay(date);
  final current = (now ?? DateTime.now()).toLocal();
  final today = DateTime(current.year, current.month, current.day);
  final days = today.difference(day).inDays;
  if (days <= 0) return 'Bugün';
  if (days == 1) return 'Dün';
  if (days < 7) return '$days gün önce';
  final dayMonth = '${day.day} ${_months[day.month - 1]}';
  return day.year == today.year ? dayMonth : '$dayMonth ${day.year}';
}
