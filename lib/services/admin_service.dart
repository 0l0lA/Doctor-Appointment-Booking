import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/models.dart';

/// The numbers on the admin dashboard and statistics screens (A-002,
/// A-008, US-030, figures 36 and 37).
class DashboardStats {
  final int patients;
  final int doctors;
  final int activeDoctors;
  final int admins;
  final int disabledUsers;

  final int appointments;
  final int appointmentsToday;
  final int pending;
  final int confirmed;
  final int completed;

  /// Cancelled or rejected.
  final int cancelled;

  /// Bookings per day for the last 7 days, oldest first (the chart on the
  /// statistics screen). Key: the day at midnight.
  final Map<DateTime, int> lastSevenDays;

  const DashboardStats({
    required this.patients,
    required this.doctors,
    required this.activeDoctors,
    required this.admins,
    required this.disabledUsers,
    required this.appointments,
    required this.appointmentsToday,
    required this.pending,
    required this.confirmed,
    required this.completed,
    required this.cancelled,
    required this.lastSevenDays,
  });

  /// Share of appointments that were cancelled or rejected, 0 to 1.
  double get cancellationRate =>
      appointments == 0 ? 0 : cancelled / appointments;
}

/// Loads users and appointments for the admin and the dashboard numbers
/// (task T-022, US-025, US-028, US-030).
///
/// Used by the admin dashboard, patients list, doctors list, bookings and
/// statistics screens (T-020). Changing accounts (activate, deactivate,
/// remove) is T-021.
class AdminService {
  AdminService({FirebaseFirestore? firestore, DateTime Function()? now})
    : _db = firestore ?? FirebaseFirestore.instance,
      _now = now ?? DateTime.now;

  final FirebaseFirestore _db;
  final DateTime Function() _now;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');
  CollectionReference<Map<String, dynamic>> get _appointments =>
      _db.collection('appointments');

  /// Registered users, newest first (US-025). Pass [role] for the patients
  /// list or the doctors list only.
  Stream<List<UserModel>> watchUsers({UserRole? role}) {
    Query<Map<String, dynamic>> query = _users;
    if (role != null) query = query.where('role', isEqualTo: role.name);
    return query.snapshots().map((s) {
      final list =
          s.docs
              .where((d) => d.data()['removed'] != true)
              .map((d) => UserModel.fromMap(d.id, d.data()))
              .toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  /// All appointments in the clinic, newest first (US-028, Bookings).
  /// Pass [status] to show one tab only.
  Stream<List<AppointmentModel>> watchAllAppointments({
    AppointmentStatus? status,
  }) {
    Query<Map<String, dynamic>> query = _appointments;
    if (status != null) query = query.where('status', isEqualTo: status.name);
    return query.snapshots().map((s) {
      final list =
          s.docs.map((d) => AppointmentModel.fromMap(d.id, d.data())).toList()
            ..sort((a, b) => b.dateTime.compareTo(a.dateTime));
      return list;
    });
  }

  /// The dashboard numbers (US-030). Reads the users and appointments of
  /// the clinic once.
  Future<DashboardStats> getDashboardStats() async {
    final usersSnap = await _users.get();
    final apptSnap = await _appointments.get();
    final users = usersSnap.docs
        .where((d) => d.data()['removed'] != true)
        .map((d) => UserModel.fromMap(d.id, d.data()));
    final appts = apptSnap.docs
        .map((d) => AppointmentModel.fromMap(d.id, d.data()))
        .toList();

    final now = _now();
    final today = DateTime(now.year, now.month, now.day);
    bool isOn(DateTime date, DateTime day) =>
        date.year == day.year && date.month == day.month && date.day == day.day;
    int countStatus(Set<AppointmentStatus> s) =>
        appts.where((a) => s.contains(a.status)).length;

    final lastSevenDays = <DateTime, int>{};
    for (var i = 6; i >= 0; i--) {
      final day = DateTime(today.year, today.month, today.day - i);
      lastSevenDays[day] = appts.where((a) => isOn(a.createdAt, day)).length;
    }

    return DashboardStats(
      patients: users.where((u) => u.isPatient).length,
      doctors: users.where((u) => u.isDoctor).length,
      activeDoctors: users.where((u) => u.isDoctor && u.isActive).length,
      admins: users.where((u) => u.isAdmin).length,
      disabledUsers: users.where((u) => !u.isActive).length,
      appointments: appts.length,
      appointmentsToday: appts.where((a) => isOn(a.date, today)).length,
      pending: countStatus({AppointmentStatus.pending}),
      confirmed: countStatus({AppointmentStatus.confirmed}),
      completed: countStatus({AppointmentStatus.completed}),
      cancelled: countStatus({
        AppointmentStatus.cancelled,
        AppointmentStatus.rejected,
      }),
      lastSevenDays: lastSevenDays,
    );
  }
}
