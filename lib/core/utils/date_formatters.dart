import 'package:intl/intl.dart';

final DateFormat _roDate = DateFormat('dd.MM.yyyy');

String formatDate(DateTime date) => _roDate.format(date);

String daysRemainingLabel(int days) {
  if (days < 0) {
    final overdue = -days;
    return overdue == 1 ? 'Expirat de 1 zi' : 'Expirat de $overdue zile';
  }
  if (days == 0) return 'Expiră azi';
  if (days == 1) return '1 zi';
  return '$days zile';
}
