/// Web'deki `ShortName`: "Şeyma Kula" → "Şeyma K.". Gizlilik için soyadın
/// yalnızca baş harfi.
String shortName(String fullName) {
  final parts = fullName.trim().split(RegExp(r'\s+'))
    ..removeWhere((p) => p.isEmpty);
  if (parts.isEmpty) return '';
  if (parts.length == 1) return parts.first;
  return '${parts.sublist(0, parts.length - 1).join(' ')} ${parts.last[0]}.';
}

/// Avatar için baş harfler: "Mehmet D." → "MD".
String initials(String name) {
  final letters = name
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .map((p) => p[0])
      .take(2)
      .join();
  return letters.toUpperCase();
}
