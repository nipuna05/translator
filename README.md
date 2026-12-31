# Translator

Translates words and short phrases between 23 languages, with a focus on
Sinhala, English and Tamil. One Flutter codebase for web, mobile web,
Android, iOS and Windows.

## Use it

- **Web app:** https://nipuna05.github.io/translator/
- **Android:** [download APK](https://github.com/nipuna05/translator/releases/latest/download/translator-android.apk)
- **Windows:** [download ZIP](https://github.com/nipuna05/translator/releases/latest/download/translator-windows.zip), unzip, run `translator.exe`
- **iPhone / iPad:** open the web app in Safari, Share, Add to Home Screen

## What it does

- Choose the input and output language, type, press **Generate**.
- A **Listen** button and the pronunciation in English letters for the main
  word. The voice comes from the device: a language can be heard only if its voice
  is installed there.
- Shows the translation, synonyms, word type (noun, verb …) and an example
  where one is known.
- On-screen keyboard (the keyboard icon in the box, or the link under it) for Sinhala, Tamil and
  other scripts, on the main screen and in the Add word form.
- Checks a saved word: the right letters for the language, at most 60 per
  word, and a warning if it repeats yours or differs from the built-in one.
- Add your own words from the input side or the output side, and correct any
  result.
- Type Sinhala in English letters (Singlish): `watura` gives *water*. You can
  also save your own Singlish spelling with a word.
- The same works for every language with its own letters: an optional box
  takes English letters, so `arigatou` finds ありがとう.
- When there is no exact word, shows the closest ones.
- **Speak** a word with the microphone button, where the device or browser can
  recognise the language. **Share** a result to another app.
- **Report wrong** on a result or a phrasebook line opens a filled-in GitHub issue, or copies the
  report.
- **History and favourites**: the last 50 translations, and a star to keep any of them.
- A **Phrasebook** with Everyday, Travel, Hospital, Food and Shopping lists, offline.
- Keeps a directory inside the app. The internet is used only for words it
  does not have, and the answer is saved for next time.
- Export and import your words to move them between devices.

## Where an answer comes from

1. Your own words
2. Built-in dictionary (`assets/dictionary.json`, 481 words in all 23 languages)
3. Answers saved from earlier online lookups (the latest 500)
4. Online: [MyMemory](https://mymemory.translated.net) for the translation and
   [dictionaryapi.dev](https://dictionaryapi.dev) for English word details

Words looked up online are sent to those two services, so do not type private
text. The free MyMemory service has a daily limit and its Sinhala answers can
be wrong, which is why online results are marked "please check".

The web version needs the internet to open. Installed apps work offline.

## Run

```sh
flutter pub get
flutter run -d chrome          # web
flutter run -d <android-id>    # Android
flutter run -d windows         # Windows
flutter test
```

## Build

GitHub Actions tests and builds on every push to `main`, deploys the web app
to GitHub Pages and publishes a release with the Android and Windows files.
The unsigned iOS build is kept in the run's **Artifacts**.

Android releases are signed with a key held in the repository secrets
`ANDROID_KEYSTORE_BASE64` and `ANDROID_KEYSTORE_PASSWORD`. Keep a copy of it:
an APK signed with a different key will not update an installed app.

| Platform | Command | Note |
| --- | --- | --- |
| Web | `flutter build web --release` | Host `build/web` on any static host |
| Android | `flutter build apk --release` | Uses `android/key.properties` if present, else the debug key |
| Windows | `flutter build windows --release` | Needs Developer Mode and the "Desktop development with C++" workload |
| iOS | `flutter build ios --release` | Needs a Mac, and an Apple Developer account to install |

## Adding built-in words

Add a row to `assets/dictionary.json`; `|` separates synonyms, main word first:

```json
{"p":"noun","en":"water","si":"වතුර|ජලය","ta":"தண்ணீர்|நீர்"}
```
