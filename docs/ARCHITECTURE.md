# MediBook architecture

This diagram describes the Flutter UI in [revision 4239865](https://github.com/0l0lA/Doctor-Appointment-Booking/tree/4239865c289d83a1cd98716bf75fa9d536a3ddbd). GitHub renders both diagrams from the editable Mermaid blocks in this file.

## Session and data flow

```mermaid
flowchart TD
  App["BookingApp in main.dart"] -->|authStateChanges| Auth["Firebase Authentication"]
  App -->|Signed out| Login["Welcome and Login"]
  Login -->|Register, sign in or reset| AS["AuthService"]
  AS --> Auth
  AS -->|Profile records| DB[("Cloud Firestore")]
  App -->|Signed in| Profile["StreamBuilder watches users/uid"]
  DB -->|Role and status| Profile
  Profile -->|Active profile| UI["Clinic in screens.dart"]
  Profile -->|Missing, disabled or error| Gate["Wait or sign out"]
  UI --> Patient["Patient"]
  UI --> Doctor["Doctor"]
  UI --> Admin["Administrator"]
  Patient --> DS["SlotService and DoctorService"]
  Doctor --> AV["AvailabilityService"]
  DS --> AV
  DS --> AP["AppointmentService"]
  Patient --> AP
  Doctor --> AP
  Admin --> AP
  Admin --> AC["AdminService and AccountService"]
  AC -->|New doctor identity| Auth
  AC --> DB
  DS --> DB
  AV --> DB
  AP -->|Appointments, slots and visits| DB
  Rules["firestore.rules"] -.->|Checks client requests| DB
```

**State and navigation.** [BookingApp](https://github.com/0l0lA/Doctor-Appointment-Booking/blob/4239865c289d83a1cd98716bf75fa9d536a3ddbd/lib/thaer_ui/main.dart) observes the session and the current user document. Keys for the user ID and role give [Clinic](https://github.com/0l0lA/Doctor-Appointment-Booking/blob/4239865c289d83a1cd98716bf75fa9d536a3ddbd/lib/thaer_ui/screens.dart) fresh state when either changes. The selected destination is local widget state. The UI uses a bottom navigation bar below 760 logical pixels and an extended navigation rail at or above that width. Detail pages use Navigator routes. Date, time and confirmation use dialogs.

**Read behavior.** Appointment and availability lists use streams. The directory and administrator totals use one-time reads. Refresh the directory to check a new opening. Reopen the admin home screen to reload statistics. The doctor schedule includes non-pending records, so check each status before treating it as a future visit.

## How a slot changes hands

For a doctor working 09:00–11:00, [SlotService](https://github.com/0l0lA/Doctor-Appointment-Booking/blob/4239865c289d83a1cd98716bf75fa9d536a3ddbd/lib/services/slot_service.dart) considers four complete 30-minute intervals. It removes elapsed times and existing locks. [AppointmentService](https://github.com/0l0lA/Doctor-Appointment-Booking/blob/4239865c289d83a1cd98716bf75fa9d536a3ddbd/lib/services/appointment_service.dart) checks the requested lock again inside a transaction, since another patient can book after the directory loads.

```mermaid
sequenceDiagram
  actor P as Patient
  participant UI as Flutter
  participant S as AppointmentService
  participant DB as Firestore
  actor D as Doctor
  P->>UI: Select 09:00 and confirm
  UI->>S: bookAppointment
  S->>DB: Read the 09:00 slot in a transaction
  alt Slot already exists
    S-->>UI: Ask for a different time
  else Slot is free
    S->>DB: Write the pending appointment and slot together
    DB-->>D: Requests shows the new booking
    D->>S: Accept via Requests
    S->>DB: Set status to confirmed
    DB-->>P: My visits shows confirmed
    P->>S: Reschedule to 09:30
    S->>DB: Check both slots and move the lock atomically
    DB-->>P: Same appointment returns to pending
    P->>S: Cancel the appointment
    S->>DB: Set cancelled and release the matching 09:30 lock
  end
```

| Operation | Appointment record | Slot record |
| --- | --- | --- |
| Book | Creates a pending request | Creates a lock for the doctor, day and time |
| Accept | Changes pending to confirmed | Keeps the lock |
| Reject or cancel | Retains the decision in the history | Deletes the lock if it belongs to this appointment |
| Move to a different free time | Updates the same appointment and returns it to pending | Releases the matching old lock and writes the new one in the same transaction |
| Complete a confirmed visit at or after its start | Sets completed and writes a visit with notes | Retains the historical lock |

A new time that is already taken leaves the original booking unchanged. Selecting the identical slot in the service returns the existing record. The mobile flow only offers free times.

## Stored records

- `users/{uid}` carries the name, contact information, role and status. The role-specific collections are `patients`, `doctors` and `admins`. Firebase Authentication manages credentials.
- `availability/{periodId}` defines a weekday and start and end times for one doctor. [AvailabilityService](https://github.com/0l0lA/Doctor-Appointment-Booking/blob/4239865c289d83a1cd98716bf75fa9d536a3ddbd/lib/services/availability_service.dart) rejects overlapping active periods for the same weekday.
- `appointments/{id}` connects the patient, doctor, date, time, reason and status. A `slots/{doctorId}_{yyyy-MM-dd}_{HH:mm}` record points to an appointment. A completed visit uses its appointment ID in `visits`.
- [AccountService](https://github.com/0l0lA/Doctor-Appointment-Booking/blob/4239865c289d83a1cd98716bf75fa9d536a3ddbd/lib/services/account_service.dart) uses a secondary Firebase app when creating a doctor so the administrator keeps their session. Removing a doctor disables the user and removes the professional record while preserving historical appointment references.

## Verification boundaries

The [widget tests](https://github.com/0l0lA/Doctor-Appointment-Booking/blob/4239865c289d83a1cd98716bf75fa9d536a3ddbd/test/stage2_ui_test.dart) inject fake Firestore data into Clinic. They exercise UI interactions without contacting a live clinic. Client-side role selection controls which screens appear. The independent [rules suite](../firestore-tests/rules.test.mjs) exercises the [Firestore rules](../firestore.rules) in the emulator. See the [README](README.md) for both commands.
