<div align="center">

<img src="docs/assets/khata-logo.png" alt="Khata logo" width="118" height="118" />

# Khata

**A private, 100% on-device rupee ledger for you, your parents, and your trips.**<br />
<sub>Built with Flutter · Exact integer-paise math · Offline SMS/UPI capture · 120Hz editorial UI</sub>

<br />

[![Build](https://github.com/arpanhyd/khata-mobile/actions/workflows/ci.yml/badge.svg)](https://github.com/arpanhyd/khata-mobile/actions/workflows/ci.yml)
[![Release](https://github.com/arpanhyd/khata-mobile/actions/workflows/release.yml/badge.svg)](https://github.com/arpanhyd/khata-mobile/actions/workflows/release.yml)
[![Latest Release](https://img.shields.io/github/v/release/arpanhyd/khata-mobile?label=release&color=22c55e)](https://github.com/arpanhyd/khata-mobile/releases/latest)
[![Tests](https://img.shields.io/badge/tests-47%20passing-22c55e)](test/widget_test.dart)
[![Platform](https://img.shields.io/badge/platform-Android%20arm64-0d9488)](https://github.com/arpanhyd/khata-mobile/releases/latest)
[![Privacy](https://img.shields.io/badge/privacy-100%25%20on--device-1a1916)](SECURITY.md)
[![License](https://img.shields.io/badge/license-All%20Rights%20Reserved-b45309)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter&logoColor=white)](https://flutter.dev)

<br />

[Download Latest APK](https://github.com/arpanhyd/khata-mobile/releases/latest) &nbsp;·&nbsp;
[Features](#-features) &nbsp;·&nbsp;
[Design System](#-design-system--typography) &nbsp;·&nbsp;
[Architecture](#-architecture) &nbsp;·&nbsp;
[Local Setup](#-local-development) &nbsp;·&nbsp;
[Changelog](CHANGELOG.md)

</div>

---

## At a Glance

| | |
|---|---|
| **Zero Cloud Required** | Every expense, budget, font, and SMS parser runs strictly on-device with no backend server. |
| **Exact Indian Money Math** | Stored & calculated as **integer paise** (`₹1,25,000` Indian grouping) in **`Asia/Kolkata` (IST)**. |
| **Parent-Friendly by Design** | One-tap **Simple Mode** enlarges text and hides AI, CSV, and developer controls. |
| **Trip Splitting + UPI** | Equal, exact, and percentage splits with minimal settlements and `upi://pay` deep links. |
| **120Hz Editorial Polish** | Custom vector `₹` seal, offline 3-role typography, spend-pace sparkline, and liquid-glass navigation. |
| **Compact Signed Releases** | Automated GitHub Actions builds produce a **~19.6 MB** signed `arm64` APK with `SHA256SUMS.txt`. |

---

## Download & Install (Android)

1. Grab the latest signed APK from [**GitHub Releases (`Latest`)**](https://github.com/arpanhyd/khata-mobile/releases/latest) (`Khata-v1.4.1.apk`, ~19.6 MB).
2. Tap the downloaded APK and allow **Install unknown apps** if prompted.
3. Open **Khata** — starts with a clean empty ledger (zero sample data).

### Automatic Updates via Obtainium
1. Install [Obtainium](https://obtainium.imranr.dev/) on Android.
2. Add this repository URL:
   ```text
   https://github.com/arpanhyd/khata-mobile
   ```
3. Future **`Latest`** releases install right over your existing app without losing any expenses.

> Khata also includes a built-in update checker in **Settings → Check for updates**.

---

## ✨ Features

### Hero Bento Home & Spend-Pace Sparkline
- Big **“₹X left / safe to spend”** rolling odometer with tappable budget editing and animated progress ring.
- Subtle **`100% On-Device`** trust badge and lightweight custom `CustomPainter` **Spend-Pace Sparkline** (actual cumulative spend vs. ideal linear budget pace — zero heavy chart libraries).
- Two compact bento cards underneath: **Daily Safe Spend** (`₹X/day` for remaining IST days) and **Quick Insights** (top category & under/over pace delta).
- Solid grouped-by-day expense list with swipe right to edit, swipe left to delete with Undo rollback, and pull-to-refresh.

### Offline Smart Entry (Plain English & Hinglish)
Add, edit, delete, split, or query expenses right from the chat button — 100% offline (with an optional user-key Gemini tool-calling upgrade in Settings):

| You type | Khata does |
|---|---|
| `spent 250 on auto` | Logs ₹250 under **Auto** (Personal) |
| `mom paid 1.2k for groceries, family` | Logs ₹1,200 paid by **Mom** under **Groceries** (Family) |
| `paid 3600 for Goa hotel, split with Rahul and Sneha` | Logs ₹3,600 split equally 3 ways in **Goa Trip** |
| `how much on food this month?` | Replies with exact IST monthly Food total |
| `change that to 300` | Updates amount **and** recomputes trip splits proportionally |
| `chai pe 40 kharcha` | Logs ₹40 under **Food** (Personal) |
| `undo` | Reverts the last action |

### Offline SMS & UPI Notification Auto-Tracking
- Native Kotlin `KhataSmsReceiver` & `KhataNotificationListener` capture bank/card debit SMS and GPay/PhonePe/Paytm alerts locally.
- Deterministic regex parses exact integer paise, filters out OTPs/credits/failed payments, maps Indian merchants to categories in `< 1 ms`, and deduplicates SMS + notification pairs via UTR/reference matching.
- Zero raw banking messages ever leave your phone.

### Family Budgets & Trip Splitting
- **Family Space**: Shared monthly total, per-member contribution breakdown, and editable category budget limits (`k`, `L`, and `lac` shortcuts supported).
- **Trips & Splits**: Unlimited trips with dropdown selector, add friends without an account, equal/exact/percentage splits, minimum-cash-flow settlement solver, and one-tap **`upi://pay`** deep links (`%20`-encoded notes for clean GPay/PhonePe display).

### Important Notifications & Parent Simple Mode
- **Smart Local Alerts**: App update checks, one-time 80%/100% budget warnings, background auto-log confirmations, and a calm **9 PM IST daily recap**.
- **Simple Mode (Parents)**: Persisted toggle in Settings that scales text comfortably (`≥ 1.15×`), simplifies hints, and hides advanced tiles (Gemini AI Brain, CSV export, Obtainium URL).

---

## 🎨 Design System & Typography

All fonts are bundled locally as static TTF files in [`assets/fonts/`](assets/fonts/) — **zero runtime requests to Google Fonts**.

| Role | Font Family | Usage |
|---|---|---|
| **Display** | `Instrument Serif` (Regular & Italic) | Editorial wordmark, startup reveal, screen titles |
| **UI & Numerals** | `Plus Jakarta Sans` (`400–800`, `₹` + `tnum`) | Body copy, buttons, tabular rupee figures |
| **Micro-labels** | `Geist Mono` (`400–700`, `₹` + `tnum`) | Uppercase section tags, dates, trust & `AUTO`/`BOT` badges |

**6 Themes** (Light, Dark & System): **Obsidian Vault / Warm Ivory** (`#090A0D` / `#D9C3A3` & `#F7F5F0` / `#1A1916`), Emerald, Saffron, Cobalt, Rosewood, and Forest.

**Brand Emblem**: Matte obsidian squircle with a brushed-champagne chamfered rim and interlocking hollow-ribbon **`₹`** mark — rendered as adaptive Android icons (`mipmap-anydpi-v26`) and animated vector stroke draw-in on launch.

---

## 🏗 Architecture

```mermaid
flowchart LR
    SMS["Bank SMS & UPI Alerts<br/>(Kotlin Receivers)"] --> INBOX["Local Queue"]
    INBOX --> PARSER["Offline Parsers<br/>(SmartParser · SmsTxParser)"]
    PARSER --> STORE["KhataStore<br/>(Serialized Persist Queue)"]
    GEMINI["GeminiBrain<br/>(Optional User API Key)"] -.-> STORE
    STORE --> MATH["Exact Integer Paise<br/>(IST · UPI URI)"]
    STORE --> PREFS[("SharedPreferences<br/>(On-Device)")]
    STORE --> UI["Hero Bento UI<br/>(120Hz Liquid Glass)"]
```

See [**docs/ARCHITECTURE.md**](docs/ARCHITECTURE.md) for full details on rendering discipline, split rounding, and native Android integration.

### Repository Structure

```text
khata-mobile/
├── .github/
│   ├── ISSUE_TEMPLATE/     # Bug report & feature request forms
│   ├── workflows/          # ci.yml (analyze + test) & release.yml (signed arm64 APK)
│   ├── pull_request_template.md
│   └── release.yml         # Categorized auto-generated release notes
├── android/                # Kotlin SMS/Notification listeners, adaptive icons, signing
├── assets/fonts/           # Bundled offline TTF fonts (Instrument Serif, Plus Jakarta Sans, Geist Mono)
├── docs/
│   ├── assets/             # Transparent PNG emblem for README
│   ├── ARCHITECTURE.md     # System diagram & engineering decisions
│   └── RELEASING.md        # Release checklist & Obtainium guide
├── lib/
│   ├── core/               # Theme tokens, KhataType, exact integer-paise math
│   ├── data/               # KhataStore & serialized persistence
│   ├── models/             # Immutable domain models
│   ├── screens/            # AppShell, Home, Family, Trips, Settings
│   ├── services/           # SmartParser, SmsTxParser, GeminiBrain, AutoCapture, AppUpdater
│   └── widgets/            # KhataLogo, KhataLaunchGate, SpendPaceSparkline, LiquidNavDock
├── test/                   # 47 unit & widget tests (incl. 360px overflow & Simple Mode)
├── CHANGELOG.md
├── CONTRIBUTING.md
├── LICENSE
└── SECURITY.md
```

---

## 🛠 Local Development

**Prerequisites:** Flutter `3.50+` (Dart `3.14+`), Android SDK / JDK 17 (for APK builds).

```bash
git clone https://github.com/arpanhyd/khata-mobile.git
cd khata-mobile
flutter pub get

# Static analysis & unit/widget tests
flutter analyze --no-fatal-infos
flutter test

# Build release APK (arm64)
flutter build apk --release --target-platform android-arm64
```

See [**CONTRIBUTING.md**](CONTRIBUTING.md) for commit conventions and PR checks, and [**docs/RELEASING.md**](docs/RELEASING.md) for publishing signed GitHub Releases.

---

## 🔒 Security & Privacy

- All data lives strictly on your Android device — no backend, no analytics, no ad SDKs.
- Every release ships with `SHA256SUMS.txt` alongside the signed APK.
- Read the full policy in [**SECURITY.md**](SECURITY.md).

---

## Contributors

- **[@arpanhyd](https://github.com/arpanhyd)** — Creator & maintainer
- **Antigravity** *(Google DeepMind)* — AI pair-programmer (architecture, Flutter/Kotlin implementation, UI/UX design, testing & CI/CD)

> *Note: Antigravity is an AI coding assistant without a GitHub account, so it is credited here rather than listed in GitHub's account-based collaborators panel.*

---

## © License & Copyright

Copyright (c) 2026 **khata.ai**. All rights reserved.

This project and its source code, design assets, and emblem are proprietary and confidential. See [**LICENSE**](LICENSE) for details.

<div align="center">
  <sub>© 2026 khata.ai · Built for Indian households · Exact integer paise · <code>Asia/Kolkata</code> (IST)</sub>
</div>
