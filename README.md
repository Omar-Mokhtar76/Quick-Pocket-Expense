# Quick Pocket Expense

Track personal expenses in Egyptian pounds (EGP) on Android and Web. Quick Pocket Expense uses Flutter and Dart, Firebase Authentication, Cloud Firestore and shared_preferences. The interface supports English and Arabic with right-to-left navigation, light and dark themes and bundled Poppins fonts.

## Getting started

Use a fresh clone to keep generated outputs separate from any archived builds. Install Flutter with Dart 3.13.5 or a compatible newer Dart 3 release. For Android, configure the Android SDK, a compatible JDK and a device running Android API 24 or later. For Web, use Chrome or Edge.

```powershell
git clone https://github.com/Omar-Mokhtar76/Quick-Pocket-Expense.git
Set-Location Quick-Pocket-Expense
flutter doctor
flutter pub get
flutter devices
flutter run -d chrome
```

For Android, run `flutter run -d <device-id>` with the ID from `flutter devices`. Flutter manages local Android SDK paths and generated wrapper files. Use `flutter build apk --debug` or `flutter build web` in the clone for local builds.

The included client configuration connects to the existing Firebase project. Signing in and saving changes can affect real data. Use a dedicated development account for manual checks. The automated tests use fixtures and in-memory data.

## Project structure

| Path | Purpose |
| --- | --- |
| `lib/main.dart` | Startup, authentication state and navigation |
| `lib/core/` | Shared theme, widgets and preferences |
| `lib/data/` | Expense models, calculations and account-scoped Firestore access |
| `lib/features/` | Authentication, dashboard, expenses, reports, profile and avatar editor |
| `android/`, `web/` | Platform configuration and entry points |
| `assets/` | Poppins fonts and license |
| `test/` | Unit and widget tests |
| `docs/` | Implementation report and historical screenshots |

## Using the app

1. Choose a language, create an account, then follow the verification link in your email. Select **I verified my email** to refresh the session. Use the resend button if necessary.
2. Open **Budget** and enter your recurring monthly limit. Zero disables budget warnings. Warnings start at 80% and 100%. Overspending appears as a negative remaining amount.
3. Choose **Add Expense**. Enter a title, positive EGP amount, category, date and optional note. Up to two decimal places are accepted. Add custom categories from Profile.
4. Open **Expenses** to search titles, notes or categories and combine the search with a category filter. Tap a row or its pencil to edit. The trash icon asks for confirmation.
5. **Reports** covers Monday to today, month to date, year to date or an inclusive custom range. The donut reflects the selected range. The six-month trend ends on the final selected day. Amounts above bars are abbreviated. Long-press or hover to see an exact amount.
6. The bell shows the current weekly total, budget status and locally recorded add events. Tap a notification to mark it read. The notification preference is stored in the account. Read and cleared state is stored per account on this device.
7. **Profile → Settings** controls the language, theme, notifications and password reset. Theme and language are device preferences. Poppins has a bundled [license](assets/OFL.txt). Arabic uses platform fallback glyphs.
8. Select the camera on the profile avatar to preview, replace or remove a gallery photo. Saving updates only `users/{uid}.avatarBase64`. The app crops a square JPEG up to 256 × 256 pixels and 100,000 bytes before Base64 encoding. The default silhouette returns when the photo is removed.
9. Unchecking **Remember me** signs the account out at the next cold start. Sign out explicitly on shared devices.

## Firebase and storage

Both clients use `quick-pocket-expense`. The Android application ID is `com.quickpocket.quick_pocket_expense`. The production entry point is `lib/main.dart`. Test fixtures are confined to tests.

- `users/{uid}` stores profile, budget, custom categories, notification preference and timestamps.
- `users/{uid}/expenses/{id}` stores title, amount in EGP, category, local calendar date as a Firestore timestamp, notes and timestamps. Editing updates the same document and preserves createdAt. Amounts are rounded to integer piastres for calculation.
- Firebase Authentication handles passwords. The UI requires a verified account. Firestore rules must independently restrict profile and expense access to the verified owner. Verify the deployed rules before release.
- Reports aggregate the user's streamed history locally. Very large histories increase read volume and memory use.

## Development

Run the following from the original project directory:

```powershell
flutter pub get
dart format --output=none lib test
flutter analyze --no-pub lib test
flutter test --no-pub --concurrency=1
```

The Windows helper `tool/build-final.ps1` is specific to the original workstation and requires archived APKs, cached dependencies and a configured Gradle directory. Use the standard Flutter commands above in fresh clones.

See [implementation and verification](docs/REPORT.md) and [manual screenshot checklist](docs/screenshots/README.md).
