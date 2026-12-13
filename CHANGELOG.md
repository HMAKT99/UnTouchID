# Changelog

## [Unreleased]

### Fixed
- The `.pkg` (and so the Homebrew cask) now installs the menu bar app to
  `/Applications/TouchBridge.app`. Before, it shipped only in the `.dmg`. The
  package marks the app non-relocatable so Installer never updates a stray copy
  elsewhere, and `uninstall.sh` removes it (only if its bundle ID matches).
- The menu bar app reports the release version instead of a hard-coded
  `1.0.0`: `build-release.sh` stamps `VERSION` into `CFBundleShortVersionString`
  and `CFBundleVersion`.

### Changed
- The cask quits the menu bar app before uninstalling it.
- `build-release.sh` fails if the menu bar app doesn't build, instead of
  silently shipping without it.

## [2.0.2] — 2026-12-13

### Added
- App icon for the macOS menu bar app and the iOS companion, plus a
  1024×1024 `assets/icon.png` for listings (#50, #51). The icon is rendered by
  `scripts/generate-icon.swift`.

### Fixed
- Daemon socket connections are read and parsed on a dedicated dispatch queue
  instead of Swift's cooperative thread pool, so a slow client can no longer
  stall other replies. This fixes an intermittent CI failure on low-core
  runners (#52).
- Test-only data race in `MockBLEServer` under Thread Sanitizer (#47).

### Changed
- Internal refactors of `SocketServer` frame reading and the companion's
  `ChallengeHandler`; no protocol change (#48, #49).
- Install docs cover `brew tap` and `brew trust`; v2 on-device acceptance
  checklist added (#38).

## [2.0.1] — 2026-10-30

### Fixed
- macOS 27: `touchbridged` and `touchbridge-test` embed an `Info.plist` with the
  Bluetooth usage description, so macOS grants Bluetooth and pairing works (#41,
  originally #37).
- Release binaries are re-signed ad hoc so the embedded `Info.plist` doesn't
  trigger "Code Signature Invalid".

### Changed
- Lock-screen unlock is documented as unsupported on macOS 27 (#36, #42).
  `patch-pam.sh` warns before enabling the screensaver hook there, and the
  setup wizard no longer advertises it.

## [2.0.0] — 2026-10-26

### Security
- PAM verifies fresh canonical phone signatures against root-enrolled keys;
  untrusted daemon success strings and simulator/web results cannot authorize it.
- Privileged module/trust move to root-controlled Library/Security/TouchBridge;
  verify ancestors, symlinks, write permissions and ACLs. Enrollment explicitly
  confirms fingerprints; migration removes hooks before replacing modules.
- QR-pinned Mac identity authenticates ECDH; pairing and reconnect require
  encrypted, session-bound key possession. Tokens are consumed atomically.
- Phone signs complete user/service/identity/expiry context, not only a nonce.
- Verified companion lifecycle drives auto-lock with actual lock-state readback,
  ordered publications and fresh encrypted heartbeat leases; stale relay sessions expire.
- Menu activation/uninstall use only verified root-controlled v2 helper paths.
- Unpair cancels reconnect and pending/late signing; failed cleanup persists a
  disabled state and supports retry. Watch/plugin cannot approve unsigned data.

### Changed
- Breaking protocol v2 migration: rebuild both ends, re-pair, and explicitly
  enroll verified root trust. No downgrade to v1 or boolean PAM approval.
- Android/Watch/browser/web/simulator paths are diagnostic or unsupported for
  privileged v2; native physical-device acceptance remains a separate gate.
- Isolate simulator test logs and distinguish diagnostic fixtures from native PAM.
- Serialize permanent identity and paired-record Keychain operations at their
  shared native boundary, without retries; fix socket listener descriptor ownership
  across cancellation/restart. Regression tests reproduce both failures.
- Disable Authorization Plugin creation at its C entry until a privileged v2
  verifier exists.
- Homebrew cask now installs the v2 package. Release packages no longer contain
  stray AppleDouble (`._*`) files.

## [1.1.2] — 2026-07-17

### Changed
- **PAM hook now uses `/etc/pam.d/sudo_local` on macOS Sonoma+** (#23): Apple's
  sanctioned, unprotected include for local sudo PAM changes. This avoids editing
  the SIP-protected `/etc/pam.d/sudo` entirely — so activation can't fail with
  "Operation not permitted", removal is always possible (no Recovery Mode needed),
  and the hook survives macOS updates that reset `/etc/pam.d/sudo`. Older macOS
  without the `sudo_local` include falls back to editing `/etc/pam.d/sudo`
  directly, as before.
- Install/activate/uninstall PAM logic is unified in `scripts/pam-common.sh`;
  uninstall removes the hook before the module in all cases, including the new
  `sudo_local` path and the Homebrew cask.

### Docs
- setup.md and SECURITY.md document the `sudo_local` mechanism and a recovery
  path that works even when `/etc/pam.d/sudo` is protected.

## [1.1.1] — 2026-07-16

### Fixed
- **sudo lockout on uninstall/upgrade** (#23): the Homebrew cask deleted the
  PAM module while leaving the `/etc/pam.d/sudo` reference, which made `sudo`
  unable to initialize PAM. Uninstall now restores the pam.d backup (or strips
  our line) before removing the module. Fixed the `depends_on macos:`
  deprecation warning.
- **BLE re-identify recovery on real devices** (#28, #29): restored
  CoreBluetooth connections are reconnected cleanly instead of reused with
  stale state; ECDH now starts only after service/characteristic readiness
  (replaces a fragile fixed delay); the daemon recovers a session when a
  session key arrives before the connect event. Pairing requests are sent from
  the same readiness gate. Thanks to @Souitou-iop for the fixes and the first
  real-iPhone verification.
- `ProximityMonitor` takes an injectable lock action so tests no longer sleep
  the developer's display.

### Security
- SECURITY.md documents the missing-module PAM availability failure mode and a
  recovery that works without sudo.

## [1.1.0] — 2026-07-04

### Pairing Security
- Pairing token from the QR payload is now **enforced end-to-end**: the daemon
  rejects any pairing request whose single-use token doesn't match the active
  5-minute pairing window (previously the token was generated but never validated)
- iOS app sends wire-format pair requests and reports "Paired" only after the
  Mac accepts; rejections show recovery instructions
- Paired devices are stored under their own device ID, fixing re-identify and
  challenge verification after reconnect

### QR Code Pairing
- `touchbridge-test pair` now renders the pairing payload as a QR code image
  and opens it automatically (deleted when pairing ends)
- iOS app: camera QR scanner as the primary pairing path; manual JSON entry
  remains as fallback

### Background Auth Notifications (iOS)
- Challenges arriving while the app is backgrounded now post a local
  notification; Face ID runs when the app is opened

### Daemon Hardening
- Shared session state is lock-protected (fixes data races under concurrent
  BLE callbacks)
- Pending-auth entries are cleaned up after each auth resolves; expired
  challenges and replay nonces are pruned every 60 seconds
- PAM socket timeout now exceeds the daemon auth window by 2s, so approvals
  landing at the deadline are no longer lost

### Distribution & Docs
- New `scripts/patch-pam.sh` — standalone PAM activation for Homebrew/pkg
  installs (docs previously pointed to a file that didn't exist)
- Release artifacts are versioned from the git tag
- Test suite: 127 Swift tests (111 daemon + 16 protocol) + 38-check e2e
  validation suite

## [1.0.0] — 2026-03-29

### Menu Bar App & Installer
- macOS menu bar app with connection status, auth history, and settings
- 4-step guided setup wizard (welcome → install → pair → done)
- One-click `.pkg` installer — download, double-click, done
- `.dmg` disk image with app + installer bundled
- Release builder script (`installer/build-release.sh`)

### Android Companion
- Full Android companion app (Kotlin + Jetpack Compose)
- BLE GATT client with service discovery and notifications
- Android Keystore key generation (StrongBox/TEE backed)
- ECDH + HKDF-SHA256 + AES-256-GCM (compatible with Apple CryptoKit)
- Material 3 UI with onboarding, pairing, home screen

### Apple Watch Companion
- watchOS app for approving auth from your wrist
- WatchConnectivity relay through iPhone
- Approve/Deny UI with haptic feedback
- StatusView with auth count and connection status

### Wear OS Companion
- Wear OS app for Android Watch users
- Wearable Data Layer API for phone relay
- Compose for Wear OS UI with approve/deny chips

### Web Companion (`touchbridged serve --web`)
- Local HTTP server for browser-based auth (no app install needed)
- One-time tokens (32 bytes, 60s expiry)
- Dark-theme mobile UI with Approve/Deny buttons
- Works with ANY phone — iPhone, Android, or any browser

### Simulator Mode (`touchbridged serve --simulator`)
- Test the full sudo flow without any phone
- Auto-approve mode for testing and CI
- Interactive mode (`--interactive`) for terminal approve/deny
- Full crypto pipeline (nonce → sign → verify) with software keys

### Proximity Auto-Lock (`--auto-lock`)
- Lock Mac when companion device disconnects from BLE
- Configurable RSSI threshold and disconnect delay
- Inverse of "unlock" — lock when phone walks away

### PAM User Messages
- Terminal now shows feedback during authentication:
  - `TouchBridge: check your phone or watch...`
  - `TouchBridge: ✓ authenticated`
  - `TouchBridge: ✗ denied — falling through to password`
  - `TouchBridge: timed out — no response from phone`
  - `TouchBridge: daemon not running — falling through to password`

### Auth History & Analytics
- `touchbridge-test logs --summary` — dashboard with success rate, latency, breakdown
- `touchbridge-test logs --failures` — show only failed auth attempts
- `touchbridge-test logs --export csv` — export auth history for security review
- `AuthNotifier` — macOS notifications for auth success, failure, timeout, suspicious activity

### OpenClaw Integration
- TouchBridge skill for OpenClaw agents (SKILL.md + references)
- Published on ClawHub (clawhub.ai/hmakt99/touchbridge)
- SHA-256 checksum pinning, simulator guardrails

### Testing
- 75 unit tests (daemon)
- 16 protocol tests
- 38 E2E validation tests (complete user journey)
- **129 total tests**

### Documentation
- README rewritten for virality — problem/solution pitch, comparison tables
- Passkeys vs TouchBridge FAQ section
- MacBook Neo base version positioning
- Comprehensive installation guide (all 6 auth methods)
- GitHub Pages site
- Remotion promo video (30s, 6 scenes)
- CONTRIBUTING.md, issue templates, GitHub Actions CI

---

## [0.1.0-alpha] — 2026-03-23

### Phase 0 — Core Cryptographic Pipeline
- Challenge-response with 32-byte nonces, 10s expiry, replay protection
- ECDSA P-256 signature verification
- ECDH ephemeral session keys with AES-256-GCM encryption
- BLE GATT server (Mac) and client (iOS)
- Secure Enclave key generation and signing (iOS)
- Audit logging (NDJSON, never logs nonces)
- CLI test harness (`touchbridge-test`)
- Companion app with pairing and auth request UI

### Phase 1 — PAM Module
- `pam_touchbridge.so` universal binary (arm64 + x86_64)
- Unix domain socket server for PAM↔daemon IPC
- `sudo` and screensaver unlock via iPhone biometric
- Install/uninstall scripts with PAM file backup and restore
- LaunchAgent for daemon auto-start
- Fallback to password on timeout (configurable, default 15s)

### Phase 2 — Policy Engine
- Per-action configurable policy (biometric required vs proximity session)
- Default policies: sudo=biometric, screensaver=proximity(30m), app_store=biometric
- Proximity session tokens with configurable TTL
- RSSI proximity gate configuration
- `touchbridge-test config` CLI for policy management

### Phase 3 — Authorization Plugin
- Authorization plugin for system-level auth (App Store, System Settings)
- Same daemon socket protocol as PAM module

### Phase 4 — Browser Extensions
- Safari App Extension (Manifest V3)
- Chrome Extension (Manifest V3)
- Native messaging host (`touchbridge-nmh`)
- Password autofill and WebAuthn interception

### Phase 5 — Polish
- README with quick start guide
- SECURITY.md with threat model
- Architecture, setup, limitations, and policy documentation
