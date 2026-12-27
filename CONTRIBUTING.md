# Contributing to Khata

Thanks for helping make **Khata** faster, calmer, and more trustworthy for Indian households.

## Guiding Principles
1. **100% Private & On-Device First** — Never send raw SMS messages, balances, OTPs, or personal ledgers to any server. Any optional AI feature must stay strictly opt-in.
2. **Exact Integer Math** — Always store and compute money as integer **paise** (`1 rupee = 100 paise`). Never use floating-point arithmetic for currency.
3. **IST Timezone Discipline** — All day buckets, monthly rollups, and recaps operate in `Asia/Kolkata` (IST).
4. **120Hz Smoothness** — Keep scrolling list rows lightweight (no `BackdropFilter` inside list items), wrap heavy painters in `RepaintBoundary`, and test narrow `360px` layouts.
5. **Clean Empty Starts** — Do not ship default sample expenses in production code. Keep sample fixtures strictly inside `test/`.

## Local Setup

```bash
git clone https://github.com/arpanhyd/khata-mobile.git
cd khata-mobile
flutter pub get
```

## Checks Before Opening a PR

```bash
flutter analyze --no-fatal-infos
flutter test
flutter build apk --release --target-platform android-arm64
```

## Commit Style
Use concise [Conventional Commits](https://www.conventionalcommits.org/):
- `feat(ui): ...`
- `fix(parser): ...`
- `perf(list): ...`
- `docs: ...`
- `test: ...`
