# Khata — Mobile App (Flutter Android)

An offline-first, mobile-native **Khata** expense tracker built with **Flutter 3.50** (Dart 3.14) — zero API server or cloud keys required.

## Install the APK

The built release APK is ready at:
- `build/app/outputs/flutter-apk/app-release.apk` (**50.6 MB**)

To install on an Android phone:
1. Transfer `app-release.apk` to your phone (USB, Drive, WhatsApp Saved Messages, etc.).
2. Tap the APK file.
3. If prompted, allow **Install unknown apps** for your file manager/browser.
4. Open **Khata**!

## What's Inside

- **Home**: Frosted glass top bar (`Me` / `Family` / active trip switcher), glass hero card with rolling digit odometer in Indian format (`₹1,25,000`), animated budget progress ring, category filter chips, solid grouped-by-day expense list, pull-to-refresh, swipe right to edit / swipe left to delete with Undo rollback.
- **Add Expense (Signature Interaction)**: Floating `+` button opens a frosted glass bottom sheet with a large tactile number pad (ripple + native haptics), rolling digit entry, category icon chips, payer selector, optional **Equal / Exact / Percentage** trip split editor, and a curved **flying amount pill** animation into the hero total.
- **Offline Smart Entry (Chat Button)**: Plain-English & Hinglish parser right on device:
  - `"spent 250 on auto"`
  - `"mom paid 1.2k for groceries, family"`
  - `"paid 3600 for Goa hotel, split with Rahul and Sneha"`
  - `"how much on food this month?"`
  - `"change that to 300"`
  - `"undo"`
  - `"chai pe 40 kharcha"`
  - Missing amount? Asks one clarifying question and remembers the pending draft.
- **Family Space**: Shared monthly family total, member spending breakdown (You / Mom / Dad + add members), and tappable category budget limits with animated progress bars.
- **Trips & Splits**: Create trips, add friends by name without an account, add/edit UPI IDs, copy invite codes, exact integer-paise minimal settlement solver, one-tap **Settle Up**, and **`upi://pay`** deep-link launch into GPay/PhonePe/Paytm.
- **Settings**: Light/Dark/System theme switch, personal monthly budget editor, export expenses as CSV to clipboard, restore sample data, clear all expenses.

## Tech Highlights

- Money stored and calculated strictly as **integer paise** (no floating-point drift).
- Timezone locked to **`Asia/Kolkata` (IST)**.
- Frosted glass (`BackdropFilter`) restricted to top bar, bottom nav dock, hero summary card, and bottom sheets; expense lists stay solid for smooth 60fps scrolling on mid-range Android phones.
- Automatically respects Android reduced-motion settings.
- Persists locally on device via `shared_preferences`.

## Local Dev Commands

```bash
flutter test
flutter analyze --no-fatal-infos
flutter build apk --release
```
