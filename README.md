# మన టైలర్ (Mana Tailor)

An offline Android app for a small tailoring shop: orders by voice or touch in
Telugu (default), Hindi, Tamil and English.

## State

Milestones 1 to 5 are built: voice orders (one sentence can hold everything),
home by delivery date, customers, one-tap status, date changes by voice,
morning reminder, Call/WhatsApp/SMS, payments, design catalogue, garment
drawing, editable measurements, backup and restore.

Tests cover the rules, the database, the conversation and every screen at
several sizes, letter sizes and languages. They run on a computer with a
pretend microphone and phone. What only a real phone can prove is listed in
[docs/phone-checklist.md](docs/phone-checklist.md).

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
- Android's automatic cloud backup is off. The app's own backup is one zip file
  (`lib/services/backup.dart`): every row, every photo and a SHA-256 of each.
  It is checked completely before a restore, and a restore is one database
  transaction. The file is not encrypted.
- The daily reminder's texts are planned ahead and shown by
  `android/.../Reminder.kt`, so it works with the app closed and after a restart.
- The garment drawing is a visual reference, not a cutting pattern.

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
For a release, put your key file outside the repository and write
`android/key.properties` with `storeFile` (full path), `storePassword`,
`keyAlias` and `keyPassword`. Both are ignored by Git and must stay that way.
Android only updates the app with an APK signed by the same key.

Fonts: Anek and Tiro families, SIL Open Font License (`assets/licenses`).
