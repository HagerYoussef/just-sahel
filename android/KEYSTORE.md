# Release signing for the Play upload

The app signs release builds with an upload key that stays off the repository.
Until `android/key.properties` exists, release builds fall back to the debug
keys so `flutter run --release` keeps working.

## 1. Create the upload keystore (once)

```bash
keytool -genkey -v \
  -keystore ~/upload-keystore.jks \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -alias upload
```

Keep the file and both passwords somewhere safe (a password manager). Losing
this key means you cannot ship an update to the same Play listing unless Play
App Signing lets you reset the upload key.

## 2. Point the build at it

```bash
cp android/key.properties.example android/key.properties
```

Then fill in `storeFile` (absolute path to the .jks), `storePassword`,
`keyAlias` and `keyPassword`. `android/key.properties` is gitignored.

## 3. Build the bundle

```bash
flutter build appbundle --release
```

The AAB lands in `build/app/outputs/bundle/release/app-release.aab`. Play App
Signing handles the final signing key, so keep this upload key for every
future upload.
