import 'dart:async';

import 'package:doctor_appointment_booking/services/appointment_service.dart';
import 'package:doctor_appointment_booking/services/auth_exception.dart';
import 'package:doctor_appointment_booking/services/availability_service.dart';
import 'package:doctor_appointment_booking/services/error_messages.dart';
import 'package:doctor_appointment_booking/services/profile_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('service errors keep their own message', () {
    expect(
      errorMessage(AppointmentException.slotTaken()),
      AppointmentException.slotTaken().message,
    );
    expect(
      errorMessage(AuthException.accountDisabled()),
      contains('deactivated'),
    );
    expect(
      errorMessage(const AvailabilityException('overlap', 'Overlap!')),
      'Overlap!',
    );
    expect(errorMessage(const ProfileException('bad-fee', 'Fee!')), 'Fee!');
  });

  test('Firestore errors get a clear message', () {
    FirebaseException fe(String code) =>
        FirebaseException(plugin: 'cloud_firestore', code: code);

    expect(errorMessage(fe('permission-denied')), contains('permission'));
    expect(errorMessage(fe('unavailable')), contains('not available'));
    expect(
      errorMessage(fe('some-new-code')),
      'Something went wrong. Please try again.',
    );
  });

  test('other errors get the general message', () {
    expect(errorMessage(TimeoutException('x')), contains('internet'));
    expect(
      errorMessage(Exception('boom')),
      'Something went wrong. Please try again.',
    );
  });
}
