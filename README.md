# మన టైలర్ (Mana Tailor)

An offline Android app for a small tailoring shop: orders by voice or touch in
Telugu (default), Hindi, Tamil and English.

## State

Milestones 1 to 5 are built: voice orders (one sentence can hold everything),
home by delivery date, customers, one-tap status, date changes by voice,
morning reminder, Call/WhatsApp/SMS, payments, design catalogue, garment
drawing, editable measurements, backup and restore.

Version 2.1 adds styles in the order's name ("Round neck blouse"), the last
price of a style as a suggestion, new garments learned by voice, lessons in the
tailor's own words, a new home page, and voice files for listening without
internet.
Since 2.1.3 it listens without Google's tones and waits until a
long order is finished. Since 2.1.4 WhatsApp opens by itself when a garment is
marked ready, with a UPI QR code for the exact balance. The UPI ID is typed in
Settings and stays on the phone (and in its backup files). The person presses
Send: WhatsApp has no way for an app to do that from a personal number.

Tests cover the rules, the database, the conversation and every screen at
several sizes, letter sizes and languages. They run on a computer with a
pretend microphone and phone. What only a real phone can prove is listed in
[docs/phone-checklist.md](docs/phone-checklist.md).

Since 2.2.0 orders may be said in everyday words: `lib/core/voice/small_talk.dart`
takes out talk ("ఏమో", "వచ్చేసి", "కుట్టాలి"), takes endings off known words and
applies corrections ("28 కాదు 30"). The page behind "అడగండి లేదా చెప్పండి" answers
questions about the orders and writes down payments, ready, delivered and deleted
orders after a "yes" (`lib/core/voice/shop_request.dart`,
`lib/flow/assistant_controller.dart`). It is a fixed grammar on the phone, not an
online AI. Orders, customers and photos can be deleted.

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
  speech app, which may itself use the internet, or by a voice file inside the
  app, which never does.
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

## Voice files

Settings → Voice check adds one file per language and switches between the
phone's voice and the file. The engine is
[sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx); any NeMo CTC model for it
fits, for example AI4Bharat's IndicConformer (MIT). Make a file with:

```bash
python3 tool/make_voice_pack.py te model.int8.onnx tokens.txt "AI4Bharat IndicConformer, MIT" mana-tailor-voice-te.zip
```

`lib/services/offline_voice.dart` records and decides when an answer has ended,
`recognizer.dart` runs the model on its own thread, and `voice_packs.dart`
checks every file (SHA-256) before it replaces anything. The model writes down
what it hears; the exact-match rules above still decide what it means.
`tool/make_test_model.py` makes the toy model used by the tests.

Models tried, with 40 recordings each of real people reading general sentences
([FLEURS](https://huggingface.co/datasets/google/fleurs)). Tailoring talk by a
real tailor has not been measured.

| Language | Model | Words wrong | Letters wrong |
| --- | --- | --- | --- |
| Telugu | [IndicConformer int8](https://huggingface.co/csndhanasekar/sherpa-onnx-indicconformer-te-int8), MIT | 19% | 4% |
| Hindi | [IndicConformer int8](https://huggingface.co/daxpatel235/sherpa-onnx-indicconformer-hi-ctc-int8), MIT | 14% | 6% |
| Tamil | [IndicConformer int8](https://huggingface.co/csndhanasekar/sherpa-onnx-indicconformer-ta-int8), MIT | 23% | 6% |
| English | [NVIDIA NeMo FastConformer int8](https://huggingface.co/parismitaglobalsolutions/indicconformer-sherpa-onnx), CC BY 4.0 | 12% | 7% |

Vosk's small Telugu model got 74% of the words wrong, so it is not used.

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
