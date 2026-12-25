# మన టైలర్ (Mana Tailor)

An offline Android app for a small tailoring shop: orders by voice or touch in
Telugu (default), Hindi, Tamil and English.

## State

Milestone 1: database, design, and the voice order flow with delivery-date
rules. Customers, status, reminders, Call/WhatsApp, payment history, design
catalogue, 2D garment view and backup are later milestones.

## Rules the code keeps

- Measurements are whole eighths of an inch and money is whole rupees; the
  database refuses anything else.
- Spoken words are matched exactly against an editable dictionary
  (`lib/data/db/seed.dart` holds the UNVERIFIED starter list). There is no
  guessing and no language model.
- Delivery dates come from `lib/core/voice/date_parser.dart` only.
- Every record has a UUID, `shop_id`, `created_at` and `updated_at`. Screens use
  the interfaces in `lib/data/repositories/repositories.dart`.
- The app has no internet permission. Listening is done by the phone's own
  speech app, which may itself use the internet.
- Android's automatic cloud backup is off; the app's own backup is milestone 5.

## Folders

`lib/core` rules and parsers, `lib/data` database, `lib/flow` the order
conversation, `lib/services` voice and photos, `lib/ui` screens, `lib/l10n`
texts. `android/.../VoiceBridge.kt` talks to Android speech.

## Commands

```bash
flutter test
flutter build apk --release --target-platform android-arm,android-arm64
```

Without `android/key.properties` the APK is signed with a temporary debug key.
Signing keys are ignored by Git and must stay that way.

Fonts: Anek and Tiro families, SIL Open Font License (`assets/licenses`).
