import 'package:intl/intl.dart';

String fmtDateTime(dynamic iso) {
  final d = DateTime.tryParse('$iso')?.toLocal();
  return d == null ? '' : DateFormat('d MMM, h:mm a').format(d);
}

String fmtTime(dynamic iso) {
  final d = DateTime.tryParse('$iso')?.toLocal();
  return d == null ? '' : DateFormat('h:mm a').format(d);
}

String fmtDate(dynamic iso) {
  final d = DateTime.tryParse('$iso')?.toLocal();
  return d == null ? '' : DateFormat('EEE, d MMM y').format(d);
}

/// Minor units (paise) -> rupees.
String fmtMoney(num? minor) =>
    NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0).format((minor ?? 0) / 100);

String initials(String name) {
  final p = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
  if (p.isEmpty) return '?';
  return (p.first[0] + (p.length > 1 ? p.last[0] : '')).toUpperCase();
}
