# RallyTrack app

Runs on Android 7 or newer and iOS 15 or newer. To run it during development, see the
[main README](../README.md).

## Before the first release

1. `config/prod.json` holds the API address, `https://rallytrack-api.brokoders.com/api/v1`.
   It is built into the app, so a different address needs a new build. Release builds
   refuse to start with an address that is not `https`.
2. The app identifier is `com.brokoders.rallytrack`. To change it, edit `applicationId` and
   `namespace` in `android/app/build.gradle.kts` (and the package of `MainActivity.kt`), and
   the bundle identifier in Xcode. It cannot be changed after publishing.

## Android

Create a signing key once, and keep it with its passwords somewhere safe. Updates to a
published app are impossible without it.

```sh
keytool -genkey -v -keystore ~/rallytrack-release.jks -keyalg RSA -keysize 2048 \
  -validity 10000 -alias rallytrack
```

Create `android/key.properties` (ignored by Git):

```properties
storeFile=/Users/you/rallytrack-release.jks
storePassword=…
keyAlias=rallytrack
keyPassword=…
```

```sh
flutter build appbundle --release --dart-define-from-file=config/prod.json   # Play Store
flutter build apk --release --dart-define-from-file=config/prod.json         # direct install
```

Without `key.properties` the result is unsigned and cannot be installed.

## iOS

Needs a Mac with Xcode and an Apple Developer account.

1. Open `ios/Runner.xcworkspace`, select the *Runner* target, then *Signing & Capabilities*,
   and choose your team.
2. Build, then upload the `.ipa` from `build/ios/ipa` with Apple's Transporter app:

```sh
BYPASS_PERMISSION_LOCATION_ALWAYS=1 flutter build ipa --release --dart-define-from-file=config/prod.json
```

The first setting leaves out code for permanent location access, which this app does not use
and Apple would ask about. Run `flutter clean` first if you built without it before.

The iOS Simulator has no camera, so test photographs on an iPhone. To reach a development
API from it, use the Mac's name in the config file, for example `http://my-mac.local:4000/api/v1`.

## Privacy forms in the stores

The app collects names, optional mobile numbers, vehicle photographs, vehicle numbers, and
the precise location and time of each vehicle photograph. They are stored only on your server.
There is no tracking, advertising or analytics.

For location, declare *precise location*, collected while the app is in use, linked to the
user, for app functionality. There is no background location.

To show an address, the phone's own map service (Google on most Android phones, Apple on
iPhones) is given the coordinates of the photograph. It is free and needs no account. *View on
Map* opens the coordinates in Google Maps. Mention both in your privacy policy.

ML Kit never sends photographs or text anywhere, but it reports usage statistics to Google. The
Android manifest switches this off. On iPhones it cannot be switched off, so declare Google's
[ML Kit data](https://developers.google.com/ml-kit/ios-data-disclosure) in the App Store form.

## Location

The permission is asked for when the first photograph is taken. If it is refused, the
photograph can still be used, and the administrator sees a note. A location can be read again for five
minutes after the capture; after that the photograph has to be retaken.

## Number plate reading

Google ML Kit reads the photograph on the phone (`google_mlkit_text_recognition`, Latin letters
only). `lib/core/plate_finder.dart` then picks the registration number out of all visible text:
ordinary, commercial, two-row and Bharat series plates. Look-alike characters such as O and 0
are corrected by their position. It leaves the field empty for temporary, military and
diplomatic numbers and for very old ones without series letters. A number the person typed is
never overwritten.

- **Android:** `android/app/proguard-rules.pro` is needed. Without it, reading fails in release
  builds only, so always try a release build after updating the package.
- **iOS:** the linker flags in `ios/Flutter/*.xcconfig` and `ios/Runner/MLKit/LatinOCRResources.bundle`
  are needed. The bundle comes from the `d-date/google-mlkit-swiftpm` release that the package
  names (9.0.3); replace it when that version changes.

## Text

All wording is in `lib/l10n/app_en.arb` and `lib/l10n/app_hi.arb`. A test fails if the two
files do not have the same entries.
