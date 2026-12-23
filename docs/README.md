# Doctor Appointment Booking

**MediBook** is a Flutter course project for a clinic. Patients choose a doctor and request an available time. Doctors set weekly hours and review those requests. Administrators manage accounts and see bookings across the clinic.

[دليل الاستخدام بالعربية](USER_GUIDE.md) · [Architecture and booking flow](ARCHITECTURE.md) · [Two-minute video](MediBook-demo.mp4) · [Presentation with speaker notes](MediBook.pptx)

> These materials follow the interfaces in [PR #60](https://github.com/0l0lA/Doctor-Appointment-Booking/pull/60), revision [4239865](https://github.com/0l0lA/Doctor-Appointment-Booking/tree/4239865c289d83a1cd98716bf75fa9d536a3ddbd). The team's default entry point stays intact. Use the separate target below for this walkthrough.

## A visit from request to cancellation

| Patient | Doctor | Administrator |
| --- | --- | --- |
| <img src="images/directory.png" alt="Doctors with their next available times" width="235"> | <img src="images/requests.png" alt="Doctor reviewing a pending request" width="235"> | <img src="images/admin.png" alt="Clinic dashboard with one pending booking" width="235"> |
| Choose **Doctors**, select a profile and book a time. Check **My visits** for the decision. | Set **Hours**, then open **Requests** to accept or reject. Accepted visits appear in **Schedule**. | Check the totals on **Home** and open **Bookings** for the details. |

The recording predates the separate entry point. We verified that all 42 captured screen states match the isolated UI with the preview fonts. The demo uses fictional accounts. It records Flutter widgets with a local Firestore test double and simulated taps. It switches roles directly and skips live sign-in. The video has English synthetic narration, optional English captions and Arabic explanations on screen. Download the MP4 or PPTX using **Download raw file** if GitHub shows a binary file preview.

## Run the project

Use Flutter with Dart `^3.11.5` as specified in [pubspec.yaml](../pubspec.yaml). The documented test run used Flutter 3.50.4 and Dart 3.14.4. Install the Android toolchain for Android or Xcode on macOS for iOS. The app's [Firebase options](https://github.com/0l0lA/Doctor-Appointment-Booking/blob/4239865c289d83a1cd98716bf75fa9d536a3ddbd/lib/firebase_options.dart) select Android and iOS. Web and desktop have no configured Firebase options.

```sh
git clone https://github.com/0l0lA/Doctor-Appointment-Booking.git
cd Doctor-Appointment-Booking
git switch --detach 4239865c289d83a1cd98716bf75fa9d536a3ddbd
flutter doctor
flutter pub get
flutter test
```

This checkout contains the optional UI in `lib/thaer_ui/`. For ongoing development, switch back to your working branch. The Flutter tests use fake services and do not require a signed-in phone.

### Run on a device

1. Use an authorized development Firebase project. The checked-in files point to the team's project. For an independent setup, enable Email/Password sign-in, create a Firestore database and apply [firestore.rules](../firestore.rules) in your own test project. Keep credentials and real patient records out of the repository.
2. For a separate project, run `flutterfire configure --platforms=android,ios` in your working copy and select the test project. Check that the generated Dart options and platform configuration refer to the same project. Android uses `com.university.doctor_appointment_booking`, and iOS uses `com.university.doctorAppointmentBooking`.
3. Connect a device or start an emulator, run `flutter devices`, then select your device with `flutter run -t lib/thaer_ui/main.dart`. This uses system font fallbacks. To match the recorded fonts, run `dart tool/thaer_fonts.dart` followed by `flutter run -t build/thaer_ui/preview.dart`. The optional font loader only writes to the ignored build directory. Running `flutter run` without a target starts the original team interface.
4. Use an existing clinic administrator test account. Self-registration creates patients only. If the database is empty, the project owner needs to provision a test administrator with an Auth identity and a matching active `users/{uid}` record as defined in [UserModel](https://github.com/0l0lA/Doctor-Appointment-Booking/blob/4239865c289d83a1cd98716bf75fa9d536a3ddbd/lib/models/user_model.dart).
5. From the administrator account, add a doctor. Sign in as the doctor and save working hours for a future day. Register a patient and book a time on that day. Keep these accounts fictional.

## Verify changes

Run `flutter test` for the model, service and widget tests. For the role and booking flows alone, run `flutter test test/stage2_ui_test.dart` on the UI revision above. The suite covers navigation at 360 and 1100 logical pixels. The local run on that revision passed 75 tests, including eight in the UI test file.

The Firestore rules suite runs separately. It requires Node.js with npm, the Firebase CLI and a compatible Java runtime. From the repository root, run the following commands against the demo emulator project.

```sh
npm ci --prefix firestore-tests
firebase emulators:exec --only firestore --project demo-medibook "npm --prefix firestore-tests test"
```

The Flutter test count excludes these rules tests. Before a device demonstration, check real sign-in, password recovery email, two simultaneous booking attempts and the layout on the intended phone.

## Project structure

| Location | Responsibility |
| --- | --- |
| [lib/thaer_ui/main.dart](https://github.com/0l0lA/Doctor-Appointment-Booking/blob/4239865c289d83a1cd98716bf75fa9d536a3ddbd/lib/thaer_ui/main.dart) | Firebase startup, session and profile checks, registration and password recovery |
| [lib/thaer_ui/screens.dart](https://github.com/0l0lA/Doctor-Appointment-Booking/blob/4239865c289d83a1cd98716bf75fa9d536a3ddbd/lib/thaer_ui/screens.dart) | Role-specific navigation, schedules, appointments and account screens |
| [lib/thaer_ui/design.dart](https://github.com/0l0lA/Doctor-Appointment-Booking/blob/4239865c289d83a1cd98716bf75fa9d536a3ddbd/lib/thaer_ui/design.dart) and [lib/editor.dart](https://github.com/0l0lA/Doctor-Appointment-Booking/blob/4239865c289d83a1cd98716bf75fa9d536a3ddbd/lib/editor.dart) | Shared theme, cards, fields and validation |
| [lib/services](https://github.com/0l0lA/Doctor-Appointment-Booking/tree/4239865c289d83a1cd98716bf75fa9d536a3ddbd/lib/services) and [lib/models](https://github.com/0l0lA/Doctor-Appointment-Booking/tree/4239865c289d83a1cd98716bf75fa9d536a3ddbd/lib/models) | Scheduling, account operations, Firestore transactions and data models |
| [test](../test) and [firestore-tests](../firestore-tests) | Flutter tests and separate rules tests |

The [team plan](https://github.com/0l0lA/Doctor-Appointment-Booking/issues/17) assigns the user interface and presentation to Thaer Jarrar, application logic to Basel Saleh, and Firebase integration to Ahmad Salem.
