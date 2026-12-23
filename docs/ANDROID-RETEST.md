# Android improvements and retest guide

The December 23, 2026 run passed all 23 Flutter tests and Flutter analysis. The nine [new tests](../test/improvements_test.dart) use fixtures and a simulated Android method channel. They do not prove native delivery or exercise live Firebase. No Android device appeared in the ADB list during the audit.

| Area | Before | Current behavior |
| --- | --- | --- |
| Voice | Manual typing only | Tap the microphone beside the title. Android recognition returns an editable draft in the selected language. |
| Categories | New entries defaulted to Food | Local Arabic and English rules suggest a category. Unknown or competing matches use Other. Manual choices and categories on existing records take priority. |
| Automatic Tracking | No import option | Settings offers an account-specific opt-in on this device. Paste one selected transaction, review it, then explicitly confirm. |
| Alerts | In-app list only | Android alerts for local additions, monthly thresholds and the next weekly summary supplement the existing list. |
| Category labels | Shared translation helper already covered all eight built-ins | The new forms reuse the same labels. Regression tests check old and new records, custom labels and unchanged totals. |
| Status bar | Icons could disappear on light surfaces | Themes specify dark icons in light mode and light icons in dark mode. |
| Navigation bar | Light background could persist in dark mode | Theme-aware background and icons, subject to Android edge-to-edge and navigation mode. |

## Manual Android retest

Use a dedicated test account on a physical device and, where available, a second device. Preserve installed data. If Android reports a signing conflict, stop and use a matching signing key. The current release variant uses the project's existing debug signing configuration.

1. Sign in, verify the dashboard and open Add Expense. Deny microphone access and check typing still works. Grant access and try “Coffee, 100 pounds” in English and “قهوة بمية جنيه” in Arabic. Expect Food and EGP 100.00. Cancel using Android Back and check nothing was saved. Recognition depends on an installed provider and language packs. English requests offline recognition. Arabic offers Egypt or Saudi Arabia and discloses possible network processing before recording. The app does not store audio.
2. Enter Netflix, then Uber. Expect Entertainment then Transport. Pick a custom category and change the title. The manual choice should stay selected. Edit a saved record and check its existing category.
3. In Settings → Automatic Tracking, enable local imports. Try the built-in examples or paste only a selected line such as `Uber | 75.50 | 2026-01-01`. The supported format is merchant, EGP amount and ISO date separated by vertical bars. Use a merchant name without numbers. This is a structured import, with no SMS, bank, clipboard polling or notification access. Never paste full messages, account numbers, secrets or codes. Cancel the preview first. Then confirm a test expense and repeat it. Matching merchant, amount and calendar day are treated as duplicates. The import also uses an account-scoped document ID and a Firestore transaction, which requires connectivity. Two genuine identical purchases on one day require manual entry. Disable imports and check the form disappears.
4. Allow alerts after saving or through Settings. On Android 13 and later, check the notification permission prompt. Deny it and verify in-app alerts still work. Enable notifications in Android settings if previously blocked. With a test budget of EGP 100, record EGP 60, then EGP 40, then EGP 1. Check the panel, in-app read state, clear action and Notifications switch. Each budget level is limited to once per month per account on this device. Success alerts share one tray slot.
5. For weekly checks, keep a known test total and allow notifications. Check the next Monday boundary in foreground, background and after normal closure in separate trials. The inexact alarm carries the last synchronized total for the week. It can be delayed by battery policies. Reopen the app each week to schedule the next summary and after reboot or force-stop. New records on another device need an active sync session for immediate local alerts. There is no remote push service.
6. Switch languages and inspect existing and new entries in recent expenses, history, filters, reports and the editor. Coffee and قهوة should retain their original spelling. Food should display as طعام. Check notes, custom names and totals. Confirm the same data on the other device. Verify editing, deletion of a disposable test record, search, charts, sign-out, account isolation and profile photos.
7. Switch light and dark modes on the dashboard, settings and forms. Check the clock, battery and network indicators, gesture area, three-button navigation, keyboard and RTL layout. Android may enforce transparent bars or contrast scrims. Older Android versions have limited control over navigation icon brightness.

No screenshot automation, Firebase rules changes or production data migration are required.
