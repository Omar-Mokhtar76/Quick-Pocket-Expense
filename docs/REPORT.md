# Quick Pocket Expense implementation report

## Scope

The starter counter was replaced with a Flutter expense tracker. The interface uses purple gradients, a wallet illustration, Poppins, a five-item navigation bar, a gallery-editable profile picture with a default silhouette, category icons and charts. English and Arabic support includes RTL navigation. Language and theme preferences persist locally. There are no bank connections, income records, AI suggestions or voice features.

| Files | Changes |
| --- | --- |
| lib/main.dart, lib/firebase_options.dart | Firebase initialization, verified-user routing, locale and theme selection, Web registration |
| lib/core/ui.dart, assets/ | Reusable panels, actions, typography, shared preferences, Poppins and the OFL license |
| lib/data/model.dart, lib/data/store.dart | Piastre arithmetic, date intervals, expense grouping, user-scoped snapshots, profile creation and merge writes |
| lib/features/auth.dart | Onboarding, registration, verification and resend, login, remember setting and password reset |
| lib/features/home.dart | Dashboard, navigation, monthly limit, warning thresholds, profile, settings, notifications, custom categories and sign out |
| lib/features/expenses.dart, lib/features/reports.dart | Expense validation, history, search, filtering, deletion, date ranges, donut and trend charts |
| android/app/build.gradle.kts, android/app/src/main/AndroidManifest.xml, android/gradle.properties | API 24 minimum, JVM target 17 retained, network permission, app label and build resource limits |
| web/index.html | Browser startup |
| pubspec.yaml, pubspec.lock | Added flutter_localizations, intl and shared_preferences. Retained the three Firebase dependencies |
| test/widget_test.dart, test/screens_test.dart | Arithmetic and widget checks |
| test/capture.dart, test/sample.dart | Android screen capture entry point and isolated fixture |
| README.md, docs/ | Usage, test evidence and implementation notes |

## Firebase

The existing project is quick-pocket-expense. The Firebase CLI reported no registered Web app. A Web app was registered in that same project, and the CLI's client settings were added to the existing platform switch. Android retains the original Google Services file and com.quickpocket.quick_pocket_expense ID. No deployed rules were modified. No test expenses were added to production.

The UI requires email verification before opening Home. Firestore paths use the signed-in UID. Server authorization depends on the deployed rules, which were not verified. No local rules file was present.

## Verification

- Flutter 3.47.7, Dart 3.13.5. [Dependency resolution](pub.log) and [formatting](format.log) completed.
- [Static analysis](verified-analysis.log) found no issues.
- [All six tests](verified-tests.log) passed. Unit tests cover currency parsing including Arabic numerals, invalid precision, zero limit, budget boundaries, date rollover, category totals and record conversion. Widget tests cover registration field validation, dashboard and budget figures, history search, report navigation, theme, RTL, decimal input, read and clear actions, deletion confirmation and streamed list changes. Tests used an isolated data source.
- [Web build](web.log) succeeded. Edge rendered the release bundle locally. Tree shaking reported a Cupertino font reference. The app uses Material icons.
- [Android debug build](apk.log) succeeded using the permanent Windows user variable `GRADLE_USER_HOME=D:\GradleCache`. The original Gradle cache on C was left in place. Open a new shell or restart an already running IDE to inherit the setting. Temporary files were redirected only for the build sessions. Gradle printed a Java native access warning. No JVM target change was made.
- The Firebase-enabled APK is [build/QuickPocketExpense-debug.apk](../build/QuickPocketExpense-debug.apk). The isolated test target is excluded from this deliverable.
- Both copies of the final APK retained SHA-256 `F62B4E94A0E431C103FBBA5D7B5D7DA60AAC9F67227BEF9E309C63FA46DA7A5E` before and after the isolated build. The final APK was not installed or launch-tested during capture.
- [Isolated capture APK](../build/QuickPocketExpense-capture.apk) was built in a separate project copy under build/capture-project with the .capture package suffix and without the Google Services plugin. Its SHA-256 is `43939EEF194D8B22BCAD5C9A54AE3223C9DA16DB5DE7D73C8FC20C04718E438F`. The hardened build omits Firebase dependencies, INTERNET and ACCESS_NETWORK_STATE. It has not been installed or run. See [offline verification](offline-capture.md).
- ADB initially showed no devices. After checking for duplicates, the existing Pixel_8 AVD was started with approval. An earlier capture build installed and its launch was requested on emulator-5554. The emulator disconnected before any Android screenshot was exported. A further restart was declined. [Capture helper](../tool/capture-pixel.ps1) checks the serial, AVD name, boot state and isolated APK hash before installation.

## Remaining checks before release

1. Use dedicated accounts and controlled mailboxes to check verification delivery and resend, sign-in, forgotten password, remembered sessions and logout. The tests did not send real emails.
2. Check that the deployed Firestore rules allow only the verified owner to read and write both profile and expense paths. Verify isolation between two accounts, real-time sync on a second device, category persistence, profile edits and offline recovery.
3. Confirm language, theme and notification flags after a full restart. Check custom ranges, month rollover and warning transitions with real test records.
4. Confirm the Web deployment domain and email templates in Firebase Authentication. No Web publishing or production signing was performed.

See the [screenshot index](screenshots/README.md).
