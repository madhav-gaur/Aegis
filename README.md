# Aegis

Aegis is a personal safety app for sending SOS messages to trusted contacts. It
can send an SOS through the Android phone's SIM, show a live alert in the app
and notification shade, and send an end-alert message when the user is safe.

## Features

- Email/password and Google sign-in with Firebase Authentication.
- Trusted contact management and optional phone contact import.
- SOS and end-alert SMS sent through the Android SIM.
- Optional location in an SOS message.
- Active alert timer, persistent notification, and end-alert action.
- Alert history, profile, and account deletion.

## Aegis apk
[Download Aegis](https://github.com/madhav-gaur/Aegis/releases/download/Aegis-Release/app-release.apk)

``
Link -> https://github.com/madhav-gaur/Aegis/releases/download/Aegis-Release/app-release.apk
``

## App Screenshots
<img height="400" alt="image" src="https://github.com/user-attachments/assets/40d6aba4-b93a-4203-9118-8fe1e6a5c978" />
<img height="400" alt="image" src="https://github.com/user-attachments/assets/ac11fdb9-2488-4b63-a58a-a5011136ebd2" />
<img height="400" alt="image" src="https://github.com/user-attachments/assets/acc45f53-dcd3-4001-b219-f09668341cf5" />
<img height="400" alt="image" src="https://github.com/user-attachments/assets/428d2837-08ca-4558-9a7f-76a3d749cdc4" />
<img height="400" alt="image" src="https://github.com/user-attachments/assets/b5582e85-5929-4236-a2c0-c45afcbc3d42" />
<img height="400" alt="image" src="https://github.com/user-attachments/assets/03c02fbb-d826-4ddb-9c3d-ef87e2ea2db4" />
<img height="400" alt="image" src="https://github.com/user-attachments/assets/7a22987a-659a-4ad2-882d-2f233794dc64" />

## Requirements

- Flutter SDK with Dart `3.13.1` or compatible with the SDK constraint in
  `pubspec.yaml`.
- Java Development Kit (JDK) 17 and Android SDK tools.
- Node.js/npm for installing and using the Firebase CLI.
- A Firebase project with Authentication and Cloud Firestore enabled.
- For real SOS testing: an Android phone with a working SIM and SMS service.

The direct SIM SMS implementation is Android-only. A simulator or emulator
cannot reproduce sending messages through a physical SIM. SMS messages are sent
to the saved contacts, so use numbers you control when trying the feature.

## Set up the project

1. Clone the repository and enter its directory:

   ```sh
   git clone <repository-url>
   cd aegis
   ```

2. Install Flutter dependencies:

   ```sh
   flutter pub get
   ```

3. Configure Firebase for your Firebase project:

   - Register an Android app with application ID `com.aegis`.
   - Enable **Email/Password** and **Google** under Firebase Authentication.
   - Create a Cloud Firestore database.
   - Add your Android SHA-1 and SHA-256 signing fingerprints in Firebase if you
     want to use Google sign-in.
   - Install and sign in to the Firebase CLI, then install FlutterFire CLI:

     ```sh
     npm install -g firebase-tools
     firebase login
     dart pub global activate flutterfire_cli
     ```

   - Generate the Flutter Firebase options for the platforms you use (Android
     is required for the SOS flow):

     ```sh
     flutterfire configure --project=<firebase-project-id> --platforms=android,ios
     ```

     This generates `lib/firebase_options.dart`. Download the Android app
     configuration from the Firebase Console and save it as
     `android/app/google-services.json`. Both files are gitignored; generate or
     download them locally and do not commit private service-account files or
     signing keys.

4. Deploy the Firestore security rules. They restrict access to each user's own
   profile, contacts, and alerts, including deletion of that user's data:

   ```sh
   firebase deploy --only firestore:rules --project <firebase-project-id>
   ```

5. Check the local toolchain and connected devices:

   ```sh
   flutter doctor -v
   flutter devices
   ```

## Run the app

Connect an Android phone, accept the permission prompts, then run:

```sh
flutter run -d <device-id>
```

To try the SOS flow, create an account, add a trusted contact using an
international phone number (for example, `+14155552671`), and grant SMS
permission when prompted. Location, contacts, and notification access are
optional permissions used by their respective features.

## Build an Android APK

```sh
flutter build apk --release
```

The APK is written to `build/app/outputs/flutter-apk/`. Before publishing,
configure a private release signing key; the current Android Gradle setup uses
debug signing for release builds.

## Firebase project notes

The repository's Firebase project ID is `aegis-a3442`. To reproduce against
that project, use it in the setup and rules deployment commands and supply
Firebase configuration files generated for that project. If you use a different
Firebase project, configure the app for your project and deploy the rules to the
same project.

The Firestore rules are in `firestore.rules` and are selected by `firebase.json`.

## Repository layout

- `lib/` — Flutter screens, routing, providers, services, and models.
- `android/` — Android app, including direct SMS support.
- `ios/`, `macos/`, `windows/`, `linux/`, `web/` — Flutter platform runners.
- `firestore.rules` — Firestore access and data validation rules.
- `assets/` — app icon and other bundled assets.
