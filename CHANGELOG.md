# Changelog

All notable changes to **Khata Mobile** are documented here.
The project follows [Semantic Versioning](https://semver.org/).

## [1.4.1] — 2026-12-27

### Added
- **Added copyright**: Added proprietary `LICENSE` (All Rights Reserved — khata.ai), copyright headers across all Dart & Kotlin source files, copyright footer in Settings, and updated repository notices.

## [1.4.0] — 2026-12-27

### Added
- **Obsidian & Brushed-Champagne Interlocking `₹` Seal**: Replaced the default Flutter Android launcher icons (`mipmap-mdpi` → `xxxhdpi`) with adaptive launcher icons (`mipmap-anydpi-v26`) and matched the native pre-Flutter splash screen to `#090A0D`.
- **Luxury Editorial Startup (`KhataLaunchGate`)**: Vector stroke trace-in of the interlocking `₹` emblem, slow metallic sheen sweep, `Instrument Serif` wordmark reveal, `Geist Mono` caption (`PRIVATE LEDGER · 100% ON-DEVICE`), symmetrical `1px` champagne horizon loader, and smooth vault dissolve into Home.
- **Offline 3-Role Typography**: Bundled static TTF assets in `assets/fonts/` (`Instrument Serif`, `Plus Jakarta Sans` with `₹` & tabular numerals, and `Geist Mono`) with zero runtime network font calls.
- **Obsidian Vault & Warm Ivory Theme Preset**: High-contrast editorial dark (`#090A0D` / `#D9C3A3`) and light (`#F7F5F0` / `#1A1916`) palette alongside the 5 existing palettes.
- **Hero Bento Home Redesign**: Big **“₹X left / safe to spend”** hero card, `100% On-Device` trust badge, lightweight `CustomPainter` **Spend-Pace Sparkline**, and two compact bento cards underneath (**Daily Safe Spend** & **Quick Insights**).
- **Parent Simple Mode**: Persisted toggle in Settings that scales text comfortably (`>= 1.15×`), simplifies hints, and hides advanced/developer tiles (Gemini AI Brain, CSV export, Obtainium URL).

### Fixed
- Prevented horizontal `RenderFlex` overflows on narrow `360px` phones and under `1.15×` Simple Mode text scaling in `LiquidSpaceSwitcher`, Hero spent/budget pill, and `NotificationsCard`.

## [1.3.3] — 2026-12-25

### Added
- **120Hz Liquid-Glass Dock & Space Switcher**: Sliding, stretching translucent droplet indicator with horizontal drag scrubbing across tabs.

## [1.3.1] — 2026-12-25

### Fixed
- Preserved `AppShell` widget state cleanly across the launch splash morph transition using `KeyedSubtree`.

## [1.3.0] — 2026-12-25

### Added
- **Inline Budget Editing**: Tap budgets directly on Home, Family, Trips, and Settings (supports `k`, `L`, and `lac` shortcuts).
- **Offline SMS & UPI Notification Auto-Tracking**: On-device bank SMS & GPay/PhonePe/Paytm parser with UTR deduplication and zero raw message uploads.
- **Important Notifications**: Daily update checks, 80%/100% budget alerts, background auto-log confirmations, and calm 9 PM IST daily recap.
- **Clean Empty Start**: Removed default sample expenses and added a one-time legacy seed cleanup migration.

## [1.2.1] — 2026-12-25

### Added
- Automated signed `arm64` GitHub Release APK pipeline with Gradle & Flutter caching (~19 MB APK).
- In-app GitHub Releases update checker & Obtainium auto-update support.

## [1.2.0] — 2026-12-25

### Added
- Core Khata offline expense tracker: Personal, Family, and Trip spaces, tactile odometer Add Expense sheet, offline Smart Entry + optional Gemini tool-calling brain, exact integer-paise splits, and `upi://pay` deep-link settlements.
