/// Helpers shared by all models to read values coming from Firestore.
///
/// Firestore returns dates as `Timestamp`. To keep the models free of any
/// Firebase dependency, we accept a `Timestamp` (anything with `toDate()`),
/// a `DateTime`, an ISO-8601 `String` or milliseconds since epoch (`int`).
DateTime? parseDate(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  try {
    // cloud_firestore Timestamp
    return (value as dynamic).toDate() as DateTime;
  } catch (_) {
    return null;
  }
}

/// Reads a number (int or double) from Firestore as a double.
double parseDouble(dynamic value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? fallback;
  return fallback;
}

/// Reads a number (int or double) from Firestore as an int.
int parseInt(dynamic value, [int fallback = 0]) {
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? fallback;
  return fallback;
}
