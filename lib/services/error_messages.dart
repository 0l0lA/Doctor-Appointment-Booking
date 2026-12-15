import 'dart:async';

import 'package:firebase_core/firebase_core.dart';

import 'appointment_service.dart';
import 'auth_exception.dart';
import 'availability_service.dart';
import 'profile_service.dart';

/// Turns any error from the services into one short message the screens
/// can show in a snackbar or under a form (task T-023).
///
/// ```dart
/// try {
///   await appointments.bookAppointment(...);
/// } catch (e) {
///   ScaffoldMessenger.of(context)
///       .showSnackBar(SnackBar(content: Text(errorMessage(e))));
/// }
/// ```
String errorMessage(Object error) {
  if (error is AuthException) return error.message;
  if (error is AppointmentException) return error.message;
  if (error is AvailabilityException) return error.message;
  if (error is ProfileException) return error.message;
  if (error is TimeoutException) return _messages['network']!;
  if (error is FirebaseException) {
    return _messages[error.code] ?? _messages['unknown']!;
  }
  return _messages['unknown']!;
}

/// Firestore error codes that a user can meet, and what to tell them.
const _messages = <String, String>{
  'permission-denied': 'You do not have permission to do this.',
  'unauthenticated': 'Please sign in again.',
  'not-found': 'This item was not found. It may have been removed.',
  'already-exists': 'This item already exists.',
  'unavailable':
      'The service is not available right now. Check your connection and try again.',
  'network': 'No internet connection. Check your connection and try again.',
  'deadline-exceeded': 'This is taking too long. Please try again.',
  'aborted': 'Someone changed this at the same time. Please try again.',
  'resource-exhausted': 'Too many requests. Please wait a moment.',
  'failed-precondition': 'This cannot be done right now. Please try again.',
  'unknown': 'Something went wrong. Please try again.',
};
