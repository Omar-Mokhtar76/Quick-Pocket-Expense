# Quick Pocket Expense implementation report

Quick Pocket Expense tracks expenses in Egyptian pounds on Android and Web. Users can set a monthly budget, manage categories, search and edit expenses, and review spending by category or date range. The interface supports light and dark themes, English and Arabic, and right-to-left navigation.

See the [setup and usage guide](../README.md) and [screenshot index](screenshots/README.md).

## Application structure

| Component | Responsibility |
| --- | --- |
| [Startup](../lib/main.dart) and [authentication](../lib/features/auth.dart) | Initialize Firebase, handle registration and password resets, and require email verification before opening Home. |
| [Shared UI](../lib/core/ui.dart) | Provide reusable controls, typography, language and theme preferences. |
| [Expense model](../lib/data/model.dart) and [Firestore store](../lib/data/store.dart) | Calculate amounts in integer piastres, group records by date and stream account-specific data. |
| [Home](../lib/features/home.dart) | Show the dashboard, monthly budget, warnings, notifications, custom categories, profile and settings. |
| [Expenses](../lib/features/expenses.dart) | Validate entries, edit and delete records, and combine search with category filters. |
| [Reports](../lib/features/reports.dart) | Show category totals and a six-month trend for the selected reporting period. |

## Profile pictures

The [avatar editor](../lib/features/avatar.dart) uses `image_picker` to select a gallery image and `image` to process it. The camera button stays visible on the profile avatar. Users can preview a replacement or removal before saving. Cancelling leaves the saved picture unchanged.

The editor corrects image orientation, crops a square, and encodes a JPEG up to 256 × 256 pixels. It checks the 100,000-byte limit before Base64 encoding. Only the processed picture is sent to Firestore. Invalid selections and unconfirmed saves display an error.

## Firebase and account isolation

Android and Web use the existing [Firebase client configuration](../lib/firebase_options.dart). The store addresses the signed-in user's document at `users/{uid}`. Saving a picture updates only `avatarBase64`. Removing it deletes that field and restores the default silhouette. Accounts without a picture use the same default.

The dashboard and profile read the same Firestore snapshot stream. This allows the picture to follow the account across sessions and devices without Firebase Storage. Server-side access control depends on the deployed Firestore rules.

## Verification

The December 17, 2026 run passed **14 of 14 automated tests**. Flutter analysis found no issues. The Android debug and Web builds succeeded. The tests used isolated fixtures and in-memory account documents.

### [Profile picture tests](../test/avatar_test.dart) — 3 passed

1. Enforce square JPEG dimensions and the byte limit, and reject invalid image data.
2. Preview and save a photo, reopen the account, switch accounts, replace the photo and remove it.
3. Handle cancellation, invalid selection and a failed save while keeping the editor usable.

### [Expense and account tests](../test/final_test.dart) — 5 passed

4. Stop the trend at the selected end date across a year boundary.
5. Create and edit one expense, then update the streamed total and budget warning.
6. Combine category and search filters and reset the category with All.
7. Close an open editor and clear account-specific alerts when the account changes.
8. Render the dashboard and reports in Arabic dark mode on a narrow screen.

### [Screen tests](../test/screens_test.dart) — 4 passed

9. Exercise onboarding, login and registration validation.
10. Navigate the dashboard, history, reports and preferences with right-to-left support.
11. Reject a zero amount and preserve piastre precision when saving.
12. Read and clear notifications, confirm deletion and receive updated records.

### [Calculation tests](../test/widget_test.dart) — 2 passed

13. Check piastre arithmetic and budget limits.
14. Check month rollover and expense grouping.

## Manual checks before release

- Exercise the native Android gallery and Web file picker. Verify photo persistence after restarting, signing out and signing back in, and synchronization on a second device.
- Use dedicated accounts to verify email delivery, password reset, session preferences and server-enforced isolation of profiles and expenses.
- Check offline recovery, budget warnings and saved preferences on real devices. Confirm the Web deployment domain and authentication email templates before release.
