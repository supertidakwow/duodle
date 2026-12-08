import 'package:intl/intl.dart';

/// Shared Indonesian date formatting for card metadata (Caption token).
String dateLabel(DateTime date) =>
    DateFormat('EEE, d MMM yyyy', 'id').format(date);

String timeLabel(DateTime date) => DateFormat('HH.mm', 'id').format(date);

String dayMonthLabel(DateTime date) => DateFormat('d MMM', 'id').format(date);
