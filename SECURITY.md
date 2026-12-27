# Security & Privacy Policy

## Core Privacy Commitments

- **Local-Only Ledger**: All expenses, family budgets, trip splits, and settings are stored strictly on-device via `shared_preferences`. Khata has no backend server and collects zero analytics or telemetry.
- **Offline Fonts & Parsing**: Typography (`Instrument Serif`, `Plus Jakarta Sans`, `Geist Mono`), natural-language parsing (`SmartParser`), and bank/UPI SMS & notification parsing (`SmsTxParser`) run entirely on-device.
- **Optional External Calls**:
  - **GitHub Releases Update Check** (`AppUpdater`): Fetches public release metadata from `api.github.com/repos/arpanhyd/khata-mobile/releases/latest` only to detect newer APK versions.
  - **Optional Gemini AI Brain** (`GeminiBrain`): Disabled by default. Only activates if you explicitly enter your own API key in Settings. Raw SMS bodies, OTPs, and account balances are never sent.
- **Signed Release APKs**: Every official GitHub Release includes a signed `arm64` APK and matching `SHA256SUMS.txt` checksum so updates verify integrity cleanly.

## Reporting a Vulnerability

If you discover a security or privacy issue, please **do not** open a public issue with sensitive details. Instead, open a private security advisory via GitHub's **Security → Advisories** tab on this repository.

We aim to acknowledge reports promptly and ship a fix in the next tagged release.
