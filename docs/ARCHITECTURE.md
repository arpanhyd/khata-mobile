# Architecture Overview

Khata is an offline-first, single-device Android application built with **Flutter** and lightweight native **Kotlin** receivers.

```mermaid
flowchart TD
    subgraph Android["Android Native Layer (Kotlin)"]
        SMS["KhataSmsReceiver (SMS_RECEIVED)"]
        NOTIF["KhataNotificationListener (GPay / PhonePe / Paytm)"]
        DAILY["KhataDailyReceiver (9 PM IST Recap)"]
        INBOX["AutoExpenseInbox (Local Queue)"]
        KNOTIF["KhataNotifier (Local Alerts)"]
        SMS --> INBOX
        NOTIF --> INBOX
    end

    subgraph Flutter["Flutter App (Dart)"]
        STORE["KhataStore (ChangeNotifier + Serialized Persist Queue)"]
        MONEY["money.dart (Exact Integer Paise + IST + UPI URI)"]
        PARSER["SmartParser & SmsTxParser (100% Offline)"]
        GEMINI["GeminiBrain (Optional User-Key Tool Calling)"]
        UI["Hero Bento Home · Family · Trips · Settings"]
        UPD["AppUpdater (GitHub Releases SemVer)"]
        PREFS[("SharedPreferences (Local Device Storage)")]

        INBOX --> PARSER
        PARSER --> STORE
        GEMINI -.->|"Opt-in only"| STORE
        STORE --> MONEY
        STORE --> PREFS
        STORE --> UI
        STORE --> KNOTIF
        DAILY --> KNOTIF
        UPD --> UI
    end
```

## Key Engineering Decisions

| Decision | Why |
|---|---|
| **Integer Paise (`int`)** | Avoids floating-point rounding drift across splits, budgets, and settlements. Largest-remainder allocation guarantees shares always sum to the exact total. |
| **Serialized `_persist()` Queue** | Chains JSON writes via `_persistChain` so rapid mutations (e.g. delete → undo) never overwrite newer state out of order. |
| **`Asia/Kolkata` (IST) Lock** | Ensures day buckets, monthly budgets, spend-pace sparklines, and daily recaps match Indian calendar boundaries regardless of device locale quirks. |
| **120Hz Rendering Discipline** | Avoids `BackdropFilter` inside scrollable lists, keeps `AmbientBackground` paused in a `RepaintBoundary`, isolates `OdometerText` and `SpendPaceSparkline`, and mounts `LiquidTap` overlays only during active presses. |
| **Bundled Static TTF Fonts** | `Instrument Serif`, `Plus Jakarta Sans` (with `₹` & `tnum`), and `Geist Mono` ship in `assets/fonts/` so typography renders identically offline with zero network calls. |
| **Signed `arm64` Releases** | Targeting `android-arm64` with Gradle & Flutter caching keeps APKs ~19.6 MB and CI builds under ~5 minutes. |

## Directory Layout

- `android/` — Native Kotlin SMS/notification listeners, local notifier, adaptive launcher icons, and release signing configuration.
- `assets/fonts/` — Offline static TTF fonts (3-role editorial type system).
- `docs/` — Architecture guide, release process, and branding assets.
- `lib/core/` — Theme tokens (`KhataColors`, `KhataType`), exact integer-paise money & UPI helpers (`money.dart`).
- `lib/data/` — `KhataStore` state management & serialized local persistence.
- `lib/models/` — Immutable models (`Expense`, `Trip`, `TripMember`, `ExpenseCategory`, `SplitMode`).
- `lib/screens/` — `AppShell`, `HomeScreen`, `FamilyScreen`, `TripsScreen`, `SettingsScreen`.
- `lib/services/` — `SmartParser`, `SmsTxParser`, `GeminiBrain`, `AutoCaptureService`, `NotificationService`, `AppUpdater`.
- `lib/widgets/` — `KhataLogo`, `KhataLaunchGate`, `SpendPaceSparkline`, `BudgetRing`, `OdometerText`, `LiquidNavDock`, `AddExpenseSheet`, `ExpenseRow`.
- `test/` — Unit and widget tests covering math, parsers, AI fallbacks, themes, narrow `360px` layouts, and Simple Mode.
