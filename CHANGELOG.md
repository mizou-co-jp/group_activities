# Changelog

## 0.1.2

- README: add an overview, a quick start and a platform support table.

## 0.1.1

- Shorten the pubspec description and document the remaining public API.

## 0.1.0

First release.

- Start a SharePlay activity (`startActivity`) with title, subtitle, activity
  type, a JSON context and a fallback URL; optional `prepareForActivation`.
- Eligibility (`isEligible`, `EligibilityChanged`).
- Sessions: join, leave, end, current session snapshot.
- Participant list and its changes.
- Messages through `GroupSessionMessenger`: bytes or JSON, reliable or
  unreliable, to everyone or to selected participants.
- Session end notification (`SessionStateChanged` with `invalidated` and the
  reason).
- iOS 26.0 and macOS 26.0 (shared Darwin source, Swift Package Manager and
  CocoaPods).
- Typed exceptions.
