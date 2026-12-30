# Algoradex Member Mobile App (Android & iOS)

Native Flutter mobile application for Algoradex members, built against the existing Algoradex Supabase project (`auth`, Postgres + RLS, RPCs, Storage `kyc-docs`, Edge Function `verify-deposit`, Realtime `notifications`) and public Binance market data endpoints.

> **Read-only backend guarantee:** This mobile app reuses the existing member portal backend contracts without modifying any database schema, policies, functions, buckets, or the web portal source code. Admin routes and public marketing pages are intentionally excluded.

---

## Project Structure

```text
lib/
  app/                # App root, Material 3 Light/Dark/System theme, go_router guards
  core/               # AppConfig, countries, Web3 constants, decimal/date/image/route utils, shared widgets
  data/
    interfaces/       # AuthGateway, MemberRepository, WalletGateway, MarketGateway
    models/           # Typed Dart models matching Supabase tables & RPCs
    repositories/     # Supabase, Reown AppKit (WalletConnect), Binance implementations
  features/
    auth/             # Splash, Login, Register, Forgot Password, Reset Password, Blocked & Access Lock
    shell/            # 5-tab bottom navigation shell (Home, Wallet, Invest, Activity, More)
    dashboard/        # Home dashboard, Navy balance card, 14-day UTC chart, Offer modal
    wallet/           # Wallet overview, BEP20 USDT Deposit, Withdrawal, Fund Transfer, Buy ADEX Token
    invest/           # Active Investment Plans, My Investments, Live Trading Bot (educational examples)
    activity/         # Paginated, searchable, filterable Transaction ledger + detail sheet
    more/             # Profile, Change Password, KYC, Refer, Teams, Daily Check-In, Notifications, Support, White Paper PDF
docs/
  member-parity.md    # Route-by-route web-to-mobile contract & discrepancy map
test/
  fixtures/           # Isolated in-memory test doubles
  unit/               # Fee rounding, UTC boundaries, KYC compression, Web3 encoding, route sanitization
  widget/             # Auth guards, blocked users, account switching, financial flows, responsive layouts
```

---

## Prerequisites (Windows PowerShell)

- **Flutter SDK** (`3.50.x` or compatible stable channel) & **Dart** (`3.14.x`)
- **Android Studio / Android SDK** (with JDK 17+ and Android SDK Platform / Build Tools) for Android builds and emulators
- **macOS with Xcode & CocoaPods** (required to build or archive the iOS target)

Verify your toolchain in PowerShell:

```powershell
flutter doctor -v
```

---

## Safe Configuration (`config.local.json`)

Never commit real project configuration or `.env` files. Only `config.example.json` is tracked in git; `config.local.json` is gitignored.

1. Copy the placeholder file in PowerShell:

```powershell
Copy-Item config.example.json config.local.json
```

2. Edit `config.local.json` and fill in your member portal values:

```json
{
  "SUPABASE_URL": "https://your-project-ref.supabase.co",
  "SUPABASE_PUBLISHABLE_KEY": "your-supabase-publishable-key",
  "REOWN_PROJECT_ID": "your-reown-project-id",
  "MEMBER_PORTAL_ORIGIN": "https://www.algoradex.com",
  "APP_DEEP_LINK_SCHEME": "algoradex",
  "APP_DEEP_LINK_HOST": "app.algoradex.com"
}
```

> Never put service-role keys, database passwords, admin tokens, private keys, or wallet seed phrases into `config.local.json` or mobile source code.

---

## Running & Testing (Windows PowerShell)

```powershell
# 1. Install Dart/Flutter dependencies
flutter pub get

# 2. Format, static analysis, and automated tests
dart format lib test
flutter analyze
flutter test

# 3. Run on a connected Android device or emulator
flutter run --dart-define-from-file=config.local.json
```

---

## Building for Android & iOS

### Android Debug APK

```powershell
flutter build apk --debug --dart-define-from-file=config.local.json
```

Output: `build/app/outputs/flutter-apk/app-debug.apk`

### Android Release APK / App Bundle (AAB)

Configure genuine release signing (`android/key.properties` and `signingConfigs.create("release")` in `android/app/build.gradle.kts`) before building a production release. Never ship a debug-signed APK as a production release.

```powershell
flutter build apk --release --dart-define-from-file=config.local.json
flutter build appbundle --release --dart-define-from-file=config.local.json
```

### iOS (macOS + Xcode only)

```bash
flutter build ios --no-codesign --dart-define-from-file=config.local.json
```

---

## Key Features & Parity Reference

See [docs/member-parity.md](docs/member-parity.md) for the complete route-to-backend mapping, RPC parameters, RLS expectations, and documented discrepancies.

- **Identity & Security:** Session persistence in OS-protected storage (`flutter_secure_storage`), cold-start & resume `is_blocked` checks, strict exclusion of `/admin` routes, and full state/wallet/realtime cleanup on sign-out or account switch.
- **BEP20 USDT Deposit (BSC Chain ID 56):** Contract verification gate against active payment & USDT addresses, Reown/WalletConnect integration, pre-approval review modal, per-user pending `tx_hash` persistence across restarts, on-chain receipt polling, `verify-deposit` Edge Function reconciliation, and retry-verification-only recovery.
- **Financial Precision:** `Decimal` arithmetic for USDT balances, 5-decimal `level_income`, 4-decimal `ADEX` quantities, 2-decimal 10% withdrawal fee preview, and `BigInt` 18-decimal ERC-20 base units.
